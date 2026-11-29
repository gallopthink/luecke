module Learning
  # The words of the case drills: every verb and every preposition of the lexicon with the case it takes, as ONE answer class.
  #   verbs         akk | dat | gen | datakk (a dative AND an accusative object: geben, zeigen); verbs with only a predicate nominative
  #                 (sein, werden, bleiben) and the three akk-or-gen verbs are left out, they have no single answer
  #   prepositions  akk | dat | gen | wechsel (two-way: both cases, the meaning decides)
  # The cards carry the right answer (`klass`) and the four options in a fixed order (so the learner's fingers learn them). The rule that
  # decides the case is shown after the answer (ui.drill.rule.<kind>.<klass>), not a list of other words.
  module CaseWords
    CLASSES = { "verb" => %w[akk dat gen datakk].freeze, "prep" => %w[akk dat gen wechsel].freeze }.freeze

    Word = Data.define(:kind, :lemma, :klass, :cefr) do
      def to_card = { "format" => "case", "kind" => kind, "lemma" => lemma, "klass" => klass, "options" => CLASSES.fetch(kind), "cefr" => cefr }
    end

    module_function

    def all(kind, raw = nil)
      return build(kind, raw) if raw

      (@all ||= {})[kind] ||= build(kind, Grammar::Data.load("lexicon"))
    end

    def build(kind, raw)
      list = kind == "verb" ? Array(raw["verbs"]).filter_map { |v| verb_word(v) } : Array(raw["prepositions"]).filter_map { |p| prep_word(p) }
      list.freeze
    end

    def verb_word(v)
      return nil if v.fetch("lemma").start_with?("sich ") # dative reflexive pronoun + object: the question "which case" has no single answer

      cases = Array(v["governs"]).map { |g| g["case"].to_s }.uniq - [ "nom" ]
      klass = if cases == [ "akk" ] then "akk"
      elsif cases == [ "dat" ] then "dat"
      elsif cases == [ "gen" ] then "gen"
      elsif cases.sort == %w[akk dat] then "datakk"
      end
      klass && Word.new(kind: "verb", lemma: v.fetch("lemma"), klass: klass, cefr: v["cefr"].to_s)
    end

    def prep_word(p)
      cases = Array(p["governs"]).map(&:to_s).uniq
      klass = cases.size > 1 ? "wechsel" : cases.first
      CLASSES["prep"].include?(klass) ? Word.new(kind: "prep", lemma: p.fetch("lemma"), klass: klass, cefr: p["cefr"].to_s) : nil
    end

    def find(kind, lemma) = all(kind).find { |w| w.lemma == lemma }

    def card_for(word, rng: nil, pool: nil) = word.to_card

    # The example sentence of one word (data/grammar/case_examples.yaml), or nil.
    def example(kind, lemma) = Grammar::Data.load("case_examples").dig(kind, lemma)
  end
end
