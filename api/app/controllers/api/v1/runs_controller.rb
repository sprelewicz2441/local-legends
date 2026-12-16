module Api
  module V1
    # Play a run (Solo game or one Challenge turn). Access is by the run's secret token (X-Run-Token), which is
    # handed out only to the player who started it.
    class RunsController < ApplicationController
      include UserAuth

      # POST /cities/:city_slug/solo { settings: {topic_slugs, difficulty, count}, visitor }
      def create_solo
        city = city!
        s = params.fetch(:settings, {}).permit(:difficulty, :count, :format, :time_limit_s, topic_slugs: [])
        settings = { "topic_slugs" => Array(s[:topic_slugs]).map(&:to_s) & Topic.pluck(:slug),
                     "difficulty" => Game::Room::DIFFICULTY_LEVELS.key?(s[:difficulty].to_s) ? s[:difficulty].to_s : "mixed",
                     "count" => (s[:count].presence || 10).to_i.clamp(3, 30) }
        if s[:format].to_s == "timed"
          seconds = s[:time_limit_s].to_i
          raise Game::Error.new(:invalid_settings, "Pick a time limit") unless Run::TIME_CHOICES.include?(seconds)
          settings.merge!("format" => "timed", "time_limit_s" => seconds, "count" => Run::TIMED_POOL)
        end
        run = Run.begin!(city: city, kind: "solo", settings: settings, user: current_user, visitor: visitor)
        render json: run.view, status: :created
      end

      # GET /cities/:city_slug/daily   today's challenge: its number, when it resets, and (if signed in) your own run
      def daily
        city = city!
        date = Game::Daily.today
        mine = current_user && Run.find_by(user: current_user, city: city, daily_on: date)
        render json: { date: date.iso8601, number: Game::Daily.number(date), next_at: Game::Daily.next_at_ms(date), count: Game::Daily::COUNT,
                       players: Run.finished.where(city: city, kind: "daily", daily_on: date).count,
                       streak: current_user ? Game::Daily.streak(current_user, city, date) : nil, run: mine&.view }
      end

      # POST /cities/:city_slug/daily/start { visitor }   starts today's daily (or returns a signed-in player's existing run)
      def start_daily
        city = city!
        existed = current_user && Run.exists?(user: current_user, city: city, daily_on: Game::Daily.today)
        run = Run.begin_daily!(city: city, user: current_user, visitor: visitor)
        render json: run.view, status: existed ? :ok : :created
      end

      def show = render(json: run.view)

      def answer
        render json: run.answer!(params[:choice].to_s).view
      end

      def advance
        render json: run.advance!.view
      end

      private

      def run
        @run ||= begin
          token = request.headers["X-Run-Token"].to_s
          r = Run.find_by(id: params[:id])
          raise Game::Error.new(:not_found, "Game not found") unless r && token.present? && ActiveSupport::SecurityUtils.secure_compare(r.token, token)
          r
        end
      end
    end
  end
end
