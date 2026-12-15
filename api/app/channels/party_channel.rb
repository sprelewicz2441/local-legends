# Live party-game socket. Players subscribe with { code, token }; the shared screen with { code } only.
class PartyChannel < ApplicationCable::Channel
  def subscribed
    @room = Game::Room.find(params[:code])
    if params[:token].present?
      player = @room.player_for(params[:token]) or return reject
      @player_id = player["id"]
      stream_from Game::Broadcaster.player_stream(@room.code, @player_id)
      @room.set_connected!(@player_id, true)
      transmit({ type: "state", view: Game::View.for_player(@room.state, @player_id) })
    else
      stream_from Game::Broadcaster.display_stream(@room.code)
      transmit({ type: "state", view: Game::View.for_display(@room.state) })
    end
    Game::Runner.ensure_running(@room.code) unless %w[lobby final].include?(@room.state["phase"])
  rescue Game::Error
    reject
  end

  def unsubscribed
    @room&.set_connected!(@player_id, false) if @player_id
  rescue Game::Error
    nil
  end

  def answer(data)
    guard { @room.answer!(@player_id, data["choice"]) }
  end

  def start(_data = nil)
    guard { @room.start!(@player_id) }
  end

  def rematch(_data = nil)
    guard { @room.rematch!(@player_id) }
  end

  private

  def guard
    raise Game::Error.new(:unauthorized) unless @player_id
    yield
  rescue Game::Error => e
    transmit({ type: "error", code: e.code.to_s, message: e.message })
  end
end
