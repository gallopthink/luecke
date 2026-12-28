module Grammar
  # SOURCE OF TRUTH for answer keys, chips, facets and rule-context tags (docs/02-architecture.md ADR-8).
  # Pure and deterministic: reads only paradigms, lexicon and taxonomy.
  class Inflector
    Token = Struct.new(:role, :lemma, :forms, :stem_len_fold, :facets, :chip, keyword_init: true) do
      # The word shown on the chip: plain nominative singular citation form of the gender (docs/data-formats.md "Chips").
      def chip_text = chip || lemma

      def to_info(index = nil)
        { "role" => role.to_s, "lemma" => lemma, "form" => forms.first, "stem_len_fold" => stem_len_fold, "facets" => facets.map(&:dup) }
      end
    end
    Inflected = Struct.new(:gap, :tokens, :variants, :chips, :facets, :trap, :head_lemma, keyword_init: true) do
      def answer = variants.first

      def token_info = tokens.map(&:to_info)
    end

    attr_reader :paradigms, :lexicon, :taxonomy

    def initialize(paradigms:, lexicon:, taxonomy:)
      @paradigms = paradigms
      @lexicon = lexicon
      @taxonomy = taxonomy
    end

    # gap: GapSpec or Hash. Raises Grammar::InflectionError for combinations that do not exist.
    def inflect(gap, trap: true)
      spec = GapSpec.parse(gap)
      inflected = build(spec)
      inflected.trap = compute_trap(spec, inflected) if trap
      inflected
    rescue GapSpec::Invalid => e
      raise InflectionError, e.message
    end

    # -> { codes: [...], by_token: { 0 => [codes], ... } }. Raises DataError if a facet resolves to no RC.
    def rc_codes(gap)
      inflected = gap.is_a?(Inflected) ? gap : inflect(gap, trap: false)
      codes = []
      by_token = {}
      inflected.tokens.each_with_index do |t, i|
        by_token[i] = t.facets.map { |f| @taxonomy.classify!(f) }.uniq
        by_token[i].each { |c| codes << c unless codes.include?(c) }
      end
      { codes: codes, by_token: by_token }
    end

    # Reverse lookup: [Analysis] for a typed token. hint_lemma narrows to one lemma.
    def analyze(string, hint_lemma: nil)
      known_forms.analyze(string, hint_lemma: hint_lemma)
    end

    def known_form?(string) = known_forms.known?(string)

    def known_forms = (@known_forms ||= KnownForms.new(self))

    # Noun surface forms for a case/number: [[forms], [facets]]. Public: KnownForms and the number cue index use it.
    def noun_forms(noun, kase, number)
      ov = noun.overrides["#{kase}_#{number}"]
      facets = []
      if number == "pl"
        raise InflectionError, "#{noun.lemma} has no plural" unless noun.plural_form?

        facets << { "word_class" => "noun", "phenomenon" => "plural_formation", "plural_class" => noun.plural_class }
        forms = ov ? Data.as_list(ov) : [ noun.plural ]
        if kase == "dat" && !ov
          rule = @paradigms.dat_pl_n
          if forms.none? { |f| rule["except_endings"].any? { |e| f.end_with?(e) } }
            forms = forms.map { |f| f + rule["add"] }
            facets << { "word_class" => "noun", "phenomenon" => "dat_pl_n" }
          end
        end
        return [ forms, facets ]
      end
      raise InflectionError, "#{noun.lemma} is plural only" if noun.plural_only

      if noun.n_decl
        return [ Data.as_list(ov || noun.lemma), facets ] if kase == "nom"

        forms = ov ? Data.as_list(ov) : n_decl_form(noun, kase)
        return [ forms, facets + [ { "word_class" => "noun", "phenomenon" => "n_declension", "case" => kase } ] ]
      end
      if kase == "gen"
        forms = ov ? Data.as_list(ov) : noun.gen_sg
        facets << { "word_class" => "noun", "phenomenon" => "gen_sg_s" } if %w[m n].include?(noun.gender)
        return [ forms, facets ]
      end
      [ Data.as_list(ov || noun.lemma), facets ]
    end

    # Common prefix length of two strings after folding.
    def self.common_prefix_fold(a, b)
      x = Content::TextNormalizer.fold(a)
      y = Content::TextNormalizer.fold(b)
      n = 0
      n += 1 while n < x.length && n < y.length && x[n] == y[n]
      n
    end

    # Length of the part of `form` that is not inflectional suffix (folded characters). A lemma-final -e counts
    # as part of the suffix zone when the form extends it (Kunde -> Kunden: stem "Kund", suffix "en").
    def self.stem_length(lemma, form)
      p = common_prefix_fold(lemma, form)
      lf = Content::TextNormalizer.fold(lemma)
      ff = Content::TextNormalizer.fold(form)
      p -= 1 if p == lf.length && lf.end_with?("e") && ff.length > p && p > 1
      p
    end

    private

    def n_decl_form(noun, kase)
      rule = @paradigms.n_declension
      return [ @paradigms.genitive_extra[noun.lemma] ] if kase == "gen" && @paradigms.genitive_extra[noun.lemma]

      [ noun.lemma + (noun.lemma.end_with?("e") ? rule["suffix_after_e"] : rule["suffix_otherwise"]) ]
    end

    def build(spec)
      return order_inflected(spec) if spec.order?
      return prep_inflected(spec) if spec.prep?

      tokens = if spec.verb? then verb_tokens(spec)
      elsif spec.np? then np_tokens(spec)
      else pron_tokens(spec)
      end
      variants = tokens.map(&:forms).reduce([ "" ]) { |acc, forms| acc.product(forms).map { |a, f| a.empty? ? f : "#{a} #{f}" } }.uniq
      chips = tokens.map(&:chip_text)
      Inflected.new(gap: spec, tokens: tokens, variants: variants, chips: chips, facets: tokens.flat_map(&:facets),
                    trap: false, head_lemma: spec.np? ? spec.noun : tokens.first.lemma)
    end

    # Word order: one token per word, the chip is the word itself (nothing to inflect, the order is the task). The rule-context facet sits on
    # the first word; alternative orders that are just as correct are extra answer variants.
    def order_inflected(spec)
      tokens = spec.words.each_with_index.map do |w, i|
        facets = i.zero? ? [ { "word_class" => "syntax", "phenomenon" => "wo_#{spec.order_kind}" } ] : []
        Token.new(role: :word, lemma: w, chip: w, forms: [ w ], stem_len_fold: Content::TextNormalizer.fold(w).length, facets: facets)
      end
      variants = ([ spec.words.join(" ") ] + spec.alts.map { |a| a.join(" ") }).uniq
      Inflected.new(gap: spec, tokens: tokens, variants: variants, chips: spec.words.dup, facets: tokens.flat_map(&:facets),
                    trap: false, head_lemma: "Satzbau")
    end

    # Choosing the preposition: the preposition token (no chip: choosing it is the task) carries the prep rule-context; the phrase after it is
    # inflected as usual (its article and ending keep their own rule-contexts), or fixed words (nach Hause, um acht Uhr). A contraction
    # (am, im, zum, ins ...) swallows the definite article: its token carries the article facet too, and the article gets no chip.
    def prep_inflected(spec)
      contraction = Data::CONTRACTIONS[spec.prep]
      facet = { "word_class" => "prep", "phenomenon" => "prep_#{spec.prep_kind}" }
      facet["case"] = spec.kase unless spec.kase.empty?
      rest = if spec.np
        np_spec = GapSpec.parse(spec.np.merge("type" => "np", "case" => spec.kase))
        list = np_tokens(np_spec)
        list = list.drop(1) if contraction && list.first&.role == :det
        list
      else
        gn = rest_gender(spec.rest)
        rest = spec.rest
        rest.each_with_index.map do |w, i|
          chip = rest_chip(w, gn)
          # an adjective the lexicon does not know ("einem fernen Land"): between a determiner or adjective and the noun its ending would
          # still show the case, so the chip is the bare stem like the rest (owner, 2026-12-28: "adjective is declined but shouldn't be")
          chip = adjective_stem(w) if chip == w && i.positive? && i < rest.size - 1 && rest.last.match?(/\A[[:upper:]]/) && w.match?(/\A[[:lower:]]/)
          Token.new(role: :word, lemma: w, chip: chip, forms: [ w ], stem_len_fold: Content::TextNormalizer.fold(w).length, facets: [])
        end
      end
      facets = [ facet ]
      if contraction && spec.np
        noun = @lexicon.noun(spec.np["noun"]) or raise InflectionError, "unknown noun #{spec.np['noun'].inspect}"
        gn = spec.np["number"].to_s == "pl" ? "pl" : noun.gender
        raise InflectionError, "#{spec.prep} needs a masculine or neuter noun" if %w[am im zum beim vom].include?(spec.prep) && !%w[m n].include?(gn)
        raise InflectionError, "zur needs a feminine noun" if spec.prep == "zur" && gn != "f"
        raise InflectionError, "#{spec.prep} needs a neuter noun" if %w[ins ans aufs].include?(spec.prep) && gn != "n"
        facets << { "word_class" => "art", "det_type" => "def", "case" => spec.kase, "gn" => gn }
      end
      lemma = contraction ? contraction[0] : spec.prep
      prep_token = Token.new(role: :prep, lemma: lemma, chip: nil, forms: [ spec.prep ], stem_len_fold: Content::TextNormalizer.fold(spec.prep).length, facets: facets)
      tokens = [ prep_token ] + rest
      variants = tokens.map(&:forms).reduce([ "" ]) { |acc, forms| acc.product(forms).map { |a, f| a.empty? ? f : "#{a} #{f}" } }
      variants = (variants + spec.alts).uniq
      head = spec.np ? spec.np["noun"].to_s : (spec.rest.last || spec.prep)
      chips = rest.map(&:chip_text)
      chips = [ spec.prep.start_with?("wo") ? "wo-" : "da-" ] if chips.empty? # da-/wo-words: one hint chip, the preposition is the task
      Inflected.new(gap: spec, tokens: tokens, variants: variants, chips: chips, facets: tokens.flat_map(&:facets),
                    trap: false, head_lemma: head)
    end

    # Fixed words after a preposition ("auf meinen Sohn"): a determiner's chip is its plain form, as everywhere (A-37: the nominative
    # singular of the noun's gender, "mein"), never the declined one, so the case is part of the task and the chip gives nothing away
    # (owner, 2026-12-19: "sometimes the determiner is declined, sometimes not, let's keep it not declined").
    DEF_ART = %w[der die das dem den des].freeze
    EIN_WORDS = %w[ein kein mein dein sein ihr unser euer].freeze
    DER_WORDS = %w[dies jed jen manch welch solch].freeze

    NOT_ADJ_STEM = %w[beiden beide vielen viele wenigen wenige meisten meiste sieben sechzehn siebzehn mehreren mehrere einigen einige
                      allen alle selben gleichen].freeze

    def adjective_stem(word)
      return word if NOT_ADJ_STEM.include?(word.downcase)

      stem = word.sub(/(em|en|er|es|e)\z/, "")
      stem.length >= 3 ? stem : word
    end

    def rest_chip(word, gn)
      w = word.to_s
      low = w.downcase
      cap = ->(x) { w.match?(/\A[[:upper:]]/) ? x.capitalize : x }
      if DEF_ART.include?(low)
        art = { "m" => "der", "f" => "die", "n" => "das", "pl" => "die" }[gn]
        return art ? cap.call(art) : w
      end
      if low.match?(/\Aeu(e)?r(e|en|em|er|es)?\z/)
        out = { "m" => "euer", "n" => "euer", "f" => "eure", "pl" => "eure" }[gn]
        return out ? cap.call(out) : w
      end
      if (stem = EIN_WORDS.find { |st| low.match?(/\A#{st}(e|en|em|er|es)?\z/) })
        ending = { "m" => "", "n" => "", "f" => "e", "pl" => "e" }[gn]
        return ending ? cap.call("#{stem}#{ending}") : w
      end
      if (stem = DER_WORDS.find { |st| low.match?(/\A#{st}(e|en|em|er|es)\z/) })
        ending = { "m" => "er", "n" => "es", "f" => "e", "pl" => "e" }[gn]
        return ending ? cap.call("#{stem}#{ending}") : w
      end
      # a pronoun, a noun or an adjective as its base form: "außer dir", "wegen meines Bruders", "während des gesamten Weges" would
      # otherwise show the case in the chips (owner, 2026-12-20: "you already conjugate the determinant in dativ for mit")
      return PERSONAL_BASE[w] if PERSONAL_BASE.key?(w)
      return noun_base(w) if w.match?(/\A[[:upper:]]/)

      adj_stem = low.sub(/(e|en|em|er|es)\z/, "")
      return adj_stem if adj_stem != low && @lexicon.adjective(adj_stem)

      w
    end

    NOT_ADJ = %w[sieben sechzehn siebzehn achtzehn neunzehn zwanzig dreißig vierzig fünfzig sechzig siebzig achtzig neunzig hundert
                 tausend mehreren einigen wenigen vielen anderen allen beiden].freeze

    PERSONAL_BASE = { "mir" => "ich", "mich" => "ich", "dir" => "du", "dich" => "du", "ihm" => "er", "ihn" => "er", "uns" => "wir",
                      "euch" => "ihr", "ihnen" => "sie", "Ihnen" => "Sie" }.freeze

    # Bruders -> Bruder, Kindern -> Kinder (the nominative plural), Kollegen -> Kollege
    def noun_base(w)
      return w if @lexicon.noun(w)

      @plural_index ||= @lexicon.nouns.each_with_object({}) { |n, h| h[n.plural] ||= n if n.plural.present? }
      return w if @plural_index[w]
      return w.delete_suffix("n") if w.end_with?("n") && @plural_index[w.delete_suffix("n")]

      [ w.sub(/es\z/, ""), w.sub(/s\z/, ""), w.sub(/en\z/, ""), w.sub(/n\z/, "") ].each do |stem|
        return stem if stem != w && @lexicon.noun(stem)
      end
      w
    end

    # gender (or "pl") of the noun at the end of fixed words, nil when unknown
    def rest_gender(words)
      noun = words.to_a.reverse.find { |x| x.to_s.match?(/\A[[:upper:]]/) } or return nil
      if (n = @lexicon.noun(noun))
        return n.gender
      end
      @plural_index ||= @lexicon.nouns.each_with_object({}) { |n, h| h[n.plural] ||= n if n.plural.present? }
      return "pl" if @plural_index[noun] || @plural_index[noun.sub(/n\z/, "")]

      stem = [ noun.sub(/(es|s)\z/, ""), noun.sub(/(en|n)\z/, "") ].find { |x| @lexicon.noun(x) }
      stem && @lexicon.noun(stem).gender
    end

    # werden: one token; the chip is the infinitive (it gives no form away), the facets carry the verb form for the rule-context.
    def verb_tokens(spec)
      form = VerbForms.form(spec.verb_form, spec.person) or raise InflectionError, "no werden form for #{spec.to_h}"
      facet = { "word_class" => "verb", "verb_form" => spec.verb_form }
      facet["person"] = spec.person if spec.person
      [ Token.new(role: :verb, lemma: VerbForms::LEMMA, chip: VerbForms::LEMMA, forms: [ form ], stem_len_fold: [ form.length - 2, 1 ].max, facets: [ facet ]) ]
    end

    def np_tokens(spec)
      noun = @lexicon.noun(spec.noun) or raise InflectionError, "unknown noun #{spec.noun.inspect}"
      pl = spec.number == "pl"
      gn = pl ? "pl" : noun.gender
      raise InflectionError, "#{noun.lemma} is singular only" if pl && noun.singular_only
      raise InflectionError, "det none needs a plural or a singular-only noun" if spec.det_type == "none" && !(pl || noun.singular_only)

      tokens = []
      det = det_forms(spec, gn, noun.gender)
      if det
        forms, lemma, chip = det
        tokens << Token.new(role: :det, lemma: lemma, chip: chip, forms: forms, stem_len_fold: self.class.common_prefix_fold(lemma, forms.first),
                            facets: [ { "word_class" => "art", "det_type" => spec.det_type, "case" => spec.kase, "gn" => gn } ])
      end
      decl = @paradigms.adjective_decl_after(spec.det_type)
      spec.adj.each do |a|
        adj = @lexicon.adjective(a) or raise InflectionError, "unknown adjective #{a.inspect}"
        form = adj.stem_for_ending + @paradigms.adj_ending(decl, spec.kase, gn)
        tokens << Token.new(role: :adj, lemma: a, forms: [ form ], stem_len_fold: Content::TextNormalizer.fold(adj.stem_for_ending).length,
                            facets: [ { "word_class" => "adj", "decl" => decl, "case" => spec.kase, "gn" => gn } ])
      end
      forms, facets = noun_forms(noun, spec.kase, spec.number)
      tokens << Token.new(role: :noun, lemma: noun.lemma, forms: forms, stem_len_fold: self.class.stem_length(noun.lemma, forms.first), facets: facets)
      tokens
    end

    # -> [forms, chip lemma] or nil (zero article)
    def det_forms(spec, gn, noun_gender)
      case spec.det_type
      when "none" then nil
      when "def", "indef", "neg"
        forms = @paradigms.article_forms(spec.det_type, spec.kase, gn)
        raise InflectionError, "no #{spec.det_type} article for #{spec.kase}/#{gn}" if forms.empty?

        [ forms, @paradigms.article_lemma(spec.det_type), det_chip(spec, noun_gender) ]
      when "poss"
        raise InflectionError, "unknown possessive #{spec.det_lemma}" unless @paradigms.possessive_lemmas.include?(spec.det_lemma)

        [ @paradigms.possessive_forms(spec.det_lemma, spec.kase, gn), spec.det_lemma, det_chip(spec, noun_gender) ]
      when "dem"
        forms = @paradigms.demonstrative_forms(spec.det_lemma, spec.kase, gn)
        raise InflectionError, "#{spec.det_lemma} not allowed with #{gn}" if forms.empty?

        [ forms, spec.det_lemma, det_chip(spec, noun_gender) ]
      end
    end

    # Chip of a determiner: ALWAYS the plain nominative singular form of the noun's own gender (der/die/das, ein/eine/ein,
    # kein/keine/kein, mein/meine/mein, dieser/diese/dieses ...), whatever case and number the gap needs. Owner decision A-37.
    #
    # Exception: in a plural gap the negation and possessive chips are the bare lemma (kein, mein): "keine"/"meine" would give the plural
    # ending away, and for a feminine noun it is also the singular form.
    def det_chip(spec, gender)
      pr = @paradigms
      # demonstratives (jeder, dieser, welcher, jener) show the ending-free base "jede/diese/welche/jene", never the gendered "-r"
      return spec.det_lemma.sub(/er\z/, "e") if spec.det_type == "dem" && spec.det_lemma.to_s.end_with?("er")
      return pr.article_lemma("neg") if spec.det_type == "neg" && spec.plural?
      return spec.det_lemma if spec.det_type == "poss" && spec.plural? && spec.det_lemma

      forms = case spec.det_type
      when "def", "indef", "neg" then pr.article_forms(spec.det_type, "nom", gender)
      when "poss" then pr.possessive_forms(spec.det_lemma, "nom", gender)
      when "dem" then pr.demonstrative_forms(spec.det_lemma, "nom", gender)
      end
      forms&.first || spec.det_lemma || pr.article_lemma(spec.det_type) # e.g. plural-only "alle"
    end

    # Personal and reflexive pronoun chips (owner decision A-38): the NOMINATIVE personal pronoun of the gap form's own person
    # (mich/mir -> ich, dich/dir -> du, ihn/ihm/sich(3sg_m) -> er, ... uns -> wir, euch -> ihr, sich(formal) -> Sie), never "sich".
    # Pronoun chip: nominative singular form of the antecedent's/referent's gender (plural referent: nominative plural).
    def pron_chip(type, gn, fallback)
      @paradigms.pronoun(type, gn, "nom").first || fallback
    end

    def pron_tokens(spec)
      kase = spec.kase
      forms, chip, facet = case spec.pron_type
      when "personal"
        [ @paradigms.pronoun(:personal, spec.person, kase), @paradigms.pronoun(:personal, spec.person, "nom").first,
          { "word_class" => "pron", "pron_type" => "personal", "case" => kase, "person" => spec.person } ]
      when "reflexive"
        [ @paradigms.pronoun(:reflexive, spec.person, kase), @paradigms.pronoun(:personal, spec.person, "nom").first,
          { "word_class" => "pron", "pron_type" => "reflexive", "case" => kase, "person" => spec.person } ]
      when "relative"
        [ @paradigms.pronoun(:relative, spec.gn, kase), pron_chip(:relative, spec.gn, "der"), { "word_class" => "pron", "pron_type" => "relative", "case" => kase, "gn" => spec.gn } ]
      when "demonstrative"
        [ @paradigms.pronoun(:demonstrative, spec.gn, kase), pron_chip(:demonstrative, spec.gn, "der"), { "word_class" => "pron", "pron_type" => "demonstrative", "case" => kase, "gn" => spec.gn } ]
      when "possessive"
        [ @paradigms.pronoun(:possessive, spec.lemma, kase, spec.gn), @paradigms.possessive_forms(spec.lemma, "nom", spec.gn).first || spec.lemma,
          { "word_class" => "pron", "pron_type" => "possessive", "case" => kase, "gn" => spec.gn } ]
      when "interrogative"
        [ @paradigms.pronoun(:interrogative, "wer", kase), "wer", { "word_class" => "pron", "pron_type" => "interrogative", "case" => kase } ]
      when "indefinite"
        # einer / keiner: the chip is the bare article word (ein, kein), like "mein" for the possessive. The nominative form would give the answer away.
        gendered = %w[einer keiner].include?(spec.lemma)
        facet = { "word_class" => "pron", "pron_type" => "indefinite", "case" => kase, "phenomenon" => Data::INDEF_GROUPS.fetch(spec.lemma) }
        facet["gn"] = spec.gn if gendered
        [ @paradigms.pronoun(:indefinite, spec.lemma, kase, spec.gn), gendered ? spec.lemma.delete_suffix("er") : spec.lemma, facet ]
      end
      raise InflectionError, "no #{spec.pron_type} pronoun form for #{spec.to_h}" if forms.nil? || forms.empty? || chip.nil?

      # The reflexive keeps the lemma "sich" (engine/analysis key); its chip is the subject's nominative personal pronoun (A-38).
      lemma = if %w[possessive indefinite].include?(spec.pron_type) then spec.lemma
      elsif spec.pron_type == "interrogative" then "wer"
      elsif spec.pron_type == "reflexive" then "sich"
      elsif %w[relative demonstrative].include?(spec.pron_type) then "der"
      else chip
      end
      [ Token.new(role: :pron, lemma: lemma, chip: chip, forms: forms, stem_len_fold: self.class.common_prefix_fold(lemma, forms.first), facets: [ facet ]) ]
    end

    # docs/02-architecture.md 6.4: n-declension noun in an oblique case, umlaut plural class, or the same answer for >= 2 cases.
    def compute_trap(spec, inflected)
      return false if spec.verb? || spec.order? || spec.prep?

      return true if spec.np? && inflected.tokens.last.facets.any? { |f| f["phenomenon"] == "n_declension" }
      return true if spec.plural? && %w[umlaut_e umlaut_er umlaut].include?(inflected.tokens.last.facets.first&.fetch("plural_class", nil))

      own = inflected.variants.first
      (Data::CASES - [ spec.kase ]).any? do |other|
        build(spec.with(case: other)).variants.include?(own)
      rescue InflectionError, GapSpec::Invalid
        false
      end
    end
  end
end
