export class ApiError extends Error {
  code: string
  status: number
  constructor(code: string, message: string, status: number) {
    super(message)
    this.code = code
    this.status = status
  }
}

export const userTokenKey = 'll:user-token'

/** Calls the public API. Sends the signed-in player's token when there is one, and any extra headers (e.g. a run token). */
export async function api<T>(path: string, body?: unknown, method = body === undefined ? 'GET' : 'POST', extra: Record<string, string> = {}): Promise<T> {
  let token: string | null = null
  try { token = localStorage.getItem(userTokenKey) } catch { /* storage blocked */ }
  const headers: Record<string, string> = { ...(body === undefined ? {} : { 'Content-Type': 'application/json' }), ...(token ? { Authorization: `Bearer ${token}` } : {}), ...extra }
  const res = await fetch(`/api/v1${path}`, {
    method,
    headers: Object.keys(headers).length ? headers : undefined,
    body: body === undefined ? undefined : JSON.stringify(body),
  })
  const data = await res.json().catch(() => ({}))
  if (!res.ok) throw new ApiError(data.error ?? 'error', data.message ?? 'Something went wrong. Try again.', res.status)
  return data as T
}
