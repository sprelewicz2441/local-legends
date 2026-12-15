const KEY = 'll:source'

/**
 * Remembers where the visitor came from (a ?ref= or ?utm_source= tag on the link they followed) for the rest
 * of the tab session, so cross-promos can be measured. The first tag wins. Call once on app start.
 */
export function captureVisitor(search = window.location.search): void {
  try {
    const params = new URLSearchParams(search)
    const tag = params.get('ref') ?? params.get('utm_source')
    if (tag && !sessionStorage.getItem(KEY)) sessionStorage.setItem(KEY, tag.slice(0, 48))
  } catch { /* storage blocked: metrics are best-effort */ }
}

/** What we send when creating or joining a game. Coarse facts only; the server adds location from the request. */
export function visitorInfo(): { source?: string; timezone?: string } {
  let source: string | undefined
  let timezone: string | undefined
  try { source = sessionStorage.getItem(KEY) ?? undefined } catch { /* ignore */ }
  try { timezone = Intl.DateTimeFormat().resolvedOptions().timeZone } catch { /* ignore */ }
  return { source, timezone }
}
