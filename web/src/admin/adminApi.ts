import { ApiError } from '../lib/api'

const KEY = 'll:admin-token'
export const getToken = () => localStorage.getItem(KEY)
export const setToken = (t: string) => localStorage.setItem(KEY, t)
export const clearToken = () => localStorage.removeItem(KEY)

/** Fired when the server says our token is no longer valid, so the layout can show the login form. */
export const AUTH_LOST = 'll:admin-auth-lost'

export async function adminApi<T>(path: string, body?: unknown, method = body === undefined ? 'GET' : 'POST'): Promise<T> {
  const token = getToken()
  const res = await fetch(`/api/v1/admin${path}`, {
    method,
    headers: { ...(body === undefined ? {} : { 'Content-Type': 'application/json' }), ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  })
  const data = await res.json().catch(() => ({}))
  if (res.status === 401 && token) {
    clearToken()
    window.dispatchEvent(new Event(AUTH_LOST))
  }
  if (!res.ok) throw new ApiError(data.error ?? 'error', data.message ?? 'Something went wrong', res.status)
  return data as T
}
