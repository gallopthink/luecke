module Content
  # Turns "this rule-context needs items" into Specs: frame, domain, register and seed rotate so that a batch is varied (13.4).
  class SpecPlanner
    def initialize(registry: Grammar::Registry.current, view: PoolView.new)
      @registry = registry
      @view = view
    end

    # n specs of `count` items each for one rule-context. avoid_frames / avoid_lemmas come from the latest pool items.
    def for_rc(rc_code, specs: 1, count: 4, seed: 0, avoid_frames: [], avoid_lemmas: [], frame_driven: false, only_frames: nil, after_frame: nil)
      rc = @registry.taxonomy.rc!(rc_code)
      counts = @view.frame_counts(rc_code)
      frames = candidate_frames(rc, avoid_frames)
      frames = frames.select { |f| only_frames.include?(f.id) } if only_frames
      return [] if frames.empty?

      rng = Random.new(seed)
      ordered = frames.sort_by { |f| [ counts.fetch(f.id, 0), rng.rand ] }
      ordered.rotate!(1) if after_frame && ordered.size > 1 && ordered.first.id == after_frame
      Array.new(specs) do |i|
        frame = ordered[i % ordered.size]
        Spec.new(rc_codes: [ rc_code ], primary_rc: rc_code, cefr: rc.cefr, domain: pick_domain(frame, rng, rc.cefr), register: frame.register,
                 frame_id: frame_driven || specs > 1 ? frame.id : nil, lexical: { "banned_lemmas" => avoid_lemmas, "banned_frame_ids" => avoid_frames },
                 count: count, seed: rng.rand(2**31))
      end
    end

    private

    def candidate_frames(rc, avoid)
      lvl = Grammar::Data::CEFR.index(rc.cefr)
      @registry.frames.for_rc(rc.code).select { |f| Grammar::Data::CEFR.index(f.cefr) <= lvl + 1 && !avoid.include?(f.id) }
    end

    # Work-related domains with probability work_share_target (0.30 since the real-life shift), the rest otherwise (A-30); inside the group the
    # pick is weighted by the domain's topics.yaml weight and gated by its cefr_min, so personal-life domains (family, friends, party, trips,
    # feelings, ...) are chosen in proportion to their weight.
    def pick_domain(frame, rng, cefr = frame.cefr)
      topics = @registry.topics
      lvl = Grammar::Data::CEFR.index(cefr)
      doms = frame.domains.filter_map { |d| topics.domain(d) }
      return frame.domains.first if doms.empty?

      doms = doms.select { |d| Grammar::Data::CEFR.index(d.cefr_min) <= lvl }.presence || doms
      work = doms.select(&:work_related)
      other = doms - work
      pool = work.any? && (other.empty? || rng.rand < topics.work_share_target) ? work : (other.presence || work)
      weighted_pick(pool, rng).id
    end

    def weighted_pick(pool, rng)
      total = pool.sum { |d| d.weight.to_f.positive? ? d.weight.to_f : 1.0 }
      roll = rng.rand * total
      pool.each do |d|
        roll -= d.weight.to_f.positive? ? d.weight.to_f : 1.0
        return d if roll <= 0
      end
      pool.last
    end
  end
end
