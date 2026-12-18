module Learning
  # Which servable sentences have an adjective of a given declension, case and gender/number ("decl":"weak","case":"dat","gn":"f" in
  # their token info). Answering that with a LIKE scan over every exercise took up to a minute per quiz once the corpus brought ~37,000
  # more sentences (owner, 2026-12-18: "loading takes forever"); there are only 48 combinations, so each is scanned once and kept in memory
  # for half an hour.
  module DeclIndex
    TTL = 30 * 60
    @cache = {}
    @mutex = Mutex.new

    module_function

    # [[id, source], ...] of every servable exercise with that adjective slot.
    def ids(decl, kase, gn, now: Time.current)
      key = [ decl, kase, gn ].join(":")
      @mutex.synchronize do
        hit = @cache[key]
        return hit[1] if hit && now - hit[0] < TTL
      end
      pattern = %("decl":"#{decl}","case":"#{kase}","gn":"#{gn}")
      list = ::Exercise.servable.where("CAST(token_info AS TEXT) LIKE ?", "%#{pattern}%").pluck(:id, :source).freeze
      @mutex.synchronize { @cache[key] = [ now, list ] }
      list
    end

    # A random sample of ids, hand-written seed sentences first (as the scans before did with their 300-row limit).
    def sample(decl, kase, gn, rng:, limit: 300)
      ids(decl, kase, gn).shuffle(random: rng).first(limit).sort_by { |_, src| src == "seed" ? 0 : 1 }
    end

    def reset! = @mutex.synchronize { @cache.clear }
  end
end
