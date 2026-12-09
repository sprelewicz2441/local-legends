import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom'
import { CityLayout } from './lib/city'
import { HomePage } from './party/HomePage'
import { PlayPage } from './party/PlayPage'
import { TvPage } from './party/TvPage'
import { BotsPage } from './dev/BotsPage'

export default function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/" element={<Navigate to="/buffalo" replace />} />
        <Route path="/:citySlug" element={<CityLayout />}>
          <Route index element={<HomePage />} />
          <Route path="join/:code" element={<HomePage />} />
          <Route path="play/:code" element={<PlayPage />} />
          <Route path="tv/:code" element={<TvPage />} />
        </Route>
        {import.meta.env.DEV && <Route path="/dev/bots" element={<BotsPage />} />}
      </Routes>
    </BrowserRouter>
  )
}
