module Grammar
  # `rake grammar:check`: loads every data file and runs the cross-reference and coverage checks of
  # docs/data-formats.md section 11. Collects ALL errors; warnings never fail the run.
  class Check
    Report = Struct.new(:errors, :warnings, :info, keyword_init: true) do
      def ok? = errors.empty?
    end

    CEFR = Data::CEFR

    def self.run(dir: nil) = new(dir: dir).run

    def initialize(dir: nil)
      @dir = dir
      @errors = []
      @warnings = []
      @info = []
    end

    def run
      @r = begin
        Registry.new(dir: @dir)
      rescue DataError => e
        @errors.concat(e.errors)
        return report
      end
      cross_references
      decision_table
      rule_cards
      seeds
      frames
      a1_texts
      report
    end

    private

    def report = Report.new(errors: @errors, warnings: @warnings, info: @info)

    def err(where, msg) = @errors << "#{where}: #{msg}"

    def warn_(where, msg) = @warnings << "#{where}: #{msg}"

    def lvl(c) = CEFR.index(c)

    # 1. ids referenced exist --------------------------------------------------------------------
    def cross_references
      tax = @r.taxonomy
      @r.lexicon.nouns.each do |n|
        n.domains.each { |d| err("lexicon #{n.id}", "unknown domain #{d}") unless @r.topics.domain(d) }
      end
      @r.lexicon.adjectives.each do |a|
        a.domains.each { |d| err("lexicon adjective #{a.lemma}", "unknown domain #{d}") unless @r.topics.domain(d) }
      end
      tax.rules.each { |rule| err("taxonomy rule #{rule.id}", "rulecard #{rule.rulecard} missing") unless @r.rule_cards.find(rule.rulecard) }
      @r.rule_cards.rule_context_cards.each { |c| err("rulecards #{c.id}", "no rule uses this card") unless tax.rules.any? { |rule| rule.rulecard == c.id } }
      @r.frames.all.each do |f|
        f.domains.each { |d| err("frame #{f.id}", "unknown domain #{d}") unless @r.topics.domain(d) }
        t = f.trigger
        err("frame #{f.id}", "unknown verb #{t['id']}") if t["kind"] == "verb" && !@r.lexicon.verb(t["id"])
        err("frame #{f.id}", "unknown preposition #{t['id']}") if t["kind"] == "prep" && !@r.lexicon.prep(t["id"])
        err("frame #{f.id}", "unlocked frame without direction") if f.case_locked == false && f.direction.nil?
        err("frame #{f.id}", "direction with case_locked") if f.case_locked && f.direction
        frame_slot_keys(f)
      end
      tax.rcs.each do |rc|
        rc.triggers.each do |t|
          next if t == "any"

          kind, id = t.split(":", 2)
          known = kind == "verb" ? @r.lexicon.verb(id) : kind == "prep" ? @r.lexicon.prep(id) : true
          warn_("taxonomy #{rc.code}", "trigger #{t} not in the lexicon") unless known
        end
      end
      @info << "rule-contexts #{tax.rcs.size}, nouns #{@r.lexicon.nouns.size}, adjectives #{@r.lexicon.adjectives.size}, verbs #{@r.lexicon.verbs.size}, frames #{@r.frames.size}, seeds #{@r.seeds.all.size}"
    end

    def frame_slot_keys(f)
      f.slots.each do |name, v|
        next unless v.is_a?(Hash)

        keys = if f.np?
          f.number == "pl" ? [ "pl" ] : Grammar::GapEnumerator.frame_nouns(f, @r.lexicon).map(&:gender).uniq
        else
          Array(f.gap["gn"] || f.gap["person"])
        end
        missing = keys - v.keys
        err("frame #{f.id}", "slot #{name} lacks keys #{missing.join(',')}") if missing.any?
      end
    end

    # 3. decision table ---------------------------------------------------------------------------
    def decision_table
      tax = @r.taxonomy
      facets = reachable_facets
      uncovered = []
      ambiguous = []
      facets.each do |f|
        m = tax.matching(f)
        if m.empty? then uncovered << f
        elsif m.count { |r| r.attrs.size == m.first.attrs.size } > 1 then ambiguous << [ f, m.map(&:code) ]
        end
      end
      uncovered.first(10).each { |f| err("decision table", "facet #{f} matches no rule-context") }
      ambiguous.first(10).each { |f, codes| err("decision table", "facet #{f} is ambiguous: #{codes.join(', ')}") }
      used = facets.filter_map { |f| tax.matching(f).first&.code }.to_set
      tax.rcs.reject { |r| used.include?(r.code) }.each { |r| warn_("taxonomy #{r.code}", "no producible facet resolves to this rule-context") }
      @info << "facets producible: #{facets.size}, uncovered #{uncovered.size}, ambiguous #{ambiguous.size}"
    end

    def reachable_facets
      inf = @r.inflector
      facets = Set.new
      nouns = @r.lexicon.nouns.uniq { |n| GapEnumerator.signature(n) }
      Data::CASES.each do |kase|
        %w[sg pl].each do |num|
          nouns.each do |n|
            [ [ "def" ], [ "indef" ], [ "neg" ], [ "poss", "mein" ], [ "dem", "dieser" ], [ "dem", "jeder" ], [ "dem", "alle" ], [ "none" ] ].each do |dt, lem|
              [ 0, 1 ].each do |ac|
                det = { "type" => dt }
                det["lemma"] = lem if lem
                facets.merge(inf.inflect({ "type" => "np", "case" => kase, "number" => num, "det" => det, "adj" => [ "klein" ] * ac, "noun" => n.id }, trap: false).facets)
              rescue InflectionError
                next
              end
            end
          end
        end
        Data::PERSONS.each do |p|
          %w[personal reflexive].each do |t|
            facets.merge(inf.inflect({ "type" => "pron", "pron_type" => t, "person" => p, "case" => kase }, trap: false).facets)
          rescue InflectionError
            next
          end
        end
        facets.merge(inf.inflect({ "type" => "pron", "pron_type" => "interrogative", "case" => kase }, trap: false).facets)
        Data::INDEF_GROUPS.each_key do |l|
          (%w[einer keiner].include?(l) ? Data::GNS : [ nil ]).each do |gn|
            gap = { "type" => "pron", "pron_type" => "indefinite", "lemma" => l, "case" => kase }
            gap["gn"] = gn if gn
            facets.merge(inf.inflect(gap, trap: false).facets)
          rescue InflectionError
            next
          end
        end
        Data::GNS.each do |gn|
          %w[relative demonstrative].each { |t| facets.merge(inf.inflect({ "type" => "pron", "pron_type" => t, "gn" => gn, "case" => kase }, trap: false).facets) }
          @r.paradigms.possessive_lemmas.each do |l|
            facets.merge(inf.inflect({ "type" => "pron", "pron_type" => "possessive", "lemma" => l, "gn" => gn, "case" => kase }, trap: false).facets)
          rescue InflectionError
            next
          end
        end
      end
      Data::ORDER_KINDS.each { |k| facets.merge(inf.inflect({ "type" => "order", "kind" => k, "words" => %w[a b] }, trap: false).facets) }
      Data::PREP_KINDS.each do |k|
        ({ "da" => [ "" ], "verb_akk" => %w[akk], "verb_dat" => %w[dat], "fest_akk" => %w[akk], "fest_dat" => %w[dat], "fest_gen" => %w[gen] }[k] || %w[akk dat]).each { |c| facets.merge(inf.inflect({ "type" => "prep", "kind" => k, "prep" => "auf", "case" => c, "rest" => %w[x] }, trap: false).facets) }
      end
      VerbForms::FORM_KEYS.each do |vf|
        gap = { "type" => "verb", "lemma" => VerbForms::LEMMA, "verb_form" => vf }
        gap["person"] = "1sg" if VerbForms.finite?(vf)
        facets.merge(inf.inflect(gap, trap: false).facets)
      end
      facets.to_a
    end

    # 5. rule cards ---------------------------------------------------------------------------------
    def rule_cards
      cards = @r.rule_cards
      @r.taxonomy.rcs.each do |rc|
        covering = cards.all.select { |c| c.covers?(rc.code) }
        err("rulecards", "#{rc.code} is covered by #{covering.size} cards (#{covering.map(&:id).join(', ')})") unless covering.size == 1
      end
      cards.all.each do |c|
        c.see_also.each { |id| err("rulecards #{c.id}", "see_also #{id} is not a card") unless cards.find(id) }
        warn_("rulecards #{c.id}", "not reviewed by a native speaker (reviewed: false)") unless c.reviewed?
        next if c.government?

        err("rulecards #{c.id}", "covers pattern matches nothing: #{c.covers.join(', ')}") if @r.taxonomy.rcs.none? { |rc| c.covers?(rc.code) }
      end
      government_cards
      unreviewed = cards.all.count { |c| !c.reviewed? }
      @info << "rule cards #{cards.all.size}, unreviewed #{unreviewed}, error patterns #{cards.all.sum { |c| c.error_patterns.size }}"
    end

    # 5b. government cards: the words they list exist and govern the case; every trigger of seeds and frames resolves to a government card
    def government_cards
      @r.rule_cards.government_cards.each do |c|
        where = "rulecards #{c.id}"
        kase = c.lex["case"]
        Array(c.lex["verbs"]).each do |id|
          v = @r.lexicon.verb(id)
          if v.nil? then err(where, "lex verb #{id} not in the lexicon")
          elsif kase && !v.governs_case?(kase) then err(where, "lex verb #{id} does not govern #{kase}")
          end
        end
        Array(c.lex["preps"]).each do |id|
          pr = @r.lexicon.prep(id)
          if pr.nil? then err(where, "lex preposition #{id} not in the lexicon")
          elsif kase && !pr.governs_case?(kase) then err(where, "lex preposition #{id} does not govern #{kase}")
          end
        end
      end
      ids = @r.government.cards.values
      ids.each { |id| err("government", "card #{id} missing or not a government card") unless @r.rule_cards.find(id)&.government? }
      triggers = @r.seeds.all.reject { |s| %w[verb order prep].include?(s.gap["type"]) }.map { |s| [ s.trigger, s.gap["case"], s.id ] } + @r.frames.all.map { |f| [ f.trigger, f.gap["case"], f.id ] }
      triggers.each do |t, kase, id|
        found = @r.government.card_id_for(kind: t["kind"], id: t["id"], kase: kase)
        err("trigger of #{id}", "#{t['kind']}:#{t['id']} (#{kase}) resolves to no government card") unless found && ids.include?(found)
      end
      @info << "government cards #{@r.rule_cards.government_cards.size}, triggers resolved #{triggers.size}"
    end

    # 6, 7, 9, 10: seeds -----------------------------------------------------------------------------
    def seeds
      inf = @r.inflector
      tax = @r.taxonomy
      cue = Content::NumberCue.new(@r)
      per_rc_frames = Hash.new { |h, k| h[k] = Hash.new(0) }
      @r.seeds.all.each do |s|
        w = "seed #{s.id}"
        begin
          res = inf.inflect(s.gap)
        rescue InflectionError, GapSpec::Invalid => e
          err(w, "inflection failed: #{e.message}")
          next
        end
        err(w, "answers #{s.answers.inspect} != engine #{res.variants.inspect}") unless res.variants == s.answers
        begin
          derived = inf.rc_codes(res)[:codes]
          err(w, "rc #{s.rc.inspect} != derived #{derived.inspect}") unless derived.sort == s.rc.sort
        rescue DataError => e
          err(w, e.errors.first)
        end
        err(w, "chips #{s.chips.inspect} do not match the answer lemmas #{res.chips.inspect}") if s.chips && s.chips.sort != res.chips.sort
        s.rc.each { |c| err(w, "unknown rule-context #{c}") unless tax.rc(c) }
        err(w, "unknown domain #{s.domain}") unless @r.topics.domain(s.domain)
        err(w, "register #{s.register} invalid") unless Data::REGISTERS.include?(s.register)
        max = s.rc.filter_map { |c| tax.rc(c)&.cefr }.map { |c| lvl(c) }.max
        err(w, "cefr #{s.cefr} below its rule-contexts' level") if max && lvl(s.cefr) < max
        dom = @r.topics.domain(s.domain)
        warn_(w, "domain #{s.domain} needs #{dom.cefr_min}, seed is #{s.cefr}") if dom && lvl(dom.cefr_min) > lvl(s.cefr)
        seed_trigger(s, w)
        seed_lexicon_level(s, w)
        full = s.sentence.sub("___", res.variants.first)
        err(w, "matches a banned frame") if @r.topics.banned_frame?(full)
        term = @r.topics.blocked_term?(full)
        err(w, "contains blocked term #{term}") if term
        warn_(w, "A1 sentence longer than 15 words") if s.cefr == "A1" && s.sentence.split.size > 15
        number_check(s, w, cue)
        frame_check(s, w, per_rc_frames)
      end
      per_rc_frames.each do |rc, frames|
        n = frames.values.sum
        limit = FrameConformance.share_limit(n)
        frames.each { |fid, k| err("seeds #{rc}", "frame #{fid} produces #{k} of #{n} seeds (limit #{limit})") if k > limit }
      end
      tax.rcs.each do |rc|
        mine = @r.seeds.for_rc(rc.code)
        warn_("taxonomy #{rc.code}", "fewer than 2 seeds with different frames (#{mine.map(&:frame).uniq.size})") if mine.map(&:frame).uniq.size < 2
      end
      @info << "seeds recomputed: #{@r.seeds.all.size}"
    end

    def seed_trigger(s, w)
      kind = s.trigger["kind"]
      id = s.trigger["id"]
      kase = s.gap["case"]
      if kind == "verb"
        v = @r.lexicon.verb(id)
        if v.nil? then err(w, "unknown verb #{id}")
        elsif !v.governs_case?(kase) then err(w, "verb #{id} does not govern #{kase}")
        elsif lvl(v.cefr) > lvl(s.cefr) then warn_(w, "verb #{id} (#{v.cefr}) above the seed level")
        end
      elsif kind == "prep"
        pr = @r.lexicon.prep(id)
        if pr.nil? then err(w, "unknown preposition #{id}")
        elsif !pr.governs_case?(kase) then err(w, "preposition #{id} does not govern #{kase}")
        elsif lvl(pr.cefr) > lvl(s.cefr) then warn_(w, "preposition #{id} (#{pr.cefr}) above the seed level")
        end
      end
      err(w, "trigger text_de missing") if s.trigger["text_de"].to_s.empty?
    end

    def seed_lexicon_level(s, w)
      return unless s.gap["type"] == "np"

      extra = @r.topics.gap_extra_levels
      noun = @r.lexicon.noun(s.gap["noun"])
      err(w, "gap noun #{noun.id} (#{noun.cefr}) too hard for #{s.cefr}") if noun && lvl(noun.cefr) > lvl(s.cefr) + extra
      Array(s.gap["adj"]).each do |a|
        adj = @r.lexicon.adjective(a)
        err(w, "gap adjective #{a} (#{adj.cefr}) too hard for #{s.cefr}") if adj && lvl(adj.cefr) > lvl(s.cefr) + extra
      end
      if s.cefr == "A1"
        err(w, "A1 seed with non-A1 gap noun #{noun.id}") if noun && noun.cefr != "A1"
        Array(s.gap["adj"]).each { |a| err(w, "A1 seed with non-A1 adjective #{a}") if @r.lexicon.adjective(a)&.cefr != "A1" }
      end
    end

    def number_check(s, w, cue)
      g = s.gap
      if g["type"] == "pron"
        err(w, "pronoun seed needs number_forced_by kind fixed") unless s.number_forced_by["kind"] == "fixed"
        return
      end
      noun = @r.lexicon.noun(g["noun"]) or return
      gender = g["number"] == "pl" ? "pl" : noun.gender
      if s.number_forced_by["kind"] == "label" # shown under the gap: the sentence only must not contradict it
        err(w, "number label #{g['number']} contradicted by the sentence") unless cue.admits(s.sentence, case: g["case"], gender: gender).include?(g["number"])
      else
        res = cue.check(s.sentence, case: g["case"], number: g["number"], gender: gender, declared: s.number_forced_by)
        res.errors.each { |e| err(w, "number reading: #{e}") }
      end
      err(w, "number_forced_by.forces must equal gap.number") unless s.number_forced_by["forces"] == g["number"]
    end

    def frame_check(s, w, per_rc_frames)
      fid = s.frame
      if fid != s.id
        frame = @r.frames.find(fid)
        if frame.nil? then err(w, "unknown frame #{fid}")
        else
          item = { "gap" => s.gap.merge("det" => s.gap["det"]), "trigger" => s.trigger, "cue_kind" => s.number_forced_by["kind"] }
          err(w, "does not conform to frame #{fid}") unless FrameConformance.conforms?(item, frame, @r.lexicon)
        end
      end
      s.rc.each { |c| per_rc_frames[c][fid] += 1 }
    end

    # 10 (frames part) -------------------------------------------------------------------------------
    def frames
      cue = Content::NumberCue.new(@r)
      @r.frames.all.each do |f|
        next unless f.np?

        nouns = GapEnumerator.frame_nouns(f, @r.lexicon)
        err("frame #{f.id}", "fewer than 5 nouns in the pool") if nouns.size < 5
        genders = f.number == "pl" ? [ "pl" ] : nouns.map(&:gender).uniq
        sentences = if f.number_cue["kind"] == "antecedent"
          tails = f.slots["tail"]
          genders.flat_map { |gn| Array(tails.is_a?(Hash) ? tails[gn] : nil).map { |t| [ f.text.sub("{tail}", t), gn ] } }
        else
          genders.map { |gn| [ f.text, gn ] }
        end
        err("frame #{f.id}", "no tail for some noun gender (#{genders.join(',')})") if sentences.size < genders.size
        sentences.each do |sentence, gn|
          if f.number_cue["kind"] == "label" # the number is shown under the gap: the sentence only must not contradict it
            adm = cue.admits(sentence, case: f.kase, gender: gn)
            err("frame #{f.id}", "number label #{f.number} contradicted [#{gn}]: admits #{adm.to_a.sort}") unless adm.include?(f.number)
            next
          end
          res = cue.check(sentence, case: f.kase, number: f.number, gender: gn)
          res.errors.each { |e| err("frame #{f.id}", "number reading [#{gn}]: #{e}") }
        end
      end
      thin = @r.taxonomy.rcs.filter_map { |rc| [ rc.code, @r.frames.for_rc(rc.code) ] }.select { |_, fs| fs.size < 12 || fs.flat_map(&:domains).uniq.size < 2 }
      thin.each { |code, fs| warn_("taxonomy #{code}", "only #{fs.size} frames (target >= 12 frames in >= 2 domains)") }
      @info << "frames checked: #{@r.frames.size}; rule-contexts below the frame target: #{thin.size}"
    end

    # 8. AC-30 -----------------------------------------------------------------------------------------
    def a1_texts
      a1 = A1Words.load(dir: @dir)
      bad = Hash.new { |h, k| h[k] = Set.new }
      long = []
      each_a1_text do |src, text, length|
        v = a1.violations(text, check_length: length, skip_quoted: true)
        v[:unknown_words].each { |wd| bad[wd] << src.split(":").first }
        v[:too_long].each { |sent| long << "#{src}: #{sent}" }
      end
      bad.first(15).each { |wd, srcs| err("A1 word list", "#{wd.inspect} used in #{srcs.to_a.first(3).join(', ')}") }
      long.first(10).each { |l| err("A1 sentence length", l) }
      @info << "A1 texts: #{bad.size} unknown words, #{long.size} long sentences"
    end

    def each_a1_text
      @r.rule_cards.all.each do |c|
        c.variants.select { |v| v["cefr_min"] == "A1" }.each do |v|
          %w[rule_de mistake_de hook_de].each { |k| yield "#{c.id}:#{k}", v[k], true }
          Array(v["examples"]).each_with_index { |e, i| yield "#{c.id}:ex#{i}", e["de"], true }
        end
        c.error_patterns.each { |p| yield "#{c.id}:#{p.id}", p.note_de, true }
      end
      @r.seeds.all.select { |s| s.cefr == "A1" }.each do |s|
        yield "#{s.id}:trigger", s.trigger["text_de"], true
        yield "#{s.id}:notes", s.notes, true if s.notes
      end
      @r.frames.all.select { |f| f.cefr == "A1" }.each { |f| yield "#{f.id}:trigger", f.trigger["text_de"], true }
    end
  end
end
