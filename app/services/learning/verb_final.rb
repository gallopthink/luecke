module Learning
  # Verb-final practice: two sentences and a conjunction ("Ich bin müde. Die Nacht war kurz. — weil"); the learner TYPES the subordinate
  # clause ("die Nacht kurz war"). Owner, 2026-12-13: "this is good, my issue is that I mess this up under cognitive load: thinking what to
  # say, putting it in German, I forget to bring the verb to the end". Built on skill-acquisition research: production rather than
  # recognition, then time pressure, then more to hold in mind:
  #   level 1  one verb, short clause                (ich fertig bin)
  #   level 2  one verb after a long middle field    (der Bus heute wegen der Baustelle eine andere Strecke fährt)
  #   level 3  two verbs / a separable verb at the end (ich heute früh aufstehen musste, du in Köln ankommst)
  # Inside a level, the countdown starts once the clause comes out right without one, and shrinks as it keeps coming out right. A level
  # opens when the one before is right under the clock. Word memory: "vf:<id>" per sentence, "level:<n>" per level (kind "vfinal").
  module VerbFinal
    KIND = "vfinal"
    LEVELS = [ 1, 2, 3 ].freeze
    PER_DRILL = 3          # cards of this kind in each mixed drill until level 3 is mastered under the clock
    TIMER_AFTER = 3        # answers in a level before the clock starts...
    TIMER_BELOW = 0.4      # ...when the level's error average is under this
    MASTERED_AFTER = 8     # a level is mastered after this many answers...
    MASTERED_BELOW = 0.2   # ...with an error average under this (most of them timed)

    module_function

    def items
      @items ||= YAML.load_file(Rails.root.join("data/grammar/verb_final.yaml"))["items"].map(&:freeze).freeze
    end

    def item(id) = items.find { |i| i["id"] == id.to_s }

    def level_stats(user) = WordTracker.stats_for(user, kind: KIND)

    def mastered?(stat) = stat && stat.attempts.to_i >= MASTERED_AFTER && stat.ewma_error.to_f < MASTERED_BELOW

    def timed?(stat) = stat && stat.attempts.to_i >= TIMER_AFTER && stat.ewma_error.to_f < TIMER_BELOW

    # The level the learner works on: the first one not yet mastered (the last when all are).
    def current_level(stats) = LEVELS.find { |l| !mastered?(stats["level:#{l}"]) } || LEVELS.last

    # Seconds for a clause under the clock: generous at first (3 s + 1.3 s per word), down to 60 % as the level keeps coming out right.
    def seconds_for(item, stat)
      return nil unless timed?(stat)

      factor = [ 1.0 - 0.05 * (stat.attempts.to_i - TIMER_AFTER), 0.6 ].max
      ((3 + item["answer"].split.size * 1.3) * factor).round
    end

    def card(item, stats)
      level_stat = stats["level:#{item["level"]}"]
      { "format" => KIND, "drill_kind" => KIND, "lemma" => "vf:#{item["id"]}", "level" => item["level"], "main" => item["main"],
        "conj" => item["conj"], "clause" => item["clause"], "form" => item["answer"], "verbs" => item["verbs"],
        "full" => "#{item["main"].sub(/[.?!]\z/, "")}, #{item["conj"]} #{item["answer"]}#{item["main"].end_with?("?") ? "?" : "."}",
        "seconds" => seconds_for(item, level_stat), "result" => nil, "answer" => nil, "new" => false }
    end

    # Cards for one drill: missed sentences of the current level first, then ones not seen yet, then the longest unseen. Nothing once
    # every level is mastered under the clock.
    def cards_for(user, at:, rng: Random.new, count: PER_DRILL, exclude: [])
      stats = level_stats(user)
      return [] if LEVELS.all? { |l| mastered?(stats["level:#{l}"]) }

      level = current_level(stats)
      pool = items.select { |i| i["level"] == level && !exclude.include?("vf:#{i["id"]}") }
      ranked = pool.shuffle(random: rng).sort_by do |i|
        st = stats["vf:#{i["id"]}"]
        [ st&.last_result == false ? 0 : (st ? 2 : 1), st&.last_seen_at || Time.at(0) ]
      end
      ranked.first(count).map { |i| card(i, stats) }
    end

    # Another sentence of the same level, for a retry.
    def retry_card(user, card, exclude:, rng: Random.new)
      stats = level_stats(user)
      pool = items.select { |i| i["level"] == card["level"] && !exclude.include?("vf:#{i["id"]}") }
      (i = pool.sample(random: rng)) && card(i, stats)
    end

    def words(text) = text.to_s.downcase.gsub(/[.,!?;:„“"]/, " ").split

    # [correct, cause, notes]. The words are given in the task, so this practises only where the verb goes (owner, 2026-12-13: "this
    # should be resistant to typos and break down the actual error"): each typed word is matched to a word of the clause, a word off by a
    # letter or two (maf -> mag, keinem -> keinen) is a typo, noted but not a miss. Then:
    #   right        the verb(s) close the clause (the order inside the middle is not what is practised here)
    #   verb_end     the same words, the verb not at the end
    #   verb_order   both verbs at the end, the wrong way round (musste aufstehen)
    #   other        a word missing or one that is not in the clause
    # notes: [{given:, expected:}] typos, [{missing:}] / [{extra:}] words.
    def grade(card, answer)
      given = words(answer)
      given = given.drop(1) if given.first == card["conj"].to_s.downcase
      want = words(card["form"])
      verbs = Array(card["verbs"]).map(&:downcase)
      mapped, notes = align(given, want)
      missing = want.dup
      mapped.compact.each { |w| (i = missing.index(w)) && missing.delete_at(i) }
      extras = given.each_index.select { |i| mapped[i].nil? }.map { |i| given[i] }
      notes += missing.map { |w| { "missing" => w } } + extras.map { |w| { "extra" => w } }
      words_ok = missing.empty? && extras.empty?
      seq = mapped.compact
      forms = notes.select { |n| n["form"] }
      verb_right = seq.last(verbs.size) == verbs
      # a wrong ending (keinem for keinen) is a grammar mistake, not a typo: the card is not right (owner, 2026-12-13)
      return [ false, "form", notes ] if words_ok && verb_right && forms.any?
      return [ true, nil, notes ] if words_ok && verb_right
      return [ false, "verb_order", notes ] if words_ok && seq.last(verbs.size).sort == verbs.sort
      return [ false, "verb_end", notes ] if words_ok

      [ false, "other", notes ]
    end

    # Each typed word -> the word of the clause it stands for (exact first, then the closest within 1 edit, 2 for words of 7+ letters).
    def align(given, want)
      left = want.dup
      notes = []
      mapped = given.map { |g| (i = left.index(g)) ? left.delete_at(i) : :pending }
      mapped = mapped.each_with_index.map do |m, i|
        next m unless m == :pending

        g = given[i]
        best = left.min_by { |w| distance(g, w) }
        if best && (ending_swap?(g, best) || distance(g, best) <= (best.length >= 7 ? 2 : 1))
          left.delete_at(left.index(best))
          notes << { "given" => g, "expected" => best }.merge(ending_swap?(g, best) ? { "form" => true } : {})
          best
        end
      end
      [ mapped, notes ]
    end

    ENDINGS = %w[em en er es e n s r m].freeze

    # keinem / keinen, guten / gutes, dem / den, Kindern / Kinder: the same stem, another inflection ending. A grammar mistake, never a
    # typo. A dropped final -e or -s alone (Kaffe for Kaffee) stays a typo.
    def ending_swap?(given, expected)
      return false if given == expected

      stems = ->(w) { [ w ] + ENDINGS.filter_map { |e| w.delete_suffix(e) if w.end_with?(e) && w.length - e.length >= 2 } }
      (stems.call(given) & stems.call(expected)).any? do |stem|
        a, b = given.delete_prefix(stem), expected.delete_prefix(stem)
        pair = [ a, b ].sort
        a != b && ([ "" ] + ENDINGS).include?(a) && ([ "" ] + ENDINGS).include?(b) && pair != [ "", "e" ] && pair != [ "", "s" ]
      end
    end

    def distance(a, b)
      prev = (0..b.length).to_a
      a.each_char.with_index(1) do |ca, i|
        cur = [ i ]
        b.each_char.with_index(1) { |cb, j| cur << [ prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (ca == cb ? 0 : 1) ].min }
        prev = cur
      end
      prev.last
    end
  end
end
