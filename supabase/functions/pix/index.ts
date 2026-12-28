// Studio Flor: Mercado Pago Pix for the booking deposit.
//   GET/POST /functions/v1/pix          booking page (create charge / poll status)
//   POST     /functions/v1/pix/webhook  Mercado Pago notifications
// The integ_* database functions only run with the service-role key, which
// exists only inside this function. MP_ACCESS_TOKEN is an Edge Function secret.

const SB_URL = Deno.env.get("SUPABASE_URL")!;
const SB_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
// Trim: a token pasted with spaces or line breaks is sent as an empty value.
const MP_TOKEN = () => (Deno.env.get("MP_ACCESS_TOKEN") || "").replace(/^Bearer\s+/i, "").replace(/\s+/g, "");
const MP = "https://api.mercadopago.com";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "content-type, apikey, authorization, x-client-info",
};
const json = (o: unknown, status = 200) =>
  new Response(JSON.stringify(o), { status, headers: { ...CORS, "Content-Type": "application/json", "Cache-Control": "no-store" } });

async function rpc<T = unknown>(fn: string, args: Record<string, unknown>): Promise<T> {
  const r = await fetch(`${SB_URL}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: { apikey: SB_KEY, Authorization: `Bearer ${SB_KEY}`, "Content-Type": "application/json" },
    body: JSON.stringify(args),
  });
  if (!r.ok) throw new Error(`rpc ${fn} ${r.status}: ${(await r.text()).slice(0, 200)}`);
  return r.json() as Promise<T>;
}

async function mp(path: string, init: RequestInit = {}) {
  const r = await fetch(MP + path, {
    ...init,
    headers: { Authorization: `Bearer ${MP_TOKEN()}`, "Content-Type": "application/json", ...(init.headers || {}) },
  });
  const body = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(`mercadopago ${r.status}: ${JSON.stringify(body).slice(0, 300)}`);
  return body as any;
}

// Confirms the booking only after reading the payment straight from Mercado Pago.
async function syncPayment(paymentId: string | number) {
  const p = await mp(`/v1/payments/${encodeURIComponent(String(paymentId))}`);
  if (p.status !== "approved" || !p.external_reference) return { status: p.status as string, resultado: null };
  const resultado = await rpc<string>("integ_confirmar", {
    p_secret: "", p_codigo: p.external_reference, p_payment_id: String(p.id), p_valor: Number(p.transaction_amount),
  });
  return { status: p.status as string, resultado };
}

type Reserva = { codigo: string; status: string; valor_reserva: number; mp_payment_id: string | null; expira_em: string; servico: string; studio: string; taxa_pct?: number };
// Amount to charge so that, after Mercado Pago's fee, the owner receives the full deposit.
// Rounded up to whole reais: deposit R$ 60 -> Pix R$ 61.
const bruto = (r: Reserva) => { const t = Number(r.taxa_pct || 0) / 100; const v = Number(r.valor_reserva); return t > 0 ? Math.ceil(v / (1 - t) - 1e-9) : v; }; // whole reais, rounded up
const mpDate = (d: Date) => new Date(d.getTime() - 3 * 3600e3).toISOString().replace("Z", "-03:00");

function charge(p: any, r: Reserva) {
  const t = p.point_of_interaction?.transaction_data || {};
  const valor = Number(p.transaction_amount), sinal = Number(r.valor_reserva);
  return { status: "reservado", qr_code: t.qr_code, qr_code_base64: t.qr_code_base64, valor, sinal, taxa: Math.max(0, Math.round((valor - sinal) * 100) / 100), expira_em: r.expira_em };
}

async function webhook(req: Request, url: URL) {
  if (!MP_TOKEN()) return new Response("not configured", { status: 200 });
  const body = await req.json().catch(() => ({} as any));
  const type = body.type || body.topic || url.searchParams.get("type") || url.searchParams.get("topic");
  const id = body?.data?.id || url.searchParams.get("data.id") || url.searchParams.get("id");
  if (type !== "payment" || !id || !/^\d+$/.test(String(id))) return new Response("ignored", { status: 200 });
  try {
    const r = await syncPayment(String(id));
    console.log("mp payment", id, r.status, r.resultado);
    return new Response("ok", { status: 200 });
  } catch (e) {
    console.error(e);
    return new Response("retry", { status: 500 }); // Mercado Pago retries
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  const url = new URL(req.url);
  if (url.pathname.endsWith("/webhook")) return req.method === "POST" ? webhook(req, url) : new Response("ok");
  if (!MP_TOKEN()) return json({ modo: "manual" }, 503);

  const input = req.method === "POST" ? await req.json().catch(() => ({})) : Object.fromEntries(url.searchParams);
  const codigo = String(input.codigo || "").toUpperCase().trim(), whatsapp = String(input.whatsapp || "");
  if (!/^[A-Z0-9]{6}$/.test(codigo)) return json({ erro: "Código inválido." }, 400);

  try {
    // The client must know the booking's WhatsApp number to touch it.
    const st = await rpc<{ status: string } | null>("public_status", { p_codigo: codigo, p_whatsapp: whatsapp });
    if (!st) return json({ erro: "Reserva não encontrada." }, 404);
    const r = await rpc<Reserva | null>("integ_reserva", { p_secret: "", p_codigo: codigo });
    if (!r) return json({ modo: "manual" }, 503);

    if (req.method === "GET") {
      if (r.status === "reservado" && r.mp_payment_id) {
        const s = await syncPayment(r.mp_payment_id);
        if (s.resultado === "confirmado" || s.resultado === "ja_confirmado") return json({ status: "confirmado" });
        return json({ status: r.status, pagamento: s.status });
      }
      return json({ status: r.status });
    }

    if (r.status === "confirmado") return json({ status: "confirmado" });

    // Client went back to fix the booking: cancel the pending charge and free the slot.
    // If the Pix was already paid, confirm instead of cancelling.
    if (input.acao === "cancelar") {
      if (r.status !== "reservado") return json({ status: r.status });
      if (r.mp_payment_id) {
        const p = await mp(`/v1/payments/${r.mp_payment_id}`);
        if (p.status === "approved") { await syncPayment(p.id); return json({ status: "confirmado" }); }
        if (p.status === "pending" || p.status === "in_process") {
          await mp(`/v1/payments/${r.mp_payment_id}`, { method: "PUT", body: JSON.stringify({ status: "cancelled" }) });
        }
      }
      await rpc("integ_cancelar", { p_secret: "", p_codigo: codigo });
      return json({ status: "cancelado" });
    }

    if (r.status !== "reservado") return json({ erro: "Essa reserva não está mais ativa. Faça uma nova reserva." }, 409);
    const expira = new Date(r.expira_em);
    if (expira.getTime() - Date.now() < 31 * 60e3) return json({ erro: "O prazo dessa reserva acabou. Faça uma nova reserva." }, 409);

    if (r.mp_payment_id) {
      const p = await mp(`/v1/payments/${r.mp_payment_id}`);
      if (p.status === "pending") return json(charge(p, r));
      if (p.status === "approved") { await syncPayment(p.id); return json({ status: "confirmado" }); }
    }
    const p = await mp("/v1/payments", {
      method: "POST",
      headers: { "X-Idempotency-Key": `${codigo}-${r.mp_payment_id || "1"}` },
      body: JSON.stringify({
        transaction_amount: bruto(r),
        description: `Sinal ${r.servico} - ${r.studio} (${codigo})`.slice(0, 120),
        payment_method_id: "pix",
        external_reference: codigo,
        notification_url: `${SB_URL}/functions/v1/pix/webhook`,
        date_of_expiration: mpDate(expira),
        payer: { email: `reserva.${codigo.toLowerCase()}@studioflor.app` },
      }),
    });
    await rpc("integ_set_payment", { p_secret: "", p_codigo: codigo, p_payment_id: String(p.id) });
    return json(charge(p, r));
  } catch (e) {
    console.error(e);
    return json({ modo: "manual" }, 503);
  }
});
