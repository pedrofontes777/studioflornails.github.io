# Studio Flor · reservas e agenda

Site estático (GitHub Pages) + Supabase.

- `index.html`: página de reservas para clientes (sinal de 50% no Pix). Outro estúdio: `?s=slug`.
- `painel.html`: painel de reservas da dona (login).
- `agenda.html`: agenda, clientes, preços e financeiro (mesmo login).
- `supabase/functions/pix`: Pix automático do Mercado Pago (Edge Function `pix`, segredo `MP_ACCESS_TOKEN`).
- `db/schema.sql`: estrutura do banco.
