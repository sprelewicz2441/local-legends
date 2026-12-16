Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  mount ActionCable.server => "/cable"

  namespace :api do
    namespace :v1 do
      get "cities/:slug", to: "cities#show"

      namespace :admin do
        resource :session, only: %i[create show]
        get "meta", to: "meta#show"
        resources :questions, only: %i[index show update] do
          member { post :approve; post :reject; post :reset }
        end
        resources :batches, only: %i[index show create]
        get "metrics", to: "metrics#show"
      end
      post "auth/code", to: "auth#request_code"
      post "auth/verify", to: "auth#verify"
      resource :me, only: %i[show update], controller: "me" do
        get :games
        get :friends
        get "runs/:id", action: :run
        delete "friends/:id", action: :unfriend
      end
      get "challenges/:token", to: "challenges#show"
      post "challenges/:token/accept", to: "challenges#accept"
      post "challenges/:token/cancel", to: "challenges#cancel"
      post "challenges/:token/nudge", to: "challenges#nudge"
      post "challenges/:token/rounds/:number/start", to: "challenges#start_turn"
      get "runs/:id", to: "runs#show"
      post "runs/:id/answer", to: "runs#answer"
      post "runs/:id/next", to: "runs#advance"
      scope "cities/:city_slug" do
        post "solo", to: "runs#create_solo"
        get "daily", to: "runs#daily"
        post "daily/start", to: "runs#start_daily"
        post "challenges", to: "challenges#create"
        post "rooms", to: "rooms#create"
        get "rooms/:code", to: "rooms#show"
        post "rooms/:code/players", to: "rooms#join"
        get "rooms/:code/me", to: "rooms#me"
        post "rooms/:code/bots", to: "rooms#bots"
      end
    end
  end

  root "static#index"
  get "sitemap.xml", to: "static#sitemap"
  get "*path", to: "static#index", constraints: ->(req) { !req.path.include?(".") && !req.path.start_with?("/api", "/cable", "/up", "/rails") }
end
