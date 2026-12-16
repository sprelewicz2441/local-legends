module Game
  # How long a question stays open. Everyone gets the base time (10 seconds by default); long questions get extra
  # reading time on top, so a 26-word question isn't harder just because it takes longer to read. The extra is
  # 0.3 s for every word beyond 14 (prompt plus all four options), capped at 6 s. Short questions are untouched.
  module Timing
    FREE_WORDS = 14
    PER_WORD_MS = 300
    MAX_EXTRA_MS = 6_000

    module_function

    def reading_words(prompt, options) = prompt.to_s.split.size + Array(options).sum { _1.to_s.split.size }

    def extra_ms(prompt, options)
      ((reading_words(prompt, options) - FREE_WORDS) * PER_WORD_MS).clamp(0, MAX_EXTRA_MS)
    end

    def limit_ms(prompt, options, base)
      base + (extra_ms(prompt, options) / 100.0).round * 100
    end
  end
end
