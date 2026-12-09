require "rails_helper"

RSpec.describe Topic do
  it { expect(build(:topic)).to be_valid }
  it "restricts category_group to known groups" do
    expect(build(:topic, category_group: "weather")).not_to be_valid
  end
end
