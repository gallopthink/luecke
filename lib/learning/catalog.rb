require "yaml"

module Learning
  # Static facts about rule-contexts the engine needs, independent of where they come from (DB rows, taxonomy.yaml,
  # test doubles). The Catalog is the only view of the taxonomy the pure engine has.
  class Catalog
    LEVELS = %w[A1 A2 B1 B2 C1 C2].freeze

    RcInfo = Data.define(:code, :rule_code, :parent_code, :topic, :cefr, :position, :prerequisites, :difficulty_weight, :title) do
      def cefr_index = LEVELS.index(cefr)
      def band = Points.band(cefr)
      # Back-off group: RCs sharing a parent borrow strength from each other.
      def group = parent_code || rule_code
    end

    class << self
      def level_index(cefr) = LEVELS.index(cefr.to_s)

      def level_at(index) = LEVELS[[ [ index, 0 ].max, LEVELS.size - 1 ].min]

      # Rows are hashes with string or symbol keys: code, rule_code, grammar_topic|topic, cefr, parent_code|parent,
      # prerequisites, difficulty_weight, position, title_de|title.
      def from_rows(rows)
        infos = rows.each_with_index.map do |row, i|
          r = row.to_h.transform_keys(&:to_sym)
          RcInfo.new(code: r[:code], rule_code: r[:rule_code] || r[:rule], parent_code: r[:parent_code] || r[:parent],
                     topic: r[:grammar_topic] || r[:topic], cefr: r[:cefr], position: r[:position] || i,
                     prerequisites: Array(r[:prerequisites]), difficulty_weight: (r[:difficulty_weight] || 1.0).to_f,
                     title: r[:title_de] || r[:title])
        end
        new(infos)
      end

      # data/grammar/taxonomy.yaml (used by the simulation and by tests that want the real 150+ rule-contexts).
      def from_taxonomy_file(path)
        raw = YAML.safe_load_file(path, aliases: true)
        topic_of_rule = raw.fetch("rules").to_h { |r| [ r.fetch("id"), r.fetch("topic") ] }
        rows = raw.fetch("rule_contexts").each_with_index.map do |rc, i|
          { code: rc.fetch("code"), rule_code: rc.fetch("rule"), parent_code: rc["parent"], topic: topic_of_rule.fetch(rc.fetch("rule")),
            cefr: rc.fetch("cefr"), prerequisites: rc["prerequisites"], difficulty_weight: rc["difficulty_weight"], position: i,
            title: rc["title_de"] }
        end
        from_rows(rows)
      end
    end

    include Enumerable

    attr_reader :infos

    def initialize(infos)
      @infos = infos.sort_by { |i| [ i.cefr_index, i.position ] }.freeze
      @by_code = @infos.to_h { |i| [ i.code, i ] }.freeze
      @by_group = @infos.group_by(&:group).freeze
    end

    def each(&) = @infos.each(&)

    def [](code) = @by_code[code]

    def fetch(code) = @by_code.fetch(code)

    def key?(code) = @by_code.key?(code)

    def size = @infos.size

    def codes = @by_code.keys

    def siblings(code)
      info = @by_code[code] or return []
      @by_group.fetch(info.group).reject { |i| i.code == code }
    end

    def group_members(group) = @by_group.fetch(group, [])

    def groups = @by_group.keys

    # Fallback targets when an RC has no servable exercise: same parent first (closest position), then prerequisites.
    def neighbours(code)
      info = @by_code[code] or return []
      same_parent = siblings(code).sort_by { |s| [ (s.position - info.position).abs, s.position ] }
      prereqs = info.prerequisites.filter_map { |c| @by_code[c] }
      (same_parent + prereqs).uniq(&:code)
    end

    def topics = @infos.map(&:topic).uniq
  end
end
