module Grammar
  # "Warum dieser Kasus?": picks the case-government rule card that explains an exercise, from its trigger (kind + id) and the case of its gap.
  # Data: data/grammar/government.yaml (rules in its header). Pure; the same algorithm runs in script/grammar/validate_all.py.
  class Government
    KINDS = %w[verb prep construction].freeze

    attr_reader :cards, :by_case, :overrides

    def self.load(dir: nil, lexicon:)
      new(Data.load("government", dir: dir), lexicon: lexicon)
    end

    def initialize(raw, lexicon:)
      errors = []
      Data.check_keys(raw, where: "government", required: %w[version cards by_case overrides], errors: errors)
      @cards = raw["cards"].to_h
      @by_case = raw["by_case"].to_h
      @overrides = raw["overrides"].to_h
      @lexicon = lexicon
      (@by_case.values + @overrides.values).each { |key| errors << "government: unknown card key #{key}" unless @cards.key?(key) }
      raise DataError, errors unless errors.empty?
    end

    # Card id (e.g. "GOV.VERB.DAT") or nil when the trigger is unusable.
    def card_id_for(kind:, id:, kase:)
      kind = kind.to_s
      id = id.to_s
      kase = kase.to_s
      key = @overrides["#{kind}:#{id}"] || computed(kind, id, kase)
      @cards[key]
    end

    private

    def computed(kind, id, kase)
      case kind
      when "verb" then verb_key(@lexicon.verb(id), kase)
      when "prep" then prep_key(@lexicon.prep(id), kase)
      end || @by_case[kase]
    end

    def verb_key(verb, kase)
      return nil unless verb

      both = verb.governs_case?("akk") && verb.governs_case?("dat")
      case kase
      when "nom" then "erkennen"
      when "gen" then "verb_gen"
      when "akk" then both ? "verb_dat_akk" : "verb_akk"
      when "dat" then both || !verb.governs_case?("dat") ? "verb_dat_akk" : "verb_dat"
      end
    end

    def prep_key(prep, kase)
      return nil unless prep

      return "prep_wechsel" if prep.two_way

      { "akk" => "prep_akk", "dat" => "prep_dat", "gen" => "prep_gen" }[prep.governs.first]
    end
  end
end
