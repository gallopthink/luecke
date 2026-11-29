module Learning
  # Process-wide Catalog built from active `rule_contexts` rows. Cheap staleness check (count + newest updated_at), so a
  # `grammar:sync` or a test that edits rule-contexts is picked up without a restart.
  module CatalogCache
    module_function

    def fetch
      key = [ RuleContext.active.count, RuleContext.active.maximum(:updated_at)&.to_f ]
      @catalog = nil if @key != key
      @key = key
      @catalog ||= build
    end

    def reset! = (@catalog = nil)

    def build
      rows = RuleContext.active.order(:position, :id).map do |rc|
        { code: rc.code, rule_code: rc.rule_code, parent_code: rc.parent_code, topic: rc.grammar_topic, cefr: rc.cefr,
          position: rc.position, prerequisites: rc.prerequisites, difficulty_weight: rc.difficulty_weight, title: rc.title_de }
      end
      Catalog.from_rows(rows)
    end
  end
end
