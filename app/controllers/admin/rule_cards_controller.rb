module Admin
  # Read-only list of rule cards with the "not yet reviewed" flag (AC-32).
  class RuleCardsController < ApplicationController
    before_action :require_admin!

    def index
      registry = Grammar::Registry.current
      rows = registry.rule_cards.all.map { |card| RuleCardPresenter.admin_row(card, registry: registry) }
      @screen = Ui::AdminScreen.new(section: :rule_cards, rule_cards: rows, unreviewed_count: rows.count { |r| !r[:reviewed] })
    end
  end
end
