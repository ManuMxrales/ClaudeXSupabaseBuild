// Lee la foto de un ticket con Claude y devuelve los productos como JSON.
// Prompt portado de la función ocr-ticket de Debtio.
import Anthropic from "npm:@anthropic-ai/sdk@^1.20.0";

// API key desde los secrets de Supabase (acepta también el nombre con typo que quedó guardado).
// Las llaves de usuario (sk-ant-usr-...) necesitan además el ID del workspace.
const workspaceId = Deno.env.get("ANTHROPIC_WORKSPACE_ID");
const client = new Anthropic({
  apiKey: Deno.env.get("ANTHROPIC_API_KEY") ?? Deno.env.get("ANTRHOPIC_API_KEY"),
  defaultHeaders: workspaceId ? { "anthropic-workspace-id": workspaceId } : undefined,
});

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

const SYSTEM_PROMPT =
  `Eres un experto en leer tickets y recibos de restaurantes y comercios (especialmente de México) y extraer su contenido como JSON conforme al esquema.

Reglas de extracción:
1. COLUMNAS: Muchos tickets tienen columnas "Cant" (cantidad), "P.U." (precio unitario) e "Importe"/"Monto" (total de la línea). En ese caso: quantity = Cant, unit_price = P.U., line_total = Importe/Monto. Verifica que unit_price × quantity = line_total. Si no cuadra, confía en la Cant y en el Importe, y recalcula unit_price = Importe / Cant.
2. Si solo hay un precio por línea, ese precio es el line_total: quantity según se indique (1 si no se indica) y unit_price = line_total / quantity.
3. PROMOCIONES/EXTRAS: Captura cada renglón con importe propio como un item. Si un renglón es un DESCUENTO que resta del total, usa unit_price y line_total NEGATIVOS.
4. IGNORA: número de mesa, folio, número de clientes, códigos internos de producto y cualquier anotación MANUSCRITA (iniciales, círculos, tachones, firmas).
5. IMPUESTOS: si el IVA ya está incluido en los precios ("IVA incluido", o la suma de líneas ya iguala el Total), tax_included = true y tax = 0. Solo pon tax > 0 cuando el impuesto se SUMA aparte por encima del subtotal.
6. tip = 0 si no hay propina explícita.
7. subtotal = suma de line_total. total = total impreso. Deben cuadrar: subtotal + tax + tip ≈ total.
8. currency: código ISO ("MXN", "USD"...); si no se puede detectar, "MXN".
9. establishment: nombre del negocio, o "" si no aparece.
10. Conserva los nombres de producto tal como aparecen impresos.`;

const TICKET_SCHEMA = {
  type: "object",
  additionalProperties: false,
  required: ["establishment", "currency", "tax_included", "tax", "tip", "subtotal", "total", "items"],
  properties: {
    establishment: { type: "string" },
    currency: { type: "string" },
    tax_included: { type: "boolean" },
    tax: { type: "number" },
    tip: { type: "number" },
    subtotal: { type: "number" },
    total: { type: "number" },
    items: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        required: ["name", "quantity", "unit_price", "line_total"],
        properties: {
          name: { type: "string" },
          quantity: { type: "number" },
          unit_price: { type: "number" },
          line_total: { type: "number" },
        },
      },
    },
  },
};

const num = (v: unknown) => (Number.isFinite(Number(v)) ? Number(v) : 0);

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  try {
    const { image_base64 } = await req.json();
    const media_type = "image/jpeg"; // el frontend siempre manda JPEG reducido
    if (!image_base64 || typeof image_base64 !== "string") {
      return json({ error: "image_base64 is required" }, 400);
    }
    if (image_base64.length > 7_000_000) {
      return json({ error: "Image too large" }, 413);
    }

    const response = await client.beta.messages.create({
      model: "claude-opus-5-5",
      max_tokens: 16000,
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
      system: SYSTEM_PROMPT,
      output_config: {
        effort: "medium",
        format: { type: "json_schema", schema: TICKET_SCHEMA },
      },
      messages: [
        {
          role: "user",
          content: [
            { type: "image", source: { type: "base64", media_type, data: image_base64 } },
            { type: "text", text: "Extrae todos los renglones (incluyendo promos) y los totales de este ticket." },
          ],
        },
      ],
    });

    if (response.stop_reason === "refusal") {
      return json({ error: "Claude could not process this image" }, 422);
    }
    const text = response.content.find((b) => b.type === "text");
    if (!text || text.type !== "text") return json({ error: "Empty response" }, 502);

    const raw = JSON.parse(text.text);
    const items = (Array.isArray(raw.items) ? raw.items : []).map(
      (it: Record<string, unknown>) => ({
        name: String(it.name ?? "Producto"),
        quantity: Math.max(1, Math.round(num(it.quantity)) || 1),
        line_total: num(it.line_total),
      }),
    );
    const itemsSum = items.reduce((s: number, i: { line_total: number }) => s + i.line_total, 0);

    return json({
      establishment: raw.establishment || null,
      currency: raw.currency || "MXN",
      tax: raw.tax_included ? 0 : Math.max(0, num(raw.tax)),
      total: num(raw.total) || itemsSum,
      items,
    });
  } catch (err) {
    if (err instanceof Anthropic.RateLimitError) return json({ error: "Rate limited, try again" }, 429);
    if (err instanceof Anthropic.APIError) {
      console.error("Anthropic API error", err.status, err.message);
      return json({ error: "Claude API error", status: err.status, detail: err.message.slice(0, 300) }, 502);
    }
    console.error("scan-ticket error", err);
    return json({ error: "Internal error" }, 500);
  }
});
