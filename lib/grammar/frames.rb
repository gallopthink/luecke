module Grammar
  # Sentence frames (data/grammar/frames.yaml): prompt skeletons for Claude and templates for the mock generator.
  class Frames
    Frame = Struct.new(:id, :text, :slots, :gap, :number_cue, :trigger, :cefr, :domains, :register, :case_locked, :direction, :plural_cue, keyword_init: true) do
      def np? = gap["type"] == "np"
      def pron? = gap["type"] == "pron"
      def number = gap["number"]
      def kase = gap["case"]
      # a plural frame supplies its own explicit plural cue (numeral/quantifier in the text, slots ignored): only then may it take low plural_affinity nouns
      def plural_cue? = plural_cue ? true : false
      def trigger_key = "#{trigger['kind']}:#{trigger['id']}"
    end

    KEYS = %w[id text gap number_cue trigger cefr domains register case_locked direction slots].freeze
    GAP_KEYS = %w[type case number det adj_count noun_sem noun_cefr_max adj_sem_ok adj_tone nouns pron_type person gn lemma].freeze

    attr_reader :frames

    def self.load(dir: nil) = new(Data.load("frames", dir: dir))

    def initialize(raw)
      errors = []
      Data.check_keys(raw, where: "frames.yaml", required: %w[version frames], errors: errors)
      @frames = Array(raw["frames"]).map { |h| build(h, errors) }.compact
      @by_id = {}
      @frames.each do |f|
        errors << "frames.yaml: duplicate frame id #{f.id}" if @by_id.key?(f.id)
        @by_id[f.id] = f
      end
      raise DataError, errors unless errors.empty?

      @frames.each { |f| Data.deep_freeze(f.gap) }
      @frames.freeze
    end

    def find(id) = @by_id[id]

    def all = @frames

    def size = @frames.size

    # Registry attaches itself so that `for_rc` can enumerate gap shapes through the Inflector.
    def attach(registry)
      @registry = registry
      self
    end

    # Frames whose allowed gap shapes can produce a facet of this rule-context.
    def for_rc(code)
      rc_index.fetch(code, [])
    end

    # frame id -> Set of RC codes
    def rc_codes(frame_id)
      rc_index
      @rc_by_frame.fetch(frame_id, Set.new)
    end

    private

    def rc_index
      @rc_index ||= begin
        raise "Frames not attached to a registry" unless @registry

        index = Hash.new { |h, k| h[k] = [] }
        @rc_by_frame = {}
        @frames.each do |f|
          codes = GapEnumerator.rc_codes_for(f, @registry)
          @rc_by_frame[f.id] = codes
          codes.each { |c| index[c] << f }
        end
        index.default_proc = nil
        index
      end
    end

    def build(h, errors)
      where = "frames.yaml #{h.is_a?(Hash) ? h['id'] : '?'}"
      return nil unless Data.check_keys(h, where: where, required: KEYS - %w[slots], optional: %w[slots], errors: errors)

      Data.check_keys(h["gap"], where: "#{where} gap", required: %w[type case], optional: GAP_KEYS - %w[type case], errors: errors)
      errors << "#{where}: text needs exactly one ___" unless h["text"].to_s.scan("___").size == 1
      errors << "#{where}: space before punctuation" if h["text"].to_s.match?(/\s[.,!?;:]/)
      gap = h["gap"] || {}
      if gap["type"] == "np"
        errors << "#{where}: np frame needs a single gap.number" unless %w[sg pl].include?(gap["number"])
        Array(gap["det"]).each { |d| Data.check_in(d, Data::DET_TYPES, where: where, key: "gap.det", errors: errors) }
      end
      Data.check_in(gap["case"], Data::CASES, where: where, key: "gap.case", errors: errors)
      Data.check_in(h["cefr"], Data::CEFR, where: where, key: "cefr", errors: errors)
      Data.check_in(h["register"], Data::REGISTERS, where: where, key: "register", errors: errors)
      cue = h["number_cue"] || {}
      errors << "#{where}: number_cue.kind missing" unless cue["kind"]
      errors << "#{where}: np frame needs number_cue.forces == gap.number" if gap["type"] == "np" && cue["forces"] != gap["number"]
      errors << "#{where}: pron frame needs number_cue kind fixed" if gap["type"] == "pron" && cue["kind"] != "fixed"
      placeholders = h["text"].to_s.scan(/\{(\w+)\}/).flatten
      slots = h["slots"] || {}
      (placeholders - slots.keys).each { |p| errors << "#{where}: slot #{p} undefined" }
      (slots.keys - placeholders).each { |p| errors << "#{where}: slot #{p} unused" }
      Frame.new(id: h["id"], text: h["text"], slots: slots, gap: gap, number_cue: cue, trigger: h["trigger"], cefr: h["cefr"],
                domains: h["domains"], register: h["register"], case_locked: h["case_locked"], direction: h["direction"],
                plural_cue: PluralCue.default.explicit?(h["text"].to_s.gsub(/\{\w+\}/, "{}")))
    end
  end
end
