Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  mount ActionCable.server => "/cable"

  namespace :api do
    namespace :v1 do
      get "cities/:slug", to: "cities#show"
      scope "cities/:city_slug" do
        post "rooms", to: "rooms#create"
        get "rooms/:code", to: "rooms#show"
        post "rooms/:code/players", to: "rooms#join"
        get "rooms/:code/me", to: "rooms#me"
        post "rooms/:code/bots", to: "rooms#bots"
      end
    end
  end

  root "static#index"
  get "*path", to: "static#index", constraints: ->(req) { !req.path.include?(".") && !req.path.start_with?("/api", "/cable", "/up", "/rails") }
end
