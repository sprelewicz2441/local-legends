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
import { SharePage } from './admin/SharePage'
import { AuthProvider } from './lib/auth'
import { ModeHome } from './modes/ModeHome'
import { SignInPage } from './modes/SignInPage'
import { SoloPage } from './modes/SoloPage'
import { RunPage } from './modes/RunPage'
import { ChallengeHome } from './modes/ChallengeHome'
import { GameReview } from './modes/GameReview'
import { ChallengeNew } from './modes/ChallengeNew'
import { ChallengePage } from './modes/ChallengePage'
import { ShareLanding } from './modes/ShareLanding'
import { DailyPage } from './modes/DailyPage'

export default function App() {
  return (
    <AuthProvider>
    <BrowserRouter>
      <Routes>
        <Route path="/" element={<Navigate to="/buffalo" replace />} />
        <Route path="/admin" element={<AdminLayout />}>
          <Route index element={<Navigate to="review" replace />} />
          <Route path="generate" element={<GeneratePage />} />
          <Route path="review" element={<ReviewPage />} />
          <Route path="library" element={<LibraryPage />} />
          <Route path="metrics" element={<MetricsPage />} />
          <Route path="share" element={<SharePage />} />
        </Route>
        <Route path="/:citySlug" element={<CityLayout />}>
          <Route index element={<ModeHome />} />
          <Route path="party" element={<HomePage />} />
          <Route path="signin" element={<SignInPage />} />
          <Route path="solo" element={<SoloPage />} />
          <Route path="run/:id" element={<RunPage />} />
          <Route path="games/:id" element={<GameReview />} />
          <Route path="challenge" element={<ChallengeHome />} />
          <Route path="challenge/new" element={<ChallengeNew />} />
          <Route path="c/:token" element={<ChallengePage />} />
          <Route path="share" element={<ShareLanding />} />
          <Route path="daily" element={<DailyPage />} />
          <Route path="join/:code" element={<HomePage />} />
          <Route path="play/:code" element={<PlayPage />} />
          <Route path="tv/:code" element={<TvPage />} />
        </Route>
        {import.meta.env.DEV && <Route path="/dev/bots" element={<BotsPage />} />}
      </Routes>
    </BrowserRouter>
    </AuthProvider>
  )
}
