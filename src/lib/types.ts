export type Bill = {
  id: string
  code: string
  establishment: string | null
  currency: string
  tip_percent: number
  tax: number
  total: number
}

export type Item = {
  id: string
  bill_id: string
  name: string
  quantity: number
  line_total: number
  position: number
}

export type Participant = {
  id: string
  bill_id: string
  name: string
  color: string
}

export type Claim = {
  item_id: string
  participant_id: string
  bill_id: string
}

/** Respuesta de la Edge Function scan-ticket. */
export type ScanResult = {
  establishment: string | null
  currency: string
  tax: number
  total: number
  items: { name: string; quantity: number; line_total: number }[]
}
