module Api
  module V1
    class ChallengesController < ApplicationController
      include UserAuth
      before_action :require_user!, except: :show

      # POST /cities/:city_slug/challenges
      def create
        city = city!
        p = params.permit(:rounds_total, :questions_per_round, :difficulty, :invite_email, :friend_id, :format, :time_limit_seconds, topic_slugs: [])
        challenge = Challenge.build_for(creator: current_user, city: city, params: p, visitor: visitor)
        raise Game::Error.new(:invalid_settings, challenge.errors.full_messages.to_sentence) unless challenge.valid?
        challenge.open!
        render json: ChallengePresenter.full(challenge, current_user), status: :created
      end

      # GET /challenges/:token  (public preview; full detail for the two players)
      def show
        c = find_challenge.sync!
        render json: ChallengePresenter.full(c, current_user)
      end

      def accept
        c = find_challenge.accept!(current_user, visitor: visitor)
        render json: ChallengePresenter.full(c, current_user)
      end

      def cancel
        c = find_challenge
        c.cancel!(current_user)
        render json: ChallengePresenter.full(c, current_user)
      end

      def nudge
        c = find_challenge
        c.nudge!(current_user)
        head :no_content
      end

      # POST /challenges/:token/rounds/:number/start -> the run (first question)
      def start_turn
        run = find_challenge.start_turn!(current_user, params[:number].to_i, visitor: visitor)
        render json: run.view, status: :ok
      end

      private

      def find_challenge
        Challenge.includes(:city, :creator, :opponent, :winner, rounds: :runs).find_by(token: params[:token]) ||
          raise(Game::Error.new(:not_found, "Challenge not found"))
      end
    end
  end
end
