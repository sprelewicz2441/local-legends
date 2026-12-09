#!/usr/bin/env bash
# Render build: compile the React app, drop it where Rails serves it, install gems, migrate.
set -o errexit
cd "$(dirname "$0")/../.."

(cd web && npm ci && npm run build)
mkdir -p api/public api/spa
rm -rf api/public/assets
cp -r web/dist/assets api/public/assets
cp web/dist/index.html api/spa/index.html
# Any other static files from the build (favicon etc.), excluding index.html and assets
find web/dist -maxdepth 1 -type f ! -name index.html -exec cp {} api/public/ \;

cd api
bundle install
bundle exec rails db:migrate db:seed
