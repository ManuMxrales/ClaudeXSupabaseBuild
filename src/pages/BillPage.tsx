import { QRCodeSVG } from 'qrcode.react'
import { useMemo, useState, type FormEvent } from 'react'
import { Link, useLocation, useParams } from 'react-router'
import { Avatar, Centered, Logo, Spinner } from '../components/ui'
import { useBill } from '../hooks/useBill'
import { getLastName, getMe, saveMe, type Me } from '../lib/identity'
import { computeSplit } from '../lib/split'
import type { Bill, Participant } from '../lib/types'
import { formatMoney } from '../lib/utils'

const TIP_OPTIONS = [0, 10, 15, 20]

export default function BillPage() {
  const code = (useParams().code ?? '').toUpperCase()
  const [me, setMe] = useState<Me | null>(() => getMe(code))
  const { status, bill, items, participants, claims, onlineIds, toggleClaim, setTip, join } = useBill(code, me?.id ?? null)
  const [showShare, setShowShare] = useState(false)
  const demoFallback = Boolean((useLocation().state as { demoFallback?: boolean } | null)?.demoFallback)

  const split = useMemo(
    () => (bill ? computeSplit(bill, items, participants, claims) : null),
    [bill, items, participants, claims],
  )
  const byId = useMemo(() => new Map(participants.map((p) => [p.id, p])), [participants])

  if (status === 'loading') return <Centered><Spinner /></Centered>
  if (status === 'not_found')
    return (
      <Centered>
        <p>No existe la mesa <b>{code}</b>.</p>
        <Link to="/" className="font-medium text-indigo-600">Volver al inicio</Link>
      </Centered>
    )
  if (status === 'error' || !bill || !split) return <Centered>No se pudo cargar la mesa.</Centered>

  if (!me || !byId.has(me.id)) {
    return (
      <JoinForm
        bill={bill}
        itemsCount={items.length}
        participants={participants}
        onJoin={async (name) => {
          const newMe = await join(name)
          saveMe(code, newMe)
          setMe(newMe)
        }}
      />
    )
  }

  const currency = bill.currency
  const money = (n: number) => formatMoney(n, currency)
  const mine = split.people.find((p) => p.participant.id === me.id)
  const url = `${window.location.origin}/t/${bill.code}`

  return (
    <div className="min-h-dvh bg-slate-50 pb-32">
      <header className="sticky top-0 z-10 border-b border-slate-200 bg-white/90 backdrop-blur">
        <div className="mx-auto flex max-w-md items-center gap-3 px-4 py-3">
          <Link to="/"><Logo className="size-9" /></Link>
          <div className="min-w-0 flex-1">
            <h1 className="truncate font-semibold text-slate-900">{bill.establishment || 'Mesa'}</h1>
            <p className="text-xs text-slate-500">Mesa {bill.code} · Ticket {money(Number(bill.total))}</p>
          </div>
          <button
            onClick={() => setShowShare((v) => !v)}
            className="rounded-full bg-indigo-600 px-4 py-2 text-sm font-semibold text-white"
          >
            {showShare ? 'Cerrar' : 'Invitar'}
          </button>
        </div>
        {showShare && <SharePanel url={url} code={bill.code} />}
      </header>

      <main className="mx-auto max-w-md space-y-6 px-4 py-5">
        {demoFallback && (
          <p className="rounded-xl bg-amber-50 p-3 text-sm text-amber-800">
            Claude no respondió en este momento, así que se usó el ticket de ejemplo ya leído.
          </p>
        )}
        <section className="flex flex-wrap items-center gap-2">
          {participants.map((p) => (
            <span key={p.id} className="flex items-center gap-1.5 rounded-full bg-white py-1 pr-3 pl-1 text-sm shadow-sm">
              <Avatar p={p} size="sm" online={onlineIds.includes(p.id)} />
              {p.id === me.id ? 'Tú' : p.name}
            </span>
          ))}
        </section>

        <section>
          <h2 className="mb-2 text-sm font-semibold tracking-wide text-slate-500 uppercase">Toca lo que consumiste</h2>
          <ul className="space-y-2">
            {items.map((item) => {
              const claimers = claims
                .filter((c) => c.item_id === item.id)
                .map((c) => byId.get(c.participant_id))
                .filter((p): p is Participant => Boolean(p))
              const isMine = claimers.some((p) => p.id === me.id)
              const amount = Number(item.line_total)
              return (
                <li key={item.id}>
                  <button
                    onClick={() => toggleClaim(item.id)}
                    className={`w-full rounded-2xl border p-3 text-left transition active:scale-[0.99] ${
                      isMine ? 'border-indigo-500 bg-indigo-50 ring-2 ring-indigo-500/20' : 'border-slate-200 bg-white'
                    }`}
                  >
                    <div className="flex items-start gap-3">
                      <div className="min-w-0 flex-1">
                        <p className="font-medium text-slate-900">
                          {item.quantity > 1 && <span className="text-slate-500">{item.quantity}× </span>}
                          {item.name}
                        </p>
                        {claimers.length > 1 && (
                          <p className="text-xs text-slate-500">
                            {money(amount / claimers.length)} c/u entre {claimers.length}
                          </p>
                        )}
                      </div>
                      <p className="font-semibold text-slate-900 tabular-nums">{money(amount)}</p>
                    </div>
                    {claimers.length > 0 ? (
                      <div className="mt-2 flex -space-x-1.5">
                        {claimers.map((p) => <Avatar key={p.id} p={p} size="sm" />)}
                      </div>
                    ) : (
                      <p className="mt-1 text-xs font-medium text-amber-600">Sin asignar</p>
                    )}
                  </button>
                </li>
              )
            })}
          </ul>
        </section>

        <section>
          <h2 className="mb-2 text-sm font-semibold tracking-wide text-slate-500 uppercase">Propina</h2>
          <div className="grid grid-cols-4 gap-2">
            {TIP_OPTIONS.map((t) => (
              <button
                key={t}
                onClick={() => setTip(t)}
                className={`rounded-xl py-2 font-semibold ${
                  Number(bill.tip_percent) === t ? 'bg-slate-900 text-white' : 'border border-slate-200 bg-white text-slate-700'
                }`}
              >
                {t}%
              </button>
            ))}
          </div>
        </section>

        <section className="rounded-2xl bg-white p-4 shadow-sm">
          <h2 className="mb-3 text-sm font-semibold tracking-wide text-slate-500 uppercase">Cuánto paga cada quien</h2>
          <ul className="space-y-2">
            {split.people.map(({ participant: p, total }) => (
              <li key={p.id} className="flex items-center gap-3">
                <Avatar p={p} size="sm" />
                <span className="flex-1 text-slate-800">{p.id === me.id ? `${p.name} (tú)` : p.name}</span>
                <span className="font-semibold tabular-nums">{money(total)}</span>
              </li>
            ))}
          </ul>
          {split.unassigned > 0.005 ? (
            <p className="mt-3 rounded-lg bg-amber-50 p-2 text-sm text-amber-800">
              Falta asignar {money(split.unassigned)} · alguien se está haciendo el disimulado 👀
            </p>
          ) : (
            items.length > 0 && (
              <p className="mt-3 rounded-lg bg-emerald-50 p-2 text-center text-sm font-semibold text-emerald-800">
                ¡Cuadró! 🎉 Todo el ticket está asignado
              </p>
            )
          )}
          <div className="mt-3 flex justify-between border-t border-slate-100 pt-3 text-sm text-slate-500">
            <span>Total con propina</span>
            <span className="font-semibold text-slate-900 tabular-nums">{money(split.grandTotal)}</span>
          </div>
        </section>
      </main>

      {mine && (
        <footer className="fixed inset-x-0 bottom-0 border-t border-slate-200 bg-white/95 pb-[env(safe-area-inset-bottom)] backdrop-blur">
          <div className="mx-auto flex max-w-md items-center justify-between px-5 py-4">
            <div>
              <p className="text-xs text-slate-500">Tú pagas</p>
              <p className="text-xs text-slate-400">
                Consumo {money(mine.subtotal)}
                {mine.tax > 0 && ` + imp. ${money(mine.tax)}`} + propina {money(mine.tip)}
              </p>
            </div>
            <p className="text-2xl font-bold text-indigo-600 tabular-nums">{money(mine.total)}</p>
          </div>
        </footer>
      )}
    </div>
  )
}

function SharePanel({ url, code }: { url: string; code: string }) {
  const [copied, setCopied] = useState(false)

  async function share() {
    if (navigator.share) {
      try {
        await navigator.share({ title: 'Cuadre', text: `Únete a la mesa ${code} y marca lo que consumiste`, url })
      } catch {
        /* el usuario canceló */
      }
      return
    }
    await navigator.clipboard?.writeText(url)
    setCopied(true)
  }

  return (
    <div className="mx-auto flex max-w-md flex-col items-center gap-3 px-4 pb-5">
      <div className="rounded-2xl bg-white p-4 shadow-md">
        <QRCodeSVG value={url} size={200} />
      </div>
      <p className="text-sm text-slate-500">
        Código de mesa: <b className="tracking-widest text-slate-900">{code}</b>
      </p>
      <button onClick={share} className="rounded-full border border-slate-200 bg-white px-5 py-2 text-sm font-medium">
        {copied ? '¡Link copiado!' : 'Compartir link'}
      </button>
    </div>
  )
}

function JoinForm({
  bill,
  itemsCount,
  participants,
  onJoin,
}: {
  bill: Bill
  itemsCount: number
  participants: Participant[]
  onJoin: (name: string) => Promise<void>
}) {
  const [name, setName] = useState(getLastName)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)

  async function submit(e: FormEvent) {
    e.preventDefault()
    if (!name.trim()) return
    setBusy(true)
    setError(null)
    try {
      await onJoin(name.trim())
    } catch {
      setError('No se pudo entrar a la mesa. Intenta de nuevo.')
      setBusy(false)
    }
  }

  return (
    <div className="flex min-h-dvh flex-col items-center justify-center bg-gradient-to-b from-indigo-50 to-slate-50 px-6">
      <form onSubmit={submit} className="flex w-full max-w-sm flex-col items-center gap-5 text-center">
        <Logo className="size-16" />
        <div>
          <p className="text-sm text-slate-500">Te invitaron a la mesa</p>
          <h1 className="text-2xl font-bold text-slate-900">{bill.establishment || bill.code}</h1>
          <p className="mt-1 text-sm text-slate-500">
            {itemsCount} productos · {formatMoney(Number(bill.total), bill.currency)}
          </p>
        </div>
        {participants.length > 0 && (
          <div className="flex -space-x-2">
            {participants.map((p) => <Avatar key={p.id} p={p} />)}
          </div>
        )}
        <input
          autoFocus
          value={name}
          onChange={(e) => setName(e.target.value)}
          placeholder="¿Cómo te llamas?"
          maxLength={20}
          className="w-full rounded-xl border border-slate-200 bg-white px-4 py-3 text-center text-lg focus:border-indigo-500 focus:outline-none"
        />
        <button
          disabled={busy || !name.trim()}
          className="w-full rounded-2xl bg-indigo-600 py-4 text-lg font-semibold text-white disabled:opacity-50"
        >
          {busy ? 'Entrando…' : 'Entrar a la mesa'}
        </button>
        {error && <p className="text-sm text-red-600">{error}</p>}
      </form>
    </div>
  )
}
