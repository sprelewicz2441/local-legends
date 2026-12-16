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

    it "gives every other page the standard picture, once" do
      get "/buffalo"
      expect(response.body).to include('property="og:image" content="https://locallegends.fun/og-image.png"')
      expect(response.body.scan('property="og:image"').size).to eq 1
      get "/buffalo/play/ABCD"
      expect(response.body.scan('property="og:image"').size).to eq 1
    end

    it "lists the daily as an indexable landing page and in the sitemap" do
      get "/buffalo/daily"
      expect(response.body).to include("<title>Buffalo Daily Trivia")
      expect(response.headers["X-Robots-Tag"]).to be_nil
      get "/sitemap.xml"
      expect(response.body).to include("https://locallegends.fun/buffalo/daily")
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

    context "link previews" do
      it "names the score in a shared solo result and keeps the page out of search" do
        get "/buffalo/share", params: { k: "solo", s: 1240, c: 7, t: 10, ref: "share-solo" }
        expect(response.body).to include("<title>I scored 1,240 on Buffalo trivia. Can you beat it?</title>")
        expect(response.body).to include("7 of 10 right")
        expect(response.body).to include('property="og:title"')
        expect(response.headers["X-Robots-Tag"]).to include("noindex")
      end

      it "describes party and match results, and ignores anything it does not recognise" do
        get "/buffalo/share", params: { k: "party", r: 1, p: 8 }
        expect(response.body).to include("I won a Buffalo trivia party")
        get "/buffalo/share", params: { k: "party", r: 3, p: 8 }
        expect(response.body).to include("I finished #3 of 8")
        get "/buffalo/share", params: { k: "win", w: 2, l: 1 }
        expect(response.body).to include("I beat a friend 2\u20131 at Buffalo trivia")
        get "/buffalo/share", params: { k: "<script>", s: 5 }
        expect(response.body).to include("<title>Local Legends</title>")
        get "/buffalo/share", params: { k: "solo", s: "<img onerror=x>" }
        expect(response.body).not_to include("onerror")
      end

      it "names the daily number and score in a shared daily result" do
        get "/buffalo/share", params: { k: "daily", n: 12, s: 1060, c: 4, t: 5 }
        expect(response.body).to include("<title>I scored 1,060 on Buffalo Daily Trivia #12. Can you beat it?</title>")
        expect(response.body).to include("4 of 5 right. Everyone in Buffalo gets the same five questions each day")
        get "/buffalo/share", params: { k: "daily", s: 1060 }
        expect(response.body).to include("<title>Local Legends</title>")
      end

      it "names the challenger on an invite link" do
        creator = User.create!(email: "sam@example.com", display_name: "Sam")
        challenge = Challenge.build_for(creator: creator, city: City.find_by!(slug: "buffalo"), params: {}).tap(&:save!)
        get "/buffalo/c/#{challenge.token}"
        expect(response.body).to include("<title>Sam challenged you to Buffalo trivia</title>")
        expect(response.body).to include('property="og:image" content="https://locallegends.fun/og-invite.jpg"')
        expect(response.body.scan('property="og:image"').size).to eq 1
        get "/buffalo/c/nope"
        expect(response.body).to include("<title>Local Legends</title>")
      end
    end
  end
end
