require "rails_helper"

RSpec.describe "SPA fallback" do
  let(:file) { Rails.root.join("spa/index.html") }

  around do |ex|
    original = file.exist? ? file.read : nil
    FileUtils.mkdir_p(file.dirname)
    File.write(file, "<html><head>\n<!--seo-->\n<title>generic</title>\n<!--/seo-->\n</head><body>app</body></html>")
    ex.run
    original ? File.write(file, original) : File.delete(file)
  end

  it "serves index.html, uncached, for the root and deep client routes" do
    ["/buffalo", "/buffalo/play/ABCD", "/buffalo/tv/ABCD"].each do |path|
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

  context "SEO" do
    before { City.create!(name: "Buffalo, NY", slug: "buffalo", theme: { primary: "#2f6bff", accent: "#ff3b4e", deep: "#0a1230", highlight: "#ffc83d" }) }

    it "sends / to the home city with a permanent redirect" do
      get "/"
      expect(response).to have_http_status(:moved_permanently)
      expect(response.location).to end_with("/buffalo")
    end

    it "gives landing pages their own title, description and canonical URL, and lets them be indexed" do
      get "/buffalo/solo"
      expect(response.body).to include("<title>Solo Buffalo Trivia")
      expect(response.body).to include('rel="canonical" href="https://locallegends.fun/buffalo/solo"')
      expect(response.body).to include('name="description"')
      expect(response.body).not_to include("generic")
      expect(response.headers["X-Robots-Tag"]).to be_nil
    end

    it "adds structured data on the city home page only" do
      get "/buffalo"
      expect(response.body).to include("application/ld+json")
      expect(response.body).to include("WebApplication")
      get "/buffalo/party"
      expect(response.body).not_to include("ld+json")
    end

    it "keeps games, matches, sign-in, unknown cities and admin out of search results" do
      ["/buffalo/play/ABCD", "/buffalo/join/ABCD", "/buffalo/c/sometoken", "/buffalo/signin", "/buffalo/run/3", "/nowhere", "/nowhere/solo", "/admin/metrics"].each do |path|
        get path
        expect(response.headers["X-Robots-Tag"]).to eq("noindex, nofollow"), path
        expect(response.body).to include('name="robots" content="noindex, nofollow"'), path
      end
    end

    it "lists every active city's landing pages in the sitemap" do
      City.create!(name: "Rochester, NY", slug: "rochester", active: false, theme: { primary: "#2f6bff", accent: "#ff3b4e", deep: "#0a1230", highlight: "#ffc83d" })
      get "/sitemap.xml"
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to include("xml")
      expect(response.body).to include("<loc>https://locallegends.fun/buffalo</loc>", "<loc>https://locallegends.fun/buffalo/challenge</loc>")
      expect(response.body).not_to include("rochester")
    end
  end
end
