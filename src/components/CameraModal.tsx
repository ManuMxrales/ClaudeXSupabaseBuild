import { useEffect, useRef, useState } from 'react'

/** Cámara dentro de la app (getUserMedia). Se usa en compu, donde <input capture> no abre la webcam. */
export function CameraModal({ onCapture, onClose }: { onCapture: (photo: Blob) => void; onClose: () => void }) {
  const videoRef = useRef<HTMLVideoElement>(null)
  const [ready, setReady] = useState(false)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    if (!navigator.mediaDevices?.getUserMedia) {
      setError('Este navegador no permite usar la cámara. Sube una imagen en su lugar.')
      return
    }
    let stream: MediaStream | null = null
    let cancelled = false
    navigator.mediaDevices
      .getUserMedia({
        audio: false,
        video: { facingMode: { ideal: 'environment' }, width: { ideal: 1920 }, height: { ideal: 1080 } },
      })
      .then((s) => {
        if (cancelled) return s.getTracks().forEach((t) => t.stop())
        stream = s
        if (videoRef.current) videoRef.current.srcObject = s
      })
      .catch(() => setError('No pudimos abrir la cámara. Revisa el permiso del navegador o sube una imagen.'))
    return () => {
      cancelled = true
      stream?.getTracks().forEach((t) => t.stop())
    }
  }, [])

  function capture() {
    const video = videoRef.current
    if (!video?.videoWidth) return
    const canvas = document.createElement('canvas')
    canvas.width = video.videoWidth
    canvas.height = video.videoHeight
    canvas.getContext('2d')!.drawImage(video, 0, 0)
    canvas.toBlob((blob) => blob && onCapture(blob), 'image/jpeg', 0.92)
  }

  return (
    <div className="fixed inset-0 z-50 flex flex-col bg-black">
      <div className="relative flex flex-1 items-center justify-center overflow-hidden">
        <video
          ref={videoRef}
          autoPlay
          playsInline
          muted
          onLoadedMetadata={() => setReady(true)}
          className="max-h-full max-w-full object-contain"
        />
        {error ? (
          <p className="absolute inset-x-6 text-center text-white">{error}</p>
        ) : (
          <>
            <div className="pointer-events-none absolute inset-10 rounded-3xl border-2 border-dashed border-white/50" />
            <p className="absolute inset-x-0 top-5 text-center text-sm text-white/90">
              Acerca el ticket a la cámara hasta que se lean bien los precios
            </p>
          </>
        )}
      </div>
      <div className="flex items-center justify-between px-8 pt-5 pb-[max(1.5rem,env(safe-area-inset-bottom))]">
        <button onClick={onClose} className="w-20 text-left font-medium text-white">Cancelar</button>
        <button
          onClick={capture}
          disabled={!ready || Boolean(error)}
          aria-label="Tomar foto"
          className="size-18 rounded-full bg-white ring-4 ring-white/40 transition active:scale-95 disabled:opacity-30"
        />
        <span className="w-20" />
      </div>
    </div>
  )
}
