import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import '@fontsource/chakra-petch/500.css'
import '@fontsource/chakra-petch/700.css'
import '@fontsource/cinzel/600.css'
import '@fontsource/cinzel/800.css'
import '@fontsource-variable/inter'
import './theme/tokens.css'
import './ui/ui.css'
import './ui/art.css'
import App from './App'
import { captureVisitor } from './lib/visitor'

captureVisitor()

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App />
  </StrictMode>,
)
