module Api
  module V1
    class MeController < ApplicationController
      include UserAuth
      before_action :require_user!

      def show = render(json: user_json(current_user))

      def update
        name = Game::NameFilter.clean!(params[:name])
        current_user.update!(display_name: name)
        render json: user_json(current_user)
      end

      # Everything on the "my games" screen: matches (whose turn first) plus solo history and bests.
      def games
        challenges = current_user.challenges.includes(:city, :creator, :opponent, :winner, rounds: :runs).order(updated_at: :desc).limit(50).to_a
        challenges.each(&:sync!)
        summaries = challenges.map { ChallengePresenter.summary(_1, current_user) }
        runs = current_user.runs.solo.finished.order(finished_at: :desc)
        render json: {
          challenges: summaries.sort_by { [_1[:my_turn] ? 0 : 1, _1[:status].in?(%w[open active]) ? 0 : 1] },
          solo: { recent: runs.limit(10).map { |r| solo_json(r) }, best: runs.order(score: :desc).first&.then { solo_json(_1) }, played: runs.count }
        }
      end

      private

      def user_json(u) = { id: u.id, email: u.email, name: u.display_name }
      def solo_json(r) = { id: r.id, score: r.score, correct: r.correct_count, total: r.total, finished_at: r.finished_at }
    end
  end
end
