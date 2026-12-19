module Learning
  # The clock of the timed quiz checks, fitted to the learner (owner, 2026-12-13: "fit the time to your own answer speed, based on failed
  # answers that normally succeed without the timer, and keep pushing to shorter durations"). A staircase per card kind, replayed from the
  # learner's own timed cards (no stored state): it starts at the kind's base time; a timed card missed (too late, or a wrong pick under
  # the clock: these are words answered right without it, the only ones that get a clock) makes the next one UP times longer; two right in
  # a row make it DOWN times shorter. Four-down/one-up settles where about 84 % of timed answers come out right (Levitt 1971, transformed
  # up-down method), the error rate at which practice teaches most (about 15 %, Wilson et al. 2019, "The Eighty Five Percent Rule").
  # It was two-down (about 70 % right): too tight, "I often rush to an answer because I don't have time to think or even read"
  # (owner, 2026-12-19, "Brunnen").
  module StressClock
    BASE = { "gender" => 4.0, "plural" => 6.0, "verb" => 6.0, "prep" => 7.0, "adj" => 9.0 }.freeze
    FLOOR = { "gender" => 1.5, "plural" => 2.5, "verb" => 2.5, "prep" => 3.0, "adj" => 3.5 }.freeze
    UP = 1.3
    DOWN = 0.9
    DOWN_AFTER = 4
    HISTORY_DRILLS = 40

    module_function

    # Never less than the time to read the card and decide: 2 s to decide, about 0.3 s per word read (adult silent reading, ~200-250
    # words a minute, Brysbaert 2019) of the question line, the sentence and every choice, and 0.4 s per choice to compare it (owner,
    # 2026-12-18: a 3-second card "way too fast"; 2026-12-19: "Brunnen just too tight": the question and the four forms were not counted).
    PROMPT_WORDS = 5 # "Wie lautet der Plural?", "Welcher Artikel passt?", ...

    def reading_floor(card)
      text = [ card["sentence"], card["lemma"] && !card["sentence"] ? card["lemma"] : nil ].compact.join(" ")
      words = text.scan(/[[:alpha:]]+/).size + PROMPT_WORDS
      options = Array(card["options"])
      option_words = options.sum { |o| o.to_s.scan(/[[:alpha:]]+/).size }
      (2.0 + 0.3 * (words + option_words) + 0.4 * options.size).round(1)
    end

    # The card's clock: the learner's staircase for its kind, never below the card's reading time.
    def for_card(card, clock_seconds) = [ clock_seconds.to_f, reading_floor(card) ].max.round(1)

    # {kind => seconds} for the next drill.
    def seconds(user)
      return BASE.transform_values(&:ceil) unless user

      cards = user.word_drills.order(created_at: :desc).limit(HISTORY_DRILLS).pluck(:cards).reverse.flat_map { |cs| Array(cs) }
      timed = cards.select { |c| c["stress"] && !c["result"].nil? && !c["retry"] }
      BASE.to_h do |kind, base|
        s = base
        run = 0
        timed.each do |c|
          next unless c["drill_kind"] == kind

          if c["result"] == false
            s *= UP
            run = 0
          elsif (run += 1) >= DOWN_AFTER
            s *= DOWN
            run = 0
          end
          s = s.clamp(FLOOR.fetch(kind), base * 2)
        end
        [ kind, s.round(1) ]
      end
    end
  end
end
