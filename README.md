# Local Legends

Multiplayer trivia about a city's history, food, landmarks, culture and sports. Buffalo, NY first; city-scoped from day one.

- `api/`: Rails 8 API + Action Cable, Postgres, Redis
- `web/`: React + TypeScript + Vite
- `docs/design-proposal.html`: design system and screen mockups

## Run locally

One-time setup (macOS/Homebrew): `brew install redis postgresql@16 && brew services start redis && brew services start postgresql@16`

```
cd api && bundle install && bin/rails db:setup   # creates DBs, runs migrations, seeds Buffalo + topics
bin/rails server                                 # http://localhost:3000

cd web && npm install && npm run dev             # http://localhost:5173 (proxies /api and /cable to Rails)
```

## Tests

```
cd api && bundle exec rspec
cd web && npm test
```

## Play-test alone with bots

With both servers running, open http://localhost:5173/dev/bots, create a room, play as host, and open the shared screen in a second tab. Tick "Fast timers" for 5-second questions. The bot endpoint only exists in development/test.

## Admin: generating and reviewing questions

Only **approved** questions are ever served to players. Claude writes drafts; you approve them.

1. Put your key in `api/.env` (git-ignored; copy `api/.env.example`): `ANTHROPIC_API_KEY=...`, then restart Rails.
2. Create your admin login: `cd api && EMAIL=you@example.com ADMIN_PASSWORD='10+ characters' bin/rails admin:create`
3. Open http://localhost:5173/admin and sign in.
   - **Generate**: pick city, topics, count (10-40) and difficulty. Claude searches the web and writes drafts, each with a source link. A batch takes 1-3 minutes.
   - **Review**: one draft at a time. **A** approve, **R** reject, **E** edit, **U** undo, arrow keys to browse. Each card shows the source link with a badge: *found in search* (the page was among the results Claude retrieved) or *not seen in search* (check by hand).
   - **Library**: every question with times served, % correct and average answer time. "Flagged only" shows questions that almost nobody (or everybody) gets right, or whose Easy/Hard label disagrees with results (needs 20+ plays). Bot answers are not counted.

Override the model with `QUESTION_MODEL` / `QUESTION_EFFORT` (defaults: `claude-opus-5-5`, `medium`). On Render, set `ANTHROPIC_API_KEY` as a secret env var and run the `admin:create` task from the service shell.

## Game modes and accounts

The home screen offers three modes:

- **Party** (`/buffalo/party`): the original shared-screen game; no account.
- **Daily** (`/buffalo/daily`): five questions, the same for everyone in the city, once a day (easy to hard, last one worth double; resets at
  midnight Buffalo time). The set is fixed by the day's first run (`Game::Daily`). Open to everyone: anonymous players keep their one try and
  their streak on the device; signed-in players get one run per day on the server, a server streak, and work across devices. The result shows
  today's top scores and "you beat X%" once 10 other people have played. Finished dailies count as their own mode in Metrics.
- **Solo** (`/buffalo/solo`): a server-timed run on your own; personal best kept on the device (and in the account if signed in).
- **Challenge a friend** (`/buffalo/challenge`): asynchronous head-to-head, Words-with-Friends style. Best of 1, 3 or 5 rounds,
  3 to 15 questions per round, 24 hours per turn. Both players get the same questions each round and scores stay hidden until
  both have played. Level after the planned rounds means a tiebreak round (up to 2). Missing a deadline forfeits the round.

**Timed format** (Solo and Challenge): pick a time (1:00–5:00). One server-held clock for the whole run; answering goes
straight to the next question, wrong answers cost nothing, and each right answer scores 100 + a small difficulty bonus
(easy 0 / medium +5 / hard +10), with no speed bonus. Most points wins (then most correct).

**Friends**: accepting a challenge saves both players as friends (`friendships`, two rows). New Game lists friends first
and challenges them directly (`friend_id`): the invite is emailed and shows under *Invites* in My games, and only they can
accept it. Friend emails are never sent to clients, only names.

**Sound**: console-style effects (cursor blip, A confirm, B back, screen swoosh, correct/wrong, last-seconds tick, win/lose fanfares) are synthesized live with the Web Audio API in `web/src/lib/sfx.ts`, with no audio files. Browsers allow sound only after a first tap or key press; a mute button sits in the corner and the choice is remembered.

Setup screens use the console-style kit in `web/src/ui/console.tsx` (↑↓ move, ←→ change, Enter = A, Esc = B).

Accounts are passwordless: enter an email, get a 6-digit code (or tap the link in the email). Solo and Challenge turns run on
`Run` (the server holds the clock); Challenge state is in Postgres (`challenges`, `challenge_rounds`, `runs`), never Redis.
Every mode feeds the admin Metrics page.

**Email** (sign-in codes, invites, "your turn" alerts) uses SMTP. Set `SMTP_PASSWORD` (e.g. a Resend API key), plus `MAIL_FROM`
on a domain verified with the provider. In development, emails are written to `log/development.log` instead.

## Admin: metrics

`/admin/metrics` shows games, players, completion, scores, winners, time of day, location, device and cross-promo source.
Every game is written to Postgres (`game_sessions`, `game_players`) as it is created, started and finished, because the
live game state in Redis disappears. No IP addresses are stored.

- **Location** comes from Cloudflare's `CF-IPCountry` (and `CF-IPCity` / `CF-Region` when "Add visitor location headers" is on).
  The browser's time zone is sent too, as a fallback. `from_buffalo` is true for Buffalo, NY.
- **Cross-promo**: link people to `https://locallegends.fun/?ref=<name>` (or `?utm_source=<name>`); the first tag in a tab session is
  stored with the game and shown under "Cross-promo source".
- **Modes**: `game_sessions.mode` records the mode; add new modes to `Game::Room::MODES` and a winner rule in
  `Metrics::GameRecorder.winners_for`.

## Deploy (Render)

`render.yaml` defines a free web service (Rails serves the API, Action Cable and the built React app) and a free Redis-compatible key-value store. Postgres is on Neon (free): create a project there and paste its pooled connection string into the service's `DATABASE_URL` env var. The deploy seeds the approved question bank from `db/seeds/approved_questions.json`; refresh it with `bin/rails questions:export_approved` and commit.

1. Push this repo to GitHub.
2. Render dashboard -> New -> Blueprint -> pick the repo. Render reads `render.yaml`, creates the three resources and generates `SECRET_KEY_BASE`.
3. First deploy runs `api/bin/render-build.sh`: builds the React app, copies it into Rails (`api/public/assets`, `api/spa/index.html`), installs gems, migrates and seeds Buffalo + topics. Production does **not** get the dev placeholder questions; approve real ones in the admin area.
4. Open the `onrender.com` URL. For `locallegends.fun`: add it under the service's Custom Domains, then add the DNS records Render shows. Wildcard subdomains (`buffalo.locallegends.fun`) can be added the same way later.

Important constraints:
- **Keep a single web instance** (`numInstances: 1`, `WEB_CONCURRENCY=1`). Each live game's clock runs in a thread inside the web process. If the process restarts mid-game, play resumes when a player or the shared screen reconnects.
- The build script and Node/Ruby versions on Render have not been exercised yet: expect to fix small things on the first deploy.

## Scoring (Party, Solo rounds, Challenge rounds)

A right answer scores its difficulty base (100 / 125 / 150) plus a speed bonus (up to 50), plus a **streak bonus** of 10 for each answer
already in a row (capped at +40). In games of five or more questions the **last question counts double**, so whoever is behind can
still win. The reveal shows who moved up or down the leaderboard, and the Party final screen hands out awards (Sharpshooter, On fire,
Quick draw). Timed mode keeps its own rules (see above): no streaks, no double.

## Pacing (all modes except timed)

- **Question time** (`Game::Timing`): every question gets the base 10 seconds, plus 0.3 s for each word past 14 (prompt and all four options
  together), capped at +6 s. The median question is about 20 words, so most get a little extra and the longest get 16 s. Speed bonuses are
  measured against that question's own time. Views carry `question_ms` for the countdown.
- **Difficulty curve** (`Game::Deal`): "Mixed" is about 30% easy, 45% medium and 25% hard, played easy to hard (10 questions: 3/5/2), so a game warms
  up and the double-points last question is the hardest. Picking one difficulty is a plain random draw. The approved pool is 16% easy, 39% medium
  and 45% hard, so a purely random "mixed" used to be nearly half hard.

