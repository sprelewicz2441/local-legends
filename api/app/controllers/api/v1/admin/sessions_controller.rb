module Api
  module V1
    module Admin
      class SessionsController < BaseController
        LIMITER = ActiveSupport::Cache::MemoryStore.new
        skip_before_action :authenticate_admin!, only: :create
        rate_limit to: 8, within: 1.minute, only: :create, store: LIMITER,
                   with: -> { render json: { error: "rate_limited", message: "Too many attempts. Wait a minute." }, status: :too_many_requests }

        def create
          admin = AdminUser.find_by(email: params[:email].to_s.strip.downcase)
          if admin&.authenticate(params[:password].to_s)
            render json: { token: admin.generate_token_for(:api), email: admin.email }
          else
            render json: { error: "invalid_credentials", message: "Wrong email or password" }, status: :unauthorized
          end
        end

        def show = render(json: { email: @admin.email })
      end
    end
  end
end
