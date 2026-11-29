module Learning
  # RuleCardRef hashes (docs/api-contract.md 2.4) for a list of rule-context codes: one entry per code, built from the reviewed
  # rule card that covers the code (title and first rule sentence for the learner's level). A code without a card falls back
  # to the rule-context's own title so a recap never loses a mistake.
  module RuleCardRefs
    module_function

    def for(rc_codes, level: nil, registry: Grammar::Registry.current)
      codes = Array(rc_codes).uniq
      rows = RuleContext.where(code: codes).index_by(&:code)
      level = level.presence || "A2"
      codes.filter_map do |code|
        card = registry.rule_cards.card_for_rc(code)
        if card
          { rc_code: code, card_id: card.id, slug: card.id, title: card.title_de, summary: Content::Exercises.summary(card, level),
            reviewed: card.reviewed?, url: "/regeln/#{card.id}", api_url: "/api/v1/rule_cards/#{card.id}" }
        elsif (rc = rows[code])
          slug = rc.rulecard_id.presence || rc.rule_code
          { rc_code: rc.code, card_id: slug, slug: slug, title: rc.title_de.to_s, summary: rc.title_de.to_s, reviewed: false,
            url: "/regeln/#{slug}", api_url: "/api/v1/rule_cards/#{slug}" }
        end
      end
    end
  end
end
