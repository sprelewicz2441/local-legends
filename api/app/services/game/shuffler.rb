module Game
  # Per-player option order. Deterministic from (player token, question index) so a
  # reconnecting player sees the same order, but different players see different orders.
  module Shuffler
    def self.for_player(question, token, index)
      seed = Zlib.crc32("#{token}:#{index}:#{question['id']}")
      question["options"].shuffle(random: Random.new(seed))
    end
  end
end
