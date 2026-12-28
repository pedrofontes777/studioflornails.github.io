-- Studio Flor: full schema for a fresh Supabase project.
-- Owner tables are protected by RLS (each account sees only its own rows).
-- The public booking page only talks to the SECURITY DEFINER functions below.

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

-- ---------- tables ----------
CREATE TABLE public.clientes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL DEFAULT auth.uid(),
  nome text NOT NULL DEFAULT '', whats text NOT NULL DEFAULT '', niver text NOT NULL DEFAULT '', obs text NOT NULL DEFAULT '',
  avisos jsonb NOT NULL DEFAULT '{}'::jsonb, created_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE public.servicos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL DEFAULT auth.uid(),
  nome text NOT NULL DEFAULT '', preco numeric NOT NULL DEFAULT 0, dur integer NOT NULL DEFAULT 60, ciclo integer NOT NULL DEFAULT 0,
  publico boolean NOT NULL DEFAULT true, created_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE public.atendimentos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL DEFAULT auth.uid(),
  cliente_id uuid REFERENCES public.clientes(id) ON DELETE SET NULL, servico_id uuid REFERENCES public.servicos(id) ON DELETE SET NULL,
  data date NOT NULL, hora text NOT NULL DEFAULT '09:00', preco numeric NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'agendado' CHECK (status IN ('agendado','confirmado','feito','faltou','cancelado','reservado')),
  pago boolean NOT NULL DEFAULT false, forma text NOT NULL DEFAULT 'pix' CHECK (forma IN ('pix','dinheiro','debito','credito')),
  obs text NOT NULL DEFAULT '', lembrado boolean NOT NULL DEFAULT false, pos boolean NOT NULL DEFAULT false,
  origem text NOT NULL DEFAULT 'manual', valor_reserva numeric, codigo text, comprovante_path text, valor_pago numeric NOT NULL DEFAULT 0,
  mp_payment_id text, pago_em timestamptz, created_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE public.despesas (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL DEFAULT auth.uid(),
  "desc" text NOT NULL DEFAULT '', valor numeric NOT NULL DEFAULT 0, data date NOT NULL, created_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE public.bloqueios (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), user_id uuid NOT NULL DEFAULT auth.uid(),
  data date NOT NULL, inicio time, fim time, motivo text NOT NULL DEFAULT '', created_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE public.config (
  user_id uuid PRIMARY KEY DEFAULT auth.uid(),
  ciclo integer NOT NULL DEFAULT 20, sumida integer NOT NULL DEFAULT 45, meta numeric NOT NULL DEFAULT 4000,
  t_agend text NOT NULL DEFAULT 'Oi, {nome}! Seu horário tá marcado: {data}, às {hora} ({servico}). Qualquer imprevisto me avisa por aqui, tá? Te espero no Studio 🤍',
  t_conf text NOT NULL DEFAULT 'Oi, {nome}! Passando pra confirmar seu horário amanhã às {hora} ({servico}). Posso contar com você? 💅',
  t_manut text NOT NULL DEFAULT 'Oi, {nome}! Já faz {dias} dias da sua última manutenção. Bora deixar essas unhas impecáveis de novo? Me fala o melhor dia que eu separo seu horário 🤍',
  t_sumida text NOT NULL DEFAULT 'Oi, {nome}, quanto tempo! Senti sua falta aqui no Studio. Abri uns horários essa semana, quer que eu guarde um pra você?',
  t_niver text NOT NULL DEFAULT 'Feliz aniversário, {nome}! 🎉 Que seu ano seja lindo. Tem um mimo te esperando no seu próximo horário aqui no Studio 🤍',
  t_pos text NOT NULL DEFAULT 'Oi, {nome}! Amou as unhas? Se puder, me manda uma fotinho delas no dia a dia, eu adoro ver 🥰',
  reservas_ativas boolean NOT NULL DEFAULT true, slug text NOT NULL DEFAULT 'studioflor',
  nome_exibicao text NOT NULL DEFAULT 'Studio Flor Nails', profissional text NOT NULL DEFAULT 'Evelyn Felix',
  whatsapp_dona text NOT NULL DEFAULT '5512996622311',
  pix_chave text NOT NULL DEFAULT '', pix_nome text NOT NULL DEFAULT 'EVELYN FELIX', pix_cidade text NOT NULL DEFAULT 'UBATUBA',
  cobranca text NOT NULL DEFAULT 'sinal' CHECK (cobranca IN ('integral','sinal')), sinal_pct integer NOT NULL DEFAULT 50,
  horarios jsonb NOT NULL DEFAULT '{"0":{"aberto":false,"inicio":"09:00","fim":"18:00","pausa_inicio":"12:00","pausa_fim":"13:00"},"1":{"aberto":false,"inicio":"09:00","fim":"18:00","pausa_inicio":"12:00","pausa_fim":"13:00"},"2":{"aberto":true,"inicio":"09:00","fim":"18:00","pausa_inicio":"12:00","pausa_fim":"13:00"},"3":{"aberto":true,"inicio":"09:00","fim":"18:00","pausa_inicio":"12:00","pausa_fim":"13:00"},"4":{"aberto":true,"inicio":"09:00","fim":"18:00","pausa_inicio":"12:00","pausa_fim":"13:00"},"5":{"aberto":true,"inicio":"09:00","fim":"18:00","pausa_inicio":"12:00","pausa_fim":"13:00"},"6":{"aberto":true,"inicio":"09:00","fim":"18:00","pausa_inicio":"12:00","pausa_fim":"13:00"}}'::jsonb,
  passo_min integer NOT NULL DEFAULT 30, antecedencia_horas integer NOT NULL DEFAULT 2, janela_dias integer NOT NULL DEFAULT 30, expira_horas integer NOT NULL DEFAULT 2,
  endereco text NOT NULL DEFAULT '', regras text NOT NULL DEFAULT '',
  t_reserva_ok text NOT NULL DEFAULT 'Oi, {nome}! Pix recebido, seu horário está confirmado: {data} às {hora} ({servico}). Te espero no Studio 🤍',
  t_reserva_recusa text NOT NULL DEFAULT 'Oi, {nome}! Não consegui confirmar seu Pix, então seu horário ficou disponível novamente. Qualquer dúvida me chama por aqui 🤍');
CREATE TABLE public.integracao (id integer PRIMARY KEY DEFAULT 1 CHECK (id = 1), secret_hash text NOT NULL);

CREATE UNIQUE INDEX config_slug_key ON public.config (lower(slug));
CREATE UNIQUE INDEX atendimentos_codigo_key ON public.atendimentos (codigo) WHERE codigo IS NOT NULL;
CREATE INDEX ON public.clientes (user_id); CREATE INDEX ON public.servicos (user_id);
CREATE INDEX ON public.atendimentos (user_id, data); CREATE INDEX ON public.atendimentos (cliente_id); CREATE INDEX ON public.atendimentos (servico_id);
CREATE INDEX ON public.despesas (user_id, data); CREATE INDEX ON public.bloqueios (user_id, data);

-- ---------- access ----------
GRANT SELECT, INSERT, UPDATE, DELETE ON public.clientes, public.servicos, public.atendimentos, public.despesas, public.config, public.bloqueios TO authenticated;
REVOKE ALL ON public.clientes, public.servicos, public.atendimentos, public.despesas, public.config, public.bloqueios, public.integracao FROM anon;
REVOKE ALL ON public.integracao FROM authenticated;
ALTER TABLE public.clientes ENABLE ROW LEVEL SECURITY; ALTER TABLE public.servicos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.atendimentos ENABLE ROW LEVEL SECURITY; ALTER TABLE public.despesas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.config ENABLE ROW LEVEL SECURITY; ALTER TABLE public.bloqueios ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.integracao ENABLE ROW LEVEL SECURITY;
CREATE POLICY "own clientes" ON public.clientes FOR ALL TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "own servicos" ON public.servicos FOR ALL TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "own atendimentos" ON public.atendimentos FOR ALL TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "own despesas" ON public.despesas FOR ALL TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "own config" ON public.config FOR ALL TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);
CREATE POLICY "own bloqueios" ON public.bloqueios FOR ALL TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);

-- New account: give it a config row; only the first one gets the public slug.
CREATE OR REPLACE FUNCTION public.on_new_user() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  INSERT INTO public.config (user_id, slug)
  VALUES (NEW.id, CASE WHEN EXISTS (SELECT 1 FROM public.config WHERE lower(slug) = 'studioflor') THEN 'conta-' || substr(NEW.id::text, 1, 8) ELSE 'studioflor' END)
  ON CONFLICT (user_id) DO NOTHING;
  RETURN NEW;
END; $$;
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.on_new_user();

-- ---------- public booking functions ----------
CREATE OR REPLACE FUNCTION public.public_perfil(p_slug text) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_cfg public.config%rowtype; v_services jsonb; v_out jsonb;
BEGIN
  SELECT * INTO v_cfg FROM public.config c WHERE lower(c.slug) = lower(trim(p_slug)) AND c.reservas_ativas LIMIT 1;
  IF NOT FOUND THEN RETURN NULL; END IF;
  SELECT coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'nome', s.nome, 'preco', s.preco, 'dur', s.dur) ORDER BY s.nome), '[]'::jsonb) INTO v_services
    FROM public.servicos s WHERE s.user_id = v_cfg.user_id AND s.publico;
  v_out := jsonb_build_object('nome_exibicao', v_cfg.nome_exibicao, 'profissional', v_cfg.profissional, 'endereco', v_cfg.endereco, 'regras', v_cfg.regras,
    'cobranca', v_cfg.cobranca, 'sinal_pct', v_cfg.sinal_pct, 'pix_nome', v_cfg.pix_nome, 'pix_cidade', v_cfg.pix_cidade,
    'whatsapp_dona', v_cfg.whatsapp_dona, 'expira_horas', v_cfg.expira_horas, 'servicos', v_services);
  IF nullif(v_cfg.pix_chave, '') IS NOT NULL THEN v_out := v_out || jsonb_build_object('pix_chave', v_cfg.pix_chave); END IF;
  RETURN v_out;
END; $$;

CREATE OR REPLACE FUNCTION public.public_disponibilidade(p_slug text, p_servico_id uuid, p_data_inicio date, p_data_fim date)
RETURNS TABLE (data date, hora text) LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_cfg public.config%rowtype; v_dur integer; v_now timestamp; v_start date; v_end date; v_d date; v_h jsonb;
  v_inicio time; v_fim time; v_pi time; v_pf time; v_day_start timestamp; v_pause_start timestamp; v_pause_end timestamp;
  v_s timestamp; v_e timestamp; v_min integer; v_step integer; v_total integer; v_min_start timestamp;
BEGIN
  SELECT * INTO v_cfg FROM public.config c WHERE lower(c.slug) = lower(trim(p_slug)) AND c.reservas_ativas LIMIT 1;
  IF NOT FOUND THEN RETURN; END IF;
  SELECT s.dur INTO v_dur FROM public.servicos s WHERE s.id = p_servico_id AND s.user_id = v_cfg.user_id AND s.publico;
  IF NOT FOUND THEN RETURN; END IF;
  v_now := now() AT TIME ZONE 'America/Sao_Paulo';
  v_start := greatest(coalesce(p_data_inicio, v_now::date), v_now::date);
  v_end := least(coalesce(p_data_fim, v_now::date + v_cfg.janela_dias), v_now::date + greatest(0, v_cfg.janela_dias));
  IF v_start > v_end THEN RETURN; END IF;
  v_min_start := v_now + make_interval(hours => greatest(0, v_cfg.antecedencia_horas));
  v_step := greatest(5, coalesce(v_cfg.passo_min, 30));
  FOR v_d IN SELECT d::date FROM generate_series(v_start, v_end, interval '1 day') AS d LOOP
    v_h := v_cfg.horarios -> extract(dow from v_d)::integer::text;
    IF v_h IS NULL OR coalesce((v_h ->> 'aberto')::boolean, false) IS NOT TRUE THEN CONTINUE; END IF;
    v_inicio := coalesce(nullif(v_h ->> 'inicio', '')::time, '09:00'); v_fim := coalesce(nullif(v_h ->> 'fim', '')::time, '18:00');
    v_pi := nullif(v_h ->> 'pausa_inicio', '')::time; v_pf := nullif(v_h ->> 'pausa_fim', '')::time;
    v_day_start := v_d + v_inicio;
    v_total := floor(extract(epoch from ((v_d + v_fim) - v_day_start)) / 60)::integer;
    IF v_total < v_dur THEN CONTINUE; END IF;
    IF EXISTS (SELECT 1 FROM public.bloqueios b WHERE b.user_id = v_cfg.user_id AND b.data = v_d AND (b.inicio IS NULL OR b.fim IS NULL)) THEN CONTINUE; END IF;
    v_pause_start := v_d + v_pi; v_pause_end := v_d + v_pf;
    FOR v_min IN 0..(v_total - v_dur) BY v_step LOOP
      v_s := v_day_start + make_interval(mins => v_min); v_e := v_s + make_interval(mins => v_dur);
      IF v_s < v_min_start THEN CONTINUE; END IF;
      IF v_pause_start IS NOT NULL AND v_pause_end IS NOT NULL AND v_s < v_pause_end AND v_e > v_pause_start THEN CONTINUE; END IF;
      IF EXISTS (SELECT 1 FROM public.bloqueios b WHERE b.user_id = v_cfg.user_id AND b.data = v_d AND b.inicio IS NOT NULL AND b.fim IS NOT NULL
                 AND v_s < (v_d + b.fim) AND v_e > (v_d + b.inicio)) THEN CONTINUE; END IF;
      IF EXISTS (SELECT 1 FROM public.atendimentos a LEFT JOIN public.servicos s ON s.id = a.servico_id
                 WHERE a.user_id = v_cfg.user_id AND a.data = v_d AND a.status IN ('agendado','confirmado','reservado')
                   AND (a.status <> 'reservado' OR a.comprovante_path IS NOT NULL OR a.created_at > now() - make_interval(hours => greatest(1, v_cfg.expira_horas)))
                   AND v_s < (v_d + a.hora::time + make_interval(mins => coalesce(s.dur, 60))) AND v_e > (v_d + a.hora::time)) THEN CONTINUE; END IF;
      data := v_d; hora := to_char(v_s, 'HH24:MI'); RETURN NEXT;
    END LOOP;
  END LOOP;
END; $$;

CREATE OR REPLACE FUNCTION public.norm_whats(p text) RETURNS text LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
  SELECT CASE WHEN length(regexp_replace(coalesce(p, ''), '\D', '', 'g')) IN (10, 11) THEN '55' || regexp_replace(p, '\D', '', 'g') ELSE regexp_replace(coalesce(p, ''), '\D', '', 'g') END;
$$;

CREATE OR REPLACE FUNCTION public.public_reservar(p_slug text, p_servico_id uuid, p_data date, p_hora text, p_nome text, p_whatsapp text, p_obs text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_cfg public.config%rowtype; v_sv public.servicos%rowtype; v_cli_id uuid; v_whats text; v_codigo text; v_valor numeric; v_open integer;
BEGIN
  SELECT * INTO v_cfg FROM public.config c WHERE lower(c.slug) = lower(trim(p_slug)) AND c.reservas_ativas FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'Esta página de reservas não está disponível.'); END IF;
  SELECT * INTO v_sv FROM public.servicos s WHERE s.id = p_servico_id AND s.user_id = v_cfg.user_id AND s.publico;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'Serviço não encontrado.'); END IF;
  IF length(trim(coalesce(p_nome, ''))) < 2 THEN RETURN jsonb_build_object('ok', false, 'erro', 'Informe seu nome.'); END IF;
  v_whats := public.norm_whats(p_whatsapp);
  IF length(v_whats) NOT IN (12, 13) THEN RETURN jsonb_build_object('ok', false, 'erro', 'Confira o WhatsApp com DDD.'); END IF;
  SELECT count(*) INTO v_open FROM public.atendimentos a JOIN public.clientes c ON c.id = a.cliente_id
    WHERE a.user_id = v_cfg.user_id AND a.status = 'reservado' AND public.norm_whats(c.whats) = v_whats
      AND a.created_at > now() - make_interval(hours => greatest(1, v_cfg.expira_horas));
  IF v_open >= 3 THEN RETURN jsonb_build_object('ok', false, 'erro', 'Você já tem 3 reservas aguardando Pix. Conclua uma delas ou fale com a Evelyn.'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.public_disponibilidade(p_slug, p_servico_id, p_data, p_data) d WHERE d.data = p_data AND d.hora = p_hora) THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'Esse horário acabou de ser reservado. Escolha outro horário.');
  END IF;
  SELECT c.id INTO v_cli_id FROM public.clientes c WHERE c.user_id = v_cfg.user_id AND public.norm_whats(c.whats) = v_whats LIMIT 1;
  IF v_cli_id IS NULL THEN
    INSERT INTO public.clientes (user_id, nome, whats) VALUES (v_cfg.user_id, trim(p_nome), v_whats) RETURNING id INTO v_cli_id;
  END IF;
  LOOP
    v_codigo := 'SF' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 4));
    EXIT WHEN NOT EXISTS (SELECT 1 FROM public.atendimentos a WHERE a.codigo = v_codigo);
  END LOOP;
  v_valor := CASE WHEN v_cfg.cobranca = 'sinal' THEN round(v_sv.preco * v_cfg.sinal_pct / 100.0, 2) ELSE v_sv.preco END;
  INSERT INTO public.atendimentos (user_id, cliente_id, servico_id, data, hora, preco, status, pago, forma, obs, origem, valor_reserva, codigo, valor_pago)
    VALUES (v_cfg.user_id, v_cli_id, v_sv.id, p_data, p_hora, v_sv.preco, 'reservado', false, 'pix', left(coalesce(p_obs, ''), 500), 'online', v_valor, v_codigo, 0);
  RETURN jsonb_build_object('ok', true, 'codigo', v_codigo, 'valor_reserva', v_valor);
END; $$;

CREATE OR REPLACE FUNCTION public.public_anexar_comprovante(p_codigo text, p_whatsapp text, p_path text) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid;
BEGIN
  SELECT a.id INTO v_id FROM public.atendimentos a JOIN public.clientes c ON c.id = a.cliente_id
    WHERE a.codigo = upper(trim(p_codigo)) AND a.origem = 'online' AND a.status = 'reservado' AND public.norm_whats(c.whats) = public.norm_whats(p_whatsapp) LIMIT 1;
  IF v_id IS NULL OR p_path IS NULL OR p_path NOT LIKE upper(trim(p_codigo)) || '/%' THEN RETURN false; END IF;
  UPDATE public.atendimentos SET comprovante_path = p_path WHERE id = v_id;
  RETURN true;
END; $$;

CREATE OR REPLACE FUNCTION public.public_status(p_codigo text, p_whatsapp text) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT jsonb_build_object('status', a.status, 'valor_pago', a.valor_pago) FROM public.atendimentos a JOIN public.clientes c ON c.id = a.cliente_id
  WHERE a.codigo = upper(trim(p_codigo)) AND a.origem = 'online' AND public.norm_whats(c.whats) = public.norm_whats(p_whatsapp) LIMIT 1;
$$;

-- ---------- Mercado Pago integration (called by Netlify Functions with a shared secret) ----------
CREATE OR REPLACE FUNCTION public.integ_ok(p_secret text) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT EXISTS (SELECT 1 FROM public.integracao i WHERE i.secret_hash = encode(extensions.digest(coalesce(p_secret, ''), 'sha256'), 'hex'));
$$;

CREATE OR REPLACE FUNCTION public.integ_reserva(p_secret text, p_codigo text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE r jsonb;
BEGIN
  IF NOT public.integ_ok(p_secret) THEN RETURN NULL; END IF;
  SELECT jsonb_build_object('codigo', a.codigo, 'status', a.status, 'valor_reserva', a.valor_reserva, 'preco', a.preco, 'mp_payment_id', a.mp_payment_id,
    'expira_em', a.created_at + make_interval(hours => greatest(1, cfg.expira_horas)), 'servico', s.nome, 'data', a.data, 'hora', a.hora, 'studio', cfg.nome_exibicao)
  INTO r FROM public.atendimentos a JOIN public.config cfg ON cfg.user_id = a.user_id LEFT JOIN public.servicos s ON s.id = a.servico_id
  WHERE a.codigo = upper(trim(p_codigo)) AND a.origem = 'online';
  RETURN r;
END; $$;

CREATE OR REPLACE FUNCTION public.integ_set_payment(p_secret text, p_codigo text, p_payment_id text) RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NOT public.integ_ok(p_secret) THEN RETURN false; END IF;
  UPDATE public.atendimentos SET mp_payment_id = p_payment_id WHERE codigo = upper(trim(p_codigo)) AND origem = 'online' AND status = 'reservado';
  RETURN FOUND;
END; $$;

CREATE OR REPLACE FUNCTION public.integ_confirmar(p_secret text, p_codigo text, p_payment_id text, p_valor numeric) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE a public.atendimentos%rowtype;
BEGIN
  IF NOT public.integ_ok(p_secret) THEN RETURN 'negado'; END IF;
  SELECT * INTO a FROM public.atendimentos x WHERE x.codigo = upper(trim(p_codigo)) AND x.origem = 'online' FOR UPDATE;
  IF NOT FOUND THEN RETURN 'nao_encontrado'; END IF;
  IF a.status = 'confirmado' AND a.mp_payment_id = p_payment_id THEN RETURN 'ja_confirmado'; END IF;
  IF a.status <> 'reservado' THEN
    IF a.obs NOT LIKE '%[Pix do sinal recebido%' THEN
      UPDATE public.atendimentos SET obs = trim(obs || ' [Pix do sinal recebido depois do cancelamento: devolver ou remarcar]'), mp_payment_id = p_payment_id WHERE id = a.id;
    END IF;
    RETURN 'conflito';
  END IF;
  IF p_valor + 0.009 < coalesce(a.valor_reserva, 0) THEN RETURN 'valor_menor'; END IF;
  UPDATE public.atendimentos SET status = 'confirmado', mp_payment_id = p_payment_id, valor_pago = p_valor, pago = (p_valor + 0.009 >= a.preco), forma = 'pix', pago_em = now() WHERE id = a.id;
  RETURN 'confirmado';
END; $$;

REVOKE ALL ON FUNCTION public.integ_ok(text), public.on_new_user() FROM public, anon, authenticated;
REVOKE ALL ON FUNCTION public.public_perfil(text), public.public_disponibilidade(text, uuid, date, date), public.public_reservar(text, uuid, date, text, text, text, text),
  public.public_anexar_comprovante(text, text, text), public.public_status(text, text), public.integ_reserva(text, text),
  public.integ_set_payment(text, text, text), public.integ_confirmar(text, text, text, numeric) FROM public;
GRANT EXECUTE ON FUNCTION public.public_perfil(text), public.public_disponibilidade(text, uuid, date, date), public.public_reservar(text, uuid, date, text, text, text, text),
  public.public_anexar_comprovante(text, text, text), public.public_status(text, text), public.integ_reserva(text, text),
  public.integ_set_payment(text, text, text), public.integ_confirmar(text, text, text, numeric) TO anon, authenticated;

-- ---------- receipts storage (clients upload, only the owner reads) ----------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('comprovantes', 'comprovantes', false, 5242880, ARRAY['image/jpeg','image/png','image/webp','image/heic','image/heif','application/pdf'])
ON CONFLICT (id) DO NOTHING;
CREATE POLICY "comprovantes anon insert" ON storage.objects FOR INSERT TO anon WITH CHECK (bucket_id = 'comprovantes' AND name ~ '^[A-Z0-9]{6}/[^/]+$');
CREATE POLICY "comprovantes owner read" ON storage.objects FOR SELECT TO authenticated USING (bucket_id = 'comprovantes' AND EXISTS (
  SELECT 1 FROM public.atendimentos a WHERE a.user_id = (select auth.uid()) AND a.codigo = (storage.foldername(name))[1]));

-- ---------- realtime for the owner screens ----------
ALTER PUBLICATION supabase_realtime ADD TABLE public.atendimentos, public.clientes, public.servicos, public.despesas, public.bloqueios;
