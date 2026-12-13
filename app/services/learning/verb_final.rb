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

    # The learner's own typing pace, in characters per second: the median of the right untimed clauses they typed (the page measures
    # from showing the card to sending it, reading included). DEFAULT_CPS until there are 3. Owner, 2026-12-13: "the time is too tight,
    # I'm a quick typer; the timing should fit the typing speed of the user".
    DEFAULT_CPS = 2.5
    MARGIN = 1.6     # the clock starts at 1.6 x the learner's usual time for that clause...
    TIGHTEST = 1.15  # ...and never gets below 1.15 x, however long the level keeps coming out right

    def typing_cps(user)
      rates = user.word_drills.order(created_at: :desc).limit(30).flat_map do |d|
        Array(d.cards).filter_map do |c|
          next unless c["format"] == KIND && c["result"] == true && c["seconds"].nil? && c["elapsed_ms"].to_i.positive?

          (c["clause"].to_s.length + c["answer"].to_s.length).fdiv(c["elapsed_ms"] / 1000.0)
        end
      end
      return DEFAULT_CPS if rates.size < 3

      rates.sort[rates.size / 2].clamp(0.8, 12.0)
    end

    # Seconds for a clause under the clock: what this learner usually needs to read the two sentences and type the clause, with a
    # margin that narrows from 1.6 to 1.15 as the level keeps coming out right.
    def seconds_for(item, stat, cps = DEFAULT_CPS)
      return nil unless timed?(stat)

      usual = (item["clause"].length + item["answer"].length) / cps.to_f
      margin = [ MARGIN - 0.05 * (stat.attempts.to_i - TIMER_AFTER), TIGHTEST ].max
      (usual * margin + 1).ceil
    end

    # The text before the gap: "Ich bin müde, weil …" or, with the subordinate clause first, "Weil die Nacht kurz war, …".
    def lead(item) = item["lead"].presence || "#{item["main"].sub(/[.?!]\z/, "")}, #{item["conj"]}"

    def card(item, stats, cps = DEFAULT_CPS)
      level_stat = stats["level:#{item["level"]}"]
      { "format" => KIND, "drill_kind" => KIND, "lemma" => "vf:#{item["id"]}", "level" => item["level"], "main" => item["main"],
        "conj" => item["conj"], "clause" => item["clause"], "form" => item["answer"], "verbs" => item["verbs"],
        "type" => item["type"] || "end", "lead" => lead(item), "decoy" => decoy(item),
        "full" => "#{lead(item)} #{item["answer"]}#{item["main"].end_with?("?") && item["lead"].blank? ? "?" : "."}",
        "seconds" => seconds_for(item, level_stat, cps), "result" => nil, "answer" => nil, "new" => false }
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
      # every drill mixes connectors that send the verb to the end with ones that do not, in a shuffled order, so the order has to be
      # decided each time (interleaving of confusable categories)
      ends, others = ranked.partition { |i| (i["type"] || "end") == "end" }
      picked = (ends.first((count + 1) / 2) + others.first(count / 2 + 1)).first(count)
      picked += (ranked - picked).first(count - picked.size)
      cps = typing_cps(user)
      picked.shuffle(random: rng).map { |i| card(i, stats, cps) }
    end

    # One word card that does not belong (the verb in the wrong person: "waren" next to "war"), so the cards are not only put in order.
    VERB_SWAP = { "ist" => "sind", "sind" => "ist", "war" => "waren", "waren" => "war", "hat" => "haben", "haben" => "hat", "habe" => "hat",
                  "kann" => "können", "kannst" => "kann", "muss" => "müssen", "will" => "wollen", "bin" => "ist", "bist" => "ist",
                  "hast" => "hat", "habt" => "habt" }.freeze

    def decoy(item)
      v = Array(item["verbs"]).last.to_s
      return nil if v.empty?

      swap = VERB_SWAP[v.downcase] ||
             (v.end_with?("en") ? "#{v.delete_suffix("en")}t" : (v.end_with?("t") ? "#{v.delete_suffix("t")}en" : "#{v}en"))
      swap == v || item["answer"].to_s.split.include?(swap) ? nil : swap
    end

    # Another sentence of the same level, for a retry.
    def retry_card(user, card, exclude:, rng: Random.new)
      stats = level_stats(user)
      pool = items.select { |i| i["level"] == card["level"] && !exclude.include?("vf:#{i["id"]}") }
      (i = pool.sample(random: rng)) && card(i, stats, typing_cps(user))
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
      # the verb(s) at the end, or for the other connectors at their own place in the answer (denn: second, deshalb: right after it)
      verb_right = if (card["type"] || "end") == "end" then seq.last(verbs.size) == verbs
                   else verbs.all? { |v| seq.index(v) && seq.index(v) == want.index(v) }
                   end
      # a wrong ending (keinem for keinen) is a grammar mistake, not a typo: the card is not right (owner, 2026-12-13)
      return [ false, "form", notes ] if words_ok && verb_right && forms.any?
      return [ true, nil, notes ] if words_ok && verb_right
      return [ false, card["type"], notes ] if words_ok && %w[v2 inv front].include?(card["type"])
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
