const PATHS: Record<string, string> = {
  trophy: 'M8 21h8M12 17v4M7 4h10v5a5 5 0 0 1-10 0V4zM17 5h3v2a3 3 0 0 1-3 3M7 5H4v2a3 3 0 0 0 3 3',
  column: 'M3 10l9-6 9 6zM4 21h16M6 10v11M10 10v11M14 10v11M18 10v11',
  fork: 'M7 3v7a2 2 0 0 0 2 2v9M11 3v7M7 3v5M17 3c-2 2-3 5-2 9h2v9',
  pin: 'M12 21s7-6.2 7-11a7 7 0 0 0-14 0c0 4.8 7 11 7 11zM12 12.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5z',
  mask: 'M4 5c5 2 11 2 16 0v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V5zM8.5 10h2M13.5 10h2M9 15c2 1.5 4 1.5 6 0',
}

export function CategoryIcon({ name, size = 20 }: { name: string; size?: number }) {
  return (
    <svg className="icon" width={size} height={size} viewBox="0 0 24 24" aria-hidden="true">
      <path d={PATHS[name] ?? PATHS.pin} />
    </svg>
  )
}
