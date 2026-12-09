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

## Deploy (Render)

Added with the first deployable build (render.yaml).
