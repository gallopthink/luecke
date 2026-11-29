module Learning
  # The hard variety filters of docs/02-architecture.md 6.3 step 2 (AC-19 to AC-21). Pure functions over candidates and
  # the learner's history. (a) "never served before" is handled by the chooser because it selects the candidate *set*.
  #
  #   (b) frame: not used earlier in this session for this RC, and not among the last W served for this RC,
  #       W = min(15, frames_at_level - 1)
  #   (c) head lemma: not among the last 10 served for this RC, nor the last 5 of the session
  #   (d) domain: picks 2 and 3 of an RC in one session use a domain not yet used for it (>= 3 distinct from k >= 4)
  #   (e) register: the 4th pick uses a new register when only one has been used (>= 2 from k >= 6)
  #
  # If a filter empties the set they are relaxed in the order e, d, c, b_session, b_window; the result says which.
  module Variety
    RELAX_ORDER = %i[e d c b_session b_window].freeze

    # served_rc: newest-first Array<Served> for this RC; session_rc: oldest-first, this session and RC;
    # session_recent: newest-first, this session, any RC.
    Context = Data.define(:served_rc, :session_rc, :session_recent, :window, :lemma_window, :session_lemma_window)

    Result = Data.define(:candidates, :relaxed, :cause)

    module_function

    # `relaxed` pre-relaxes rules (a prefix of RELAX_ORDER): the chooser walks the relaxation levels itself so that every
    # source of candidates (own, neighbours, repeats) is tried strictly before a window gives way.
    def filter(cands, ctx, relax: true, relaxed: [])
      relaxed = relaxed.dup
      loop do
        out = cands.select { |c| passes?(c, ctx, relaxed) }
        return Result.new(out, relaxed.dup, cause(relaxed)) if !out.empty? || !relax

        step = RELAX_ORDER.find { |r| !relaxed.include?(r) }
        return Result.new([], relaxed.dup, nil) unless step

        relaxed << step
      end
    end

    def passes?(cand, ctx, relaxed)
      RELAX_ORDER.all? { |rule| relaxed.include?(rule) || send(:"rule_#{rule}", cand, ctx) }
    end

    def rule_e(cand, ctx)
      used = ctx.session_rc.filter_map(&:register).uniq
      return true unless ctx.session_rc.size == 3 && used.size == 1 && cand.register

      !used.include?(cand.register)
    end

    def rule_d(cand, ctx)
      return true unless [ 1, 2 ].include?(ctx.session_rc.size) && cand.domain

      !ctx.session_rc.filter_map(&:domain).include?(cand.domain)
    end

    def rule_c(cand, ctx)
      return true unless cand.head_lemma

      ctx.served_rc.first(ctx.lemma_window).none? { |s| s.head_lemma == cand.head_lemma } &&
        ctx.session_recent.first(ctx.session_lemma_window).none? { |s| s.head_lemma == cand.head_lemma }
    end

    def rule_b_session(cand, ctx) = ctx.session_rc.none? { |s| s.frame_id == cand.frame_id }

    def rule_b_window(cand, ctx)
      ctx.window.zero? || ctx.served_rc.first(ctx.window).none? { |s| s.frame_id == cand.frame_id }
    end

    # Frame exhaustion = the frame filters had to give way (more sentences of the same frames would not help);
    # anything else is a supply problem (more varied sentences would help).
    def cause(relaxed)
      return nil if relaxed.empty?

      %i[b_session b_window].include?(relaxed.last) ? :frame_exhausted : :supply
    end
  end
end
