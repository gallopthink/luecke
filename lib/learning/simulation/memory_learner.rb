module Learning
  module Simulation
    # A synthetic learner that FORGETS, for questions about timing (spacing, review load, the sweet spot of difficulty). The plain Learner
    # never forgets, so a review can never pay off against it.
    #
    # Memory per rule-context, FSRS-like: P(correct) = floor + (0.97 - floor) * R with retrievability R = 0.5^(days_since / S).
    #   first answer  S = s0 (1 day for a rule at or below the learner's level, 0.4 one level above, 0.15 further up or weak), x1.5 when right
    #   right answer  S' = S * (1.1 + gain * (1 - R)): a recall that was hard (low R) strengthens memory the most (spacing effect,
    #                 "desirable difficulty"); a recall a minute later (R ~ 1) adds almost nothing (massed practice)
    #   wrong answer  S' = max(S / 2, s0 / 2) (the learner sees the correction)
    # `floor` is what they get right without any practice: start_p at or below their level, 0.35 one level above, 0.12 further, 0.25 weak.
    class MemoryLearner
      DAY = 86_400.0

      def initialize(catalog:, true_level:, rng:, weak_codes: [], start_p: 0.7, gain: 3.0)
        @catalog = catalog
        @level = Catalog.level_index(true_level)
        @weak = weak_codes.to_set
        @rng = rng
        @start_p = start_p
        @gain = gain
        @memory = {}
      end

      def floor(rc_code)
        return 0.25 if @weak.include?(rc_code)

        i = @catalog.fetch(rc_code).cefr_index
        i <= @level ? @start_p : (i == @level + 1 ? 0.35 : 0.12)
      end

      def s0(rc_code)
        return 0.15 if @weak.include?(rc_code)

        i = @catalog.fetch(rc_code).cefr_index
        i <= @level ? 1.0 : (i == @level + 1 ? 0.4 : 0.15)
      end

      def p_correct(rc_code, at)
        m = @memory[rc_code] or return floor(rc_code)

        floor(rc_code) + ((0.97 - floor(rc_code)) * retrievability(m, at))
      end

      def answer_at(rc_code, at)
        ok = @rng.rand < p_correct(rc_code, at)
        m = @memory[rc_code]
        s = if m.nil? then s0(rc_code) * (ok ? 1.5 : 1.0)
        elsif ok then m[:s] * (1.1 + (@gain * (1 - retrievability(m, at))))
        else [ m[:s] / 2.0, s0(rc_code) / 2.0 ].max
        end
        @memory[rc_code] = { s: [ s, 365.0 ].min, t: at }
        ok
      end

      private

      def retrievability(m, at) = 0.5**(((at - m[:t]) / DAY) / m[:s])
    end
  end
end
