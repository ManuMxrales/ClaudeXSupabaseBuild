import type { ReactNode } from 'react'
import type { Participant } from '../lib/types'

export function Logo({ className = 'size-10' }: { className?: string }) {
  return <img src="/logo.svg" alt="Cuadre" className={className} />
}

export function Avatar({ p, online, size = 'md' }: { p: Participant; online?: boolean; size?: 'sm' | 'md' }) {
  const dim = size === 'sm' ? 'size-6 text-[10px]' : 'size-9 text-sm'
  return (
    <span className="relative inline-flex shrink-0" title={p.name}>
      <span
        className={`${dim} inline-flex items-center justify-center rounded-full font-semibold text-white ring-2 ring-white`}
        style={{ backgroundColor: p.color }}
      >
        {p.name.trim().charAt(0).toUpperCase()}
      </span>
      {online && <span className="absolute -right-0.5 -bottom-0.5 size-3 rounded-full bg-emerald-400 ring-2 ring-white" />}
    </span>
  )
}

export function Centered({ children }: { children: ReactNode }) {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center gap-4 p-6 text-center text-slate-600">
      {children}
    </div>
  )
}

export function Spinner() {
  return <span className="size-8 animate-spin rounded-full border-4 border-indigo-200 border-t-indigo-600" />
}
