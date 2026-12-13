module Content
  # Would a native speaker say this? Cheap, explicit rules that keep generated (mock) sentences natural (QA D-12). Pure: takes the lexicon and
  # the tail-clause table, never the database. The linguist's seeds are exempt; the Mock generator uses the same rules to CHOOSE (adjectives,
  # tails), and Validators::Plausibility uses them to REJECT.
  #
  # Rules:
  #  * at most one adjective in a gap, except two adjectives of different, non-evaluative dimensions (alt + gross, never "schwarz weiss" or "nett krank")
  #  * an adjective must suit the noun's semantic class (lexicon sem_fit), general adjectives only from a short safe list, adult-only adjectives never
  #    with children, medical/negative adjectives never as casual modifiers
  #  * a bare plural (no determiner) only where German says it: after a preposition, in the nominative, after a few "indefinite object" verbs
  #  * a PLURAL gap with a low plural_affinity noun ("die Chefs", "die Sofas": things normally thought of as ONE) needs an explicit plural cue
  #    outside the gap, a numeral or quantifier (zwei, viele, mehrere, alle, beide ...); verb agreement or a tail pronoun ("sie haben") is not enough
  #  * the tail clause (", der in Köln sitzt") must suit the NOUN (not just its gender), may not be bland filler, and must not repeat the gap adjective;
  #    a denn/weil clause with only a bland predicate adjective is rejected (TailAudit), and a tail pronoun must agree with its antecedent
  class Plausibility
    # dimension of an adjective for stacking; adjectives without one never stack
    DIMENSIONS = {
      "size" => %w[klein groß lang kurz breit eng weit hoch niedrig], "age" => %w[neu alt jung modern veraltet aktuell],
      "colour" => %w[rot blau grün gelb schwarz weiß grau braun], "state" => %w[sauber leer voll hell dunkel laut leise ruhig bequem gemütlich],
      "quality" => %w[gut schön praktisch nützlich günstig billig teuer wichtig interessant einfach], "temperature" => %w[warm kalt heiß frisch],
      "trait" => %w[nett freundlich höflich fleißig klug sympathisch lustig ehrlich zuverlässig pünktlich geduldig neugierig kreativ motiviert erfahren
                    kompetent hilfsbereit aufmerksam selbstständig flexibel]
    }.freeze
    DIM_OF = DIMENSIONS.flat_map { |dim, ws| ws.map { |w| [ w, dim ] } }.to_h.freeze
    # dimension pairs that read naturally together ("der neue große Monitor", "die junge freundliche Kollegin")
    STACKABLE = [ %w[age size], %w[age colour], %w[size colour], %w[age trait], %w[size state], %w[age state], %w[size quality], %w[age quality],
                  %w[colour state], %w[temperature state] ].map { |a| a.sort }.freeze

    # never used as a casual modifier in generated sentences
    AVOID = %w[billig schlecht langweilig krank traurig ungesund mangelhaft fehlerhaft anonym umstritten erneuerbar klimaneutral ausgebucht überfüllt
               verspätet defekt falsch gelassen müde].freeze
    # general adjectives (sem_fit "any") that suit nearly every noun
    SAFE_ANY = %w[neu alt klein groß gut wichtig interessant].freeze
    # adjective => noun sems it never modifies although the lexicon lists them ("schnelles Konzert", "starke Milch", "kalter Müll")
    SEM_BLOCK = { "schnell" => %w[event], "langsam" => %w[event], "stark" => %w[food], "kalt" => %w[object], "kurz" => %w[object], "weit" => %w[place], "kritisch" => %w[object document food] }.freeze
    # adjective + noun pairs that read oddly ("leckeres Wasser" as the source of heat)
    PAIR_BLOCK = [ %w[lecker Wasser], %w[scharf Wasser], %w[kostenlos Absturz], %w[cool Wasser], %w[cool Saft] ].freeze
    # nouns that are already a temperature or a noise: no temperature adjective ("kalter Lärm", "heiße Hitze", "kalte Kälte")
    TEMPERATURE_NOUNS = %w[Lärm Hitze Kälte].freeze
    TEMPERATURE_ADJ = %w[warm kalt heiß frisch mild].freeze
    # bad-news nouns take only a few size/urgency adjectives
    NEGATIVE_NOUNS = %w[Müll Absturz Fehler Problem Störung Krankheit Verspätung Unfall Streit].freeze
    NEGATIVE_OK = %w[groß klein neu dringend wichtig schwierig kritisch].freeze
    # People and roles take character traits and a few general adjectives, nothing else (no "schwacher", "politischer", "freier" Kollege).
    PERSON_OK = (DIMENSIONS["trait"] + %w[neu alt jung groß klein gut]).freeze
    ADULT_ONLY = %w[erfahren kompetent qualifiziert zuverlässig motiviert selbstständig belastbar teamfähig engagiert ehrgeizig verantwortungsvoll
                    flexibel alt hilfsbereit].freeze
    # grandparents and uncles are never "young" or "new" in a mock sentence ("jede junge Großmutter")
    SENIOR_NOUNS = %w[Oma Opa Großmutter Großvater Tante Onkel].freeze
    SENIOR_BLOCK = %w[jung neu klein].freeze
    CHILD_NOUNS = %w[Kind Baby Junge Mädchen Enkel Tochter Sohn Schüler Schülerin].freeze
    CHILD_DOMAINS = %w[familie bildung alltag freizeit wohnen essen].freeze
    ABSTRACT_OK = %w[neu gut wichtig interessant einfach schwierig aktuell richtig konkret kritisch relevant dringend persönlich beruflich technisch
                     finanziell rechtlich strategisch offiziell nachhaltig wirtschaftlich komplex digital flexibel zusätzlich detailliert verbindlich
                     langfristig kurzfristig individuell gesetzlich politisch gesellschaftlich sozial kulturell historisch wissenschaftlich].freeze
    # Abstract nouns without a plural (Ruhe, Stress, Feedback, Armut) are states or masses, not tasks: "schwierige Ruhe", "komplexer Stress" read as nonsense.
    MASS_ABSTRACT_OK = %w[gut groß stark neu wichtig].freeze
    MEASURABLE_MASS = %w[Stress Fieber Arbeitsbelastung Lautstärke Datenvolumen Nachfrage Verantwortung Armut Verkehr].freeze
    MEASURABLE_OK = %w[hoch niedrig].freeze
    NATURE_OK = %w[stark mild warm kalt heiß frisch schön ruhig].freeze
    COLOUR = DIMENSIONS["colour"].freeze
    # tail clauses that say something odd about a beginner / child ("der Praktikant, der viel Erfahrung hat")
    EXPERIENCED_ONLY = [ "viel Erfahrung", "schon lange im Team", "immer pünktlich" ].freeze
    JUNIOR_NOUNS = %w[Praktikant Praktikantin Azubi Schüler Schülerin Student Studentin Kind Bewerber Bewerberin Anfänger Patient Patientin].freeze
    # clauses that read as non sequiturs after most nouns
    MOCK_AVOID_TAILS = [ "immer wichtiger", "oft ein Thema", "heute Zeit", "oft gefragt", "immer pünktlich", "für uns wichtig", "uns allen bekannt", "für uns neu",
                         "uns bekannt", "schon lange bekannt", "sehr gut ist", "sehr wichtig" ].freeze
    # Tail clauses (data/grammar/tail_clauses.yaml) are RELATIVE clauses that state a concrete property of the noun class they list ("der in Köln sitzt").
    # There is no "denn"/"weil" tail any more: a reason clause needs a real cause (Content::TailAudit rejects bland ones, "denn sie ist sehr nett").
    # The real-life domains (2026 shift): their frames carry tone-tagged tail clauses (data/grammar/tail_clauses.yaml life_sems) that need no verb whitelist.
    LIFE_DOMAINS = %w[familie_streit freunde party urlaub langeweile gefuehle nachbarn berlin koeln regionen social_media].freeze
    # evaluative adjectives that only suit people ("die lustige Datei", "der hübsche Aufzug" read as jokes)
    PEOPLE_ONLY_ADJ = %w[lustig hübsch sympathisch].freeze

    # verbs after which a bare plural object is natural ("Wir suchen erfahrene Entwickler")
    BARE_PLURAL_VERBS = %w[suchen brauchen einstellen kaufen bestellen vermieten mieten haben besuchen anbieten verkaufen sammeln bauen
                           gründen planen liefern vermissen schreiben lesen].freeze

    attr_reader :lexicon, :tails, :plural_cue

    # Hand-written per-noun allowlists (data/grammar/noun_fit.yaml): which adjectives and which tail clauses a noun takes. Listed nouns follow the
    # list only; people are not listed and keep the class rules below.
    NOUN_FIT_PATH = File.expand_path("../../data/grammar/noun_fit.yaml", __dir__)

    def self.noun_fit
      @noun_fit ||= File.exist?(NOUN_FIT_PATH) ? (YAML.safe_load_file(NOUN_FIT_PATH) || {}) : {}
    end

    def self.allowed_adjectives(noun) = noun_fit.fetch("adjectives", {})[noun.lemma.to_s]

    # nil when the noun may take the tail clause, else a reason
    def self.tail_rule_problem(pre, noun)
      rule = noun_fit.fetch("tails", {})[pre] or return nil
      lemma = noun.lemma.to_s
      return "tail_not_for_noun:#{pre}+#{lemma}" if rule.key?("allow") && !Array(rule["allow"]).include?(lemma)
      return "tail_not_for_noun:#{pre}+#{lemma}" if Array(rule["block"]).include?(lemma)

      nil
    end

    # The gap noun must not already stand in the sentence ("Im Wohnzimmer steht das Sofa neben dem Sofa").
    def self.noun_repeated?(noun, rest)
      rest.to_s.match?(/(?<![[:alpha:]])#{Regexp.escape(noun)}(e|en|n|s|es)?(?![[:alpha:]])/i)
    end

    def initialize(lexicon:, tails:, plural_cue: nil)
      @lexicon = lexicon
      @tails = tails
      @plural_cue = plural_cue || Grammar::PluralCue.default
    end

    # --- plural naturalness ---------------------------------------------------------------------------------------------
    # "plural_unnatural" when the gap is a plural of a low plural_affinity noun and the sentence has no explicit plural cue outside the gap, else nil.
    def plural_problem(gap, sentence_with_gap) = plural_cue.problem(gap, sentence_with_gap, lexicon)

    # --- adjectives ---------------------------------------------------------------------------------------------------
    def adjective_fits?(adjective, noun)
      lemma = adjective.lemma
      return false if AVOID.include?(lemma)
      if (allowed = self.class.allowed_adjectives(noun))
        return allowed.include?(lemma)
      end

      sem = noun.sem.first
      return false if CHILD_NOUNS.include?(noun.id) && ADULT_ONLY.include?(lemma)
      return false if SENIOR_NOUNS.include?(noun.id) && SENIOR_BLOCK.include?(lemma)
      return false if sem == "food" && COLOUR.include?(lemma)
      return false if SEM_BLOCK.fetch(lemma, []).intersect?(noun.sem) || PAIR_BLOCK.include?([ lemma, noun.id ])
      return false if TEMPERATURE_NOUNS.include?(noun.id) && TEMPERATURE_ADJ.include?(lemma)
      return false if NEGATIVE_NOUNS.include?(noun.id) && NEGATIVE_OK.exclude?(lemma)
      return false if PEOPLE_ONLY_ADJ.include?(lemma) && (noun.sem & %w[person role]).empty?

      allowed = case sem
      when "person", "role" then PERSON_OK.include?(lemma)
      when "abstract"
        if noun.plural_form?
          ABSTRACT_OK.include?(lemma)
        else
          MASS_ABSTRACT_OK.include?(lemma) || (MEASURABLE_MASS.include?(noun.id) && MEASURABLE_OK.include?(lemma))
        end
      when "nature" then NATURE_OK.include?(lemma)
      else true
      end
      return false unless allowed

      adjective.sem_fit.include?("any") ? SAFE_ANY.include?(lemma) : adjective.sem_fit.include?(sem)
    end

    # Frame gap adj_tone: "negative" (the gap names a trouble) takes only adjectives that make or intensify one; "positive" (the gap
    # names something liked) takes none that make it unpleasant.
    NEGATIVE_TONE = %w[schlecht stark schwer kalt hoch heftig extrem eisig dicht nass laut teuer gefährlich groß].freeze
    UNPLEASANT = %w[schlecht gefährlich langweilig hässlich kaputt].freeze

    def adjectives_for(noun, level:, banned: [])
      lexicon.adjectives.select do |a|
        Grammar::Data::CEFR.index(a.cefr) <= level && !banned.include?(a.lemma) && adjective_fits?(a, noun)
      end
    end

    # Reason string when the adjectives of a gap are implausible, else nil.
    def adjective_problem(gap)
      adjs = Array(gap["adj"])
      noun = gap["noun"] && lexicon.noun(gap["noun"])
      adjs.each do |lemma|
        a = lexicon.adjective(lemma)
        return "unknown_adjective:#{lemma}" unless a
        return "adjective_not_fitting:#{lemma}+#{gap['noun']}" if noun && !adjective_fits?(a, noun)
      end
      return nil if adjs.size < 2
      return "too_many_adjectives" if adjs.size > 2

      dims = adjs.map { |l| DIM_OF[l] }
      return "adjectives_clash:#{adjs.join('+')}" if dims.any?(&:nil?) || dims.uniq.size < 2 || STACKABLE.exclude?(dims.sort)

      nil
    end

    # --- determiners ---------------------------------------------------------------------------------------------------
    # frame: the Grammar::Frames::Frame. A bare plural needs a reason in German.
    def determiner_problem(gap, frame)
      det = gap["det"].is_a?(Hash) ? gap["det"]["type"] : gap["det"]
      return nil unless gap["type"] == "np"
      return "child_noun_outside_family_frame" if frame && CHILD_NOUNS.include?(gap["noun"]) && (frame.domains & CHILD_DOMAINS).empty?

      if det == "none" && gap["number"] == "pl" && gap["case"] != "nom" && gap["case"] != "gen"
        # a described bare plural is natural after any dative/accusative verb ("Wir helfen neuen Kollegen"); a plain one needs a reason
        ok = Array(gap["adj"]).any? || (frame && (frame.trigger["kind"] == "prep" || (frame.trigger["kind"] == "verb" && BARE_PLURAL_VERBS.include?(frame.trigger["id"]))))
        return "bare_plural_without_reason" unless ok
      end
      determiner_fit_problem(gap, det, frame)
    end

    # data/grammar/noun_fit.yaml: "jeder" is never generated (episodic sentences: "Im Kühlschrank liegt jede Zutat"), "mein" only with nouns one
    # has (people, belongings), kinship nouns without "dieser"/"ein" ("diese Schwester"), "kein" only as the object of a having/getting verb.
    def determiner_fit_problem(gap, det, frame)
      fit = self.class.noun_fit
      lemma = gap["det"].is_a?(Hash) ? gap["det"]["lemma"].to_s : ""
      noun = gap["noun"].to_s
      return "det_jeder" if det == "dem" && lemma == "jeder"
      return "det_possessive_not_for:#{noun}" if det == "poss" && fit["possessive"] && !Array(fit["possessive"]).include?(noun)
      if Array(fit["kinship"]).include?(noun)
        return "det_kinship:#{det}" if det == "indef" || (det == "dem" && lemma != "alle")
      end
      if det == "neg" && frame && fit["kein_verbs"]
        verb_ok = gap["case"] == "akk" && frame.trigger["kind"] != "prep" && Array(fit["kein_verbs"]).include?(frame.trigger["id"].to_s)
        return "det_kein_here" unless verb_ok
      end
      nil
    end

    # --- tails --------------------------------------------------------------------------------------------------------
    # Reason string when the number-cue tail of a sentence does not suit the gap noun, else nil.
    def tail_problem(gap, sentence_text, frame = nil)
      return nil unless gap["type"] == "np" && gap["noun"]

      noun = lexicon.noun(gap["noun"]) or return nil
      # no filler reason ("..., denn sie ist sehr nett") and the pronoun of a tail agrees with the gap noun in gender and number
      audit = TailAudit.problems(sentence_text, gap: gap, lexicon: lexicon).first || TailAudit.negation_problem(sentence_text, gap)
      return audit if audit
      avoided = MOCK_AVOID_TAILS.find { |t| sentence_text.include?(t) }
      return "tail_filler:#{avoided}" if avoided

      # a tail clause follows the gap: "Der Kollege kommt gerade aus ___." has no tail, "gerade" before the gap is not one
      after = sentence_text.include?("___") ? sentence_text.split("___", 2).last : sentence_text
      clause = tails.find_in(after) or return nil
      return "tail_filler:#{clause.pre}" if clause.generic? || MOCK_AVOID_TAILS.include?(clause.pre)
      return "tail_for_junior:#{clause.pre}" if EXPERIENCED_ONLY.include?(clause.pre) && JUNIOR_NOUNS.include?(noun.id)
      return "tail_not_for_#{noun.sem.first}:#{clause.pre}" unless clause.suits?(noun)
      if (fit = self.class.tail_rule_problem(clause.pre, noun))
        return fit
      end
      return "tail_for_bad_news:#{clause.pre}" if NEGATIVE_NOUNS.include?(noun.id) && !(clause.life_for?(noun) && frame && frame.domains.intersect?(LIFE_DOMAINS))
      return "tail_new_but_experienced:#{clause.pre}" if clause.pre == "neu hier" && ((Array(gap["adj"]) & ADULT_ONLY).any? || CHILD_NOUNS.include?(noun.id))
      return "tail_repeats_trait:#{clause.pre}" if clause.pre == "sehr nett" && Array(gap["adj"]).any? { |a| DIM_OF[a] == "trait" }
      return "tail_repeats_trait:#{clause.pre}" if clause.pre == "neu hier" && Array(gap["adj"]).include?("neu")
      return "tail_repeats_adjective:#{clause.pre}" if Array(gap["adj"]).any? { |a| a == clause.pre.split.last || clause.pre.split.include?(a) }

      nil
    end

    # Slot option filter for the Mock: keeps only tail options that suit the noun.
    def tail_option_ok?(option, gap, frame = nil)
      tail_problem(gap, option, frame).nil?
    end
  end
end
