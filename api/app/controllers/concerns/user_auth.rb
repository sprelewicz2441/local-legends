# Player accounts: `Authorization: Bearer <token>` from POST /auth/verify. Separate from the admin login.
module UserAuth
  extend ActiveSupport::Concern

  included do
    rescue_from Game::Error do |e|
      status = { room_not_found: :not_found, not_found: :not_found, unauthorized: :unauthorized, not_allowed: :forbidden,
                 rate_limited: :too_many_requests, email_unavailable: :service_unavailable }.fetch(e.code, :unprocessable_content)
      render json: { error: e.code, message: e.message }, status: status
    end
  end

  private

  def current_user
    return @current_user if defined?(@current_user)
    token = request.authorization.to_s.delete_prefix("Bearer ").strip
    @current_user = token.present? ? User.find_by_token_for(:session, token) : nil
    @current_user&.touch(:last_seen_at) if @current_user && (@current_user.last_seen_at.nil? || @current_user.last_seen_at < 1.hour.ago)
    @current_user
  end

  def require_user!
    raise Game::Error.new(:unauthorized, "Please sign in") unless current_user
  end

  def visitor
    Metrics::Visitor.from_request(request, params.fetch(:visitor, {}).permit(:source, :timezone))
  end

  def city!(slug = params[:city_slug]) = City.active.find_by(slug: slug) || raise(Game::Error.new(:not_found, "City not found"))
end
