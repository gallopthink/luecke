require "digest"

module Content
  # Mirrors data/grammar/taxonomy.yaml into the rule_contexts table (ADR-15). Idempotent; never deletes rows
  # (an RC that disappears from the file is deactivated, because attempts and masteries still point at it).
  class RuleContextSync
    Result = Struct.new(:created, :updated, :unchanged, :deactivated, keyword_init: true)

    def self.call(registry: Grammar::Registry.current) = new(registry).call

    def initialize(registry)
      @registry = registry
    end

    def call
      tax = @registry.taxonomy
      version = taxonomy_version
      res = Result.new(created: 0, updated: 0, unchanged: 0, deactivated: 0)
      existing = ::RuleContext.all.index_by(&:code)
      ::RuleContext.transaction do
        tax.rcs(active_only: false).each do |rc|
          attrs = attributes_for(rc, tax, version)
          row = existing.delete(rc.code)
          if row.nil?
            ::RuleContext.create!(attrs.merge(code: rc.code))
            res.created += 1
          else
            row.assign_attributes(attrs)
            if row.changed?
              row.save!
              res.updated += 1
            else
              res.unchanged += 1
            end
          end
        end
        existing.each_value do |row|
          next unless row.active

          row.update!(active: false)
          res.deactivated += 1
        end
      end
      res
    end

    private

    def attributes_for(rc, tax, version)
      rule = tax.rule(rc.rule)
      {
        rule_code: rc.rule, grammar_topic: rule.topic, cefr: rc.cefr, points_band: ::RuleContext.points_band_for(rc.cefr),
        difficulty_weight: Float(rc.difficulty_weight || 1.0), title_de: rc.title_de, parent_code: rc.parent,
        prerequisites: Array(rc.prerequisites), attrs: { "facet" => rc.attrs, "triggers" => Array(rc.triggers), "confusions" => Array(rc.confusions) },
        position: rc.position.to_i, rulecard_id: rule.rulecard, active: rc.active?, taxonomy_version: version
      }
    end

    def taxonomy_version
      path = File.join(@registry.dir, "taxonomy.yaml")
      "1-#{Digest::SHA256.file(path).hexdigest[0, 8]}"
    end
  end
end
