# Per-page <head> tags for the single-page app. Crawlers and link previews read index.html without
# running JavaScript, so the server fills in the title, description, canonical URL and robots hint.
# Only the public landing pages are indexable; games, matches, sign-in and admin are noindex.
class Seo
  Page = Struct.new(:title, :description, :path, :indexable, keyword_init: true)

  SECTIONS = {
    "" => ->(c) { [ "Local Legends: #{c} Trivia for People Who Live Here",
                    "How well do you know #{c}? Play local trivia on sports, history, food, landmarks and culture. Party mode for the room, solo runs, or challenge a friend." ] },
    "party" => ->(c) { [ "#{c} Trivia Party Game for Groups | Local Legends",
                         "Host #{c} trivia for a room of friends. Put the questions on the big screen, everyone answers on their phone, and the fastest right answer wins." ] },
    "solo" => ->(c) { [ "Solo #{c} Trivia: Beat Your Best Score | Local Legends",
                        "Play #{c} trivia on your own. Pick topics and difficulty, answer against the clock, and try to beat your personal best." ] },
    "challenge" => ->(c) { [ "Challenge a Friend to #{c} Trivia | Local Legends",
                             "Play #{c} trivia head-to-head, like Words with Friends. Best of 1, 3 or 5 rounds, on your own time. Send a friend the link." ] }
  }.freeze

  BASE = ENV.fetch("APP_URL", "https://locallegends.fun").chomp("/")

  # Returns a Page for a request path, or nil for paths that are not a known landing page.
  def self.page_for(path, city_name_for)
    parts = path.to_s.split("/").reject(&:blank?)
    return nil if parts.empty? || parts.size > 2
    slug, section = parts[0], parts[1].to_s
    return nil unless SECTIONS.key?(section)
    name = city_name_for.call(slug) or return nil
    title, description = SECTIONS[section].call(name.split(",").first)
    Page.new(title:, description:, path: "/#{[ slug, section.presence ].compact.join('/')}", indexable: true)
  end

  def self.head(page)
    esc = ERB::Util.method(:html_escape)
    url = "#{BASE}#{page.path}"
    tags = [
      "<title>#{esc.(page.title)}</title>",
      %(<meta name="description" content="#{esc.(page.description)}" />),
      %(<link rel="canonical" href="#{esc.(url)}" />),
      %(<meta property="og:url" content="#{esc.(url)}" />),
      %(<meta property="og:title" content="#{esc.(page.title)}" />),
      %(<meta property="og:description" content="#{esc.(page.description)}" />),
      %(<meta name="twitter:title" content="#{esc.(page.title)}" />),
      %(<meta name="twitter:description" content="#{esc.(page.description)}" />)
    ]
    tags << %(<script type="application/ld+json">#{structured_data(page, url).to_json}</script>) if page.path.count("/") == 1
    tags.join("\n    ")
  end

  def self.noindex_head
    %(<title>Local Legends</title>\n    <meta name="robots" content="noindex, nofollow" />)
  end

  def self.structured_data(page, url)
    {
      "@context" => "https://schema.org",
      "@graph" => [
        { "@type" => "WebSite", "name" => "Local Legends", "url" => BASE },
        { "@type" => "WebApplication", "name" => "Local Legends", "url" => url, "description" => page.description,
          "applicationCategory" => "GameApplication", "operatingSystem" => "Any (web browser)",
          "offers" => { "@type" => "Offer", "price" => "0", "priceCurrency" => "USD" } }
      ]
    }
  end
end
