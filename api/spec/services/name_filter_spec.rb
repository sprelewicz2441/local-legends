require "rails_helper"

RSpec.describe Game::NameFilter do
  it "accepts normal names, including ones containing short bad-word substrings" do
    ["Maria", "Dev", "Class Act", "Hancock", "Scunthorpe", "Mr. O'Neil", "José"].each { expect(described_class.clean!(_1)).to be_present }
  end
  it "trims and collapses whitespace" do
    expect(described_class.clean!("  Ann   Lee ")).to eq "Ann Lee"
  end
  it "rejects profanity, including l33t, stretched and spaced variants" do
    ["fuck", "Sh1t", "f u c k", "fuuuuck", "b!tch", "Big Ass", "xXshitXx"].each do |n|
      expect { described_class.clean!(n) }.to raise_error(Game::Error) { |e| expect(e.code).to eq :name_not_allowed }
    end
  end
  it "rejects empty, too-long and odd-character names" do
    ["", "   ", "a" * 17, "<script>"].each { |n| expect { described_class.clean!(n) }.to raise_error(Game::Error) { |e| expect(e.code).to eq :invalid_name } }
  end
end
