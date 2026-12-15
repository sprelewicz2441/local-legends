import { useEffect } from 'react'
import { play, type Sound } from '../lib/sfx'

/** Plays a sound once when it first appears on screen. */
export function PlayOnce({ sound }: { sound: Sound }) {
  useEffect(() => { play(sound) }, [sound])
  return null
}
