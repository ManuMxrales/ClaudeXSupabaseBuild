// Sin cuentas: cada dispositivo guarda quién es en cada mesa.
export type Me = { id: string; name: string }

const meKey = (code: string) => `cuadre:me:${code}`
const LAST_NAME_KEY = 'cuadre:last-name'

export function getMe(code: string): Me | null {
  try {
    return JSON.parse(localStorage.getItem(meKey(code)) ?? 'null')
  } catch {
    return null
  }
}

export function saveMe(code: string, me: Me) {
  localStorage.setItem(meKey(code), JSON.stringify(me))
  localStorage.setItem(LAST_NAME_KEY, me.name)
}

export function getLastName(): string {
  return localStorage.getItem(LAST_NAME_KEY) ?? ''
}
