module Content
  # Near-duplicate detection without embeddings (AC-22). Pure.
  module Similarity
    DEFAULTS = { jaccard: 0.8, trigram_dice: 0.85 }.freeze

    module_function

    def token_set(text) = TextNormalizer.words(text).to_set

    def jaccard(a, b)
      x = a.is_a?(Set) ? a : token_set(a)
      y = b.is_a?(Set) ? b : token_set(b)
      return 1.0 if x.empty? && y.empty?

      (x & y).size.to_f / (x | y).size
    end

    def trigrams(text)
      s = " #{TextNormalizer.words(text).join(' ')} "
      return Set.new if s.length < 3

      (0..s.length - 3).map { |i| s[i, 3] }.to_set
    end

    def dice_trigrams(a, b)
      x = a.is_a?(Set) ? a : trigrams(a)
      y = b.is_a?(Set) ? b : trigrams(b)
      return 1.0 if x.empty? && y.empty?
      return 0.0 if x.empty? || y.empty?

      2.0 * (x & y).size / (x.size + y.size)
    end

    def near_duplicate?(a, b, thresholds = {})
      t = DEFAULTS.merge(thresholds.to_h.transform_keys(&:to_sym))
      jaccard(a, b) >= t[:jaccard] || dice_trigrams(a, b) >= t[:trigram_dice]
    end
  end
end
