# Cuadre

PWA para dividir la cuenta en una mesa, hecha para el hackatón Claude x Supabase.
Es una versión web mínima del flujo "dividir cuenta" de Debtio.

## Flujo del MVP

1. Inicio (`/`): el anfitrión toma foto del ticket → Edge Function `scan-ticket` → Claude devuelve los productos → se crea la mesa (`bills` + `items`) → redirige a `/t/:code`.
2. Mesa (`/t/:code`): cada persona escribe su nombre (sin cuenta; su id vive en localStorage) y toca los productos que consumió.
   Si varias personas marcan el mismo producto, se divide en partes iguales.
3. Realtime: todos ven en vivo quién marcó qué, la propina elegida y el total de cada persona.
4. Compartir: QR y link de la mesa.

Fuera del MVP: login, guardar la foto, editar productos, dividir por unidades, descuentos.

## Stack

- Vite + React 19 + TypeScript, Tailwind v4 (`@tailwindcss/vite`), `vite-plugin-pwa`, `react-router` (modo declarativo: `BrowserRouter`/`Routes`).
- Supabase: Postgres + Realtime (postgres_changes + presence). Sin auth: RLS abierta para `anon` (atajo de hackatón, ver migración).
- Claude: `supabase/functions/scan-ticket` (Deno, `npm:@anthropic-ai/sdk`), modelo `claude-opus-5-5`, salida JSON con `output_config.format`.
  La API key vive solo en los secrets de Supabase (`ANTHROPIC_API_KEY`), nunca en el frontend.

## Estructura

- `supabase/migrations/` — esquema: `bills`, `items`, `participants`, `claims`.
- `supabase/functions/scan-ticket/` — OCR del ticket con Claude.
- `src/lib/` — `supabase.ts`, `types.ts`, `split.ts` (cálculo), `identity.ts` (localStorage), `utils.ts`.
- `src/hooks/useBill.ts` — carga de la mesa + Realtime + Presence + acciones.
- `src/components/ui.tsx` — Logo, Avatar, Spinner.
- `src/pages/` — `Home` (escanear) y `BillPage` (la mesa en vivo).
- `docs/SETUP_SUPABASE.md` — cómo crear el proyecto, publicar la función y obtener las llaves.

## Comandos

- `npm run dev` — desarrollo (necesita `.env`, ver `.env.example`).
- `npm run build` — typecheck + build de producción.
- `supabase db push` / `supabase functions deploy scan-ticket --no-verify-jwt` — backend.

## Convenciones

- UI en español, montos con `Intl.NumberFormat` según `bills.currency`.
- Mobile first: la mayoría abre la mesa desde el celular escaneando el QR.
- Cambios de esquema = nueva migración en `supabase/migrations/`, nunca editar una ya aplicada.
