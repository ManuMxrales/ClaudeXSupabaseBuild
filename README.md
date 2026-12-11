# Cuadre 🧾

**Se acabó el "yo nomás tomé agua".**

Cuadre es una app web (PWA, se instala en el celular sin tiendas) para dividir la cuenta con tus amigos:

1. **Le tomas foto al ticket** → **Claude** (Anthropic) lo lee y saca cada producto con su precio, aunque tenga rayones, promos o el IVA incluido.
2. **Compartes un QR** → tus amigos entran desde su celular, sin descargar nada ni crear cuenta.
3. **Cada quien toca lo que consumió** → con **Supabase Realtime** todos ven en vivo cuánto paga cada uno, con propina incluida. Cuando todo está asignado: *¡Cuadró! 🎉*

👉 **Pruébalo:** https://cuadre-kohl.vercel.app · mesa de demo: https://cuadre-kohl.vercel.app/t/DEMO01

Hecho en el **Builder Day de Supabase × Claude** (CDMX).

## Tecnologías

| | Para qué |
|---|---|
| **Claude Opus 5.5 (Anthropic API)** | Lee la foto del ticket y devuelve los productos como JSON estructurado |
| **Supabase Edge Functions** | `scan-ticket`: llama a Claude sin exponer la API key |
| **Supabase Postgres** | Mesas, productos, personas y quién marcó qué |
| **Supabase Realtime** | Cambios en vivo (postgres_changes) y quién está conectado (presence) |
| **React + Vite + Tailwind** | La interfaz |
| **PWA (vite-plugin-pwa)** | Se instala como app desde el navegador |
| **Vercel** | Hosting |

## Correr en local

```bash
cp .env.example .env      # VITE_SUPABASE_URL y VITE_SUPABASE_ANON_KEY
npm install
npm run dev
```

Backend: ver [docs/SETUP_SUPABASE.md](docs/SETUP_SUPABASE.md). Contexto para Claude Code: [CLAUDE.md](CLAUDE.md).
