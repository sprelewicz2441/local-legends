require "rails_helper"

RSpec.describe "Game metrics" do
  let(:t0) { 1_000_000 }
  let!(:city) { seed_game_questions(count: 12) }
  let(:visitor) { { geo_country: "US", geo_region: "NY", geo_city: "Buffalo", from_buffalo: true, source: "bills-site", device: "mobile", timezone: "America/New_York" } }

  def play_through(room, host, answers_by: {})
    room.start!(host["id"], now: t0)
    room.advance!(now: t0 + 3_000)
    room.state["questions"].size.times do |i|
      now = t0 + 3_000 + i * 18_000
      q = room.state["questions"][room.state["index"]]
      answers_by.each do |player, correct|
        room.answer!(player["id"], correct ? q["correct"] : (q["options"] - [q["correct"]]).first, now: now + 2_000)
      end
      room.advance!(now: now + 10_000)
      room.advance!(now: now + 18_000)
    end
  end

  it "records a game from creation through the final scores, with winner and per-player location" do
    room, host = Game::Room.create!(city_slug: "buffalo", host_name: "Maria", settings: { count: 3 }, visitor: visitor, now: t0)
    session = GameSession.find(room.state["session_id"])
    expect(session).to have_attributes(code: room.code, status: "lobby", mode: "classic", geo_city: "Buffalo", from_buffalo: true,
                                       source: "bills-site", device: "mobile", human_count: 1)

    dev = room.join!("Dev", visitor: { geo_country: "CA", geo_city: "Toronto", from_buffalo: false, device: "desktop" })
    room.join!("dev") # rejoining is not a new player
    expect(session.reload.human_count).to eq 2
    expect(session.game_players.pluck(:name, :geo_country, :from_buffalo, :host)).to contain_exactly(["Maria", "US", true, true], ["Dev", "CA", false, false])

    play_through(room, host, answers_by: { host => true, dev => false })
    session.reload
    expect(session).to have_attributes(status: "finished", question_count: 3, human_count: 2, winner_name: "Maria", tied: false, top_score: 165 + 175 + 185)
    expect(session.winner_score).to eq 525
    expect(session.avg_score).to eq 262.5
    expect(session.accuracy).to eq 0.5
    expect(session.started_at).to be_present
    expect(session.duration_seconds).to be > 0
    maria = session.game_players.find_by(name: "Maria")
    expect(maria).to have_attributes(rank: 1, score: 525, correct_count: 3, answered_count: 3, winner: true)
    expect(session.game_players.find_by(name: "Dev")).to have_attributes(rank: 2, correct_count: 0, answered_count: 3, winner: false)
  end

  it "ignores bots when picking a winner and counts them separately" do
    room, host = Game::Room.create!(city_slug: "buffalo", host_name: "Solo", settings: { count: 1 }, now: t0)
    room.add_bots!(2)
    play_through(room, host, answers_by: { host => false })
    s = GameSession.find(room.state["session_id"])
    expect(s).to have_attributes(human_count: 1, bot_count: 2, winner_name: "Solo")
  end

  it "never lets a metrics failure break the game" do
    allow(GameSession).to receive(:create!).and_raise(ActiveRecord::ConnectionNotEstablished, "db down")
    room, host = Game::Room.create!(city_slug: "buffalo", host_name: "Maria", settings: { count: 1 }, now: t0)
    expect(room.state["session_id"]).to be_nil
    room.join!("Dev")
    play_through(room, host, answers_by: { host => true })
    expect(room.state["phase"]).to eq "final"
  end

  describe Metrics::Visitor do
    def req(referer: nil, ua: nil, **headers)
      ActionDispatch::TestRequest.create({ "HTTP_REFERER" => referer, "HTTP_USER_AGENT" => ua }.compact.merge(headers.transform_keys { "HTTP_" + _1.upcase.tr("-", "_") }))
    end

    it "reads Cloudflare location headers and flags Buffalo, NY" do
      v = described_class.from_request(req("CF-IPCountry" => "US", "CF-IPCity" => "Buffalo", "CF-Region" => "New York"), { timezone: "America/New_York" })
      expect(v).to include(geo_country: "US", geo_city: "Buffalo", geo_region: "New York", from_buffalo: true, timezone: "America/New_York")
    end

    it "does not call Buffalo, Wyoming Buffalo" do
      v = described_class.from_request(req("CF-IPCountry" => "US", "CF-IPCity" => "Buffalo", "CF-Region" => "Wyoming"))
      expect(v[:from_buffalo]).to be false
    end

    it "treats unknown country codes and missing headers as unknown, never an error" do
      expect(described_class.from_request(req("CF-IPCountry" => "XX"))).to include(geo_country: nil, geo_city: nil, from_buffalo: false)
    end

    it "normalises the source tag, referrer host and device, and never keeps an IP" do
      v = described_class.from_request(req(referer: "https://www.Example.com/path?x=1", ua: "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0)"), { source: " Bills_Site!! " })
      expect(v).to include(source: "bills_site", referrer_host: "example.com", device: "mobile")
      expect(v.keys.map(&:to_s)).not_to include("ip")
      expect(described_class.device("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15)")).to eq "desktop"
      expect(described_class.device("Mozilla/5.0 (iPad; CPU OS 17_0)")).to eq "tablet"
    end
  end
end
