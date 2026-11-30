module Grammar
  # Inflection tables (data/grammar/paradigms.yaml). Cells are Strings or Arrays of variants (first = preferred).
  class Paradigms
    attr_reader :raw

    def self.load(dir: nil) = new(Data.load("paradigms", dir: dir))

    def initialize(raw)
      @raw = raw
      errors = []
      validate(errors)
      raise DataError, errors unless errors.empty?

      Data.deep_freeze(@raw)
    end

    # --- articles (def, indef, neg) ---------------------------------------------------------
    def article_lemma(det_type) = @raw.dig("articles", det_type, "lemma")

    # -> Array of forms; [] when the cell is nil (indefinite plural: zero article)
    def article_forms(det_type, kase, gn)
      cell = @raw.dig("articles", det_type, "forms", kase, gn)
      cell.nil? ? [] : Data.as_list(cell)
    end

    def article(det_type, kase, gn) = article_forms(det_type, kase, gn).first

    # --- possessive determiners (mein, dein, ...) ------------------------------------------
    def possessive_lemmas = @raw.dig("possessives", "lemmas").map { |h| h["lemma"] }

    def possessive_forms(lemma, kase, gn)
      ending = @raw.dig("possessives", "endings", kase, gn)
      return [] if ending.nil?

      stems = Data.as_list(@raw.dig("possessives", "stem_changes", lemma) || lemma)
      vowel_start = ending.match?(/\A[aeiouäöü]/)
      (vowel_start ? stems : [ lemma ]).map { |s| s + ending }
    end

    # --- demonstrative determiners (dieser, jener, jeder, welcher, alle) ---------------------
    def demonstrative_lemmas = @raw.dig("demonstratives", "lemmas") + (@raw.dig("demonstratives", "extra") || {}).keys

    def demonstrative_allowed?(lemma, gn)
      return false unless demonstrative_lemmas.include?(lemma)
      return false if gn == "pl" && @raw.dig("demonstratives", "no_plural").include?(lemma)
      return false if gn != "pl" && @raw.dig("demonstratives", "extra", lemma, "pl_only")

      true
    end

    def demonstrative_forms(lemma, kase, gn)
      return [] unless demonstrative_allowed?(lemma, gn)

      stem = lemma.end_with?("er") ? lemma[0..-3] : lemma.delete_suffix("e")
      [ stem + @raw.dig("demonstratives", "endings", kase, gn) ]
    end

    # --- adjectives --------------------------------------------------------------------------
    def adj_ending(decl, kase, gn) = @raw.dig("adjective", "declensions", decl, kase, gn)

    def adjective_decl_after(det_type) = @raw.dig("adjective", "after", det_type)

    # --- pronouns ----------------------------------------------------------------------------
    # type: personal|reflexive|relative|possessive|demonstrative. key: person, gn, or possessive lemma.
    # For possessive, gn is passed as the 4th argument.
    # interrogative: key "wer". indefinite: key man|jemand|niemand (no gn) or einer|keiner (gn as the 4th argument).
    def pronoun(type, key, kase, gn = nil)
      cell = if type.to_s == "possessive"
        @raw.dig("pronouns", "possessive", key, kase, gn)
      else
        @raw.dig("pronouns", type.to_s, key, kase)
      end
      cell = cell[gn] if cell.is_a?(Hash)
      cell.nil? ? [] : Data.as_list(cell)
    end

    def pronoun_keys(type) = (@raw.dig("pronouns", type.to_s) || {}).keys

    # --- noun rules --------------------------------------------------------------------------
    def dat_pl_n = @raw.dig("nouns", "dat_pl_n")

    def n_declension = @raw.dig("nouns", "n_declension")

    def genitive_extra = n_declension["genitive_extra"] || {}

    def plural_classes = @raw.dig("nouns", "plural_classes")

    private

    def validate(errors)
      w = "paradigms.yaml"
      Data.check_keys(@raw, where: w, required: %w[version articles possessives demonstratives adjective pronouns nouns], errors: errors)
      %w[def indef neg].each do |dt|
        Data::CASES.each do |c|
          Data::GNS.each do |gn|
            cell = @raw.dig("articles", dt, "forms", c, gn)
            ok_nil = dt == "indef" && gn == "pl"
            errors << "#{w}: articles.#{dt}.#{c}.#{gn} is empty" if cell.nil? && !ok_nil
            errors << "#{w}: articles.#{dt}.#{c}.#{gn} must be null (zero article)" if !cell.nil? && ok_nil
          end
        end
      end
      Data::DECLS.each do |decl|
        Data::CASES.each do |c|
          Data::GNS.each { |gn| errors << "#{w}: adjective.#{decl}.#{c}.#{gn} is empty" if @raw.dig("adjective", "declensions", decl, c, gn).to_s.empty? }
        end
      end
      Data::DET_TYPES.each { |dt| errors << "#{w}: adjective.after.#{dt} missing" unless @raw.dig("adjective", "after", dt) }
      Data::CASES.each do |c|
        Data::GNS.each do |gn|
          errors << "#{w}: possessives.endings.#{c}.#{gn} missing" unless @raw.dig("possessives", "endings", c)&.key?(gn)
          errors << "#{w}: demonstratives.endings.#{c}.#{gn} missing" if @raw.dig("demonstratives", "endings", c, gn).nil?
        end
      end
      %w[relative demonstrative].each do |type|
        Data::GNS.each do |gn|
          Data::CASES.each { |c| errors << "#{w}: pronouns.#{type}.#{gn}.#{c} missing" if @raw.dig("pronouns", type, gn, c).nil? }
        end
      end
      Data::PERSONS.each do |p|
        Data::CASES.each { |c| errors << "#{w}: pronouns.personal.#{p}.#{c} missing" if @raw.dig("pronouns", "personal", p, c).nil? }
        %w[akk dat].each { |c| errors << "#{w}: pronouns.reflexive.#{p}.#{c} missing" if @raw.dig("pronouns", "reflexive", p, c).nil? }
      end
      (@raw.dig("possessives", "lemmas") || []).each do |h|
        l = h["lemma"]
        Data::CASES.each do |c|
          Data::GNS.each { |gn| errors << "#{w}: pronouns.possessive.#{l}.#{c}.#{gn} missing" if @raw.dig("pronouns", "possessive", l, c, gn).nil? }
        end
      end
      errors << "#{w}: nouns.plural_classes must equal the closed vocabulary" unless plural_classes.sort == Data::PLURAL_CLASSES.sort
    end
  end
end
