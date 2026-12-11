# Setup de Supabase + Claude

> **Estado actual:** ya está configurado en el proyecto **Quadre** de Josué (ref `jvondnmirpzgkdqdhjzt`, us-east-2):
> tablas creadas y `scan-ticket` publicada. Para trabajar solo necesitas el `.env` (paso 7).
> Los pasos de abajo sirven si hay que rehacerlo en otro proyecto.

Tiempo estimado: 10 min. Necesitas tener el Supabase CLI con sesión iniciada (`supabase login`).

## 1. Crear el proyecto de Supabase

En https://supabase.com/dashboard → **New project**:

- Nombre: `cuadre`
- Región: la más cercana (p. ej. *East US*)
- Contraseña de la base de datos: guárdala, la pide el paso 3

Cuando termine de crearse, copia el **Project ref**: es lo que va después de `/project/` en la URL del dashboard
(`https://supabase.com/dashboard/project/<REF>`).

## 2. Clonar el repo

```bash
git clone git@github.com:ManuMxrales/ClaudeXSupabaseBuild.git
cd ClaudeXSupabaseBuild
```

## 3. Conectar el repo al proyecto y crear las tablas

```bash
supabase link --project-ref <REF>      # pide la contraseña de la BD
supabase db push                       # crea bills, items, participants, claims + Realtime
```

Verifica en el dashboard → **Table Editor** que aparezcan las 4 tablas.

## 4. API key de Claude (Anthropic)

1. Entra a https://console.anthropic.com con la cuenta que tiene los créditos del hackatón.
2. **API Keys → Create key**.
3. (Recomendado) **Limits** → pon un límite de gasto mensual, p. ej. 20 USD.
4. Guárdala como secret de Supabase (no la subas al repo ni la pegues en el chat):

```bash
supabase secrets set ANTHROPIC_API_KEY=sk-ant-...
```

## 5. Publicar la Edge Function

```bash
supabase functions deploy scan-ticket --no-verify-jwt
```

## 6. Probarla con una foto de ticket

```bash
sips -Z 1568 ticket.jpg --out /tmp/t.jpg   # reduce la foto (macOS)
printf '{"image_base64":"%s"}' "$(base64 -i /tmp/t.jpg | tr -d '\n')" > /tmp/body.json
curl -s -X POST "https://<REF>.supabase.co/functions/v1/scan-ticket" \
  -H "Content-Type: application/json" --data @/tmp/body.json
```

Debe responder algo como `{"establishment":"...","currency":"MXN","items":[...],"total":...}`.
Si falla: `supabase functions logs scan-ticket` o dashboard → Edge Functions → scan-ticket → Logs.

## 7. Pasarle al equipo las llaves públicas

Dashboard → **Project Settings → API Keys**. Manda por privado (no en el repo):

```
VITE_SUPABASE_URL=https://<REF>.supabase.co
VITE_SUPABASE_ANON_KEY=<Publishable key (sb_publishable_...) o la anon key legacy>
```

Cada quien las pone en un archivo `.env` en la raíz del repo (ver `.env.example`).
Estas dos llaves son públicas (van en el frontend). La **secret / service_role key NO se usa** y no se comparte.
