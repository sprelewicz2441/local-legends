require "rails_helper"

RSpec.describe PartyChannel, type: :channel do
  before { seed_game_questions }
  let(:room_and_host) { Game::Room.create!(city_slug: "buffalo", host_name: "Maria", settings: { count: 2 }) }
  let(:room) { room_and_host[0] }
  let(:host) { room_and_host[1] }

  it "subscribes a player, marks them connected, and sends their view" do
    subscribe(code: room.code, token: host["token"])
    expect(subscription).to be_confirmed
    expect(transmissions.last["view"]).to include("role" => "player", "phase" => "lobby")
    expect(room.state["players"][host["id"]]["connected"]).to be true
    unsubscribe
    expect(room.state["players"][host["id"]]["connected"]).to be false
  end

  it "subscribes a display with no token" do
    subscribe(code: room.code)
    expect(subscription).to be_confirmed
    expect(transmissions.last["view"]).to include("role" => "display")
  end

  it "rejects bad tokens and unknown rooms" do
    subscribe(code: room.code, token: "nope")
    expect(subscription).to be_rejected
    subscribe(code: "ZZZZ", token: host["token"])
    expect(subscription).to be_rejected
  end

  it "lets the host start and a player answer; reports errors as messages" do
    subscribe(code: room.code, token: host["token"])
    perform :answer, choice: "x"
    expect(transmissions.last).to include("type" => "error", "code" => "wrong_phase")
    perform :start
    expect(room.state["phase"]).to eq "intro"
    room.advance!(now: Game::Clock.now_ms + 4_000)
    perform :answer, choice: room.state["questions"][0]["options"][0]
    expect(room.state["answers"]).to have_key(host["id"])
  end

  it "lets the host play again after the final, and says no before it" do
    subscribe(code: room.code, token: host["token"])
    perform :rematch
    expect(transmissions.last).to include("type" => "error", "code" => "wrong_phase")
    Game::Store.update(room.code) { _1["phase"] = "final" }
    perform :rematch
    expect(room.state["phase"]).to eq "lobby"
  end

  it "sends a player their own state-change broadcasts" do
    expect { room.join!("Dev") }.to have_broadcasted_to(Game::Broadcaster.display_stream(room.code))
  end
end
