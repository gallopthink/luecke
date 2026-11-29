module Grammar
  # Nouns, adjectives, verbs, prepositions, function words (data/grammar/lexicon.yaml).
  class Lexicon
    Noun = Struct.new(:id, :lemma, :gender, :plural, :plural_class, :gen_sg, :n_decl, :cefr, :domains, :register, :sem,
                      :singular_only, :plural_only, :overrides, :verified, :plural_affinity, keyword_init: true) do
      def plural_form? = !singular_only && !plural.nil?
      # individuating roles/objects normally thought of as ONE (Chef, Sofa): a plural needs an explicit plural cue (Grammar::PluralCue)
      def low_plural_affinity? = plural_affinity == "low"
    end
    Adjective = Struct.new(:lemma, :cefr, :domains, :register, :sem_fit, :stem, keyword_init: true) do
      def stem_for_ending = stem || lemma
    end
    Verb = Struct.new(:id, :lemma, :cefr, :governs, keyword_init: true) do
      def governs_case?(kase) = governs.any? { |g| g["case"] == kase }
    end
    Prep = Struct.new(:id, :lemma, :cefr, :governs, :two_way, :note, keyword_init: true) do
      def governs_case?(kase) = governs.include?(kase)
    end

    NOUN_KEYS = %w[lemma id gender plural plural_class gen_sg n_decl cefr domains register sem singular_only plural_only overrides verified adjectival plural_affinity].freeze
    NOUN_REQ = %w[lemma gender plural plural_class gen_sg n_decl cefr domains register sem plural_affinity].freeze
    PLURAL_AFFINITIES = %w[high normal low].freeze
    ADJ_KEYS = %w[lemma cefr domains register sem_fit stem].freeze
    OVERRIDE_KEYS = %w[nom_sg akk_sg dat_sg gen_sg nom_pl akk_pl dat_pl gen_pl].freeze

    attr_reader :nouns, :adjectives, :verbs, :prepositions, :function_words

    def self.load(dir: nil, sem_classes: nil)
      new(Data.load("lexicon", dir: dir), sem_classes: sem_classes || Data.lines("sem_classes.txt", dir: dir).map { |l| l.split.first })
    end

    def initialize(raw, sem_classes: nil)
      errors = []
      Data.check_keys(raw, where: "lexicon.yaml", required: %w[version nouns adjectives verbs prepositions function_words], errors: errors)
      @sem_classes = sem_classes
      @nouns = Array(raw["nouns"]).each_with_index.map { |h, i| build_noun(h, i, errors) }.compact
      @adjectives = Array(raw["adjectives"]).each_with_index.map { |h, i| build_adjective(h, i, errors) }.compact
      @verbs = Array(raw["verbs"]).each_with_index.map { |h, i| build_verb(h, i, errors) }.compact
      @prepositions = Array(raw["prepositions"]).each_with_index.map { |h, i| build_prep(h, i, errors) }.compact
      @function_words = Array(raw["function_words"]).map(&:to_s).freeze
      index(errors)
      raise DataError, errors unless errors.empty?

      @nouns.freeze
      @adjectives.freeze
    end

    def noun(id) = @noun_by_id[id]

    def noun!(id) = @noun_by_id.fetch(id) { raise KeyError, "unknown noun #{id.inspect}" }

    def adjective(lemma) = @adj_by_lemma[lemma]

    def verb(id) = @verb_by_id[id]

    def prep(id) = @prep_by_id[id]

    def nouns_by(domain: nil, sem: nil, cefr_max: nil)
      sems = sem && Data.as_list(sem)
      limit = cefr_max && Data::CEFR.index(cefr_max)
      @nouns.select do |n|
        (domain.nil? || n.domains.include?(domain)) &&
          (sems.nil? || (sems & n.sem).any?) &&
          (limit.nil? || Data::CEFR.index(n.cefr) <= limit)
      end
    end

    # Case-sensitive exact match on the lower-case surface form; callers fold first when needed.
    def function_word?(word) = @function_set.include?(word.to_s.downcase)

    private

    def build_noun(h, i, errors)
      where = "lexicon.yaml nouns[#{i}] #{h.is_a?(Hash) ? h['lemma'] : ''}"
      return nil unless Data.check_keys(h, where: where, required: NOUN_REQ, optional: NOUN_KEYS - NOUN_REQ, errors: errors)

      Data.check_in(h["gender"], %w[m f n], where: where, key: "gender", errors: errors)
      Data.check_in(h["cefr"], Data::CEFR, where: where, key: "cefr", errors: errors)
      unless h["singular_only"]
        errors << "#{where}: plural missing" if h["plural"].to_s.empty?
        Data.check_in(h["plural_class"], Data::PLURAL_CLASSES, where: where, key: "plural_class", errors: errors)
      end
      errors << "#{where}: gen_sg must be a non-empty list" unless h["gen_sg"].is_a?(Array) && h["gen_sg"].any?
      errors << "#{where}: gender f needs gen_sg == [lemma]" if h["gender"] == "f" && h["gen_sg"] != [ h["lemma"] ]
      errors << "#{where}: domains must be non-empty" if Array(h["domains"]).empty?
      errors << "#{where}: sem must be non-empty" if Array(h["sem"]).empty?
      Data.check_in(h["plural_affinity"], PLURAL_AFFINITIES, where: where, key: "plural_affinity", errors: errors)
      Array(h["sem"]).each { |s| errors << "#{where}: unknown sem class #{s}" if @sem_classes && !@sem_classes.include?(s) }
      Array(h["register"]).each { |r| Data.check_in(r, Data::REGISTERS, where: where, key: "register", errors: errors) }
      (h["overrides"] || {}).each_key { |k| errors << "#{where}: unknown override key #{k}" unless OVERRIDE_KEYS.include?(k) }
      Noun.new(id: h["id"] || h["lemma"], lemma: h["lemma"], gender: h["gender"], plural: h["plural"], plural_class: h["plural_class"],
               gen_sg: h["gen_sg"], n_decl: h["n_decl"] ? true : false, cefr: h["cefr"], domains: h["domains"], register: h["register"],
               sem: h["sem"], singular_only: h["singular_only"] ? true : false, plural_only: h["plural_only"] ? true : false,
               overrides: h["overrides"] || {}, verified: h["verified"] != false, plural_affinity: h["plural_affinity"])
    end

    def build_adjective(h, i, errors)
      where = "lexicon.yaml adjectives[#{i}] #{h.is_a?(Hash) ? h['lemma'] : ''}"
      return nil unless Data.check_keys(h, where: where, required: %w[lemma cefr domains register sem_fit], optional: %w[stem], errors: errors)

      Data.check_in(h["cefr"], Data::CEFR, where: where, key: "cefr", errors: errors)
      Array(h["sem_fit"]).each { |s| errors << "#{where}: unknown sem_fit #{s}" if @sem_classes && s != "any" && !@sem_classes.include?(s) }
      errors << "#{where}: lemma ending in -e needs a stem" if h["lemma"].end_with?("e") && h["stem"].nil?
      Adjective.new(lemma: h["lemma"], cefr: h["cefr"], domains: h["domains"], register: h["register"], sem_fit: h["sem_fit"], stem: h["stem"])
    end

    def build_verb(h, i, errors)
      where = "lexicon.yaml verbs[#{i}] #{h.is_a?(Hash) ? h['id'] : ''}"
      return nil unless Data.check_keys(h, where: where, required: %w[id lemma cefr governs], errors: errors)

      Data.check_in(h["cefr"], Data::CEFR, where: where, key: "cefr", errors: errors)
      Array(h["governs"]).each { |g| Data.check_in(g["case"], Data::CASES, where: where, key: "governs.case", errors: errors) }
      Verb.new(id: h["id"], lemma: h["lemma"], cefr: h["cefr"], governs: h["governs"])
    end

    def build_prep(h, i, errors)
      where = "lexicon.yaml prepositions[#{i}] #{h.is_a?(Hash) ? h['id'] : ''}"
      return nil unless Data.check_keys(h, where: where, required: %w[id lemma cefr governs], optional: %w[two_way note], errors: errors)

      Data.check_in(h["cefr"], Data::CEFR, where: where, key: "cefr", errors: errors)
      Array(h["governs"]).each { |c| Data.check_in(c, Data::CASES, where: where, key: "governs", errors: errors) }
      Prep.new(id: h["id"], lemma: h["lemma"], cefr: h["cefr"], governs: h["governs"], two_way: h["two_way"] ? true : false, note: h["note"])
    end

    def index(errors)
      @noun_by_id = {}
      @nouns.each do |n|
        errors << "lexicon.yaml: duplicate noun id #{n.id}" if @noun_by_id.key?(n.id)
        @noun_by_id[n.id] = n
      end
      @adj_by_lemma = {}
      @adjectives.each do |a|
        errors << "lexicon.yaml: duplicate adjective #{a.lemma}" if @adj_by_lemma.key?(a.lemma)
        @adj_by_lemma[a.lemma] = a
      end
      @verb_by_id = @verbs.to_h { |v| [ v.id, v ] }
      @prep_by_id = @prepositions.to_h { |p| [ p.id, p ] }
      @function_set = @function_words.map(&:downcase).to_set
      @nouns.each { |n| errors << "lexicon.yaml: #{n.lemma} is both a noun and a function word" if @function_words.include?(n.lemma) }
    end
  end
end
