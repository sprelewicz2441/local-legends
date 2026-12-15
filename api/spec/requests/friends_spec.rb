require "rails_helper"

RSpec.describe "Friends" do
  include ActiveJob::TestHelper

  let!(:city) { seed_game_questions(count: 20) }
  let(:ann) { make_user("ann@example.com", name: "Ann") }
  let(:ben) { make_user("ben@example.com", name: "Ben") }
  let(:cat) { make_user("cat@example.com", name: "Cat") }

  before { ActionMailer::Base.deliveries.clear }

  def create_challenge(user, **over)
    post "/api/v1/cities/buffalo/challenges", params: { rounds_total: 1, questions_per_round: 3 }.merge(over), headers: auth(user), as: :json
    response.parsed_body
  end

  def accept(user, token)
    post "/api/v1/challenges/#{token}/accept", headers: auth(user), as: :json
    response
  end

  def friends_of(user)
    get "/api/v1/me/friends", headers: auth(user)
    response.parsed_body["friends"]
  end

  it "saves both players as friends the moment a challenge is accepted" do
    expect(friends_of(ann)).to eq []
    c = create_challenge(ann)
    expect(friends_of(ann)).to eq [] # not yet: nobody has accepted
    accept(ben, c["token"])
    expect(friends_of(ann)).to eq [ { "id" => ben.id, "name" => "Ben" } ]
    expect(friends_of(ben)).to eq [ { "id" => ann.id, "name" => "Ann" } ]
  end

  it "does not duplicate a friendship across several matches" do
    2.times { accept(ben, create_challenge(ann)["token"]) }
    expect(friends_of(ann).size).to eq 1
    expect(Friendship.count).to eq 2
  end

  it "needs sign-in" do
    get "/api/v1/me/friends"
    expect(response).to have_http_status(:unauthorized)
  end

  describe "challenging a friend directly" do
    before { Friendship.link!(ann, ben) }

    it "sends the invite to that friend only, without showing their email" do
      perform_enqueued_jobs do
        c = create_challenge(ann, friend_id: ben.id)
        expect(response).to have_http_status(:created)
        expect(c).to include("invited_name" => "Ben", "invited_email" => nil)
        expect(ActionMailer::Base.deliveries.map(&:to)).to eq [ [ "ben@example.com" ] ]
        expect(response.body).not_to include("ben@example.com")
      end
    end

    it "only lets that friend accept, and shows it in their invites" do
      c = create_challenge(ann, friend_id: ben.id)
      expect(accept(cat, c["token"])).to have_http_status(:unprocessable_content)
      get "/api/v1/challenges/#{c['token']}", headers: auth(cat)
      expect(response.parsed_body["can_accept"]).to be false

      get "/api/v1/me/games", headers: auth(ben)
      invite = response.parsed_body["invites"].first
      expect(invite).to include("token" => c["token"], "can_accept" => true)
      expect(invite["creator"]["name"]).to eq "Ann"

      expect(accept(ben, c["token"])).to have_http_status(:ok)
      get "/api/v1/me/games", headers: auth(ben)
      expect(response.parsed_body["invites"]).to eq []
    end

    it "marks the invited person on the preview" do
      c = create_challenge(ann, friend_id: ben.id)
      get "/api/v1/challenges/#{c['token']}", headers: auth(ben)
      expect(response.parsed_body).to include("invited_you" => true, "can_accept" => true)
    end

    it "refuses someone who is not your friend" do
      create_challenge(ann, friend_id: cat.id)
      expect(response).to have_http_status(:unprocessable_content)
      expect(Challenge.count).to eq 0
    end
  end

  it "removes a friend on both sides" do
    Friendship.link!(ann, ben)
    delete "/api/v1/me/friends/#{ben.id}", headers: auth(ann)
    expect(response).to have_http_status(:no_content)
    expect(friends_of(ann)).to eq []
    expect(friends_of(ben)).to eq []
  end

  it "keeps timed personal bests apart from classic ones" do
    seed_game_questions(count: 5) if Question.none?
    user = ann
    classic = Run.begin!(city: city, kind: "solo", settings: { "count" => 3 }, user: user)
    classic.update!(phase: "finished", finished_at: Time.current, score: 900, correct_count: 3)
    timed = Run.begin!(city: city, kind: "solo", settings: { "format" => "timed", "time_limit_s" => 60, "count" => 120 }, user: user)
    timed.update!(phase: "finished", finished_at: Time.current, score: 400, correct_count: 4)
    get "/api/v1/me/games", headers: auth(user)
    solo = response.parsed_body["solo"]
    expect(solo["best"]).to include("score" => 900)
    expect(solo["timed_best"]["60"]).to include("score" => 400, "timed" => true)
  end
end
