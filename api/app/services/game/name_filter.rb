module Game
  module NameFilter
    MAX_LENGTH = 16
    LEET = { "0" => "o", "1" => "i", "3" => "e", "4" => "a", "5" => "s", "7" => "t", "@" => "a", "$" => "s", "!" => "i" }.freeze
    LISTS = YAML.load_file(Rails.root.join("config/game/blocked_words.yml")).freeze

    # Returns the cleaned name or raises Game::Error.
    def self.clean!(raw)
      name = raw.to_s.unicode_normalize(:nfkc).gsub(/\s+/, " ").strip
      raise Error.new(:invalid_name, "Pick a name between 1 and #{MAX_LENGTH} characters") if name.empty? || name.length > MAX_LENGTH
      raise Error.new(:invalid_name, "Names can only use letters, numbers, spaces and . _ - ! '") unless name.match?(/\A[\p{L}\p{N} ._'!\-]+\z/)
      raise Error.new(:name_not_allowed, "Please pick a different name") if blocked?(name)
      name
    end

    def self.blocked?(name)
      normalized = normalize(name)
      squashed = normalized.delete(" ")
      return true if LISTS["strong"].any? { squashed.include?(_1) }
      normalized.split.any? { LISTS["words"].include?(_1) }
    end

    def self.normalize(name)
      name.downcase.chars.map { LEET.fetch(_1, _1) }.join.gsub(/[^a-z ]/, " ").squeeze(" ").strip.then do |s|
        # collapse stretched letters: "fuuuck" -> "fuck"
        s.gsub(/(.)\1{2,}/, '\1')
      end
    end
  end
end
