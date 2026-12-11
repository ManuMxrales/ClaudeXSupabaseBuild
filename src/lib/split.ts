import type { Bill, Claim, Item, Participant } from './types'

export type PersonTotal = {
  participant: Participant
  subtotal: number
  tax: number
  tip: number
  total: number
}

/**
 * Cada producto se divide en partes iguales entre quienes lo marcaron.
 * Impuesto (si se suma aparte) y propina se reparten en proporción al consumo.
 */
export function computeSplit(bill: Bill, items: Item[], participants: Participant[], claims: Claim[]) {
  const subtotals = new Map<string, number>(participants.map((p) => [p.id, 0]))
  let itemsSum = 0
  let unassigned = 0

  for (const item of items) {
    const amount = Number(item.line_total)
    itemsSum += amount
    const who = claims
      .filter((c) => c.item_id === item.id && subtotals.has(c.participant_id))
      .map((c) => c.participant_id)
    if (who.length === 0) {
      unassigned += amount
      continue
    }
    const share = amount / who.length
    for (const id of who) subtotals.set(id, subtotals.get(id)! + share)
  }

  const tipRate = Number(bill.tip_percent) / 100
  const taxRate = itemsSum > 0 ? Number(bill.tax) / itemsSum : 0

  const people: PersonTotal[] = participants.map((participant) => {
    const subtotal = subtotals.get(participant.id) ?? 0
    const tax = subtotal * taxRate
    const tip = subtotal * tipRate
    return { participant, subtotal, tax, tip, total: subtotal + tax + tip }
  })

  const grandTotal = itemsSum + Number(bill.tax) + itemsSum * tipRate
  return { people, unassigned, itemsSum, grandTotal }
}
