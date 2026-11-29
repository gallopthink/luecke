module Learning
  module Simulation
    # A synthetic learner with a known truth: a true CEFR level, a set of weak rule-contexts, and (optionally) practice.
    #
    #   P(correct | rc, tier) = base(rc) - tier_penalty * (tier - 1)
    #   base: RC at or below the true level -> known_p; one level above -> next_p; further -> far_p; weak RC -> weak_p
    #   growth_tau:  nil = static truth. Otherwise practice moves a below-known RC towards known_p:
    #                base(n) = known_p - (known_p - base0) * exp(-n / tau), n = own attempts + transfer * sibling attempts
    #   weak_tau:    same for the weak RCs (nil = they never improve)
    class Learner
      attr_reader :true_level, :weak_codes, :catalog

      def initialize(catalog:, true_level:, rng:, weak_codes: [], known_p: 0.92, next_p: 0.5, far_p: 0.2, weak_p: 0.25, tier_penalty: 0.03,
                     growth_tau: nil, weak_tau: nil, transfer: 0.3)
        @catalog = catalog
        @true_level = true_level
        @true_index = Catalog.level_index(true_level)
        @weak_codes = weak_codes.to_set
        @known_p = known_p
        @next_p = next_p
        @far_p = far_p
        @weak_p = weak_p
        @tier_penalty = tier_penalty
        @growth_tau = growth_tau
        @weak_tau = weak_tau
        @transfer = transfer
        @own = Hash.new(0)
        @group = Hash.new(0)
        @rng = rng
      end

      def base0(rc_code)
        info = @catalog.fetch(rc_code)
        if @weak_codes.include?(rc_code) then @weak_p
        elsif info.cefr_index <= @true_index then @known_p
        elsif info.cefr_index == @true_index + 1 then @next_p
        else @far_p
        end
      end

      def base(rc_code)
        b0 = base0(rc_code)
        tau = @weak_codes.include?(rc_code) ? @weak_tau : @growth_tau
        return b0 if tau.nil? || b0 >= @known_p

        info = @catalog.fetch(rc_code)
        n = @own[rc_code] + (@transfer * (@group[info.group] - @own[rc_code]))
        @known_p - ((@known_p - b0) * Math.exp(-n / tau))
      end

      def p_correct(rc_code, tier) = (base(rc_code) - (@tier_penalty * (tier - 1))).clamp(0.02, 0.98)

      def answer(rc_code, tier)
        ok = @rng.rand < p_correct(rc_code, tier)
        @own[rc_code] += 1
        @group[@catalog.fetch(rc_code).group] += 1
        ok
      end
    end
  end
end
