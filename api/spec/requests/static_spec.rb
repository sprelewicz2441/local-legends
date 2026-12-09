require "rails_helper"

RSpec.describe "SPA fallback" do
  let(:file) { Rails.root.join("spa/index.html") }

  around do |ex|
    existed = file.exist?
    FileUtils.mkdir_p(file.dirname)
    File.write(file, "<html>app</html>") unless existed
    ex.run
    File.delete(file) unless existed
  end

  it "serves index.html, uncached, for the root and deep client routes" do
    ["/", "/buffalo", "/buffalo/play/ABCD", "/buffalo/tv/ABCD"].each do |path|
      get path
      expect(response).to have_http_status(:ok), path
      expect(response.headers["Cache-Control"]).to include("no-cache")
    end
  end

  it "does not swallow API or unknown JSON routes" do
    get "/api/v1/nope", as: :json
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include("<html>")
  end
end
