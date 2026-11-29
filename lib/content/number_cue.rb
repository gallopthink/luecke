module Content
  # Number-reading check (docs/data-formats.md section 10.2, architecture 13.1): which grammatical numbers does the
  # sentence OUTSIDE the gap admit for the gap noun? The positional algorithm mirrors script/grammar/numcheck.py;
  # data/grammar/number_test_cases.yaml is the shared fixture. Pure.
  class NumberCue
    Result = Struct.new(:admitted, :cues, :problems, keyword_init: true)
    Check = Struct.new(:ok, :admitted, :cues, :problems, :errors, keyword_init: true) do
      def ok? = ok
    end

    SUBCONJ = %w[dass weil wenn ob damit obwohl sobald nachdem bevor da falls sodass bis seit sofern während].to_set.freeze
    SG_DET = %w[der dem des das ein einen einem eines kein keinen keinem mein meinen meinem unser unseren unserem dein deinen deinem
                sein seinen seinem jeder jeden jedem dieser dieses diesem diesen].to_set.freeze
    PL_DET = %w[viele vielen alle allen einige einigen mehrere mehreren wenige wenigen zwei drei vier fünf beide beiden zahlreiche etliche].to_set.freeze
    VFINAL_CONJ = %w[weil da sodass dass wenn obwohl damit].to_set.freeze
    REL_AFTER_GAP_DET = %w[der die das den dem denen deren].freeze
    CLEAN = /[„“”"'()–—:;?!.]/

    class << self
      def default
        current = Grammar::Registry.current
        @default = new(current) unless @default && @default_registry.equal?(current)
        @default_registry = current
        @default
      end

      # Set of admitted numbers ("sg"/"pl") for the registry's data. gender: m|f|n|pl or nil (unknown).
      def admits(sentence_outside_gap, case:, gender: nil)
        default.admits(sentence_outside_gap, case: binding.local_variable_get(:case), gender: gender)
      end

      def check(sentence, case:, number:, gender: nil, declared: nil)
        default.check(sentence, case: binding.local_variable_get(:case), number: number, gender: gender, declared: declared)
      end
    end

    def initialize(registry)
      @cues = registry.number_cues
      @inflector = registry.inflector
      @lexicon = registry.lexicon
      @pers_values = @cues.personal.values.to_set
      @rel_values = @cues.relative.values.to_set
    end

    def admits(sentence, case:, gender: nil)
      analyze(sentence, case: binding.local_variable_get(:case), gender: gender).admitted
    end

    def check(sentence, case:, number:, gender: nil, declared: nil)
      res = analyze(sentence, case: binding.local_variable_get(:case), gender: gender)
      errors = res.problems.dup
      errors << "admitted numbers #{res.admitted.to_a.sort} != [#{number}] (cues #{res.cues})" unless res.admitted == Set[number]
      if declared && declared["kind"] != "fixed" && declared[:kind] != "fixed"
        text = declared["text"] || declared[:text]
        forces = declared["forces"] || declared[:forces]
        errors << "declared cue #{declared} not found among detected #{res.cues}" unless res.cues.any? { |c| c[1] == text && c[2] == forces }
      end
      Check.new(ok: errors.empty?, admitted: res.admitted, cues: res.cues, problems: res.problems, errors: errors)
    end

    # -> Result(admitted: Set, cues: [[kind, text, number]], problems: [String])
    def analyze(sentence, case:, gender: nil)
      kase = binding.local_variable_get(:case)
      toks = tokenize(sentence)
      segs = segments(toks)
      gi = segs.index { |s| s.include?("___") } or raise ArgumentError, "sentence has no ___: #{sentence.inspect}"
      seg = segs[gi]
      gpos = seg.index("___")
      cues = []
      problems = []
      prev = seg[0...gpos].map(&:downcase)

      adjacent_cue(prev, cues)
      cues << [ "quantifier", seg[gpos + 1].downcase, "pl" ] if kase == "akk" && gpos + 1 < seg.size && %w[alle beide].include?(seg[gpos + 1].downcase)
      subject_agreement(seg, gi, cues) if kase == "nom"
      clause_after(segs, gi, seg, gpos, gender, cues, problems) if gi + 1 < segs.size && !segs[gi + 1].empty?

      forces = cues.map { |c| c[2] }.uniq
      admitted = if forces.size == 1 then Set[forces.first]
      elsif forces.empty? then Set["sg", "pl"]
      else Set.new
      end
      Result.new(admitted: admitted, cues: cues, problems: problems)
    end

    private

    CONTRACTIONS = %w[im am zum zur beim vom ins ans aufs ums fürs].freeze

    def leading_pp?(seg, j)
      first = seg[0].to_s.downcase
      return false unless prep_words.include?(first) || CONTRACTIONS.include?(first)

      seg[0...j].none? { |t| t.match?(/\A[[:lower:]]/) && finite_candidate?(t) }
    end

    def finite_candidate?(token) = @cues.respond_to?(:finite_forms) ? @cues.finite_forms.include?(token.downcase) : false

    def prep_words = (@prep_words ||= @lexicon.prepositions.map { |p| p.lemma.downcase }.to_set)

    def adjacent_cue(prev, cues)
      return if prev.empty?

      p1 = prev[-1]
      p2 = prev.size > 1 ? prev[-2..].join(" ") : ""
      if p2 == "ein paar"
        cues << [ "quantifier", "ein paar", "pl" ]
      elsif @cues.coordination_pl.include?(p1)
        cues << [ "coordination", p1, "pl" ]
      else
        %w[sg pl].each do |n|
          if @cues.numerals[n].include?(p1)
            cues << [ "numeral", p1, n ]
            break
          elsif @cues.quantifiers[n].include?(p1)
            cues << [ "quantifier", p1, n ]
            break
          end
        end
      end
    end

    def subject_agreement(seg, gi, cues)
      sub = !seg.empty? && (SUBCONJ.include?(seg[0].downcase) || (gi > 0 && REL_AFTER_GAP_DET.include?(seg[0].downcase)))
      v = finite(seg.reject { |t| t == "___" }, sub)
      cues << [ "verb_agreement", v.downcase, verb_number(v) ] if v
    end

    def clause_after(segs, gi, seg, gpos, gender, cues, problems)
      t = segs[gi + 1]
      t0 = t[0].downcase
      lead = nil
      rest = t
      if @cues.conjunctions.include?(t0) && t.size > 1
        lead = t0
        rest = t[1..]
      end
      p = rest[0].downcase
      kind = if lead.nil? && @rel_values.include?(p) then :rel
      elsif @pers_values.include?(p) then :per
      end
      return unless kind

      vfinal = kind == :rel || VFINAL_CONJ.include?(lead)
      v = finite(rest[1..], vfinal)
      return unless v

      num = verb_number(v)
      pg = { "der" => "m", "das" => "n", "er" => "m", "es" => "n" }[p]
      ok = true
      if num == "sg"
        pg = "f" if %w[die sie].include?(p)
        ok = false if gender && gender != pg
        ok = false if pg.nil?
      else
        ok = false unless %w[die sie].include?(p)
        ok = false if gender && gender != "pl"
      end
      unless ok
        problems << "tail pronoun '#{p}' + '#{v}' does not agree with gap noun gender #{gender.inspect}"
        return
      end
      if kind == :per && seg.each_with_index.any? { |x, i| x == p || (i == 0 && x.downcase == p) }
        problems << "pronoun '#{p}' also occurs in the gap clause (unclear reference)"
      end
      after = seg[(gpos + 1)..].select { |x| upper?(x) }
      problems << "noun after the gap before the relative clause: #{after}" if after.any? && kind == :rel
      target = num == "pl" ? [ "pl", "pl" ] : [ pg, "sg" ]
      seg.each_with_index do |x, j|
        next if x == "___" || !upper?(x)
        next if j.zero? && prep_words.include?(x.downcase) # "Wegen ___" opens the sentence: not the dative plural of "Weg"
        next if j.between?(1, 3) && leading_pp?(seg, j) # "Im Herbst wählen wir ___, der ...": a noun inside the opening adverbial is no antecedent

        readings = noun_index[x] || Set.new
        before = j > 0 ? seg[j - 1].downcase : ""
        if SG_DET.include?(before)
          sg = readings.select { |r| r[1] == "sg" }
          readings = sg.empty? ? readings : sg.to_set
        elsif PL_DET.include?(before)
          pl = readings.select { |r| r[1] == "pl" }
          readings = pl.empty? ? readings : pl.to_set
        end
        readings.each { |g2, n2| problems << "competing antecedent '#{x}' (#{g2},#{n2})" if [ g2, n2 ] == target }
      end
      cues << [ "antecedent", v.downcase, num ]
    end

    def upper?(token) = token.match?(/\A\p{Lu}/)

    def tokenize(sentence)
      parts = sentence.gsub("___", " ___ ").split(/(?<=[.!?])\s+/)
      k = parts.index { |p| p.include?("___") }
      clean = ->(t) { t.gsub(CLEAN, " ").gsub(",", " , ").split }
      toks = clean.call(k ? parts[k] : sentence)
      if k && k + 1 < parts.size && !toks[toks.index("___")..].include?(",")
        nxt = clean.call(parts[k + 1])
        toks = toks + [ "," ] + nxt if nxt.any? && @pers_values.include?(nxt[0].downcase)
      end
      toks
    end

    def segments(toks)
      segs = [ [] ]
      toks.each { |t| t == "," ? segs << [] : segs.last << t }
      segs
    end

    # The finite verb taken from a clause: first listed verb (V2) or last (verb-final).
    def finite(tokens, verb_final)
      c = tokens.each_with_index.select { |t, i| verb_number(t) && (t.match?(/\A\p{Ll}/) || i == 0) }
      return nil if c.empty?

      (verb_final ? c.last : c.first).first
    end

    def verb_number(token) = @cues.verb_number(token)

    # surface form -> Set of [gender, number], from the lexicon (all cases, dative plural -n included)
    def noun_index
      @noun_index ||= begin
        idx = Hash.new { |h, k| h[k] = Set.new }
        @lexicon.nouns.each do |n|
          %w[sg pl].each do |num|
            next if num == "pl" && !n.plural_form?

            CASES.each do |kase|
              forms, = @inflector.noun_forms(n, kase, num)
              forms.each { |f| idx[f] << [ num == "pl" ? "pl" : n.gender, num ] }
            rescue Grammar::InflectionError
              next
            end
          end
        end
        idx.default_proc = nil
        idx
      end
    end

    CASES = Grammar::Data::CASES.freeze
  end
end
