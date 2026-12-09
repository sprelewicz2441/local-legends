require "rails_helper"

RSpec.describe City do
  it { expect(build(:city)).to be_valid }
  it "requires a unique, url-safe slug" do
    create(:city, slug: "buffalo")
    expect(build(:city, slug: "buffalo")).not_to be_valid
    expect(build(:city, slug: "Bad Slug")).not_to be_valid
  end
  it "requires all four theme colors as hex" do
    expect(build(:city, theme: {})).not_to be_valid
    expect(build(:city, theme: build(:city).theme.merge("accent" => "red"))).not_to be_valid
  end
end
