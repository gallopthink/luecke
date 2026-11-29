# JSON shape of components/schemas/RuleCard (and the compact index rows of the HTML /regeln page).
class RuleCardPresenter
  class << self
    # Learner-facing card: the variant with the highest cefr_min <= level.
    def call(card, level: nil, registry: Grammar::Registry.current)
      variant = card.variant_for(level.presence || "A1")
      {
        id: card.id, title: card.title_de, reviewed: card.reviewed?, rc_codes: rc_codes(card, registry), url: "/regeln/#{card.id}",
        kind: card.government? ? "government" : "rule_context", see_also: see_also(card, registry),
        variant: {
          cefr_min: variant["cefr_min"], rule: variant["rule_de"].to_s, table: table(variant["table"]),
          examples: Array(variant["examples"]).map { |e| e.is_a?(Hash) ? e["de"].to_s : e.to_s }, mistake: variant["mistake_de"].presence,
          hook: variant["hook_de"].presence
        }
      }
    end

    def index_row(card, registry: Grammar::Registry.current)
      { id: card.id, title: card.title_de, cefr: lowest_cefr(card, registry), url: "/regeln/#{card.id}", kind: card.government? ? "government" : "rule_context" }
    end

    # GET /admin/rule_cards rows.
    def admin_row(card, registry: Grammar::Registry.current)
      { id: card.id, title: card.title_de, reviewed: card.reviewed?, reviewed_by: card.reviewed_by.presence,
        reviewed_at: card.reviewed_at.presence, rc_codes: rc_codes(card, registry) }
    end

    def rc_codes(card, registry)
      registry.taxonomy.rcs.map(&:code).select { |code| card.covers?(code) }
    end

    # Pointers to related cards: the "Warum dieser Kasus?" cards of a rule-context card, "Siehe auch" for a government card.
    def see_also(card, registry)
      card.see_also.filter_map do |id|
        other = registry.rule_cards.find(id) or next
        { id: other.id, title: other.title_de, url: "/regeln/#{other.id}" }
      end
    end

    def lowest_cefr(card, registry)
      return government_cefr(card, registry) if card.government?

      levels = registry.taxonomy.rcs.select { |rc| card.covers?(rc.code) }.map(&:cefr)
      levels.min_by { |c| Grammar::Data::CEFR.index(c) || 99 } || "A1"
    end

    # A government card is as easy as the easiest verb or preposition it lists.
    def government_cefr(card, registry)
      levels = Array(card.lex["verbs"]).filter_map { |id| registry.lexicon.verb(id)&.cefr } +
               Array(card.lex["preps"]).filter_map { |id| registry.lexicon.prep(id)&.cefr }
      levels.min_by { |c| Grammar::Data::CEFR.index(c) || 99 } || "A1"
    end

    def table(raw)
      return nil if raw.blank?

      { headers: Array(raw["headers"]).map(&:to_s), rows: Array(raw["rows"]).map { |row| Array(row).map(&:to_s) } }
    end
  end
end
