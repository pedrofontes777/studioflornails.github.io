// Studio Flor: shared helpers for the booking page and the owner panel.
window.SF = (() => {
  const URL_ = 'https://pemlrrtaqoehqxprstet.supabase.co';
  const KEY = 'sb_publishable_11Il4CpBgtgexa-J1uycIg_SneFlk3_';
  const sb = window.supabase.createClient(URL_, KEY, { auth: { persistSession: true, storageKey: 'sf-painel-auth' } });

  const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  // Whole amounts without cents (R$ 61), other amounts with cents (R$ 37,50).
  const brl = n => { const v = +n || 0; return new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL', minimumFractionDigits: Number.isInteger(Math.round(v * 100) / 100) ? 0 : 2, maximumFractionDigits: 2 }).format(v); };
  const pad = n => String(n).padStart(2, '0');
  const ymd = d => d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate());
  const parse = s => { const [y, m, d] = String(s).split('-').map(Number); return new Date(y, (m || 1) - 1, d || 1); };
  const today = () => ymd(new Date());
  const addDays = (s, n) => { const d = parse(s); d.setDate(d.getDate() + n); return ymd(d); };
  const longDate = s => parse(s).toLocaleDateString('pt-BR', { weekday: 'long', day: 'numeric', month: 'long' });
  const shortDate = s => parse(s).toLocaleDateString('pt-BR', { day: '2-digit', month: 'short' }).replace('.', '');
  const cap = s => s ? s[0].toUpperCase() + s.slice(1) : s;
  const digits = v => String(v || '').replace(/\D/g, '');
  const phone = v => { let d = digits(v); if (d.length === 10 || d.length === 11) d = '55' + d; return d; };
  const mask = v => { let d = digits(v); if (d.length > 11 && d.startsWith('55')) d = d.slice(2); d = d.slice(0, 11);
    if (d.length <= 2) return d; if (d.length <= 7) return `(${d.slice(0, 2)}) ${d.slice(2)}`; return `(${d.slice(0, 2)}) ${d.slice(2, 7)}-${d.slice(7)}`; };
  const fill = (tpl, v) => String(tpl || '').replace(/\{(\w+)\}/g, (m, k) => v[k] ?? m);
  const wa = (num, msg) => 'https://wa.me/' + phone(num) + '?text=' + encodeURIComponent(msg);
  const dur = m => { m = +m || 0; const h = Math.floor(m / 60), r = m % 60; return h ? (r ? `${h}h${pad(r)}` : `${h}h`) : `${r} min`; };

  // Static Pix BR Code (EMV), Banco Central spec.
  const ascii = (v, max) => String(v || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^\x20-\x7E]/g, '').trim().slice(0, max);
  const tlv = (id, v) => id + String(v.length).padStart(2, '0') + v;
  const crc16 = s => { let c = 0xffff; for (let i = 0; i < s.length; i++) { c ^= s.charCodeAt(i) << 8; for (let b = 0; b < 8; b++) c = (c & 0x8000) ? ((c << 1) ^ 0x1021) & 0xffff : (c << 1) & 0xffff; } return c.toString(16).toUpperCase().padStart(4, '0'); };
  // The panel saves the key already normalized per type; here it is used as stored.
  const pixKey = k => String(k || '').trim();
  // Normalize a key typed by the owner, given its type.
  const normKey = (tipo, k) => { k = String(k || '').trim(); const d = digits(k);
    if (tipo === 'cpf') return d.length === 11 ? d : null;
    if (tipo === 'cnpj') return d.length === 14 ? d : null;
    if (tipo === 'celular') { const n = d.length === 10 || d.length === 11 ? '55' + d : d; return /^55\d{10,11}$/.test(n) ? '+' + n : null; }
    if (tipo === 'email') return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(k) ? k.toLowerCase() : null;
    if (tipo === 'aleatoria') return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(k) ? k.toLowerCase() : null;
    return null; };
  const keyType = k => { k = String(k || ''); if (!k) return 'cpf'; if (k.includes('@')) return 'email'; if (k.startsWith('+')) return 'celular';
    if (/^[0-9a-f-]{36}$/i.test(k)) return 'aleatoria'; return digits(k).length === 14 ? 'cnpj' : 'cpf'; };
  const pix = ({ chave, nome, cidade, valor, txid }) => {
    const mai = tlv('00', 'br.gov.bcb.pix') + tlv('01', pixKey(chave));
    const body = tlv('00', '01') + tlv('26', mai) + tlv('52', '0000') + tlv('53', '986') + tlv('54', Math.max(0, +valor || 0).toFixed(2))
      + tlv('58', 'BR') + tlv('59', ascii(nome, 25) || 'RECEBEDOR') + tlv('60', ascii(cidade, 15) || 'BRASIL') + tlv('62', tlv('05', ascii(txid, 25).replace(/[^A-Za-z0-9]/g, '') || '***')) + '6304';
    return body + crc16(body);
  };

  let tt; const toast = m => { clearTimeout(tt); let el = document.querySelector('.toast'); if (!el) { el = document.createElement('div'); el.className = 'toast'; el.setAttribute('role', 'status'); document.body.append(el); } el.textContent = m; tt = setTimeout(() => el.remove(), 3200); };
  const copy = async (text, okMsg) => { try { await navigator.clipboard.writeText(text); toast(okMsg || 'Copiado!'); } catch { const t = document.createElement('textarea'); t.value = text; document.body.append(t); t.select(); try { document.execCommand('copy'); toast(okMsg || 'Copiado!'); } catch { toast('Não deu pra copiar. Segure o texto e copie.'); } t.remove(); } };

  const PIX_API = URL_ + '/functions/v1/pix';
  // Booking link for a slug, relative to wherever the site is hosted.
  const bookingUrl = slug => { const u = new URL('./', location.href); const s = slug || 'studioflor'; return s === 'studioflor' ? u.href : u.href + '?s=' + encodeURIComponent(s); };
  return { sb, URL: URL_, PIX_API, bookingUrl, esc, brl, pad, ymd, parse, today, addDays, longDate, shortDate, cap, digits, phone, mask, fill, wa, dur, pix, crc16, normKey, keyType, toast, copy };
})();
