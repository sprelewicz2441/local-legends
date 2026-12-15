import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom'
import { CityLayout } from './lib/city'
import { HomePage } from './party/HomePage'
import { PlayPage } from './party/PlayPage'
import { TvPage } from './party/TvPage'
import { BotsPage } from './dev/BotsPage'
import { AdminLayout } from './admin/AdminLayout'
import { GeneratePage } from './admin/GeneratePage'
import { ReviewPage } from './admin/ReviewPage'
import { LibraryPage } from './admin/LibraryPage'
import { MetricsPage } from './admin/MetricsPage'

export default function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/" element={<Navigate to="/buffalo" replace />} />
        <Route path="/admin" element={<AdminLayout />}>
          <Route index element={<Navigate to="review" replace />} />
          <Route path="generate" element={<GeneratePage />} />
          <Route path="review" element={<ReviewPage />} />
          <Route path="library" element={<LibraryPage />} />
          <Route path="metrics" element={<MetricsPage />} />
        </Route>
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
