module Learning
  # "So entscheidet Lücke" (/so-entscheidet-luecke): every time rule of the engine with its real numbers, and where the learner stands on
  # each rule (owner, 2026-12-20: "I need to understand more of what you build. Build a full dashboard to showcase the time based rules
  # for each case" -> "give me the dashboard inside the app"). The numbers are read from the code's constants and config/learning.yml at
  # request time, so the page never drifts from what the engine does. Read-only.
  class Insight
    CALENDAR_DAYS = 21
    STATUSES = %w[mastered nearly learning weak new].freeze

    def self.call(user, at: Time.current) = new(user, at).call

    def initialize(user, at)
      @user = user
      @at = at
      @params = Config.params
    end

    def call
      rules = rule_rows
      { rules: rules, topics: topics(rules), ladder: ladder, calendar: calendar, timing: timing, words: words,
        totals: { total: rules.size, mastered: rules.count { _1[:status] == "mastered" }, weak: rules.count { _1[:status] == "weak" },
                  new: rules.count { _1[:status] == "new" } } }
    end

    private

    def state = @state ||= StateLoader.call(@user, now: @at)

    def rule_rows
      est = state.estimator(@params)
      th = @params.thresholds
      state.catalog.map do |info|
        st = state.states[info.code]
        eff = est.effective(info.code, @at)
        status = if st.nil? || st.n.zero? then "new"
                 elsif eff >= Impact.mastered_for(th, state.catalog, info.code) then "mastered"
                 elsif eff < th.weak then "weak"
                 elsif eff < th.mid then "learning"
                 else "nearly"
                 end
        recall = st&.last_seen_at && st.stability.to_f.positive? ? 2.0**(-((@at - st.last_seen_at) / 86_400.0) / st.stability) : nil
        { code: info.code, title: info.title, topic: info.topic, cefr: info.cefr, answers: st&.n.to_i, right: st&.n_correct.to_i, mastery: eff, status: status,
          tier: st&.tier, memory: st&.stability, recall: recall, due_at: st&.n.to_i.positive? ? st.due_at : nil,
          due: st&.n.to_i.positive? && est.due?(info.code, @at) }
      end
    end

    def topics(rules)
      rules.group_by { _1[:topic] }.map do |topic, rs|
        counts = STATUSES.index_with { |s| rs.count { _1[:status] == s } }
        { topic: topic, total: rs.size, counts: counts }
      end.sort_by { |t| -t[:counts]["mastered"].fdiv(t[:total]) }
    end

    # Days until the next review after n right answers in a row: rules from the stability rule (Learning::Mastery), words from
    # WordMemory's ladders.
    def ladder
      s = @params.stability
      factor = Math.log2(1.0 / @params.theta)
      mem = s.initial.to_f
      (1..7).map do |n|
        mem = [ mem * (n >= s.streak_after ? s.streak_x : s.correct_x), s.max ].min
        { n: n, rule: (mem * factor).round(1), word: WordMemory::INTERVAL_DAYS[[ n, WordMemory::INTERVAL_DAYS.size - 1 ].min],
          hard_word: WordMemory::HARD_INTERVAL_DAYS[[ n, WordMemory::HARD_INTERVAL_DAYS.size - 1 ].min] }
      end
    end

    def calendar
      today = @at.to_date
      days = (0...CALENDAR_DAYS).to_h { |i| [ today + i, { rules: 0, words: 0 } ] }
      rule_rows_due = state.states.values.select { |st| st.n.positive? && st.due_at }
      rule_rows_due.each { |st| d = [ st.due_at.in_time_zone.to_date, today ].max; days[d][:rules] += 1 if days.key?(d) }
      WordStat.where(user: @user).where.not(due_at: nil).pluck(:due_at).each do |due|
        d = [ due.in_time_zone.to_date, today ].max
        days[d][:words] += 1 if days.key?(d)
      end
      days.map { |d, v| { date: d, **v } }
    end

    KIND_NAMES = { "gender" => "Artikel (der/die/das)", "plural" => "Plural", "word" => "Nomen in Sätzen", "adj" => "Adjektivendungen",
                   "verb" => "Verbformen", "prep" => "Kasus nach Präposition", "prepchoice" => "Welche Präposition?", "vfinal" => "Verb am Ende",
                   "vocab" => "Wortschatz" }.freeze

    def words
      WordStat.where(user: @user).group_by(&:kind).map do |kind, ws|
        { kind: KIND_NAMES.fetch(kind, kind), words: ws.size, learned: ws.count { _1.streak.to_i >= WordMemory::LEARNED_STREAK },
          due: ws.count { _1.due_at && _1.due_at <= @at },
          tricky: ws.count { _1.attempts.to_i >= WordMemory::TRIP_MIN_ATTEMPTS && _1.ewma_error.to_f >= WordMemory::TRIP_ERROR } }
      end.sort_by { -_1[:words] }
    end

    # Every time rule, written from the constants it uses.
    def timing
      p = @params
      s = p.stability
      clock = StressClock::BASE
      floor = StressClock::FLOOR
      [
        [ "Satzrunden", [
          [ "Falscher Satz kommt wieder", "Du antwortest falsch", "am nächsten Tag",
            "Einmal richtig → nach #{RetryQueue::CHECK_DAYS[0]} Tag wieder, zweimal richtig → nach #{RetryQueue::CHECK_DAYS[1]} Tagen, dann fertig. Höchstens #{RetryQueue::PER_ROUND} pro Runde." ],
          [ "Regel gleich nochmal (Burst)", "Eine Regel ist neu oder vor < #{p.burst.window_minutes} Min. falsch", "≥ #{p.burst.min_gap} andere Sätze später",
            "Bis zu #{p.burst.repeats}-mal in derselben Runde, jedes Mal ein anderer Satz" ],
          [ "Wiederholung einer Regel", "Jede Antwort", "Gedächtnis × #{Math.log2(1.0 / p.theta).round(2)} (siehe Leiter)",
            "Richtig: Gedächtnis ×#{s.correct_x.to_i}, ab dem #{s.streak_after}. Richtigen in Folge ×#{s.streak_x} (höchstens #{s.max.to_i} Tage). Falsch: ÷#{(1 / s.wrong_x).to_i} (mind. #{s.min} Tag)" ],
          [ "Schnelle Korrektur zählt weniger", "Richtig < #{p.cold.minutes} Min. nach einem Fehler in derselben Regel", "–",
            "Zählt #{(p.cold.weight * 100).round} % und verlängert das Gedächtnis nicht" ],
          [ "Nichts fällig", "Keine Regel ist fällig", "–",
            "Erst Neues, dann angefangene, noch nicht sichere Regeln (schwächste zuerst), bekannte nur als letzte Möglichkeit" ],
          [ "Schwierigkeit der Runde", "Jede Runde (#{p.session.size} Sätze)", "–",
            "Schwere Plätze nach deiner Quote der letzten #{p.challenge.window}: #{p.challenge.hard_base} bei #{(p.challenge.target * 100).round} %, ±1 je #{(p.challenge.step * 100).round} Punkte (#{p.challenge.hard_min}–#{p.challenge.hard_max})" ],
          [ "Gleiches Wort", "Satzauswahl", "#{p.variety.lemma_window} Sätze der Regel", "Dasselbe Nomen/Verb nicht wieder innerhalb der letzten #{p.variety.lemma_window} Sätze der Regel, #{p.variety.session_lemma_window} der Runde" ]
        ] ],
        [ "Hängende Regel (Reparatur)", [
          [ "Wann eine Regel hängt", "≥ #{Turbo::MIN_ATTEMPTS} Antworten und unter #{(Turbo::BELOW * 100).round} %", "–",
            "Sie bekommt die Plätze #{Repair::SLOTS.join(', ')} der normalen Runden (Platz #{Repair::SLOTS.last}: die Gegen-Regel)" ],
          [ "Reparatur-Plan", "Regel hängt", "#{Repair::FIRST_DAY_ROUNDS} Runden am 1. Tag, dann #{Repair::GAPS.join(', ')} Tage Abstand",
            "Frei nach #{Repair::RELEASE_DAYS} Tagen mit allen Reparatur-Antworten richtig" ],
          [ "Erinnerung (ganzer Bildschirm)", "Erste Reparatur-Runde einer Regel, oder direkt nach einem Fehler in der Reparatur", "Knopf 3 s grau", "Höchstens einmal pro Runde; sonst keine (wird ausgeblendet, sobald du es kannst)" ],
          [ "Verpasste Wörter", "Wörter, die du in der Regel falsch hattest", "ab dem nächsten Tag", "Eins nach dem anderen, bis zu #{Turbo::WORD_REPEAT} pro Runde" ]
        ] ],
        [ "Quiz", [
          [ "Wann ein Quiz kommt", "Nach einer Runde", "nie zweimal hintereinander",
            "Ziel: #{(WordDrillTrigger::QUIZ_SHARE * 100).round} % deiner letzten #{WordDrillTrigger::SHARE_WINDOW} Antworten sind Quizkarten; über #{(WordDrillTrigger::QUIZ_SHARE_MAX * 100).round} % keins" ],
          [ "Länge", "Start des Quiz", "#{WordDrillPlay::START_MIN}–#{WordDrillPlay::TARGET_CARDS} Karten",
            "Weniger Karten, wenn du zuletzt mehr Fehler hattest; etwa #{WordDrillPlay::TARGET_CARDS} Antworten mit Wiederholungen, nie über #{WordDrillPlay::MAX_CARDS}" ],
          [ "Falsche Karte", "Du antwortest falsch", "≥ #{WordDrillPlay::RETRY_GAP} andere Karten später", "Im selben Quiz nochmal" ],
          [ "Falsch, dann richtig", "Im selben Quiz neu gelernt", "#{WordMemory::RELEARNED_HOLD_HOURS} Stunden Pause", "Dann die Tages-Leiter" ],
          [ "Wiederholung eines Worts", "Jede richtige Antwort", "#{WordMemory::INTERVAL_DAYS.drop(1).join(', ')} Tage",
            "Ab #{WordMemory::HARD_WRONG} Fehlern ein extra 1-Tag-Schritt. Ein Fehler startet die Leiter neu" ],
          [ "Wort gilt als gelernt", "#{WordMemory::LEARNED_STREAK}-mal richtig in Folge", "an verschiedenen Tagen", "Ein Fehler beendet die Serie" ],
          [ "Antwort-Uhr", "Wiederholung eines sicheren Worts", "#{clock["gender"].to_i} s (Artikel) … #{clock["adj"].to_i} s (Adjektive)",
            "#{StressClock::DOWN_AFTER}-mal richtig: #{((1 - StressClock::DOWN) * 100).round} % weniger Zeit; ein Fehler: #{((StressClock::UP - 1) * 100).round} % mehr (mind. #{floor["gender"]}–#{floor["adj"]} s)" ],
          [ "Präposition tippen", "#{PrepChoice::TYPED_AFTER}-mal richtig in Folge in einer Gruppe", "–", "Die Präposition wird getippt, keine Auswahl" ],
          [ "Adjektiv-Paare", "Ähnliches Paar (der neue / den neuen)", "höchstens #{WordDrillPlay::PAIR_SHOWN_MAX}-mal nebeneinander",
            "Dann eine Seite allein; getippt ab #{WordDrillPlay::TYPED_ADJ_AFTER}-mal" ]
        ] ],
        [ "Schwierigkeit", [
          [ "Schwerere Sätze (Stufe 1–5)", "Deine letzten #{p.tier.window} Antworten einer Regel", "≥ #{p.tier.min_since_change} Antworten seit dem letzten Wechsel",
            "#{(p.tier.up_accuracy * p.tier.window).round} von #{p.tier.window} richtig → Stufe +1; #{p.tier.down_misses} Fehler → Stufe −1" ],
          [ "Neue Regeln", "Voraussetzungen sitzen (≥ #{(p.thresholds.prereq * 100).round} %)", "–",
            "Höchstens #{p.selector.level_cap} Niveau über deiner Einschätzung; ‚neu' bis #{p.selector.frontier_max_attempts} Antworten" ],
          [ "Gemeistert", "Beherrschung (mit Vergessen) ≥ #{(p.thresholds.mastered * 100).round} %", "–", "Wichtige Regeln brauchen bis zu 90 %" ]
        ] ]
      ]
    end
  end
end
