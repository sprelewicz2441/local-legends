require "rails_helper"

RSpec.describe AdminUser do
  it "normalizes email, requires a 10+ char password" do
    a = described_class.create!(email: "  Boss@Example.COM ", password: "long enough pw")
    expect(a.email).to eq "boss@example.com"
    expect(described_class.new(email: "x@y.com", password: "short")).not_to be_valid
  end

  it "issues tokens that stop working after a password change" do
    a = described_class.create!(email: "a@b.com", password: "long enough pw")
    token = a.generate_token_for(:api)
    expect(described_class.find_by_token_for(:api, token)).to eq a
    a.update!(password: "another long pw")
    expect(described_class.find_by_token_for(:api, token)).to be_nil
  end

  it "rejects expired tokens" do
    a = described_class.create!(email: "a@b.com", password: "long enough pw")
    token = a.generate_token_for(:api)
    travel_to(13.hours.from_now) { expect(described_class.find_by_token_for(:api, token)).to be_nil }
  end
end
