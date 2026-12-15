module Api
  module V1
    # Passwordless sign-in: emailed 6-digit code (or the link containing it).
    class AuthController < ApplicationController
      include UserAuth

      LIMITER = ActiveSupport::Cache::MemoryStore.new
      rate_limit to: 5, within: 10.minutes, only: :request_code, store: LIMITER, by: -> { params[:email].to_s.strip.downcase.presence || request.remote_ip },
                 with: -> { render json: { error: "rate_limited", message: "Too many codes requested. Try again in a few minutes." }, status: :too_many_requests }
      rate_limit to: 30, within: 1.hour, only: :request_code, store: LIMITER, name: "ip",
                 with: -> { render json: { error: "rate_limited", message: "Too many requests. Try again later." }, status: :too_many_requests }
      rate_limit to: 20, within: 10.minutes, only: :verify, store: LIMITER,
                 with: -> { render json: { error: "rate_limited", message: "Too many attempts. Wait a few minutes." }, status: :too_many_requests }

      # POST /auth/code { email, city_slug? }  -> 204 whether or not the address is known
      def request_code
        email = params[:email].to_s.strip.downcase
        raise Game::Error.new(:invalid_email, "Enter a valid email address") unless email.match?(URI::MailTo::EMAIL_REGEXP) && email.length <= 254
        raise Game::Error.new(:email_unavailable, "Email sign-in isn't set up yet") unless Rails.configuration.x.email_enabled
        code = LoginCode.issue!(email)
        UserMailer.login_code(email, code, params[:city_slug].to_s.match?(/\A[a-z0-9-]+\z/) ? params[:city_slug] : "buffalo").deliver_later
        head :no_content
      end

      # POST /auth/verify { email, code, name? } -> { token, user }
      def verify
        email = params[:email].to_s.strip.downcase
        raise Game::Error.new(:invalid_code, "That code didn't work. It may have expired.") unless LoginCode.redeem(email, params[:code])
        user = User.find_or_initialize_by(email: email)
        if user.new_record?
          user.display_name = begin
            Game::NameFilter.clean!(params[:name].presence || User.default_name(email))
          rescue Game::Error
            "Player"
          end
          user.save!
        end
        render json: { token: user.generate_token_for(:session), user: user_json(user) }
      end

      private

      def user_json(u) = { id: u.id, email: u.email, name: u.display_name }
    end
  end
end
