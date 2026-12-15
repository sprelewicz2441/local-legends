module Metrics
  # Turns a request into the few coarse facts we keep about a visitor. We never store the IP address.
  #
  # Location comes from Cloudflare's visitor-location headers when the host forwards them
  # (CF-IPCountry always; CF-IPCity / CF-Region need the "Add visitor location headers" setting).
  # The browser's time zone (sent by the web app) is a second, header-free signal.
  # `source` is the cross-promo tag: the web app captures ?ref= / ?utm_source= and passes it along.
  module Visitor
    module_function

    UNKNOWN_COUNTRY = %w[XX T1].freeze
    BUFFALO_REGIONS = ["ny", "new york"].freeze

    # client: the permitted `visitor` hash from the web app ({source:, timezone:}).
    def from_request(request, client = {})
      client = (client || {}).to_h.with_indifferent_access
      h = request.headers
      country = h["CF-IPCountry"].to_s.strip.upcase.presence
      country = nil if country.nil? || UNKNOWN_COUNTRY.include?(country)
      city = clean(h["CF-IPCity"], 80)
      region = clean(h["CF-Region"].presence || h["CF-Region-Code"], 80)
      {
        geo_country: country, geo_region: region, geo_city: city,
        timezone: clean(client[:timezone], 64),
        from_buffalo: buffalo?(country, region, city),
        source: tag(client[:source]),
        referrer_host: referrer_host(request.referer),
        device: device(request.user_agent)
      }
    end

    def buffalo?(country, region, city)
      return false unless city.to_s.casecmp?("buffalo")
      (country.nil? || country == "US") && (region.blank? || BUFFALO_REGIONS.include?(region.to_s.downcase))
    end

    def device(user_agent)
      ua = user_agent.to_s
      return nil if ua.empty?
      return "tablet" if ua.match?(/iPad|Tablet/i) || (ua.match?(/Android/i) && !ua.match?(/Mobile/i))
      ua.match?(/Mobi|iPhone|Android/i) ? "mobile" : "desktop"
    end

    def referrer_host(url)
      host = URI.parse(url.to_s).host
      host&.downcase&.delete_prefix("www.")&.first(100)
    rescue URI::InvalidURIError
      nil
    end

    # Lowercase slug so "Buffalo-Bills", "buffalo_bills " etc. group together.
    def tag(value)
      value.to_s.strip.downcase.gsub(/[^a-z0-9_.-]/, "").first(48).presence
    end

    def clean(value, max)
      value.to_s.encode("UTF-8", invalid: :replace, undef: :replace).strip.gsub(/[[:cntrl:]]/, "").first(max).presence
    end
  end
end
