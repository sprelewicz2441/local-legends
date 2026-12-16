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
        timed, classic = runs.to_a.partition(&:timed?)
        timed_best = timed.group_by { _1.settings["time_limit_s"].to_i }.transform_values { |rs| solo_json(rs.max_by(&:score)) }
        invites = Challenge.where(invited_user_id: current_user.id, status: "open").includes(:city, :creator, :opponent, :winner, rounds: :runs).order(created_at: :desc)
        render json: {
          invites: invites.map { ChallengePresenter.summary(_1, current_user).merge(can_accept: true) },
          challenges: summaries.sort_by { [_1[:my_turn] ? 0 : 1, _1[:status].in?(%w[open active]) ? 0 : 1] },
          solo: { recent: runs.limit(10).map { |r| solo_json(r) }, best: classic.max_by(&:score)&.then { solo_json(_1) },
                  timed_best: timed_best, played: runs.count },
          history: history_json
        }
      end

      # One of your finished games, question by question. A Challenge turn stays hidden until the round is settled,
      # so the answers can't be passed to an opponent who hasn't played yet.
      def run
        r = current_user.runs.finished.find_by(id: params[:id]) or raise Game::Error.new(:not_found, "Game not found")
        if r.challenge_round && r.challenge_round.status != "done"
          raise Game::Error.new(:not_ready, "Your answers show up once your opponent has played this round")
        end
        render json: history_row(r).merge(summary: r.summary)
      end

      # People saved automatically when a challenge between you was accepted.
      def friends
        list = current_user.friends.order(:display_name).map { { id: _1.id, name: _1.display_name } }
        render json: { friends: list }
      end

      def unfriend
        friend = current_user.friends.find_by(id: params[:id]) or raise Game::Error.new(:not_found, "Not in your friends list")
        Friendship.unlink!(current_user, friend)
        head :no_content
      end

      private

      # Every finished game (solo, daily and challenge turns), newest first, labelled with the mode played.
      def history_json
        current_user.runs.finished.includes(challenge_round: { challenge: %i[creator opponent] }).order(finished_at: :desc).limit(100).map { history_row(_1) }
      end

      def history_row(r)
        mode = case r.kind
        when "daily" then "Daily ##{Game::Daily.number(r.daily_on)}"
        when "challenge"
          other = r.challenge_round&.challenge&.other_player(current_user)
          other ? "Challenge vs #{other.display_name}" : "Challenge"
        else r.timed? ? "Solo timed" : "Solo"
        end
        detail = r.timed? ? "#{r.settings['time_limit_s'].to_i / 60}:#{format('%02d', r.settings['time_limit_s'].to_i % 60)}" : "#{r.total} questions"
        { id: r.id, kind: r.kind, mode: mode, detail: detail, score: r.score, correct: r.correct_count,
          total: r.timed? ? r.answers.size : r.total, finished_at: r.finished_at,
          reviewable: r.challenge_round.nil? || r.challenge_round.status == "done" }
      end

      def user_json(u) = { id: u.id, email: u.email, name: u.display_name }
      def solo_json(r)
        { id: r.id, score: r.score, correct: r.correct_count, total: r.timed? ? r.answers.size : r.total, finished_at: r.finished_at,
          timed: r.timed?, time_limit_s: r.timed? ? r.settings["time_limit_s"].to_i : nil }
      end
    end
  end
end
