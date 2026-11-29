module Grammar
  # Rule cards (data/grammar/rulecards/*.yml): graded explanations plus error patterns for feedback notes.
  class RuleCards
    Card = Struct.new(:id, :covers, :reviewed, :reviewed_by, :reviewed_at, :title_de, :variants, :error_patterns, :kind, :lex, :see_also, keyword_init: true) do
      def reviewed? = reviewed == true

      # Government cards explain WHY a verb or preposition requires a case; they cover no rule-context.
      def government? = kind == "government"

      # Variant with the highest cefr_min <= level (always exists: an A1 variant is required).
      def variant_for(cefr)
        idx = Data::CEFR.index(cefr) || 0
        variants.select { |v| Data::CEFR.index(v["cefr_min"]) <= idx }.max_by { |v| Data::CEFR.index(v["cefr_min"]) } || variants.first
      end

      def covers?(rc_code) = covers.any? { |pat| File.fnmatch?(pat, rc_code) }
    end
    Pattern = Struct.new(:id, :expected, :given, :note_de, :cause_de, keyword_init: true)

    FACET_KEYS = %w[verb_form word_class det_type case gn decl person pron_type phenomenon plural_class ending typed].freeze
    TYPED = %w[singular plural_without_dat_n gen_without_s ndecl_unchanged plural_without_umlaut bare_adjective].freeze
    PLACEHOLDERS = %w[given expected word trigger_de case_expected_de case_given_de gn_expected_de gn_given_de gn_de det_type_de lemma form_given_de form_expected_de].freeze
    CARD_KEYS = %w[version id covers reviewed reviewed_by reviewed_at title_de variants error_patterns kind lex see_also].freeze
    CARD_OPTIONAL = %w[error_patterns kind lex see_also].freeze

    attr_reader :cards

    def self.load(dir: nil)
      files = Dir.glob(File.join(dir || Data.dir, "rulecards", "*.yml")).sort
      raise DataError, [ "no rule cards found in #{File.join(dir || Data.dir, 'rulecards')}" ] if files.empty?

      new(files.map { |f| [ File.basename(f), Data.load("rulecards/#{File.basename(f)}", dir: dir) ] })
    end

    def initialize(named_hashes)
      errors = []
      @cards = named_hashes.map { |file, h| build(file, h, errors) }.compact
      @by_id = {}
      @cards.each do |c|
        errors << "rulecards: duplicate card id #{c.id}" if @by_id.key?(c.id)
        @by_id[c.id] = c
      end
      raise DataError, errors unless errors.empty?

      @cards.freeze
    end

    def find(id) = @by_id[id]

    def all = @cards

    # Cards that explain a rule-context (everything except the government cards).
    def rule_context_cards = @cards.reject(&:government?)

    def government_cards = @cards.select(&:government?)

    def variant_for(card_id, cefr) = find(card_id)&.variant_for(cefr)

    def error_patterns(card_id) = find(card_id)&.error_patterns || []

    # The unique card that covers a rule-context code.
    def card_for_rc(code) = @cards.find { |c| c.covers?(code) }

    private

    def build(file, h, errors)
      where = "rulecards/#{file}"
      return nil unless Data.check_keys(h, where: where, required: CARD_KEYS - CARD_OPTIONAL, optional: CARD_OPTIONAL, errors: errors)

      errors << "#{where}: file name must equal id" unless file == "#{h['id']}.yml"
      errors << "#{where}: reviewed_at must be a quoted string" unless h["reviewed_at"].is_a?(String)
      errors << "#{where}: kind must be government" if h.key?("kind") && h["kind"] != "government"
      errors << "#{where}: a government card covers no rule-context (covers: [])" if h["kind"] == "government" && !Array(h["covers"]).empty?
      errors << "#{where}: no A1 variant" unless Array(h["variants"]).any? { |v| v["cefr_min"] == "A1" }
      Array(h["variants"]).each do |v|
        Data.check_keys(v, where: "#{where} variant #{v['cefr_min']}", required: %w[cefr_min rule_de mistake_de hook_de], optional: %w[table examples], errors: errors)
        Data.check_in(v["cefr_min"], Data::CEFR, where: where, key: "cefr_min", errors: errors)
        errors << "#{where} #{v['cefr_min']}: needs a table or >= 2 examples" if v["table"].nil? && Array(v["examples"]).size < 2
      end
      patterns = Array(h["error_patterns"]).map do |p|
        pw = "#{where} pattern #{p.is_a?(Hash) ? p['id'] : '?'}"
        next nil unless Data.check_keys(p, where: pw, required: %w[id when note_de cause_de], errors: errors)

        Data.check_keys(p["when"], where: "#{pw} when", required: %w[expected given], errors: errors)
        %w[expected given].each do |side|
          (p.dig("when", side) || {}).each do |k, v|
            errors << "#{pw}: unknown facet key #{k}" unless FACET_KEYS.include?(k)
            errors << "#{pw}: unknown typed value #{v}" if k == "typed" && !TYPED.include?(v)
          end
        end
        p["note_de"].scan(/\{(\w+)\}/).flatten.each { |ph| errors << "#{pw}: unknown placeholder {#{ph}}" unless PLACEHOLDERS.include?(ph) }
        Pattern.new(id: p["id"], expected: p["when"]["expected"], given: p["when"]["given"], note_de: p["note_de"], cause_de: p["cause_de"])
      end.compact
      Card.new(id: h["id"], covers: h["covers"], reviewed: h["reviewed"], reviewed_by: h["reviewed_by"], reviewed_at: h["reviewed_at"],
               title_de: h["title_de"], variants: h["variants"], error_patterns: patterns, kind: h["kind"], lex: h["lex"] || {},
               see_also: Array(h["see_also"]))
    end
  end
end
