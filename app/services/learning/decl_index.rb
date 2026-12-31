module Learning
  # Which servable sentences have an adjective of a given declension, case and gender/number ("decl":"weak","case":"dat","gn":"f" in
  # their token info). Answering that with a LIKE scan over every exercise took up to a minute per quiz once the corpus brought ~37,000
  # more sentences (owner, 2026-12-18: "loading takes forever"); there are only 48 combinations, so each is scanned once and kept
  # (Learning::PoolCache).
  module DeclIndex

    module_function

    # [[id, source], ...] of every servable exercise with that adjective slot.
    def ids(decl, kase, gn, now: Time.current)
      # kept until the pool changes, across code reloads (Learning::PoolCache), not for half an hour
      PoolCache.fetch([ :decl, decl, kase, gn ]) do
        pattern = %("decl":"#{decl}","case":"#{kase}","gn":"#{gn}")
        ::Exercise.servable.where("CAST(token_info AS TEXT) LIKE ?", "%#{pattern}%").pluck(:id, :source).freeze
      end
    end

    # every cell once, in the background after boot (config/initializers/warm_frames.rb)
    def warm!
      %w[strong weak mixed].product(%w[nom akk dat gen], %w[m f n pl]).each { |d, k, g| ids(d, k, g) }
    end

    # A random sample of ids, hand-written seed sentences first (as the scans before did with their 300-row limit).
    def sample(decl, kase, gn, rng:, limit: 300)
      ids(decl, kase, gn).shuffle(random: rng).first(limit).sort_by { |_, src| src == "seed" ? 0 : 1 }
    end

    def reset! = PoolCache.clear!
  end
end
