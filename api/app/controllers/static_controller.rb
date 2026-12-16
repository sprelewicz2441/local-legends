# Serves the React single-page app for every non-API HTML route (e.g. /buffalo/play/ABCD).
# index.html lives in api/spa/ (not public/) so it is never cached; the hashed assets it points
# to are served from public/assets with a long cache. The <!--seo--> block in it is rewritten per page
# (see Seo): landing pages get their own title, description and canonical URL; everything else is noindex.
class StaticController < ActionController::API
  SEO_BLOCK = /<!--seo-->.*?<!--\/seo-->/m

  def index
    return redirect_to("/#{home_city.slug}", status: :moved_permanently) if request.path == "/" && home_city

    file = Rails.root.join("spa/index.html")
    unless file.exist?
      return render plain: "Frontend not built. In development, open the Vite server (npm run dev) on port 5173.", status: :not_found
    end

    page = Seo.page_for(request.path, ->(slug) { City.active.find_by(slug: slug)&.name })
    preview = page ? nil : link_preview
    response.headers["Cache-Control"] = "no-cache"
    response.headers["X-Robots-Tag"] = "noindex, nofollow" unless page
    head = page ? Seo.head(page) : preview || Seo.noindex_head
    render html: file.read.sub(SEO_BLOCK) { head }.html_safe, content_type: "text/html"
  end

  def sitemap
    urls = City.active.order(:id).flat_map do |c|
      [ "", "/daily", "/party", "/solo", "/challenge" ].map { |s| "#{Seo::BASE}/#{c.slug}#{s}" }
    end
    body = urls.map { |u| "  <url><loc>#{ERB::Util.html_escape(u)}</loc></url>" }.join("\n")
    render xml: %(<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n#{body}\n</urlset>\n)
  end

  private

  # Shared results (/:city/share?k=...) and challenge invites (/:city/c/:token) get a preview that names the
  # score or the challenger, so the link says something when it lands in a text or a feed.
  def link_preview
    parts = request.path.split("/").reject(&:blank?)
    return nil unless parts.size >= 2
    city = City.active.find_by(slug: parts[0])&.name or return nil
    short = city.split(",").first
    if parts.size == 2 && parts[1] == "share"
      title, desc = Seo.share_page(city, params)
      return nil unless title
      Seo.preview_head(title, desc, request.path, "?#{request.query_string}")
    elsif parts.size == 3 && parts[1] == "c"
      challenge = Challenge.includes(:creator).find_by(token: parts[2]) or return nil
      Seo.preview_head("#{challenge.creator.display_name} challenged you to #{short} trivia",
                       "Head-to-head #{short} trivia on Local Legends. Play whenever you like. Accept the challenge and see who knows the city best.",
                       request.path, image: :invite)
    end
  end

  def home_city = (@home_city ||= City.active.order(:id).first)
end
