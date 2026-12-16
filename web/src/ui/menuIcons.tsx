const base = { className: 'icon', width: 28, height: 28, viewBox: '0 0 24 24', 'aria-hidden': true } as const

export const GamepadIcon = () => (
  <svg {...base}><path d="M6 11h4M8 9v4" /><circle cx="15.5" cy="10.5" r=".6" /><circle cx="17.5" cy="12.5" r=".6" /><path d="M17.3 5H6.7a4 4 0 0 0-3.9 3.1l-1.5 6.2A2.7 2.7 0 0 0 4 17.5a2.7 2.7 0 0 0 2-.9L8 14h8l2 2.6a2.7 2.7 0 0 0 2 .9 2.7 2.7 0 0 0 2.7-3.2l-1.5-6.2A4 4 0 0 0 17.3 5Z" /></svg>
)
export const PartyIcon = () => (
  <svg {...base}><circle cx="9" cy="8" r="3" /><circle cx="17" cy="9" r="2.4" /><path d="M3 20c0-3.3 2.7-6 6-6s6 2.7 6 6M15.5 14.3c3 .2 5.5 2.4 5.5 5.7" /></svg>
)
export const SoloIcon = () => (
  <svg {...base}><circle cx="12" cy="8" r="3.5" /><path d="M5 20c0-3.9 3.1-7 7-7s7 3.1 7 7" /></svg>
)
export const VersusIcon = () => (
  <svg {...base}><path d="M4 4l7 7M20 4l-7 7M4 20l7-7M20 20l-7-7" /><circle cx="12" cy="12" r="1.5" /></svg>
)
export const ClockIcon = () => (
  <svg {...base}><circle cx="12" cy="13" r="8" /><path d="M12 9v4l3 2M9 2h6" /></svg>
)
export const DailyIcon = () => (
  <svg {...base}><rect x="3.5" y="5" width="17" height="15" rx="2.5" /><path d="M3.5 10h17M8 3v4M16 3v4" /><path d="M12 12.6l1.1 2.2 2.4.35-1.75 1.7.42 2.4L12 18.1l-2.17 1.15.42-2.4-1.75-1.7 2.4-.35Z" /></svg>
)
