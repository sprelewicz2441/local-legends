module Game
  module Broadcaster
    def self.display_stream(code) = "room:#{code}:display"
    def self.player_stream(code, pid) = "room:#{code}:p:#{pid}"

    # Pushes fresh views: each player gets their own (personal option order, own result);
    # the shared screen gets the display view. `only` limits which players are sent to.
    def self.push(state, only: nil)
      code = state["code"]
      ActionCable.server.broadcast(display_stream(code), { type: "state", view: View.for_display(state) })
      state["players"].each_value do |p|
        next if p["bot"] || (only && !only.include?(p["id"]))
        ActionCable.server.broadcast(player_stream(code, p["id"]), { type: "state", view: View.for_player(state, p["id"]) })
      end
    end
  end
end
