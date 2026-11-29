module Grammar
  # Topics, rules, rule-contexts and the facet decision table (data/grammar/taxonomy.yaml).
  class Taxonomy
    Topic = Struct.new(:id, :title_de, :position, :board, keyword_init: true)
    Rule = Struct.new(:id, :topic, :title_de, :cefr, :position, :rulecard, keyword_init: true)
    RuleContext = Struct.new(:code, :rule, :cefr, :title_de, :difficulty_weight, :parent, :prerequisites, :attrs, :triggers,
                             :confusions, :active, :position, keyword_init: true) do
      def active? = active != false

      # Facet pattern match (docs/data-formats.md section 1).
      def matches?(facet)
        attrs.all? do |k, v|
          fv = facet[k] || facet[k.to_sym]
          next false if fv.nil?

          v.is_a?(Array) ? v.include?(fv) : v == fv
        end
      end
    end

    ATTR_KEYS = %w[word_class det_type decl case gn pron_type person phenomenon plural_class verb_form].freeze
    RC_REQ = %w[code rule cefr title_de attrs].freeze
    RC_OPT = %w[difficulty_weight parent prerequisites triggers confusions active].freeze

    attr_reader :topics, :rules, :rule_contexts

    def self.load(dir: nil) = new(Data.load("taxonomy", dir: dir))

    def initialize(raw)
      errors = []
      Data.check_keys(raw, where: "taxonomy.yaml", required: %w[version topics rules rule_contexts], errors: errors)
      @topics = Array(raw["topics"]).map do |h|
        Data.check_keys(h, where: "taxonomy topic #{h.is_a?(Hash) ? h['id'] : '?'}", required: %w[id title_de position], optional: %w[board], errors: errors)
        Topic.new(id: h["id"], title_de: h["title_de"], position: h["position"], board: h["board"] ? true : false)
      end
      @rules = Array(raw["rules"]).map do |h|
        Data.check_keys(h, where: "taxonomy rule #{h.is_a?(Hash) ? h['id'] : '?'}", required: %w[id topic title_de cefr position rulecard], errors: errors)
        Rule.new(**h.slice(*%w[id topic title_de cefr position rulecard]).transform_keys(&:to_sym))
      end
      @rule_contexts = Array(raw["rule_contexts"]).each_with_index.map { |h, i| build_rc(h, i, errors) }.compact
      index_and_check(errors)
      raise DataError, errors unless errors.empty?

      @rule_contexts.each { |rc| Data.deep_freeze(rc.attrs) }
    end

    def rc(code) = @by_code[code]

    def rc!(code) = @by_code.fetch(code) { raise KeyError, "unknown rule-context #{code.inspect}" }

    def rcs(active_only: true) = active_only ? @rule_contexts.select(&:active?) : @rule_contexts

    def topic(id) = @topic_by_id[id]

    def rule(id) = @rule_by_id[id]

    def parent(code)
      rc = rc(code) or return nil
      @by_code[rc.parent] || @rule_by_id[rc.parent]
    end

    def children(code) = @rule_contexts.select { |r| r.parent == code }

    def prerequisites(code) = (rc(code)&.prerequisites || []).filter_map { |c| rc(c) }

    def topic_of(code)
      rc = rc(code) or return nil
      @topic_by_id[@rule_by_id[rc.rule]&.topic]
    end

    # All active RCs whose pattern matches the facet, most specific first.
    def matching(facet)
      rcs.select { |r| r.matches?(facet) }.sort_by { |r| -r.attrs.size }
    end

    # The decision table: the matching RC with the most pattern keys. Returns nil if none matches,
    # raises DataError if two equally specific RCs match (ambiguous decision table).
    def classify(facet)
      m = matching(facet)
      return nil if m.empty?

      best = m.select { |r| r.attrs.size == m.first.attrs.size }
      raise DataError, [ "ambiguous decision table for #{facet.inspect}: #{best.map(&:code).join(', ')}" ] if best.size > 1

      best.first.code
    end

    def classify!(facet) = classify(facet) || raise(DataError, [ "facet #{facet.inspect} matches no rule-context" ])

    private

    def build_rc(h, i, errors)
      where = "taxonomy rule_contexts[#{i}] #{h.is_a?(Hash) ? h['code'] : ''}"
      return nil unless Data.check_keys(h, where: where, required: RC_REQ, optional: RC_OPT, errors: errors)

      Data.check_in(h["cefr"], Data::CEFR, where: where, key: "cefr", errors: errors)
      (h["attrs"] || {}).each_key { |k| errors << "#{where}: unknown attrs key #{k}" unless ATTR_KEYS.include?(k) }
      weight = (h["difficulty_weight"] || 1.0).to_f
      errors << "#{where}: difficulty_weight outside 0.5..3.0" unless (0.5..3.0).cover?(weight)
      RuleContext.new(code: h["code"], rule: h["rule"], cefr: h["cefr"], title_de: h["title_de"], difficulty_weight: weight,
                      parent: h["parent"] || h["rule"], prerequisites: h["prerequisites"] || [], attrs: h["attrs"],
                      triggers: h["triggers"] || [], confusions: h["confusions"] || [], active: h["active"] != false, position: i)
    end

    def index_and_check(errors)
      @by_code = {}
      @rule_contexts.each do |r|
        errors << "taxonomy: duplicate rule-context #{r.code}" if @by_code.key?(r.code)
        @by_code[r.code] = r
      end
      @topic_by_id = @topics.to_h { |t| [ t.id, t ] }
      @rule_by_id = @rules.to_h { |r| [ r.id, r ] }
      @rules.each { |r| errors << "taxonomy: rule #{r.id} unknown topic #{r.topic}" unless @topic_by_id.key?(r.topic) }
      @rule_contexts.each do |r|
        errors << "taxonomy: #{r.code} unknown rule #{r.rule}" unless @rule_by_id.key?(r.rule)
        errors << "taxonomy: #{r.code} unknown parent #{r.parent}" unless @by_code.key?(r.parent) || @rule_by_id.key?(r.parent)
        r.prerequisites.each do |c|
          if !@by_code.key?(c) then errors << "taxonomy: #{r.code} unknown prerequisite #{c}"
          elsif Data::CEFR.index(@by_code[c].cefr) > Data::CEFR.index(r.cefr) then errors << "taxonomy: #{r.code} (#{r.cefr}) has a harder prerequisite #{c}"
          end
        end
        r.confusions.each { |c| errors << "taxonomy: #{r.code} unknown confusion #{c}" unless @by_code.key?(c) || @rule_by_id.key?(c) }
        if @rule_by_id[r.rule] && Data::CEFR.index(r.cefr) < Data::CEFR.index(@rule_by_id[r.rule].cefr)
          errors << "taxonomy: #{r.code} cefr #{r.cefr} below its rule #{r.rule} (#{@rule_by_id[r.rule].cefr})"
        end
      end
      cycle = find_cycle
      errors << "taxonomy: prerequisite cycle through #{cycle}" if cycle
    end

    def find_cycle
      state = {}
      visit = lambda do |code|
        return nil if state[code] == :done
        return code if state[code] == :open

        state[code] = :open
        (@by_code[code]&.prerequisites || []).each { |c| (hit = visit.call(c)) && (return hit) }
        state[code] = :done
        nil
      end
      @by_code.each_key { |c| (hit = visit.call(c)) && (return hit) }
      nil
    end
  end
end
