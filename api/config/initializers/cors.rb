# Only needed in dev, where Vite (5173) and Rails (3000) are separate origins.
Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    origins "http://localhost:5173"
    resource "*", headers: :any, methods: %i[get post put patch delete options], credentials: true
  end
end
