module Learning
  # Which preposition? A multiple-choice card in every mixed quiz (owner, 2026-12-16: "drill more sentence structure and selecting the
  # correct preposition for context"). The sentences are Lücke's own preposition sentences (data/grammar/prep_seeds.yaml); the card shows
  # the sentence with only the preposition missing ("Ich warte ___ den Bus.") and four prepositions of the same family: place, time,
  # verb + preposition or da-/wo-words, contractions against contractions, so the shape of the choices gives nothing away.
  # Word memory: "pc:<seed id>" per sentence (kind "prepchoice"). Missed sentences come back first, then unseen ones, then the oldest;
  # each quiz mixes the families (interleaving of confusable categories).
  module PrepChoice
    KIND = "prepchoice"
    PER_DRILL = 3

    PLAIN = %w[in an auf bei zu nach aus von über für um mit vor seit ab bis].freeze
    CONTRACTED = %w[im am zum zur beim vom ins ans aufs].freeze
    FAMILY = {
      "ort_wo" => %w[in an auf bei zu nach aus von], "ort_wohin" => %w[in an auf bei zu nach aus von], "ort_woher" => %w[in an auf bei zu nach aus von],
      "zeit_punkt" => %w[an in um zu seit vor ab bis für nach], "zeit_dauer" => %w[seit vor in ab bis für nach um],
      "verb_akk" => %w[auf an über für um von mit nach vor zu bei], "verb_dat" => %w[auf an über für um von mit nach vor zu bei aus],
      "fest_akk" => %w[durch für gegen ohne um], "fest_dat" => %w[aus bei mit nach seit von zu gegenüber außer],
      "fest_gen" => %w[wegen trotz während statt innerhalb außerhalb aufgrund],
      "da" => %w[darauf daran darüber dafür darum davon damit dazu worauf woran worüber wofür worum wovon womit wozu]
    }.freeze

    module_function

    def items
      @items ||= begin
        path = Rails.root.join("data/grammar/prep_seeds.yaml")
        File.exist?(path) ? YAML.load_file(path)["sentences"].map(&:freeze).freeze : [].freeze
      end
    end

    CORPUS_SAMPLE = 200

    # A corpus preposition sentence (Content::Corpus::PrepImporter) as an item: id "ex:<public id>".
    def item_from(ex)
      { "id" => "ex:#{ex.public_id}", "sentence" => "#{ex.sentence_before} ___#{ex.sentence_after}", "answers" => ex.answers, "gap" => ex.gap,
        "trigger" => { "text_de" => ex.trigger_text_de }, "cefr" => ex.cefr }
    end

    def corpus_scope = ::Exercise.where(source: "corpus", status: "active").where("source_ref LIKE ?", "tatoeba:%:pp")

    def item(id)
      id = id.to_s
      return items.find { |i| i["id"] == id } unless id.start_with?("ex:")

      (ex = corpus_scope.find_by(public_id: id.delete_prefix("ex:"))) && item_from(ex)
    end

    # The hand-written sentences, a random sample of the corpus sentences, and every corpus sentence the learner missed before.
    def pool_for(user, rng)
      missed = stats(user).select { |l, s| l.start_with?("pc:ex:") && s.last_result == false && Learning::WordMemory.due?(s, Time.current) }.keys.map { |l| l.delete_prefix("pc:ex:") }
      sample = corpus_scope.where(public_id: missed).to_a + corpus_scope.order(Arel.sql("RANDOM()")).limit(CORPUS_SAMPLE).to_a
      items + sample.uniq(&:id).map { |ex| item_from(ex) }
    end

    def stats(user) = WordTracker.stats_for(user, kind: KIND)

    def kind_of(item) = item.dig("gap", "kind")

    # The answer's first word is the preposition; the rest of the answer stays in the sentence.
    def split(answer)
      prep, *rest = answer.split
      [ prep, rest.join(" ") ]
    end

    # Every way of writing a right answer: the preposition, an alternative with the same rest, a contraction written out ("an das").
    def accepted(item)
      prep, rest = split(item["answers"].first)
      right = item["answers"].filter_map { |a| p, r = split(a); p if r == rest }
      (right + right.filter_map { |p| LONG[p] }).uniq
    end

    def options(item, rng)
      prep, rest = split(item["answers"].first)
      right = item["answers"].filter_map { |a| p, r = split(a); p if r == rest } # an alternative with the same rest is just as right
      pool = if kind_of(item) == "da"
        FAMILY["da"].select { |w| w.start_with?(prep.start_with?("wo") ? "wo" : "da") }
      elsif CONTRACTED.include?(prep)
        kind_of(item).start_with?("zeit") ? %w[am im um zum vom ins beim] : CONTRACTED
      else
        FAMILY.fetch(kind_of(item), PLAIN)
      end
      distractors = (pool - right).shuffle(random: rng).first(3)
      ([ prep ] + distractors).shuffle(random: rng)
    end

    # Once a family is held (three right in a row), its cards are typed, not chosen: the four choices let one recognise "ans" where
    # one would not produce it (owner, 2026-12-19: "I would have got it wrong, but could tell from the multiple choice").
    TYPED_AFTER = 3
    LONG = { "am" => "an dem", "ans" => "an das", "im" => "in dem", "ins" => "in das", "zum" => "zu dem", "zur" => "zu der",
             "beim" => "bei dem", "vom" => "von dem", "aufs" => "auf das" }.freeze

    def family_key(family) = "pcf:#{family}"

    def card(item, rng, typed: false)
      prep, rest = split(item["answers"].first)
      sentence = item["sentence"].sub("___", rest.empty? ? "___" : "___ #{rest}")
      { "format" => KIND, "typed" => typed, "accepted" => accepted(item), "drill_kind" => KIND, "lemma" => "pc:#{item["id"]}", "family" => kind_of(item), "sentence" => sentence,
        "form" => prep, "options" => options(item, rng), "why" => item.dig("trigger", "text_de"),
        "full" => item["sentence"].sub("___", item["answers"].first), "result" => nil, "answer" => nil, "new" => false,
        "hint" => hint(item) }.compact
    end

    # Place and time sentences: what the phrase is about, for the hint in the learner's language (Content::PrepHint), as in the rounds.
    def hint(item)
      kind = kind_of(item).to_s
      return nil unless Content::PrepHint::QUESTIONS.key?(kind)

      noun = item["answers"].first.to_s.split.last.to_s
      { "kind" => kind, "noun" => noun.match?(/\A[[:upper:]]/) ? noun : nil, "prep" => item["answers"].first.to_s.split.first.to_s.downcase }
    end

    def reachable?(item, user)
      level = Catalog.level_index(user.try(:level_estimate).presence || "A1") || 0
      (Catalog.level_index(item["cefr"]) || 0) <= level + 1
    end

    # Cards for one quiz: missed sentences first, then unseen, then the longest unseen; one family at most twice.
    def cards_for(user, at:, rng: Random.new, count: PER_DRILL, exclude: [])
      st = stats(user)
      pool = pool_for(user, rng).select { |i| reachable?(i, user) && !exclude.include?("pc:#{i["id"]}") }
      ranked = pool.shuffle(random: rng).sort_by do |i|
        s = st["pc:#{i["id"]}"]
        [ s&.last_result == false ? 0 : (s ? 2 : 1), s&.last_seen_at || Time.at(0) ]
      end
      picked = []
      per_family = Hash.new(0)
      ranked.each do |i|
        break if picked.size >= count
        next if per_family[kind_of(i)] >= 2 || picked.any? { |p| p["answers"].first == i["answers"].first }

        picked << i
        per_family[kind_of(i)] += 1
      end
      picked.map { |i| card(i, rng, typed: st[family_key(kind_of(i))]&.streak.to_i >= TYPED_AFTER) }
    end

    # Another sentence of the same family, for a retry (never the same sentence).
    def retry_card(user, card, exclude:, rng: Random.new)
      pool = pool_for(user, rng).select { |i| kind_of(i) == card["family"] && !exclude.include?("pc:#{i["id"]}") && reachable?(i, user) }
      (i = pool.sample(random: rng)) && card(i, rng, typed: card["typed"])
    end

    def grade(card, answer)
      if card["typed"]
        typed = answer.to_s.strip.downcase.gsub(/\s+/, " ")
        return nil if typed.empty?

        correct = Array(card["accepted"]).presence&.include?(typed) || typed == card["form"]
      else
        return nil unless card["options"].include?(answer)

        correct = answer == card["form"]
      end
      [ correct, { card["lemma"] => correct, family_key(card["family"]) => correct } ]
    end
  end
end
