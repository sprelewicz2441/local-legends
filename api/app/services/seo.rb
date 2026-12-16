# Per-page <head> tags for the single-page app. Crawlers and link previews read index.html without
# running JavaScript, so the server fills in the title, description, canonical URL and robots hint.
# Only the public landing pages are indexable; games, matches, sign-in and admin are noindex.
class Seo
  Page = Struct.new(:title, :description, :path, :indexable, keyword_init: true)

  SECTIONS = {
    "" => ->(c) { [ "Local Legends: #{c} Trivia for People Who Live Here",
                    "How well do you know #{c}? Play local trivia on sports, history, food, landmarks and culture. Party mode for the room, solo runs, or challenge a friend." ] },
    "daily" => ->(c) { [ "#{c} Daily Trivia: Five New Questions Every Day | Local Legends",
                         "Five #{c} trivia questions, the same for everyone, once a day. Build a streak, share your result, and see how you compare." ] },
    "party" => ->(c) { [ "#{c} Trivia Party Game for Groups | Local Legends",
                         "Host #{c} trivia for a room of friends. Put the questions on the big screen, everyone answers on their phone, and the fastest right answer wins." ] },
    "solo" => ->(c) { [ "Solo #{c} Trivia: Beat Your Best Score | Local Legends",
                        "Play #{c} trivia on your own. Pick topics and difficulty, answer against the clock, and try to beat your personal best." ] },
    "challenge" => ->(c) { [ "Challenge a Friend to #{c} Trivia | Local Legends",
                             "Play #{c} trivia head-to-head, like Words with Friends. Best of 1, 3 or 5 rounds, on your own time. Send a friend the link." ] }
  }.freeze

  BASE = ENV.fetch("APP_URL", "https://locallegends.fun").chomp("/")

  # The picture a link shows in a text or feed. The tags live in the page's <!--seo--> block (not above it) so a
  # page can swap the picture and a crawler only ever sees one.
  IMAGES = {
    default: [ "/og-image.png", "Local Legends: trivia for the people who live there" ],
    invite: [ "/og-invite.jpg", "You have been challenged to a head-to-head trivia match on Local Legends" ]
  }.freeze

  def self.image_tags(kind = :default)
    path, alt = IMAGES.fetch(kind)
    url = ERB::Util.html_escape("#{BASE}#{path}")
    [
      %(<meta property="og:image" content="#{url}" />),
      %(<meta property="og:image:width" content="1200" />),
      %(<meta property="og:image:height" content="630" />),
      %(<meta property="og:image:alt" content="#{ERB::Util.html_escape(alt)}" />),
      %(<meta name="twitter:card" content="summary_large_image" />),
      %(<meta name="twitter:image" content="#{url}" />)
    ]
  end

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
    tags.concat(image_tags)
    tags << %(<script type="application/ld+json">#{structured_data(page, url).to_json}</script>) if page.path.count("/") == 1
    tags.join("\n    ")
  end

  SHARE_KINDS = %w[solo party win daily].freeze

  # Link-preview page for a shared result: /:city/share?k=solo&s=1240&c=7&t=10 (see web/src/lib/share.ts).
  # Only whitelisted kinds and clamped numbers ever reach the page, never free text, so a crafted link can't
  # put words in anyone's mouth. Returns nil for anything unrecognised.
  def self.share_page(city_name, params)
    kind = params[:k].to_s
    return nil unless SHARE_KINDS.include?(kind)
    num = ->(key, max = 1_000_000) { (v = Integer(params[key].to_s, 10, exception: false)) && v.clamp(0, max) }
    city = city_name.to_s.split(",").first
    case kind
    when "solo"
      score, correct, total, limit = num.(:s), num.(:c, 1000), num.(:t, 1000), num.(:l, 3600)
      return nil unless score
      detail = limit&.positive? ? "#{correct} right in #{limit / 60}:#{format('%02d', limit % 60)}" : (correct && total ? "#{correct} of #{total} right" : nil)
      [ "I scored #{ActiveSupport::NumberHelper.number_to_delimited(score)} on #{city} trivia. Can you beat it?",
        [ detail, "Play #{city} trivia on Local Legends and see if you can top it." ].compact.join(". ") ]
    when "daily"
      number, score, correct, total = num.(:n, 100_000), num.(:s), num.(:c, 100), num.(:t, 100)
      return nil unless number&.positive? && score
      [ "I scored #{ActiveSupport::NumberHelper.number_to_delimited(score)} on #{city} Daily Trivia ##{number}. Can you beat it?",
        [ correct && total ? "#{correct} of #{total} right" : nil, "Everyone in #{city} gets the same five questions each day. One try." ].compact.join(". ") ]
    when "party"
      rank, players = num.(:r, 30), num.(:p, 30)
      return nil unless rank&.positive? && players&.positive?
      title = rank == 1 ? "I won a #{city} trivia party" : "I finished ##{rank} of #{players} at a #{city} trivia party"
      [ "#{title} on Local Legends", "Host #{city} trivia for your friends: questions on the big screen, answers on everyone's phone." ]
    when "win"
      mine, theirs = num.(:w, 9), num.(:l, 9)
      return nil unless mine && theirs
      [ "I beat a friend #{mine}\u2013#{theirs} at #{city} trivia", "Head-to-head #{city} trivia on Local Legends, on your own time. Think you can do better? Challenge a friend." ]
    end
  end

  def self.preview_head(title, description, path, query = nil, image: :default)
    esc = ERB::Util.method(:html_escape)
    url = "#{BASE}#{path}#{query}"
    [
      "<title>#{esc.(title)}</title>",
      %(<meta name="description" content="#{esc.(description)}" />),
      %(<meta name="robots" content="noindex, nofollow" />),
      %(<meta property="og:url" content="#{esc.(url)}" />),
      %(<meta property="og:title" content="#{esc.(title)}" />),
      %(<meta property="og:description" content="#{esc.(description)}" />),
      %(<meta name="twitter:title" content="#{esc.(title)}" />),
      %(<meta name="twitter:description" content="#{esc.(description)}" />),
      *image_tags(image)
    ].join("\n    ")
  end

  def self.noindex_head
    [ %(<title>Local Legends</title>), %(<meta name="robots" content="noindex, nofollow" />), *image_tags ].join("\n    ")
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
