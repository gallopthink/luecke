module Ui
  # GET /runden/:id/auswertung (screen S5).
  class RecapScreen < ViewModel
    attribute :recap                                # Recap JSON (openapi Recap): correct, of, points_earned, perfect, placement, mistakes[], rule_cards[], message
    attribute :actor, default: :guest               # :guest | :registered
    attribute :rounds_completed, default: 1
    attribute :strengths_enabled, default: true
    attribute :level_up, default: false             # a new level was reached: the main button leads to the celebration, which comes after the recap
    attribute :progress, default: nil               # Learning::RecapProgress: { points: {earned, from, to}, bar: {kind, upcoming, from, to} | nil }

    def perfect? = recap[:perfect]
    def level = recap.dig(:placement, :reliable) ? recap.dig(:placement, :level) : nil
    # How well the round went decides the headline and the line under it: perfect, >= 90 %, >= 70 %, >= 50 %, below.
    def tier
      return :perfect if perfect?

      ratio = recap[:of].to_i.positive? ? recap[:correct].to_f / recap[:of] : 0.0
      if ratio >= 0.9 then :great
      elsif ratio >= 0.7 then :good
      elsif ratio >= 0.5 then :ok
      else :low
      end
    end

    def headline
      case tier
      when :perfect then I18n.t("ui.recap.perfect")
      when :great then I18n.t("ui.recap.headline_great")
      when :good then I18n.t("ui.recap.headline_good")
      when :ok then I18n.t("ui.recap.headline_ok")
      else I18n.t("ui.recap.headline_low")
      end
    end

    def subline
      args = { correct: recap[:correct], of: recap[:of] }
      case tier
      when :perfect then I18n.t("ui.recap.perfect_body", **args)
      when :great then I18n.t("ui.recap.sub_great", **args)
      when :good then I18n.t("ui.recap.sub_good", **args)
      when :ok then I18n.t("ui.recap.sub_ok", **args)
      else I18n.t("ui.recap.sub_low", **args)
      end
    end

    # The rule(s) with the biggest gain of this round ([{ title:, gain: }]), shown by name under the bars.
    def improved_rules = Array(progress&.dig(:improved))

    # One block per sentence of the round, in order: "ok" or "bad" (the blocks light up one after the other on the recap screen).
    def segments
      wrong = Array(recap[:mistakes]).map { |m| m[:position].to_i }
      (1..recap[:of].to_i).map { |position| wrong.include?(position) ? "bad" : "ok" }
    end

    # How many confetti pieces the screen throws: more for a better round.
    def celebration
      count = { perfect: 44, great: 30, good: 18, ok: 0, low: 0 }.fetch(tier)
      count
    end
    def points = progress&.dig(:points)
    def bar = progress&.dig(:bar)
    def show_save_banner = actor == :guest && rounds_completed.to_i >= 1

    # The mistake's rule cards: the API carries rc_codes per mistake and the distinct cards on the recap level.
    def cards_for(mistake)
      codes = Array(mistake[:rc_codes])
      recap[:rule_cards].select { |card| codes.include?(card[:rc_code]) }
    end
  end
end
