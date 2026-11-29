module Api
  module V1
    # Public, cacheable (5 minutes, ETag). `level` picks the variant (default A1); `rc_code` narrows the index to the card covering it.
    class RuleCardsController < BaseController
      skip_before_action :authenticate_user!

      def index
        registry = Grammar::Registry.current
        cards = registry.rule_cards.all
        cards = cards.select { |card| card.covers?(params[:rc_code].to_s) } if params[:rc_code].present?
        body = { rule_cards: cards.map { |card| RuleCardPresenter.call(card, level: level_param, registry: registry) } }
        render_cached(body)
      end

      def show
        registry = Grammar::Registry.current
        card = registry.rule_cards.find(params[:card_id].to_s) || registry.rule_cards.card_for_rc(params[:card_id].to_s)
        raise AppError.new("not_found") unless card

        render_cached(rule_card: RuleCardPresenter.call(card, level: level_param, registry: registry))
      end

      private

      def level_param
        level = params[:level].presence
        return nil unless level
        raise AppError.validation({ level: [ I18n.t("errors.messages.inclusion") ] }, codes: { level: [ "inclusion" ] }) unless Grammar::Data::CEFR.include?(level)

        level
      end

      def render_cached(body)
        return unless stale?(etag: body.to_json, public: true)

        expires_in 5.minutes, public: true
        render json: body
      end
    end
  end
end
