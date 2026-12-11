import { useCallback, useEffect, useRef, useState } from 'react'
import type { Me } from '../lib/identity'
import { supabase } from '../lib/supabase'
import type { Bill, Claim, Item, Participant } from '../lib/types'
import { PARTICIPANT_COLORS, uuid } from '../lib/utils'

type BillState = { bill: Bill | null; items: Item[]; participants: Participant[]; claims: Claim[] }
type Status = 'loading' | 'ready' | 'not_found' | 'error'

const EMPTY: BillState = { bill: null, items: [], participants: [], claims: [] }

/** Carga una mesa por código y la mantiene sincronizada en vivo (Realtime + Presence). */
export function useBill(code: string, meId: string | null) {
  const [state, setState] = useState<BillState>(EMPTY)
  const [status, setStatus] = useState<Status>('loading')
  const [onlineIds, setOnlineIds] = useState<string[]>([])
  const requestRef = useRef(0)

  const load = useCallback(async () => {
    const request = ++requestRef.current
    const { data: bill, error } = await supabase.from('bills').select('*').eq('code', code).maybeSingle()
    if (request !== requestRef.current) return
    if (error) return setStatus('error')
    if (!bill) return setStatus('not_found')

    const [items, participants, claims] = await Promise.all([
      supabase.from('items').select('*').eq('bill_id', bill.id).order('position'),
      supabase.from('participants').select('*').eq('bill_id', bill.id).order('created_at'),
      supabase.from('claims').select('item_id, participant_id, bill_id').eq('bill_id', bill.id),
    ])
    if (request !== requestRef.current) return // llegó una carga más nueva
    setState({
      bill,
      items: items.data ?? [],
      participants: participants.data ?? [],
      claims: claims.data ?? [],
    })
    setStatus('ready')
  }, [code])

  useEffect(() => {
    load()
  }, [load])

  const billId = state.bill?.id
  useEffect(() => {
    if (!billId) return
    const filter = `bill_id=eq.${billId}`
    const channel = supabase.channel(`bill:${billId}`, { config: { presence: { key: meId ?? uuid() } } })

    channel
      .on('postgres_changes', { event: '*', schema: 'public', table: 'items', filter }, load)
      .on('postgres_changes', { event: '*', schema: 'public', table: 'participants', filter }, load)
      .on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'claims', filter }, load)
      // Los DELETE no se pueden filtrar en Realtime: recargamos y la consulta ya filtra por mesa.
      .on('postgres_changes', { event: 'DELETE', schema: 'public', table: 'claims' }, load)
      .on('postgres_changes', { event: 'UPDATE', schema: 'public', table: 'bills', filter: `id=eq.${billId}` }, load)
      .on('presence', { event: 'sync' }, () => setOnlineIds(Object.keys(channel.presenceState())))
      .subscribe(async (s) => {
        if (s === 'SUBSCRIBED' && meId) await channel.track({ online_at: new Date().toISOString() })
      })

    return () => {
      supabase.removeChannel(channel)
    }
  }, [billId, meId, load])

  const toggleClaim = useCallback(
    async (itemId: string) => {
      if (!meId || !state.bill) return
      const bill_id = state.bill.id
      const mine = state.claims.some((c) => c.item_id === itemId && c.participant_id === meId)
      // Optimista: se ve al instante; Realtime avisa a los demás.
      setState((s) => ({
        ...s,
        claims: mine
          ? s.claims.filter((c) => !(c.item_id === itemId && c.participant_id === meId))
          : [...s.claims, { item_id: itemId, participant_id: meId, bill_id }],
      }))
      const { error } = mine
        ? await supabase.from('claims').delete().match({ item_id: itemId, participant_id: meId })
        : await supabase.from('claims').insert({ item_id: itemId, participant_id: meId, bill_id })
      if (error) load()
    },
    [meId, state.bill, state.claims, load],
  )

  const setTip = useCallback(
    async (tip_percent: number) => {
      if (!state.bill) return
      const id = state.bill.id
      setState((s) => (s.bill ? { ...s, bill: { ...s.bill, tip_percent } } : s))
      const { error } = await supabase.from('bills').update({ tip_percent }).eq('id', id)
      if (error) load()
    },
    [state.bill, load],
  )

  const join = useCallback(
    async (name: string): Promise<Me> => {
      if (!state.bill) throw new Error('Mesa no cargada')
      const participant: Participant = {
        id: uuid(),
        bill_id: state.bill.id,
        name,
        color: PARTICIPANT_COLORS[state.participants.length % PARTICIPANT_COLORS.length],
      }
      const { error } = await supabase.from('participants').insert(participant)
      if (error) throw error
      setState((s) => ({ ...s, participants: [...s.participants, participant] }))
      return { id: participant.id, name }
    },
    [state.bill, state.participants.length],
  )

  return { ...state, status, onlineIds, toggleClaim, setTip, join }
}
