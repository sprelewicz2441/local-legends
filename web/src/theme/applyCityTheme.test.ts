import { describe, expect, it } from 'vitest'
import { applyCityTheme } from './applyCityTheme'

describe('applyCityTheme', () => {
  it('sets the four city colors as CSS variables', () => {
    const el = document.createElement('div')
    applyCityTheme({ primary: '#111111', accent: '#222222', deep: '#333333', highlight: '#444444' }, el)
    expect(el.style.getPropertyValue('--c-primary')).toBe('#111111')
    expect(el.style.getPropertyValue('--c-highlight')).toBe('#444444')
  })
})
