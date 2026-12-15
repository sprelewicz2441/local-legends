import { useCallback, useEffect, useRef, useState } from 'react'
import { createConsumer, type Subscription } from '@rails/actioncable'
import type { View } from './types'

export interface RoomConn {
  view: View | null
  connected: boolean
  rejected: boolean
  error: string | null
  /** serverTime - clientTime; add to Date.now() to get server time. */
  offset: number
  send: (action: 'answer' | 'start' | 'rematch', data?: Record<string, unknown>) => void
}

/** Subscribes to a room. Pass a token for a player, or none for the shared-screen view. */
export function useRoom(code: string, token?: string): RoomConn {
  const [view, setView] = useState<View | null>(null)
  const [connected, setConnected] = useState(false)
  const [rejected, setRejected] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [offset, setOffset] = useState(0)
  const sub = useRef<Subscription | null>(null)

  useEffect(() => {
    const consumer = createConsumer('/cable')
    sub.current = consumer.subscriptions.create(
      { channel: 'PartyChannel', code, token },
      {
        connected: () => setConnected(true),
        disconnected: () => setConnected(false),
        rejected: () => setRejected(true),
        received: (msg: { type: string; view?: View; message?: string }) => {
          if (msg.type === 'state' && msg.view) {
            setOffset(msg.view.server_now - Date.now())
            setView(msg.view)
            setError(null)
          } else if (msg.type === 'error') {
            setError(msg.message ?? 'Something went wrong')
          }
        },
      },
    )
    return () => { consumer.disconnect(); sub.current = null }
  }, [code, token])

  const send = useCallback((action: 'answer' | 'start' | 'rematch', data?: Record<string, unknown>) => {
    sub.current?.perform(action, data ?? {})
  }, [])

  return { view, connected, rejected, error, offset, send }
}
