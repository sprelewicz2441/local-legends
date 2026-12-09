module Questions
  module UrlMatch
    # Lowercased host (no www) + path without trailing slash; ignores scheme, query and fragment.
    def self.normalize(url)
      uri = URI.parse(url.to_s.strip)
      return url.to_s.downcase unless uri.host
      "#{uri.host.downcase.delete_prefix('www.')}#{uri.path.to_s.chomp('/')}"
    rescue URI::InvalidURIError
      url.to_s.downcase
    end
  end
end
