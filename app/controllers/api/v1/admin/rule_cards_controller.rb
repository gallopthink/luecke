module Api
  module V1
    module Admin
      class RuleCardsController < Api::V1::BaseController
        before_action :require_admin!

        def index
          registry = Grammar::Registry.current
          rows = registry.rule_cards.all.map { |card| RuleCardPresenter.admin_row(card, registry: registry) }
          render json: { rule_cards: rows, unreviewed_count: rows.count { |r| !r[:reviewed] } }
        end
      end
    end
  end
end
