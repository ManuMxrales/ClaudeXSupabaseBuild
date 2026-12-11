import { useEffect, useRef, useState, type DragEvent, type FormEvent } from 'react'
import { useNavigate } from 'react-router'
import { CameraModal } from '../components/CameraModal'
import { Logo, Spinner } from '../components/ui'
import { isSupabaseConfigured, supabase } from '../lib/supabase'
import type { ScanResult } from '../lib/types'
import { fileToJpegBase64, generateCode } from '../lib/utils'

const EXAMPLE_FALLBACK: ScanResult = {
  establishment: 'Taquería El Cuadrito',
  currency: 'MXN',
  tax: 0,
  total: 1020,
  items: [
    { name: 'Tacos al pastor', quantity: 3, line_total: 285 },
    { name: 'Gringa de pastor', quantity: 2, line_total: 190 },
    { name: 'Quesadilla flor', quantity: 1, line_total: 65 },
    { name: 'Guacamole c/totopos', quantity: 1, line_total: 120 },
    { name: 'Agua de horchata', quantity: 4, line_total: 180 },
    { name: 'Cerveza Victoria', quantity: 2, line_total: 110 },
    { name: 'Flan napolitano', quantity: 1, line_total: 70 },
  ],
}

export default function Home() {
  const navigate = useNavigate()
  const cameraRef = useRef<HTMLInputElement>(null)
  const galleryRef = useRef<HTMLInputElement>(null)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [joinCode, setJoinCode] = useState('')
  const [showCamera, setShowCamera] = useState(false)
  // En celular usamos la cámara nativa (<input capture>); en compu, la webcam dentro de la app.
  const isTouch = typeof window !== 'undefined' && window.matchMedia('(pointer: coarse)').matches

  // En compu también se puede pegar (⌘V / Ctrl+V) una imagen del ticket.
  useEffect(() => {
    const onPaste = (e: ClipboardEvent) => {
      const img = Array.from(e.clipboardData?.files ?? []).find((f) => f.type.startsWith('image/'))
      if (img) handleFile(img)
    }
    window.addEventListener('paste', onPaste)
    return () => window.removeEventListener('paste', onPaste)
  })

  function onDrop(e: DragEvent) {
    e.preventDefault()
    const img = Array.from(e.dataTransfer.files).find((f) => f.type.startsWith('image/'))
    if (img) handleFile(img)
  }

  async function tryExample() {
    try {
      const res = await fetch('/ticket-ejemplo.jpg')
      handleFile(await res.blob(), EXAMPLE_FALLBACK)
    } catch {
      setError('No se pudo cargar el ticket de ejemplo.')
    }
  }

  // Modo demo: si Claude no responde, se usa el ticket de ejemplo ya leído (la mesa muestra un aviso).
  async function handleFile(file: Blob | undefined, fallback: ScanResult = EXAMPLE_FALLBACK) {
    if (cameraRef.current) cameraRef.current.value = ''
    if (galleryRef.current) galleryRef.current.value = ''
    if (!file) return
    setBusy(true)
    setError(null)
    try {
      const image_base64 = await fileToJpegBase64(file)
      const { data: scanned, error: fnError } = await supabase.functions.invoke<ScanResult>('scan-ticket', {
        body: { image_base64 },
      })
      const usedFallback = (fnError || !scanned) && Boolean(fallback)
      const data = usedFallback ? fallback! : scanned
      if (!data) throw new Error('Claude no pudo leer el ticket. Intenta con otra foto.')
      if (data.items.length === 0) throw new Error('No encontramos productos en la foto.')

      const code = generateCode()
      const { data: bill, error: billError } = await supabase
        .from('bills')
        .insert({ code, establishment: data.establishment, currency: data.currency, tax: data.tax, total: data.total })
        .select('id')
        .single()
      if (billError || !bill) throw new Error('No se pudo crear la mesa.')

      const { error: itemsError } = await supabase
        .from('items')
        .insert(data.items.map((it, position) => ({ ...it, bill_id: bill.id, position })))
      if (itemsError) throw new Error('No se pudieron guardar los productos.')

      navigate(`/t/${code}`, { state: usedFallback ? { demoFallback: true } : undefined })
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Algo salió mal.')
      setBusy(false)
    }
  }

  function handleJoin(e: FormEvent) {
    e.preventDefault()
    const code = joinCode.trim().toUpperCase()
    if (code) navigate(`/t/${code}`)
  }

  if (busy) {
    return (
      <div className="flex min-h-dvh flex-col items-center justify-center gap-5 bg-slate-50 p-6 text-center">
        <Spinner />
        <div>
          <p className="text-lg font-semibold text-slate-900">Claude está leyendo tu ticket…</p>
          <p className="mt-1 text-sm text-slate-500">Esto tarda unos segundos</p>
        </div>
      </div>
    )
  }

  return (
    <div
      onDragOver={(e) => e.preventDefault()}
      onDrop={onDrop}
      className="flex min-h-dvh flex-col bg-gradient-to-b from-indigo-50 to-slate-50"
    >
      {showCamera && (
        <CameraModal
          onClose={() => setShowCamera(false)}
          onCapture={(photo) => {
            setShowCamera(false)
            handleFile(photo)
          }}
        />
      )}
      <main className="mx-auto flex w-full max-w-md flex-1 flex-col justify-center gap-8 px-6 py-10">
        <div className="flex flex-col items-center gap-4 text-center">
          <Logo className="size-20 drop-shadow-lg" />
          <div>
            <h1 className="text-4xl font-bold tracking-tight text-slate-900">Cuadre</h1>
            <p className="mt-3 text-2xl font-bold text-balance text-slate-900">
              Se acabó el <span className="text-indigo-600">“yo nomás tomé agua”</span>.
            </p>
            <p className="mt-2 text-balance text-slate-600">
              Escanea el ticket, comparte el QR y que cada quien marque lo suyo. Las cuentas cuadran en vivo.
            </p>
          </div>
        </div>

        {!isSupabaseConfigured && (
          <p className="rounded-xl bg-amber-100 p-3 text-sm text-amber-800">
            Falta configurar Supabase: copia <code>.env.example</code> a <code>.env</code> y llena las llaves.
          </p>
        )}

        <div className="flex flex-col gap-3">
          <button
            onClick={() => (isTouch ? cameraRef.current?.click() : setShowCamera(true))}
            className="rounded-2xl bg-indigo-600 px-6 py-4 text-lg font-semibold text-white shadow-lg shadow-indigo-600/30 active:scale-[0.98]"
          >
            📸 Escanear ticket
          </button>
          <button
            onClick={() => galleryRef.current?.click()}
            className="rounded-2xl border border-slate-200 bg-white px-6 py-3 font-medium text-slate-700 active:scale-[0.98]"
          >
            {isTouch ? 'Elegir foto de la galería' : 'Subir imagen del ticket'}
          </button>
          {!isTouch && (
            <p className="text-center text-xs text-slate-400">También puedes arrastrar o pegar (⌘V) una imagen aquí</p>
          )}
          <button onClick={tryExample} className="text-sm font-medium text-indigo-600 underline-offset-4 hover:underline">
            ¿Sin ticket a la mano? Prueba con uno de ejemplo
          </button>
          <input ref={cameraRef} type="file" accept="image/*" capture="environment" hidden onChange={(e) => handleFile(e.target.files?.[0])} />
          <input ref={galleryRef} type="file" accept="image/*" hidden onChange={(e) => handleFile(e.target.files?.[0])} />
          {error && <p className="rounded-xl bg-red-50 p-3 text-center text-sm text-red-700">{error}</p>}
        </div>

        <form onSubmit={handleJoin} className="flex gap-2">
          <input
            value={joinCode}
            onChange={(e) => setJoinCode(e.target.value)}
            placeholder="¿Tienes un código de mesa?"
            maxLength={6}
            className="min-w-0 flex-1 rounded-xl border border-slate-200 bg-white px-4 py-3 uppercase placeholder:normal-case focus:border-indigo-500 focus:outline-none"
          />
          <button className="rounded-xl bg-slate-900 px-5 font-medium text-white">Entrar</button>
        </form>
        <section className="rounded-3xl bg-white p-5 shadow-sm">
          <h2 className="text-lg font-bold text-slate-900">¿Cómo funciona?</h2>
          <ol className="mt-3 space-y-3 text-sm text-slate-700">
            <li className="flex gap-3">
              <span className="flex size-7 shrink-0 items-center justify-center rounded-full bg-indigo-100 font-bold text-indigo-700">1</span>
              <span><b>Le tomas foto al ticket.</b> Claude (la IA de Anthropic) lo lee y saca cada producto con su precio, aunque tenga rayones o promos.</span>
            </li>
            <li className="flex gap-3">
              <span className="flex size-7 shrink-0 items-center justify-center rounded-full bg-indigo-100 font-bold text-indigo-700">2</span>
              <span><b>Compartes el QR con la mesa.</b> Tus amigos entran desde su celular, sin descargar nada ni crear cuenta.</span>
            </li>
            <li className="flex gap-3">
              <span className="flex size-7 shrink-0 items-center justify-center rounded-full bg-indigo-100 font-bold text-indigo-700">3</span>
              <span><b>Cada quien toca lo que consumió.</b> Gracias a Supabase Realtime todos ven en vivo cuánto paga cada uno, con todo y propina.</span>
            </li>
          </ol>
          <div className="mt-4 flex flex-wrap gap-2 text-xs font-semibold">
            <span className="rounded-full bg-orange-100 px-3 py-1 text-orange-800">Claude · Anthropic</span>
            <span className="rounded-full bg-emerald-100 px-3 py-1 text-emerald-800">Supabase Realtime + Postgres</span>
            <span className="rounded-full bg-sky-100 px-3 py-1 text-sky-800">PWA instalable</span>
          </div>
        </section>
      </main>
      <footer className="pb-6 text-center text-xs text-slate-400">Hecho en el Builder Day con Claude + Supabase</footer>
    </div>
  )
}
