# Cuadre

Divide la cuenta en una mesa: escanea el ticket con Claude, comparte el QR y cada quien marca lo suyo en tiempo real (Supabase Realtime).

Hackatón Claude x Supabase.

- Setup del backend: [docs/SETUP_SUPABASE.md](docs/SETUP_SUPABASE.md)
- Contexto para Claude Code: [CLAUDE.md](CLAUDE.md)

## Cómo verlo

```bash
cp .env.example .env      # llena VITE_SUPABASE_URL y VITE_SUPABASE_ANON_KEY
npm install
npm run dev               # http://localhost:5173
```

**En el celular (misma red wifi):** `npm run dev -- --host` y abre en el celular la URL `Network:` que imprime (ej. `http://192.168.1.20:5173`).

**Instalar como app (PWA):** necesita HTTPS, así que hay que publicarla. En Vercel: importar el repo → framework *Vite* →
agregar las dos variables de `.env` en *Environment Variables* → Deploy. Luego en el celular: Safari → Compartir → *Agregar a inicio*,
o en Chrome → menú → *Instalar app*.

## Estructura

- `src/pages/Home.tsx` — escanear ticket / entrar con código
- `src/pages/BillPage.tsx` — la mesa en vivo (`/t/:code`)
- `src/hooks/useBill.ts` — carga + Realtime + Presence + acciones (marcar, propina, unirse)
- `src/lib/split.ts` — cálculo de cuánto paga cada quien
- `supabase/functions/scan-ticket` — lectura del ticket con Claude
- `supabase/migrations` — esquema
