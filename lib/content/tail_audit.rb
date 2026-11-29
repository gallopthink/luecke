module Content
  # Would a clause after the gap make sense? Pure text rules, shared by the Mock validator (Plausibility), the data sweep tests and the offline audit.
  #
  #  * a "denn/weil/obwohl/aber/da" clause whose whole predicate is a bland evaluative adjective ("denn sie ist sehr nett", "weil er nicht teuer ist")
  #    gives no real reason: there must be a concrete logical relation (cause, consequence, contrast, time) or no second clause at all;
  #  * a pronoun in a clause after the gap ("denn sie sind ...", ", der ... ist") must agree in gender and number with the gap noun it refers back to.
  module TailAudit
    CONJ = %w[denn weil obwohl aber da und].freeze
    # evaluative adjectives that say nothing about a cause when they are the entire predicate
    BLAND = %w[nett freundlich wichtig teuer günstig billig schön gut praktisch bequem nützlich lustig witzig interessant einfach spannend lecker toll
               super hübsch sympathisch normal bekannt schnell gemütlich beliebt hilfreich modern langweilig].freeze
    # words that may surround the bland adjective without adding content
    FILLER = %w[er sie es das dies ist sind wird werden war waren sehr so ganz ziemlich echt wirklich nicht nie immer auch zu viel total richtig schon
                oft manchmal ein bisschen für uns mir uns allen gar kein doch eben ja halt nur noch] .freeze
    CLAUSE = /,\s*(#{CONJ.join('|')})\s+([^,.!?;]+)/
    REL = /\A(der|die|das)\z/
    SG_FORMS = %w[ist hat wird arbeitet gefällt kommt braucht funktioniert].freeze
    PL_FORMS = %w[sind haben werden arbeiten gefallen kommen brauchen funktionieren].freeze
    PRONOUN_FOR = { "m" => "er", "f" => "sie", "n" => "es", "pl" => "sie" }.freeze
    REL_FOR = { "m" => "der", "f" => "die", "n" => "das", "pl" => "die" }.freeze

    module_function

    # clause texts introduced by a conjunction after a comma: [[conj, "sie ist sehr nett"], ...]
    def clauses(sentence) = sentence.to_s.scan(CLAUSE).map { |conj, rest| [ conj, rest.strip ] }

    def bland_clause?(clause)
      words = clause.downcase.split
      adjs = words & BLAND
      adjs.any? && (words - BLAND - FILLER).empty?
    end

    # "tail_bland_reason:denn sie ist sehr nett" for the first causal/concessive clause that is only a bland adjective, else nil
    def bland_problem(sentence)
      clauses(sentence).each do |conj, rest|
        next if conj == "und"

        return "tail_bland_reason:#{conj} #{rest}" if bland_clause?(rest)
      end
      nil
    end

    # Pronoun/antecedent agreement for the clause that follows the gap. gender: "m"|"f"|"n"|"pl" of the gap noun as it stands in the sentence.
    def agreement_problem(sentence_with_gap, gn)
      text = sentence_with_gap.to_s
      after = text.include?("___") ? text.split("___", 2)[1].to_s : text # a bare tail option (", die ... ist,") has no gap
      return nil if after.empty? || gn.nil?

      # relative pronoun right behind the gap: "___, die groß ist"
      if (m = after.match(/\A\s*,\s*(der|die|das)\b/)) && m[1] != REL_FOR[gn]
        return "relative_mismatch:#{m[1]}/#{gn}"
      end
      clauses(after).each do |conj, rest|
        next if conj == "und"

        words = rest.split
        pron = words.first
        next unless %w[er sie es].include?(pron)

        want = PRONOUN_FOR[gn]
        return "pronoun_mismatch:#{pron}/#{gn}" if pron != want
        next unless pron == "sie"

        plural = (words & PL_FORMS).any? ? true : ((words & SG_FORMS).any? ? false : nil)
        next if plural.nil?
        return "number_mismatch:sie #{plural ? 'pl' : 'sg'}/#{gn}" if plural != (gn == "pl")
      end
      nil
    end

    def gender_of(lexicon, gap)
      return nil unless gap["type"] == "np" && gap["noun"]

      gap["number"] == "pl" ? "pl" : lexicon.noun(gap["noun"])&.gender
    end

    def problems(sentence_with_gap, gap:, lexicon:)
      [ bland_problem(sentence_with_gap), agreement_problem(sentence_with_gap, gender_of(lexicon, gap)) ].compact
    end

    # A negated noun with a relative clause that praises it ("keiner Entwicklerinnen, die sehr nett sind", "keinen Stuhl, der sehr schön ist") says
    # nothing sensible: the generic property tails only suit a noun that exists.
    POSITIVE_TAIL = /\b(?:#{BLAND.join('|')})\b|viel Erfahrung|schon lange im Team|neu hier|gut organisiert|gut\b|noch offen|bald fertig/
    # "kein witziger Spieleabend" after a neutral sentence: negating a noun that carries an adjective only makes sense when the context says why
    # (a disappointment, a contrast). Without such a cue the combination is rejected (owner report 2026-10: far too many "kein ..." exercises).
    NEGATION_CUE = /\b(?:leider|schade|nicht|nie|niemals|kaum|ohne|aber|sondern|doch|trotzdem|dabei|fehlt|fehlen|gibt|ärgerlich|enttäuschend)\b/i
    def negated_adjective_problem(sentence_with_gap, gap)
      det = gap.is_a?(Hash) ? gap["det"] : nil
      return nil unless det.is_a?(Hash) && det["type"] == "neg" && Array(gap["adj"]).any?
      return nil if sentence_with_gap.to_s.match?(NEGATION_CUE)

      "negated_adjective_without_cue"
    end

    def negation_problem(sentence_with_gap, gap)
      det = gap.is_a?(Hash) ? gap["det"] : nil
      return nil unless det.is_a?(Hash) && det["type"] == "neg"
      return negated_adjective_problem(sentence_with_gap, gap) if Array(gap["adj"]).any? && negated_adjective_problem(sentence_with_gap, gap)

      text = sentence_with_gap.to_s
      after = text.include?("___") ? text.split("___", 2)[1].to_s : text # a bare tail option (", die ... sind") has no gap
      m = after.match(/\A\s*,\s*(?:der|die|das)\b([^,.!?;]*)/)
      m && m[1].match?(POSITIVE_TAIL) ? "negated_noun_with_praising_relative:#{m[1].strip}" : nil
    end
  end
end
