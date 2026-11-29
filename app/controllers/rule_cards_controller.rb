# Rule cards are public (feedback links to them for guests too). The variant follows the learner's level; ?stufe=B1 overrides it.
class RuleCardsController < ApplicationController
  def index
    registry = Grammar::Registry.current
    rows = registry.rule_cards.all.map { |card| RuleCardPresenter.index_row(card, registry: registry) }
    @screen = Ui::RuleCardScreen.new(cards: rows.sort_by { |r| [ Grammar::Data::CEFR.index(r[:cefr]) || 99, r[:title] ] })
  end

  def show
    registry = Grammar::Registry.current
    card = registry.rule_cards.find(params[:slug].to_s) || registry.rule_cards.card_for_rc(params[:slug].to_s)
    raise AppError.new("not_found") unless card

    stufe = Grammar::Data::CEFR.include?(params[:stufe].to_s) ? params[:stufe] : nil
    level = stufe || current_user&.level_estimate
    @screen = Ui::RuleCardScreen.new(card: RuleCardPresenter.call(card, level: level, registry: registry), back_path: back_path)
  end

  private

  # Rule cards open from feedback, the recap and the card index: "Zurück" returns to the page that linked here.
  def back_path
    ref = request.referer.to_s
    path = URI.parse(ref).path if ref.start_with?(request.base_url)
    path.present? && path != request.path ? path : rule_cards_path
  rescue URI::InvalidURIError
    rule_cards_path
  end
end
