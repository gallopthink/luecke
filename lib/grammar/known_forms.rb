module Grammar
  # Reverse index of every form of every lexicon/paradigm entry plus function words, folded.
  # Backs Inflector#known_form? (never forgive a real word as a typo, AC-63/64) and Inflector#analyze.
  # Scope is the lexicon + function words, NOT all of German (assumption A-3).
  class KnownForms
    Analysis = Struct.new(:lemma, :role, :surface, :facets, keyword_init: true)

    def initialize(inflector)
      @inflector = inflector
      @index = Hash.new { |h, k| h[k] = {} }
      build
      @index.default_proc = nil
      @index.each_value(&:freeze)
      @index.freeze
    end

    def known?(string)
      key = Content::TextNormalizer.fold(Content::TextNormalizer.strip_punctuation(string.to_s))
      @index.key?(key)
    end

    def size = @index.size

    # -> [Analysis]; unique by (lemma, facets)
    def analyze(string, hint_lemma: nil)
      key = Content::TextNormalizer.fold(Content::TextNormalizer.strip_punctuation(string.to_s))
      list = (@index[key] || {}).values
      list = list.select { |a| a.lemma == hint_lemma } if hint_lemma
      list
    end

    private

    def add(surface, lemma, role, facets)
      key = Content::TextNormalizer.fold(surface)
      slot = (@index[key] ||= {})
      uid = [ lemma, facets ]
      slot[uid] ||= Analysis.new(lemma: lemma, role: role, surface: surface, facets: facets)
    end

    def build
      p = @inflector.paradigms
      lex = @inflector.lexicon
      cases = Data::CASES
      cases.each do |c|
        Data::GNS.each do |gn|
          %w[def indef neg].each do |dt|
            p.article_forms(dt, c, gn).each { |f| add(f, p.article_lemma(dt), :det, [ { "word_class" => "art", "det_type" => dt, "case" => c, "gn" => gn } ]) }
          end
          p.possessive_lemmas.each do |l|
            p.possessive_forms(l, c, gn).each { |f| add(f, l, :det, [ { "word_class" => "art", "det_type" => "poss", "case" => c, "gn" => gn } ]) }
            p.pronoun(:possessive, l, c, gn).each { |f| add(f, l, :pron, [ { "word_class" => "pron", "pron_type" => "possessive", "case" => c, "gn" => gn } ]) }
          end
          p.demonstrative_lemmas.each do |l|
            p.demonstrative_forms(l, c, gn).each { |f| add(f, l, :det, [ { "word_class" => "art", "det_type" => "dem", "case" => c, "gn" => gn } ]) }
          end
          %w[relative demonstrative].each do |t|
            p.pronoun(t, gn, c).each { |f| add(f, "der", :pron, [ { "word_class" => "pron", "pron_type" => t, "case" => c, "gn" => gn } ]) }
          end
          lex.adjectives.each do |a|
            Data::DECLS.each do |decl|
              add(a.stem_for_ending + p.adj_ending(decl, c, gn), a.lemma, :adj, [ { "word_class" => "adj", "decl" => decl, "case" => c, "gn" => gn } ])
            end
          end
        end
        p.pronoun(:interrogative, "wer", c).each { |f| add(f, "wer", :pron, [ { "word_class" => "pron", "pron_type" => "interrogative", "case" => c } ]) }
        Data::INDEF_GROUPS.each do |l, group|
          (%w[einer keiner].include?(l) ? Data::GNS : [ nil ]).each do |gn|
            facet = { "word_class" => "pron", "pron_type" => "indefinite", "case" => c, "phenomenon" => group }
            facet["gn"] = gn if gn
            p.pronoun(:indefinite, l, c, gn).each { |f| add(f, l, :pron, [ facet ]) }
          end
        end
        Data::PERSONS.each do |person|
          p.pronoun(:personal, person, c).each { |f| add(f, p.pronoun(:personal, person, "nom").first, :pron, [ { "word_class" => "pron", "pron_type" => "personal", "case" => c, "person" => person } ]) }
          p.pronoun(:reflexive, person, c).each { |f| add(f, "sich", :pron, [ { "word_class" => "pron", "pron_type" => "reflexive", "case" => c, "person" => person } ]) }
        end
      end
      lex.adjectives.each do |a|
        add(a.lemma, a.lemma, :adj, [])
        add(a.stem_for_ending, a.lemma, :adj, [])
      end
      lex.nouns.each do |n|
        add(n.lemma, n.lemma, :noun, [])
        %w[sg pl].each do |num|
          next if num == "pl" && !n.plural_form?

          cases.each do |c|
            forms, facets = @inflector.noun_forms(n, c, num)
            forms.each { |f| add(f, n.lemma, :noun, facets) }
          rescue InflectionError
            next
          end
        end
        # the plural as written in the lexicon even in the dative (a typed bare plural is still a real word)
        add(n.plural, n.lemma, :noun, [ { "word_class" => "noun", "phenomenon" => "plural_formation", "plural_class" => n.plural_class } ]) if n.plural_form?
      end
      VerbForms.all.each do |surface, verb_form, person|
        facet = { "word_class" => "verb", "verb_form" => verb_form }
        facet["person"] = person if person
        add(surface, VerbForms::LEMMA, :verb, [ facet ])
      end
      lex.function_words.each { |w| add(w, w, :function, []) }
      lex.verbs.each { |v| add(v.lemma, v.lemma, :function, []) }
      lex.prepositions.each { |pr| add(pr.lemma, pr.lemma, :function, []) }
    end
  end
end
