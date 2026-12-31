module Learning
  # The word drills: a round of single-word cards, no case sentences. Two kinds:
  #   "ndecl"   "Hat dieses Wort die n-Deklination?" and, the further the learner has come, "Welches von diesen vier Wörtern hat sie?"
  #   "verb" / "prep"  "Welchen Fall verlangt dieses Verb / diese Präposition?" (CaseWords, CaseDrillBuilder)
  #   "gender"  "Welcher Artikel passt: der, die oder das?" for the nouns the learner keeps getting the gender of wrong
  #   "plural"  "Wie lautet der Plural?" for the nouns whose plural the learner got wrong in the sentences (PluralWords)
  # A drill opens from the normal "Üben" button when WordDrillTrigger says so. Every card feeds the per-word memory (WordTracker);
  # a wrong word comes back later in the same drill, spaced out, until it has been answered correctly. Words come from the learner's recent
  # sentences (prefer_recent).
  module WordDrillPlay
    RESUME_HOURS = 24
    RETRY_GAP = 3 # a missed word comes back after at least this many other cards (fewer only when the round has no more left)
    # Relearning to criterion (Rawson & Dunlosky: an item missed is retrieved correctly more than once before it is dropped): a missed card
    # comes back until it is answered right, then once more CHECK_GAP cards later; at most MAX_REASKS extra cards per word in one drill.
    CHECK_GAP = 3 # owner, 2026-12-05: 5 was too far
    # How long a quiz is (owner, 2026-12-19: "the 20 question session is just too long … feels like it's never ending … some smart system
    # that doesn't make it so long"): aimed at TARGET_CARDS answers in all, repeats included. Each miss adds a repeat, so the quiz starts
    # with fewer cards when the learner's recent first tries miss more (start = TARGET_CARDS / (1 + miss rate), 8 to 12), and repeats
    # stop at MAX_CARDS; whatever is still missed then comes back in a later quiz through word memory.
    TARGET_CARDS = 12
    PAIR_SHOWN_MAX = 2   # side-by-side pair cards in all, then one side alone
    TYPED_ADJ_AFTER = 4  # a pair's sides typed once it was asked this often
    MAX_CARDS = 15
    START_MIN = 8

    def self.start_cards(user)
      firsts = user.word_drills.completed.order(id: :desc).limit(3).pluck(:cards).flatten.select { |c| !c["retry"] && !c["result"].nil? && !c["probe_for"] }
      return TARGET_CARDS if firsts.size < 10

      miss = firsts.count { |c| c["result"] == false }.fdiv(firsts.size)
      (TARGET_CARDS / (1 + miss)).round.clamp(START_MIN, TARGET_CARDS)
    end
    MAX_REASKS = 3
    ARTICLES = %w[der die das].freeze
    Result = Struct.new(:correct, :card, keyword_init: true)

    module_function

    # The drill the next "Üben" should open, or nil for a normal round: an unfinished drill first, then a new one when the trigger says so
    # (only when no normal round is open: that one is finished first).
    def next_for(user, at: Time.current)
      open = user.word_drills.in_progress.where("word_drills.reason IS NULL OR word_drills.reason <> ?", GenderProbe::REASON).where("started_at > ?", at - RESUME_HOURS.hours).order(:id).last
      return open if open
      return nil if Session.current(user, now: at)

      kind, reason = WordDrillTrigger.call(user, at: at)
      kind && start(user, kind: kind, reason: reason, at: at)
    end

    KINDS = %w[ndecl gender plural verb prep adj vocab].freeze
    MIXED = "mixed"
    MIXED_SIZE = 8 # at most; fewer when fewer words need practice

    def start(user, reason:, kind: MIXED, at: Time.current)
      return start_mixed(user, reason: reason, at: at) if kind == MIXED

      done = user.word_drills.completed.where(kind: [ kind, MIXED ]).count
      seed = Zlib.crc32("#{user.public_id}:#{kind}:#{done}:#{at.to_i}")
      cards, learned = cards_for(user, kind, at: at, seed: seed, done: done)
      return nil if cards.empty?

      cards = fresh_last(cards, user, at, kind)
      WordDrill.create!(user: user, kind: kind, cards: cards, size: cards.size, learned_before: learned, reason: reason.to_s, started_at: at)
    end

    # The usual drill: ONE mixed drill of the kinds that have something to practise (WordDrillTrigger.due_kinds; all four when the learner
    # opens it by hand). The goal is the sentences, not rote learning: a short round on the words behind the learner's recent mistakes in Lücke,
    # n-Deklination, gender, verbs and prepositions interleaved (one kind after the other, the most urgent word of each first), then back to
    # the sentences. Every card carries its own kind ("drill_kind").
    def start_mixed(user, reason:, at:)
      # the trigger decides WHEN a drill comes; once it does, every word that needs practice may be in it, of any kind (a single missed
      # preposition waited until two more were due)
      kinds = reason.to_s == "intro" ? WordDrillTrigger.due_kinds(user, at: at).map(&:first) : KINDS
      seed = Zlib.crc32("#{user.public_id}:#{MIXED}:#{user.word_drills.count}:#{at.to_i}")
      queues = {}
      learned = 0
      rng = Random.new(seed)
      clock = StressClock.seconds(user) # the learner's own timer per card kind (Learning::StressClock)
      # adjective cards take their sentence from a pool shared by every missed sentence with the same ending: without this, one sentence
      # ("Auf dem Sofa schläft ein müder Papa") came back in drill after drill and was known by heart (owner, 2026-12-09). Sentences of the
      # last RECENT_DAYS of drills, and those already taken in this one, are left out while others exist.
      # the phrase too ("komplettes Chaos" in five different sentences is still the same answer by heart; owner, 2026-12-13)
      @shown = user.word_drills.where("created_at > ?", at - RECENT_DAYS * 86_400).flat_map { |d| Array(d.cards).flat_map { |c| [ c["sentence"], c["form"] ] } }.compact.to_set
      # new verbs / prepositions first: two cards each (two persons / sentences), before anything due
      intro = reason.to_s == "intro" ? WordDrillTrigger.intro_words(user, at) : []
      intro_cards = intro.flat_map do |k, l|
        2.times.filter_map { review_card(k, l, nil, rng)&.merge("drill_kind" => k, "new" => true, "result" => nil, "answer" => nil) }
           .uniq { |c| [ c["sentence"], c["person"], c["lemma"], c["format"] ] }
      end
      kinds.each do |k|
        backfill!(user, k)
        learned += learned_for(user, k)
        stats = WordTracker.stats_for(user, kind: stats_kind_for(k))
        # Only what needs practice: every word of this kind the learner got wrong before that is missed or due now (needed?), most urgent
        # first, one card each. Taken straight from the word memory: no builder in between that picks its own ten and caps them, no
        # "shown in a sentence at your level" filter (a word the learner got wrong was shown). No fillers: less to review, shorter drill.
        # look-alike pairs no longer jump the queue: they come when due like everything else (owner, 2026-12-13: "they feel shown too often")
        lemmas = stats.select { |_, st| needed?(st, at) }.sort_by { |l, st| [ -WordMemory.priority(st, at), l ] }.map(&:first)
        lemmas = spread_pairs(lemmas, stats) if k == "adj"
        queues[k] = lemmas.filter_map do |l|
          built = review_card(k, l, stats[l], rng)
          base = { "drill_kind" => k, "new" => false, "result" => nil, "answer" => nil, "_risk" => miss_risk(stats[l]) }
          # a look-alike pair after its first right answer: its two sides as two cards one after the other (kept together below)
          next built.map { |c| c.merge(base) } if built.is_a?(Array)

          timed_review(built&.merge(base), k, stats[l], clock)
        end
      end
      cards = intro_cards.first(MIXED_SIZE)
      while cards.size < MIXED_SIZE && queues.values.any?(&:any?)
        queues.each_value do |q|
          next unless q.any? && cards.size < MIXED_SIZE

          item = q.shift
          item.is_a?(Array) ? cards.concat(item) : cards << item
        end
      end
      return nil if cards.empty?

      # ride along in every regular drill (not the short one before new words): verb-final clauses and timed checks of well-known words
      extra = if reason.to_s == "intro" then []
              else
                kinds = [ VerbFinal.cards_for(user, at: at, rng: rng), PrepChoice.cards_for(user, at: at, rng: rng),
                          stress_cards(user, at, rng, exclude: cards.map { |c| [ c["drill_kind"], c["lemma"] ] }, clock: clock) ]
                # one of each kind in turn, until the quiz holds start_cards
                qs = kinds.map(&:dup)
                out = []
                qs.each { |q| out << q.shift if q.any? } while qs.any?(&:any?)
                out.first([ start_cards(user) - cards.size, 0 ].max)
              end

      # the cards most likely to be missed first, so their retries and checks fit inside the drill instead of piling up at its end
      # (owner, 2026-12-05); words seen in the last minutes still go last
      intro_part, review = cards.partition { |c| c["new"] }
      review = review.sort_by.with_index { |c, i| [ -c["_risk"].to_f, i ] }
      cards = fresh_last(intro_part + review, user, at, MIXED).map { |c| c.except("_risk") }
      # verb-final clauses and timed checks of well-known words spread through the drill, not in one block
      extra.each_with_index { |c, i| cards.insert([ (i + 1) * (cards.size + 1) / (extra.size + 1) + i, cards.size ].min, c) }
      WordDrill.create!(user: user, kind: MIXED, cards: cards, size: cards.size, learned_before: learned, reason: reason.to_s, started_at: at)
    end

    # Words the learner once got wrong and has since learned, asked again under the clock: knowing a word slowly is not knowing it under
    # load (owner, 2026-12-13: "add those same concepts to other parts of the system, for things that are well mastered, adding stress").
    # A miss or a timeout brings the word back into normal practice. Not more often than every STRESS_DAYS per word.
    # More of it (owner, 2026-12-13: "the timing is good but not shown enough, to test knowledge under stress"): up to STRESS_PER_DRILL
    # such checks a drill, every word answered right last time can be one (words once missed first), and a due review of a word already
    # right twice in a row is asked under the clock too. Retrieval under time pressure of what is already retrieved correctly is the
    # automatization step of skill acquisition (DeKeyser 2007); an item still being learned is never timed (accuracy first).
    STRESS_PER_DRILL = 4
    STRESS_DAYS = 1
    # a tad longer than the first try (owner, 2026-12-13: "a tad too short"); adjective cards now have six choices
    STRESS_SECONDS = { "gender" => 4, "plural" => 6, "verb" => 6, "prep" => 7, "adj" => 9 }.freeze
    TIMED_REVIEW_STREAK = 2

    def timed_review(card, kind, stat, clock = nil)
      return card unless card && stat && STRESS_SECONDS.key?(kind) && !%w[pair vfinal].include?(card["format"])
      return card unless stat.streak.to_i >= TIMED_REVIEW_STREAK && stat.last_result != false

      card.merge("seconds" => StressClock.for_card(card, (clock || STRESS_SECONDS).fetch(kind)), "stress" => true)
    end

    def stress_cards(user, at, rng, exclude: [], clock: nil)
      candidates = KINDS.flat_map do |k|
        next [] unless STRESS_SECONDS.key?(k)

        WordTracker.stats_for(user, kind: stats_kind_for(k)).filter_map do |lemma, st|
          next if lemma.to_s.start_with?("q:", "pair:", "habit:") || exclude.include?([ k, lemma ])
          next unless st.last_result == true && st.attempts.to_i >= 2
          next if st.last_seen_at && st.last_seen_at > at - STRESS_DAYS * 86_400

          [ k, lemma, st ]
        end
      end
      candidates.sort_by { |_, _, st| [ st.wrong.to_i.positive? ? 0 : 1, st.last_seen_at || Time.at(0), rng.rand ] }.first(STRESS_PER_DRILL * 2).filter_map do |k, lemma, st|
        card = review_card(k, lemma, st, rng) or next
        card.merge("drill_kind" => k, "new" => false, "result" => nil, "answer" => nil, "seconds" => StressClock.for_card(card, (clock || StressClock.seconds(user)).fetch(k)), "stress" => true)
      end.first(STRESS_PER_DRILL)
    end

    SOLO_AFTER = 2 # right pair reviews in a row before one side is asked alone

    CARD_POINTS = 1 # a right card on the first try; a retry earns nothing (sentences stay the main source of points)

    # Points by difficulty, like the sentences (owner, 2026-12-13: "classify the number of points based on difficulty the same way we do
    # for Lücke"): 1 for a plain pick (der/die/das, a plural, a word); +1 for a card that asks two things at once (an article AND an ending,
    # a look-alike pair, a case with its noun, a typed clause); +1 under the clock (a stress check, a timed clause); +1 for a level-3 clause.
    HARD_FORMATS = %w[adj pair pron vfinal].freeze

    def card_points(card)
      pts = CARD_POINTS
      pts += 1 if HARD_FORMATS.include?(card["format"]) || card["phrase_cases"].present?
      pts += 1 if card["stress"] || (card["format"] == "vfinal" && card["seconds"].to_i.positive?)
      pts += 1 if card["format"] == "vfinal" && card["level"].to_i >= 3
      pts
    end

    def award_points!(drill, index, at)
      pts = card_points(drill.cards[index] || {})
      PointsEvent.create!(user: drill.user, word_drill: drill, card_index: index, points: pts, base_points: CARD_POINTS, band: 1,
                          week_key: Leaderboards::Period.week_key(at), occurred_at: at)
      User.update_counters(drill.user_id, points_total: pts)
      Leaderboards::Query.invalidate!
      pts
    rescue ActiveRecord::RecordNotUnique
      0
    end

    # A word worth a card: one the learner has got WRONG at least once, and missed last time or due again by its spacing. A word only ever
    # answered right is not drilled (the sentences keep it fresh): reviewing everything met once turned the drill into an alphabetical tour
    # of easy words (owner, 2026-12-03: "are you showing me words I make mistakes on? plenty are easy").
    # A word learned again (right on LEARNED_STREAK separate days since its last miss) leaves the drill: the sentences keep checking it, and
    # a miss there brings it back (owner, 2026-12-05: "das Rathaus … well mastered, shouldn't have been shown again").
    def needed?(stat, at)
      return false unless WordMemory.seen?(stat) && stat.wrong.to_i.positive?
      return WordMemory.due?(stat, at) if stat.last_result == false # a miss is due at once, unless relearned in a quiz (then hours later)

      WordMemory.due?(stat, at) && !WordMemory.learned?(stat) && !settled?(stat)
    end

    # Right on 2 separate days since the last miss and rarely wrong lately (error average under SETTLED_ERROR), or a single slip right on 2
    # days since: the sentences check it from here (owner, 2026-12-05: "der Praktikant … well mastered and it keeps on showing").
    SETTLED_ERROR = 0.2

    def settled?(stat)
      stat.streak.to_i >= 2 && (stat.ewma_error.to_f < SETTLED_ERROR || stat.wrong.to_i == 1)
    end

    # How likely the next answer is wrong: the error average, more when the last answer was wrong, more for a word missed often.
    def miss_risk(stat)
      return 0.3 unless stat

      stat.ewma_error.to_f + (stat.last_result == false ? 0.5 : 0) + stat.wrong.to_f / [ stat.attempts.to_i, 1 ].max
    end

    FRESH_MINUTES = 30

    # A word the learner met a moment ago (a sentence missed in the round just before) is still in short-term memory: asked first, its
    # card proves nothing. Such cards go to the end of the drill, the most recently met word last, so the most time has passed by then.
    def fresh_last(cards, user, at, drill_kind)
      seen_at = Hash.new { |h, k| h[k] = WordTracker.stats_for(user, kind: stats_kind_for(k)) }
      last_seen = ->(c) { (k = c["drill_kind"] || drill_kind) && seen_at[k][lemma_of(c)]&.last_seen_at }
      fresh, rest = cards.partition { |c| (t = last_seen.call(c)) && t > at - FRESH_MINUTES * 60 }
      rest + fresh.sort_by { |c| last_seen.call(c) }
    end

    # [cards, learned count] of one kind.
    def backfill!(user, kind)
      if CaseWords::CLASSES.key?(kind) then WordTracker.backfill_case!(user, kind)
      elsif kind == "plural" then WordTracker.backfill_plural!(user)
      elsif kind == "gender" then WordTracker.backfill_gender!(user)
      elsif kind == "adj" then WordTracker.backfill_adj!(user)
      end
    end

    # One card for a word of the learner's memory, or nil when the word bank does not know it as that kind.
    def review_card(kind, lemma, stat, rng)
      if CaseWords::CLASSES.key?(kind)
        word = CaseWords.find(kind, lemma) or return nil
        # a verb with a pronoun sentence is always drilled by producing the pronoun ("Ich helfe ___ (du)": dir/dich), the most useful card
        # for the case of a verb (owner, 2026-12-03); the abstract "Welchen Fall verlangt …?" only for verbs without one, and prepositions
        # the same for prepositions with the article ("Wir laufen durch ___ Park. (der)": den/dem)
        (kind == "prep" ? PrepCards.card_for(lemma, rng: rng) : PronounCards.card_for(lemma, rng: rng)) || CaseWords.card_for(word, rng: rng)
      elsif kind == "plural" then CorpusPlural.find(lemma)&.to_card(seed: rng.rand(1_000))
      # a word the learner looked up: its translation among four (Learning::VocabCards)
      elsif kind == "vocab" then (lang = stat&.user&.translation_language) && VocabCards.card_for(lemma, lang, rng: rng)
      # the rule (same declension, case, gender) in ANOTHER sentence each time: the learner's own sentence is recognised, not practised
      # (owner, 2026-12-06: "you show me this 3 times … this is supposed to match the correct case/gender, not the exact same sentence")
      elsif kind == "adj" && lemma.to_s == "habit:en"
        # the "-en" default: a look-alike pair where one side is not -en
        card = ContrastCards.card_for(ContrastCards::EN_PAIRS.sample(random: rng), rng: rng)
        card&.merge("lemma" => "habit:en")
      elsif kind == "adj" && lemma.to_s == "habit:pl-n"
        AdjCards.plural_n_card(rng: rng)
      elsif kind == "adj" && lemma.to_s.start_with?("pair:")
        shown = (@shown ||= Set.new)
        # side by side until the pair has come out right in two separate reviews (each one only when due, so days apart), then one side
        # alone (ContrastCards.solo_card); a miss there brings the pair back. The support fades only after the difference is held over a
        # gap, not after one right answer (owner, 2026-12-13: "too abrupt, give the user time to memorise"); scaffold fading after
        # demonstrated mastery (Renkl & Atkinson 2003), successive relearning: a criterion met again in later sessions (Rawson & Dunlosky 2011).
        # Three steps (owner, 2026-12-13: "the side by side is to teach the difference; once that is done, regular cards one after the
        # other, not on the same screen: here 'neues' was given away by 'das' in the next sentence"):
        #   not right yet       side by side, one screen (the contrast is seen)
        #   right once          its two sides as two ordinary cards in a row, different sentences (compared in memory, not on screen)
        #   right SOLO_AFTER+   one side alone, mixed in with the rest
        streak = stat&.streak.to_i
        # The side-by-side card at most PAIR_SHOWN_MAX times in all (owner, 2026-12-20: "what are we doing so that I'm not memorising"
        # -> "build"): two near-identical sentences give each other's answer away, so after that each side comes alone, in its own new
        # sentence, mixed in with the rest; once it was asked TYPED_ADJ_AFTER times it is typed, not picked (recall over recognition,
        # Kang, McDermott & Roediger 2007). A miss no longer brings the pair back.
        if (streak >= SOLO_AFTER || stat&.attempts.to_i >= PAIR_SHOWN_MAX) && (solo = ContrastCards.solo_card(lemma, rng: rng, exclude: shown.to_a))
          shown << solo["sentence"]
          return stat&.attempts.to_i >= TYPED_ADJ_AFTER ? solo.merge("typed" => true) : solo
        end
        if streak == 1 && (seq = ContrastCards.sequence_cards(lemma, rng: rng, exclude: shown.to_a))
          seq.each { |c| shown << c["sentence"] }
          return seq
        end
        card = ContrastCards.card_for(lemma, rng: rng, exclude: shown.to_a)
        shown << card["lines"].first["full"] if card
        card
      elsif kind == "adj" && lemma.to_s.start_with?("q:")
        shown = (@shown ||= Set.new)
        card = AdjCards.quantifier_card(lemma, rng: rng, exclude: shown.to_a)
        shown << card["sentence"] if card
        card
      elsif kind == "adj"
        shown = (@shown ||= Set.new)
        card = AdjCards.sibling_for(lemma, rng: rng, exclude: shown.to_a) || AdjCards.sibling_for(lemma, rng: rng) || AdjCards.card_for(lemma)
        shown << card["sentence"] << card["form"] if card
        card
      elsif kind == "gender"
        # the noun's gender from different angles, in turn (owner, 2026-12-13: "drill each word from many different angles, no word only
        # ever seen as a der/die/das test"): every other review is a phrase card with that noun in a sentence (article + adjective + noun);
        # its answer counts for the gender only (grade: "review_of"). The sentence rounds bring the noun as well (Selector, due words).
        shown = (@shown ||= Set.new)
        if stat && stat.attempts.to_i.odd? &&
           (pc = AdjCards.noun_card(lemma, rng: rng, exclude: shown.to_a) || AdjCards.noun_det_card(lemma, rng: rng, exclude: shown.to_a))
          shown << pc["sentence"]
          pc.merge("review_of" => "gender", "lemma" => lemma, "drill_kind" => "gender")
        else
          GenderWords.find(lemma)&.to_card
        end
      else WordDrillBuilder.card_for(lemma, rng: rng) # n-Deklination nouns only; look-alikes return nil
      end
    end

    # needed_only (the mixed drill): the builder chooses among the words that need practice only (needed?), so a builder that takes its
    # usual 10 words cannot fill them with words that get thrown out afterwards (2026-12-03: verbs and prepositions had vanished because
    # 6 of every 10 chosen verbs were dropped by the needed? filter).
    def cards_for(user, kind, at:, seed:, done:, needed_only: false)
      pick = lambda do |words, recent, stats|
        if needed_only then words.select { |w| (w.respond_to?(:n_decl) && kind == "ndecl" && !w.n_decl) || needed?(stats[w.lemma], at) }
        else prefer_recent(words, recent, stats, at)
        end
      end
      if CaseWords::CLASSES.key?(kind)
        WordTracker.backfill_case!(user, kind)
        stats = WordTracker.stats_for(user, kind: kind)
        words = trained_words(kind, user)
        chosen = pick.call(words, recent_trigger_lemmas(user, kind), stats)
        [ CaseDrillBuilder.build(words: chosen, stats: stats, at: at, seed: seed, size: [ CaseDrillBuilder::SIZE, chosen.size ].min, pool: words),
          WordTracker.learned_count(stats, words) ]
      elsif kind == "plural"
        WordTracker.backfill_plural!(user)
        stats = WordTracker.stats_for(user, kind: "plural")
        pwords = plural_in_sentences(noun_words(PluralWords.all, user))
        chosen = pick.call(pwords, recent_nouns(user, pwords), stats)
        [ PluralDrillBuilder.build(words: chosen, stats: stats, at: at, seed: seed, size: [ PluralDrillBuilder::SIZE, chosen.size ].min),
          WordTracker.learned_count(stats, pwords) ]
      elsif kind == "gender"
        WordTracker.backfill_gender!(user)
        stats = WordTracker.stats_for(user, kind: "gender")
        gwords = noun_words(GenderWords.all, user)
        # drill-only nouns (the owner's work words) come in through a recorded gender miss: they are never in a sentence
        gwords |= GenderWords.all.select { |w| GenderWords.extra_lemmas.include?(w.lemma) && stats.key?(w.lemma) }
        chosen = pick.call(gwords, recent_nouns(user, gwords), stats)
        [ GenderDrillBuilder.build(words: chosen, stats: stats, at: at, seed: seed, size: [ GenderDrillBuilder::SIZE, chosen.size ].min),
          WordTracker.learned_count(stats, gwords) ]
      else
        stats = WordTracker.stats_for(user)
        nwords = noun_words(NDeclWords.all, user)
        chosen = pick.call(nwords, recent_nouns(user, nwords), stats)
        [ WordDrillBuilder.build(words: chosen, stats: stats, at: at, drills_done: done, seed: seed, size: [ WordDrillBuilder::SIZE, chosen.size ].min),
          WordTracker.learned_count(stats, nwords) ]
      end
    end

    def learned_for(user, kind)
      stats = WordTracker.stats_for(user, kind: stats_kind_for(kind))
      if CaseWords::CLASSES.key?(kind) then WordTracker.learned_count(stats, trained_words(kind, user))
      elsif kind == "gender" then WordTracker.learned_count(stats, noun_words(GenderWords.all, user))
      elsif kind == "plural" then WordTracker.learned_count(stats, plural_in_sentences(noun_words(PluralWords.all, user)))
      else WordTracker.learned_count(stats)
      end
    end

    # The kind of one card: its own in a mixed drill, else the drill's.
    def card_kind(drill, card) = card["drill_kind"] || drill.kind

    LEVELS = %w[A1 A2 B1 B2 C1 C2].freeze
    RECENT_ATTEMPTS = 150 # "recent Lücke exercises": the learner's last this many answers in the sentence rounds
    FILLERS = 2           # words from outside them a drill may add
    MIN_RECENT = 5        # fewer recent words than this (a new learner): the whole list as before

    # A drill practises what the learner met in Lücke lately: the words of their recent sentences, every word they last got wrong (so a
    # word missed a moment ago is always in, "Nachbar"), and at most FILLERS others (the most urgent by word memory). The builders then rank
    # inside that set (missed and due first). Replaces the old "a round under 90 % is repeated with the same words": that kept a just-missed
    # word out of the next drill and made every other press on "Üben" a drill.
    def prefer_recent(words, recent, stats, at)
      missed = words.select { |w| (s = stats[w.lemma]) && s.last_result == false && WordMemory.due?(s, at) }
      # every word met before whose spacing says "now", however long ago it was met: forgotten words come back (owner, 2026-12-02)
      due = words.select { |w| needed?(stats[w.lemma], at) }
      core = (words.select { |w| recent.include?(w.lemma) } + missed + due).uniq
      return words if core.size < MIN_RECENT

      fillers = (words - core).sort_by { |w| [ -WordMemory.priority(stats[w.lemma], at), w.lemma ] }.first(FILLERS)
      core + fillers
    end

    def recent_exercises(user)
      Exercise.where(id: Attempt.where(user_id: user.id).order(answered_at: :desc).limit(RECENT_ATTEMPTS).select(:exercise_id))
    end

    def recent_trigger_lemmas(user, kind)
      recent_exercises(user).where("trigger_key LIKE ?", "#{kind}:%").distinct.pluck(:trigger_key).map { |k| k.split(":", 2).last }.to_set
    end

    def recent_nouns(user, words)
      tokens = recent_exercises(user).pluck(:sentence_before, :sentence_after, :answers, :lemmas).flatten.compact.join(" ")
                                     .scan(Content::Glossary::TOKEN).map(&:downcase).to_set
      words.select { |w| tokens.any? { |t| t.start_with?(w.lemma.downcase) && t.size <= w.lemma.size + 3 } }.map(&:lemma).to_set
    end

    # Only verbs / prepositions that Lücke itself practises with this learner: some sentence exercise is built around the word, at a level
    # the learner can reach (their level + 1, the same reach the rule selection uses). A C1 word like "mithilfe" stays out for a B1 learner
    # until the sentences come into reach. (An empty exercise table, as in a fresh test database, falls back to the whole list.)
    def trained_words(kind, user = nil)
      words = CaseWords.all(kind)
      seen = user ? Exercise.joins(:attempts).where(attempts: { user_id: user.id }).where("exercises.trigger_key LIKE ?", "#{kind}:%").distinct.pluck(:trigger_key).map { |k| k.split(":", 2).last }.to_set : Set.new
      return words.select { |w| seen.include?(w.lemma) } if seen.size >= MIN_SEEN
      # Too little history yet: words with exercises at the learner's own level or below (no reach beyond it).
      levels = LEVELS.first(LEVELS.index(user&.level_estimate.presence || "A2").to_i + 1)
      lemmas = Exercise.where("trigger_key LIKE ?", "#{kind}:%").where(cefr: levels).distinct.pluck(:trigger_key).map { |k| k.split(":", 2).last }.to_set
      lemmas.empty? ? words : words.select { |w| lemmas.include?(w.lemma) }
    end

    # The nouns of the gender and n-Deklination drills: only words that Lücke itself shows in sentences this learner has had or can reach
    # (sentences they answered, else sentences at their level or below). A short list (fresh database) falls back to the whole bank.
    # Only nouns whose PLURAL is used in a live sentence: practising "die Radtouren" is pointless when no exercise will ever ask for it
    # (owner, 2026-12-19: "pointless to review plural if there is no chance for me to see the noun in another exercise again").

    def plural_in_sentences(words)
      words.select { |w| live_tokens.include?(w.plural.downcase) }
    end

    # Every word of every live sentence, lowercased; kept until the pool changes (Learning::PoolCache). It was a 30-minute cache in this module,
    # lost at every code reload in development, so an answer now and then waited a second for the rebuild.
    def live_tokens
      PoolCache.fetch(:live_tokens) do
        set = Set.new
        Exercise.where(status: "active").in_batches(of: 20_000) do |batch|
          batch.pluck(:sentence_before, :sentence_after, :answers).flatten.compact.join(" ").scan(Content::Glossary::TOKEN) { |t| set << t.downcase }
        end
        set
      end
    end

    def reset_live_tokens! = PoolCache.clear!

    def noun_words(words, user)
      tokens = noun_tokens(user)
      found = words.select { |w| tokens.any? { |t| t.start_with?(w.lemma.downcase) && t.size <= w.lemma.size + 3 } }
      found.size >= MIN_NOUNS ? found : words
    end

    # the learner's sentences change slowly: rebuilt once a day (and when the pool changes), not on every answer
    def noun_tokens(user)
      PoolCache.fetch([ :noun_tokens, user&.id, Date.current ]) { build_noun_tokens(user) }
    end

    def build_noun_tokens(user)
      scope = Exercise.where(status: "active")
      seen = user ? scope.where(id: Attempt.where(user_id: user.id).select(:exercise_id)) : scope.none
      rows = seen.pluck(:sentence_before, :sentence_after, :answers, :lemmas)
      if rows.size < 40
        levels = LEVELS.first(LEVELS.index(user&.level_estimate.presence || "A2").to_i + 1)
        rows += scope.where(cefr: levels).pluck(:sentence_before, :sentence_after, :answers, :lemmas)
      end
      rows.flatten.compact.join(" ").scan(Content::Glossary::TOKEN).map(&:downcase).to_set
    end

    def stats_kind_for(kind) = %w[gender plural verb prep adj vfinal vocab prepchoice].include?(kind) ? kind : "word"

    # Grades card `card_index` (must be the current one, so a double submit does nothing). Returns a Result, or nil for an answer that does not
    # belong to the card or a card that is not the current one.
    def answer!(drill, answer:, card_index:, at: Time.current, timed_out: false, elapsed_ms: nil)
      return answer_core!(drill, answer: answer, card_index: card_index, at: at, timed_out: timed_out, elapsed_ms: elapsed_ms) unless drill.user&.admin?

      # the owner's debug view: what this answer recorded and how it was read, kept on the card (Learning::DebugLog)
      recorded, result = DebugLog.collect { answer_core!(drill, answer: answer, card_index: card_index, at: at, timed_out: timed_out, elapsed_ms: elapsed_ms) }
      annotate_debug(drill, card_index, answer, recorded, at) if result
      result
    end

    def annotate_debug(drill, card_index, answer, recorded, at)
      begin
        drill.reload
        card = drill.cards[card_index]
        info = { "recorded" => recorded, "at" => at.iso8601 }
        if card["format"] == "adj" && card["result"] == false
          info["hypotheses"] = AdjCards.hypotheses(card, answer).keys
          info["gender_slip"] = AdjCards.gender_slip(card, answer)
          info["case_slip"] = AdjCards.case_slip(card, answer)
          info["declension_slip"] = AdjCards.declension_slip_answer?(card, answer)
          info["en_habit"] = AdjCards.en_habit?(card, answer)
          info["checks"] = drill.cards.select { |c| c["probe_for"] == card_index }.map { |c| "#{c["format"]}:#{c["lemma"]}" }
        end
        cards = drill.cards.map(&:dup)
        cards[card_index] = card.merge("debug" => info)
        drill.update_columns(cards: cards)
      end
    rescue StandardError => e
      Rails.logger.warn("debug annotation failed: #{e.class}: #{e.message}")
    end

    def answer_core!(drill, answer:, card_index:, at: Time.current, timed_out: false, elapsed_ms: nil)
      drill.with_lock do
        return nil unless drill.in_progress? && card_index == drill.position

        cards = drill.cards.map(&:dup)
        card = cards[drill.position]
        # the clock ran out (a card with "seconds"): a miss whatever was chosen or typed, so a word known only slowly comes back
        # (owner, 2026-12-13: "add stress to things that are well mastered")
        if timed_out && card["seconds"]
          correct = false
          touched = { lemma_of(card) => false }
          touched["level:#{card["level"]}"] = false if card["format"] == VerbFinal::KIND
          card["late"] = true
        else
          graded = grade(card, answer) or return nil
          correct, touched = graded
        end
        card["answer"] = answer
        card["result"] = correct
        card["elapsed_ms"] = elapsed_ms if elapsed_ms&.between?(300, 600_000)
        # Why was the adjective ending wrong? (owner, 2026-12-07/09)
        #   right for another gender ("gutes Musik")            -> a gender miss of the noun, not an ending miss
        #   right for another case ("starker Kaffee", trinken)   -> ALSO a case miss of the verb / preposition; the card keeps its ending miss
        #   right for both ("ein neuen Gesetz": masculine Akk or neuter Dativ) -> neither is counted yet: a gender card for the noun comes
        #     next and settles it (wrong: the gender card counts the gender miss; right: it was the case, counted then)
        probe = nil
        if card["format"] == "adj" && !correct && !card["late"]
          noun = AdjCards.gender_slip(card, answer)
          slip = AdjCards.case_slip(card, answer)
          # the "-en" default (a pattern of its own, for every learner): practised with look-alike pairs
          WordTracker.record!(drill.user, "habit:en", false, at: at, kind: "adj") if AdjCards.en_habit?(card, answer)
          WordTracker.record!(drill.user, "habit:pl-n", false, at: at, kind: "adj") if AdjCards.plural_n_slip?(card, answer)
          checks = diagnosis_checks(drill, card, answer)
          if checks.size >= 2
            # several beliefs fit this ending: one quick question per belief (gender, case, article type), asked BEFORE the correction;
            # each records its own result, and the answers lead to this card's correction (owner, 2026-12-13: "solution for all users")
            probe = checks.map { |c| c.merge("probe_for" => drill.position, "diag" => true) }
            touched = { lemma_of(card) => false }
          elsif noun && slip && (gc = GenderWords.find(noun)&.to_card)
            # asked BEFORE the correction is shown (owner, 2026-12-13: "the test needs to be before"); its answer then leads to the
            # correction of this card
            probe = [ gc.merge("drill_kind" => "gender", "new" => false, "result" => nil, "answer" => nil, "case_slip" => slip,
                               "probe_for" => drill.position) ]
            touched = {}
          elsif noun
            WordTracker.record!(drill.user, noun, false, at: at, kind: "gender")
            touched = {}
          elsif slip
            WordTracker.record!(drill.user, slip.last, false, at: at, kind: slip.first)
            # the phrase of another case: the ending was right for that case, the miss is the verb's / preposition's (owner, 2026-12-13)
            touched = {} if AdjCards.phrase_case(card, answer)
          end
          # what the retry and later reviews practise: exactly what went wrong (the preposition, the gender, quantifier sentences or
          # the same ending in another sentence)
          card["focus"] = AdjCards.focus(card, answer) unless probe
          if card["focus"]&.first == "adj" && card["focus"].last.start_with?("q:")
            WordTracker.record!(drill.user, card["focus"].last, false, at: at, kind: "adj")
            touched = {}
          elsif card["focus"]&.first == "adj" && card["focus"].last.start_with?("pair:")
            # the sentence's own ending AND the look-alike pair: reviews then bring both, mixed (Learning::ContrastCards)
            WordTracker.record!(drill.user, card["focus"].last, false, at: at, kind: "adj")
          end
        end
        # the answer to such a gender card: right means the gender was known, so the slip was the case
        # a right ending that is not -en, while the "-en" default is in practice, counts for it
        if card["format"] == "adj" && correct && card["ending"] != "en" && WordStat.exists?(user_id: drill.user_id, kind: "adj", lemma: "habit:en")
          WordTracker.record!(drill.user, "habit:en", true, at: at, kind: "adj")
        end
        if card["format"] == "adj" && correct && card["gn"] == "pl" && card["phrase_cases"].present? &&
           WordStat.exists?(user_id: drill.user_id, kind: "adj", lemma: "habit:pl-n")
          WordTracker.record!(drill.user, "habit:pl-n", true, at: at, kind: "adj")
        end
        if card["case_slip"] && correct
          WordTracker.record!(drill.user, card["case_slip"].last, false, at: at, kind: card["case_slip"].first)
        end
        # A repeat inside the same quiz (a few cards after a miss) is practice, not proof: answered right it does not move the next review
        # out, only a right first try in a later quiz does (successive relearning, Rawson & Dunlosky 2011). "das Limit" was missed on the
        # first try in 8 quizzes in a row, each time "learned" again by its in-quiz repeat (owner, 2026-12-13).
        in_quiz_repeat = card["retry"] || card["check"]
        touched.each do |lemma, ok|
          if ok && in_quiz_repeat
            WordTracker.relearned!(drill.user, lemma, at: at, kind: stats_kind_for(card_kind(drill, card)))
            next
          end

          WordTracker.record!(drill.user, lemma, ok, at: at, kind: stats_kind_for(card_kind(drill, card)))
        end
        # the noun's gender, from any card whose article shows it (a phrase card "diesem neuen Mitglied"): every context counts for the
        # same word memory, not only the der/die/das card (owner, 2026-12-13: "whatever exercise it is shown in, update the repetition")
        if card["review_of"].nil? && !(g = gender_reading(card, answer)).nil?
          if g == true && in_quiz_repeat then WordTracker.relearned!(drill.user, card["noun"], at: at, kind: "gender")
          else WordTracker.record!(drill.user, card["noun"], g, at: at, kind: "gender")
          end
        end

        drill.position += 1
        drill.correct_count += 1 if correct && !card["retry"]
        card["points"] = award_points!(drill, drill.position - 1, at) if correct && !card["retry"]
        reasks = cards.count { |c| c["retry"] && lemma_of(c) == lemma_of(card) && card_kind(drill, c) == card_kind(drill, card) }
        again_at = if GenderProbe.probe?(drill) then nil # one question, no relearning inside it: the drills do that later
                   # a verb or preposition missed: the next card uses it again, in a sentence (owner, 2026-12-13: "don't show which case it
                   # is, show a multiple choice: knowing the theory is pointless, the learner should get good at using it"); correction
                   # followed by an immediate retest of the same item in a new context (Metcalfe 2017), then the usual spacing
                   elsif !correct && %w[verb prep].include?(card_kind(drill, card)) then 0
                   elsif !correct then RETRY_GAP
                   elsif card["retry"] && !card["check"] then CHECK_GAP # right after a miss: one more check later in the drill
                   end
        # a quiz has an end: repeats and quick checks stop once it holds MAX_CARDS (the usability test answering everything wrong
        # reached 55 cards); what is still missed comes back in the next quiz
        room = drill.size < MAX_CARDS
        probe = nil unless room
        if room && again_at && reasks < MAX_REASKS && (retry_card = retry_card_for(drill, card))
          retry_card["check"] = true if correct
          cards.insert([ drill.position + again_at, cards.size ].min, retry_card)
          drill.size += 1
        end
        if probe
          cards.insert(drill.position, *probe)
          drill.size += probe.size
        end
        drill.cards = cards
        finish(drill, at) if drill.position >= drill.size
        drill.save!
        Result.new(correct: correct, card: card)
      end
    end

    # "Nicht mehr üben" on a looked-up word's card (owner, 2026-12-19: "a button on the word exercises trained after a click on the word,
    # so they're not trained anymore … only for words that were checked for translation"): the word leaves the word memory, the card
    # and its later repeats leave this quiz. Clicking the word again brings it back.
    def drop_vocab!(drill, card_index)
      drill.with_lock do
        card = drill.cards[card_index]
        return false unless card && card["format"] == "vocab" && card_index == drill.position && card["result"].nil?

        word = card["lemma"]
        WordStat.where(user_id: drill.user_id, kind: "vocab", lemma: word).delete_all
        later = drill.cards.each_index.select { |i| i >= card_index && drill.cards[i]["format"] == "vocab" && drill.cards[i]["lemma"] == word && drill.cards[i]["result"].nil? }
        drill.cards = drill.cards.reject.with_index { |_, i| later.include?(i) }
        drill.size -= later.size
        finish(drill, Time.current) if drill.position >= drill.size
        drill.save!
        true
      end
    end

    # The look-alike pairs in turn by gender (masculine, neuter, feminine, plural), the most missed of each first, so one gender does not
    # take every pair card of a drill (owner, 2026-12-13: "a lot of plural, but I'm equally bad at masculine and neuter"). Within a
    # gender, the pairs missed most often (share of misses) come first.
    def spread_pairs(lemmas, stats)
      pairs, rest = lemmas.partition { |l| l.to_s.start_with?("pair:") }
      by_gn = pairs.group_by { |l| l.to_s.split(":").last }
                   .transform_values { |ls| ls.sort_by { |l| -(stats[l].wrong.to_f / [ stats[l].attempts.to_i, 1 ].max) } }
      order = by_gn.keys.sort_by { |g| -by_gn[g].sum { |l| stats[l].wrong.to_i } }
      spread = []
      spread.concat(order.filter_map { |g| by_gn[g].shift }) while by_gn.values.any?(&:any?)
      spread + rest
    end

    # One quick question per belief that could explain a wrong adjective ending (AdjCards.hypotheses), skipping what this learner has
    # settled: the noun's gender card, a card of the preposition / verb (the case), the look-alike pair (the article type). Fewer than two
    # means no questions: the one belief left is charged directly.
    def diagnosis_checks(drill, card, answer)
      hyp = AdjCards.hypotheses(card, answer)
      user = drill.user
      solid = ->(kind, lemma) { (st = WordTracker.stats_for(user, kind: kind)[lemma]) && (WordMemory.learned?(st) || settled?(st)) }
      out = []
      if hyp[:gender] && card["noun"].present? && !solid.call("gender", card["noun"]) && (gc = GenderWords.find(card["noun"])&.to_card)
        out << gc.merge("drill_kind" => "gender", "new" => false, "result" => nil, "answer" => nil)
      end
      if hyp[:case] && card["trigger"].present?
        kind, lemma = card["trigger"].split(":", 2)
        unless solid.call(kind, lemma)
          c = kind == "prep" ? PrepCards.card_for(lemma, rng: Random.new(drill.cards.size)) : PronounCards.card_for(lemma, rng: Random.new(drill.cards.size))
          out << c.merge("drill_kind" => kind, "new" => false, "result" => nil, "answer" => nil) if c
        end
      end
      if hyp[:decl] && (key = ContrastCards.key_for(card["decl"], card["case"], card["gn"])) &&
         (pc = ContrastCards.card_for(key, rng: Random.new(drill.cards.size)))
        out << pc
      end
      out
    rescue StandardError => e
      Rails.logger.warn("diagnosis checks failed: #{e.class}: #{e.message}")
      []
    end

    # The card for a focus of a wrong adjective card; nil falls back to the usual retry.
    def focus_card(drill, kind, lemma)
      seen = drill.cards.map { |c| c["sentence"] }
      rng = Random.new(drill.cards.size)
      case kind
      when "prep" then PrepCards.card_for(lemma, rng: rng)
      when "verb" then PronounCards.card_for(lemma, rng: rng) || (w = CaseWords.find("verb", lemma)) && CaseWords.card_for(w)
      when "gender" then GenderWords.find(lemma)&.to_card
      when "adj"
        if lemma.start_with?("q:") then AdjCards.quantifier_card(lemma, rng: rng, exclude: seen)
        elsif lemma == "habit:pl-n" then AdjCards.plural_n_card(rng: rng, exclude: seen)
        elsif lemma.start_with?("pair:") then ContrastCards.card_for(lemma, rng: rng, exclude: drill.cards.filter_map { |c| c.dig("lines", 0, "full") })
        end
      end
    end

    MIN_SEEN = 8
    RECENT_DAYS = 7

    MIN_NOUNS = 24

    def lemma_of(card) = card["format"] == "pick4" ? card["target"] : card["lemma"]

    def retry_card_for(drill, card)
      lemma = lemma_of(card)
      kind = card_kind(drill, card)
      again = { "new" => false, "retry" => true, "result" => nil, "answer" => nil }
      if card["format"] == VerbFinal::KIND
        seen = drill.cards.map { |c| c["lemma"] }
        return VerbFinal.retry_card(drill.user, card, exclude: seen, rng: Random.new(drill.cards.size))&.merge(again)
      end
      if card["format"] == PrepChoice::KIND
        seen = drill.cards.map { |c| c["lemma"] }
        return PrepChoice.retry_card(drill.user, card, exclude: seen, rng: Random.new(drill.cards.size))&.merge(again)
      end
      # a wrong adjective card is retried on exactly what went wrong (the preposition, the gender, quantifier sentences)
      if card["focus"] && card["result"] == false
        fkind, flemma = card["focus"]
        focused = focus_card(drill, fkind, flemma)
        return focused.merge(again).merge("drill_kind" => fkind) if focused
      end
      again["drill_kind"] = kind if card["drill_kind"]
      if card["format"] == "pron"
        cards = kind == "prep" ? PrepCards : PronounCards
        # another person / sentence than the first time (owner, 2026-12-06: "still repeating the exact same sentence")
        tries = (0..15).filter_map { |i| cards.card_for(lemma, rng: Random.new(drill.cards.size * 31 + i)) }
        # a miss is retried in the case that was missed ("in den Rucksack" missed -> another Wohin? sentence, not a Wo? one; owner,
        # 2026-12-13: "I messed up the Akkusativ, next time I got the Dativ variant")
        same_case = tries.select { |c| c["form_case"].nil? || c["form_case"] == card["form_case"] }
        other = same_case.find { |c| c["sentence"] != card["sentence"] } || tries.find { |c| c["sentence"] != card["sentence"] } || tries.first
        return other&.merge(again)
      elsif CaseWords::CLASSES.key?(kind)
        word = CaseWords.find(kind, lemma) or return nil
        # a sentence to fill in, not the case name again ("Welchen Fall verlangt …?" only when the word has no sentence card)
        usage = (kind == "prep" ? PrepCards : PronounCards).card_for(lemma, rng: Random.new(drill.cards.size))
        return usage.merge(again) if usage
        return nil unless trained_words(kind, drill.user).any? { |w| w.lemma == lemma }
        CaseWords.card_for(word).merge(again)
      elsif kind == "adj" && lemma.to_s.start_with?("pair:")
        seen = drill.cards.filter_map { |c| c.dig("lines", 0, "full") || c["sentence"] }
        stat = WordTracker.stats_for(drill.user, kind: "adj")[lemma]
        # past the side-by-side stage the repeat is one side alone, in another sentence (see cards_for)
        if stat&.attempts.to_i >= PAIR_SHOWN_MAX && (solo = ContrastCards.solo_card(lemma, rng: Random.new(drill.cards.size), exclude: seen))
          return solo.merge(again).merge(stat.attempts.to_i >= TYPED_ADJ_AFTER ? { "typed" => true } : {})
        end
        ContrastCards.card_for(lemma, rng: Random.new(drill.cards.size), exclude: seen)&.merge(again)
      elsif kind == "adj"
        seen = drill.cards.select { |c| c["lemma"] == lemma }.map { |c| c["sentence"] }
        (AdjCards.sibling_for(lemma, rng: Random.new(drill.cards.size), exclude: seen) || AdjCards.card_for(lemma))&.merge(again)
      elsif kind == "plural"
        word = CorpusPlural.find(lemma) or return nil
        word.to_card(seed: drill.cards.size).merge(again) # other wrong plurals than the first time
      elsif kind == "gender"
        word = GenderWords.find(lemma) or return nil
        word.to_card.merge(again)
      else
        card = WordDrillBuilder.card_for(lemma, rng: Random.new(drill.cards.size)) or return nil # other look-alikes than the first time
        card.merge(again)
      end
    end

    # true / false when the picked phrase settles the noun's gender (an article of the noun's own gender, any case / another gender's
    # article), nil when it says nothing (no article, plural, a one-word card).
    def gender_reading(card, answer)
      return nil unless %w[adj pron].include?(card["format"]) && card["noun"].present? && card["det"].present? && card["gn"] != "pl" && card["phrase_cases"]
      return false if card.dig("phrase_genders", answer)

      card["phrase_cases"].key?(answer) ? true : nil
    end

    # [correct, { lemma => right? }] or nil for an invalid answer. A wrong pick of a look-alike marks that look-alike as missed too.
    def grade(card, answer)
      case card["format"]
      when "yn"
        return nil unless %w[yes no].include?(answer)

        correct = (answer == "yes") == card["n_decl"]
        [ correct, { card["lemma"] => correct } ]
      when "case"
        return nil unless card["options"].include?(answer)

        correct = answer == card["klass"]
        [ correct, { card["lemma"] => correct } ]
      when "vocab"
        return nil unless card["options"].include?(answer)

        correct = answer == card["form"]
        [ correct, { card["lemma"] => correct } ]
      when "pair"
        graded = ContrastCards.grade(card, answer) or return nil
        card["line_results"] = graded.last
        [ graded.first, { card["lemma"] => graded.first } ]
      when PrepChoice::KIND
        PrepChoice.grade(card, answer)
      when VerbFinal::KIND
        return nil if answer.to_s.strip.empty?

        correct, cause, notes = VerbFinal.grade(card, answer)
        card["cause"] = cause
        card["notes"] = notes.presence
        [ correct, { card["lemma"] => correct, "level:#{card["level"]}" => correct } ]
      when "pron", "adj"
        # a typed card: the learner's own word, compared as typed (case and spacing aside)
        if card["typed"]
          typed = answer.to_s.strip.squeeze(" ")
          answer = card["options"].find { |o| o.casecmp?(typed) } || typed
          card["answer"] = answer
        end
        return nil unless card["typed"] || card["options"].include?(answer)

        correct = answer == card["form"]
        # a phrase card asked for a gender review: the noun's gender is what counts (an article of its own gender, any case)
        return [ correct, { card["noun"] => gender_reading(card, answer) != false } ] if card["review_of"] == "gender"

        [ correct, { card["lemma"] => correct, card["pair_key"] => correct }.compact.except(nil) ]
      when "plural"
        return nil unless card["options"].include?(answer)

        correct = answer == card["plural"]
        [ correct, { card["lemma"] => correct } ]
      when "gender"
        return nil unless ARTICLES.include?(answer)

        correct = answer == card["article"]
        [ correct, { card["lemma"] => correct } ]
      else
        option = card["options"].find { |o| o["lemma"] == answer } or return nil
        correct = answer == card["target"]
        touched = { card["target"] => correct }
        touched[option["lemma"]] = false unless correct
        [ correct, touched ]
      end
    end

    def finish(drill, at)
      drill.status = "completed"
      drill.completed_at = at
      kinds = drill.kind == MIXED ? drill.cards.map { |c| c["drill_kind"] }.compact.uniq : [ drill.kind ]
      drill.learned_after = kinds.sum { |k| learned_for(drill.user, k) }
    end

    # Everything the end screen shows.
    def recap(drill)
      firsts = drill.cards.reject { |c| c["retry"] }
      # [kind, lemma] of every word missed (a wrong pick of a look-alike counts for the look-alike too)
      missed_items = firsts.reject { |c| c["result"] }.flat_map do |c|
        k = card_kind(drill, c)
        [ [ k, lemma_of(c) ], ([ k, c["answer"] ] if c["format"] == "pick4") ]
      end.compact.uniq
      stats = Hash.new { |h, k| h[k] = WordTracker.stats_for(drill.user, kind: stats_kind_for(k)) }
      newly = firsts.map { |c| [ card_kind(drill, c), lemma_of(c) ] }.uniq.filter_map do |k, l|
        s = stats[k][l]
        l if s && WordMemory.learned?(s) && s.streak == WordMemory::LEARNED_STREAK
      end
      missed = missed_items.map(&:last).uniq
      after = drill.learned_after || drill.learned_before
      before = [ drill.learned_before, after ].min # a word can be forgotten again: the counter then simply shows where the learner stands
      { segments: firsts.map { |c| c["result"] ? "ok" : "bad" }, correct: drill.correct_count, of: firsts.size, missed: missed, missed_items: missed_items,
        newly_learned: newly, learned_before: before, learned_after: after,
        points: PointsEvent.where(word_drill_id: drill.id).sum(:points),
        points_max: firsts.sum { |c| card_points(c) }, # every first-try card right: the full bar, like the sentence rounds
        retries: drill.cards.count { |c| c["retry"] } }
    end
  end
end
