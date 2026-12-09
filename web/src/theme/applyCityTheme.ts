export interface CityTheme {
  primary: string
  accent: string
  deep: string
  highlight: string
}

/** Writes a city's palette onto :root as the --c-* CSS variables the design system reads. */
export function applyCityTheme(theme: CityTheme, root: HTMLElement = document.documentElement) {
  root.style.setProperty('--c-primary', theme.primary)
  root.style.setProperty('--c-accent', theme.accent)
  root.style.setProperty('--c-deep', theme.deep)
  root.style.setProperty('--c-highlight', theme.highlight)
}
