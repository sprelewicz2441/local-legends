module Api
  module V1
    class RoomsController < ApplicationController
      rescue_from Game::Error do |e|
        status = { room_not_found: :not_found, city_not_found: :not_found, not_host: :forbidden, unauthorized: :unauthorized }.fetch(e.code, :unprocessable_content)
        render json: { error: e.code, message: e.message }, status: status
      end

      # POST /api/v1/cities/:city_slug/rooms
      def create
        room, host = Game::Room.create!(city_slug: params[:city_slug], host_name: params[:name],
                                        settings: params.fetch(:settings, {}).permit(:count, :difficulty, :mode, topics: []),
                                        timing: dev_timing, visitor: visitor)
        render json: session_json(room, host), status: :created
      end

      # GET /api/v1/cities/:city_slug/rooms/:code   (public view for the shared screen / join page)
      def show
        room = Game::Room.find(params[:code], city_slug: params[:city_slug])
        render json: Game::View.for_display(room.state)
      end

      # POST /api/v1/cities/:city_slug/rooms/:code/players   (join, or rejoin by name)
      def join
        room = Game::Room.find(params[:code], city_slug: params[:city_slug])
        player = room.join!(params[:name], visitor: visitor)
        render json: session_json(room, player)
      end

      # GET /api/v1/cities/:city_slug/rooms/:code/me?token=   (resync after a reconnect)
      def me
        room = Game::Room.find(params[:code], city_slug: params[:city_slug])
        player = room.player_for(params[:token]) or raise Game::Error.new(:unauthorized, "Unknown player")
        render json: Game::View.for_player(room.state, player["id"])
      end

      # POST /api/v1/cities/:city_slug/rooms/:code/bots   (local testing only)
      def bots
        return head :not_found unless Rails.configuration.x.dev_tools
        room = Game::Room.find(params[:code], city_slug: params[:city_slug])
        room.add_bots!(params.fetch(:count, 5).to_i)
        render json: Game::View.for_display(room.state)
      end

      private

      # Coarse facts about who is calling (location, source tag, device). Never the IP address.
      def visitor
        Metrics::Visitor.from_request(request, params.fetch(:visitor, {}).permit(:source, :timezone))
      end

      # Short timers for the local bot test page; ignored outside dev/test.
      def dev_timing
        return {} unless Rails.configuration.x.dev_tools
        params.fetch(:timing, {}).permit(:intro_ms, :question_ms, :reveal_ms).to_h
      end

      def session_json(room, player)
        { code: room.code, player_id: player["id"], token: player["token"], name: player["name"], is_host: room.state["host_id"] == player["id"] }
      end
    end
  end
end
