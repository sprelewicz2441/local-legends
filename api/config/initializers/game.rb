Rails.application.config.x.redis_url = ENV.fetch("REDIS_URL") { "redis://localhost:6379/#{Rails.env.test? ? 2 : 0}" }
# Background threads that drive live games. Off in tests, which drive the clock by hand.
Rails.application.config.x.game_runner_autostart = !Rails.env.test?
# Bot-filling endpoint for the local test page. Never enabled in production.
Rails.application.config.x.dev_tools = Rails.env.development? || Rails.env.test?
