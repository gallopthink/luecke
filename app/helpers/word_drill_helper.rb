module WordDrillHelper
  # The memory hook of a word card, as a German sentence (the card carries [kind, suffix]).
  def drill_cue(card)
    kind, suffix = Array(card["cue"])
    case kind
    when "e" then t("ui.drill.cue_e")
    when "suffix" then t("ui.drill.cue_suffix", suffix: suffix)
    when "exception" then t("ui.drill.cue_exception")
    when "er" then t("ui.drill.cue_er")
    else t("ui.drill.cue_plain")
    end
  end

  # "der Kunde hat die n-Deklination." / "der Chef hat keine n-Deklination."
  def drill_fact(word_card)
    word_card["n_decl"] ? t("ui.drill.fact_yes", word: word_card["forms"]["nom"]) : t("ui.drill.fact_no", word: word_card["forms"]["nom"])
  end

  # "Endung -ung: Wörter mit dieser Endung sind meistens feminin." (the card carries [gender, ending] or nil)
  def gender_hint(card)
    gender, suffix = Array(card["hint"])
    case gender
    when "f" then t("ui.drill.hint_f", suffix: suffix)
    when "n" then t("ui.drill.hint_n", suffix: suffix)
    when "m" then t("ui.drill.hint_m", suffix: suffix)
    end
  end

  # A drill sentence with its gap; a plural gap gets the Plural pill and flashes like in the sentences (owner, 2026-12-06: "there was no
  # flashing here").
  def drill_sentence(card)
    before, after = card["sentence"].to_s.split("___", 2)
    plural = card["gn"] == "pl"
    pill = plural ? content_tag(:span, content_tag(:span, t("ui.exercise.number_label.pl"), class: "gap__tag gap__tag--pl"), class: "gap__tags", "aria-hidden": "true") : "".html_safe
    classes = [ "gap", ("gap--pl" if plural) ].compact.join(" ")
    n = card["form"].to_s.split.size
    # one box per word, as in the sentence rounds (owner, 2026-12-20: "no separated space for each word")
    gap = if n > 1
      content_tag(:span, safe_join(Array.new(n) { |i| content_tag(:span, (i.zero? ? pill : "".html_safe), class: classes) }), class: "gaps", role: "img", "aria-label": t("ui.exercise.gap_words", count: n))
    else
      content_tag(:span, pill, class: classes, role: "img", "aria-label": t("ui.exercise.gap"))
    end
    safe_join([ glossed(before.to_s), " ", gap, " ", glossed(after.to_s) ])
  end

  # A quiz sentence with one gap ("___") and the word popovers of the learner's language around it (as in the sentence rounds; owner,
  # 2026-12-13: "the translation on the quiz seems broken": the quiz had none).
  def drill_glossed_gap(sentence)
    before, after = sentence.to_s.split("___", 2)
    return glossed(sentence.to_s) if after.nil?

    safe_join([ glossed(before.to_s), "___", glossed(after.to_s) ])
  end

  # One sentence of a look-alike pair card: the word that decides (der / ein / viele, or nothing) underlined, then the gap or, after the
  # answer, the adjective with its ending marked (owner, 2026-12-13: "the UI needs to be improved for the double sentences").
  # the plural gap carries the same "Plural" tag as the other adjective cards (owner, 2026-12-13)
  def pair_gap(plural)
    pill = plural ? content_tag(:span, content_tag(:span, t("ui.exercise.number_label.pl"), class: "gap__tag gap__tag--pl"), class: "gap__tags", "aria-hidden": "true") : "".html_safe
    content_tag(:span, pill, class: [ "gap", ("gap--pl" if plural) ].compact.join(" "), role: "img", "aria-label": t("ui.exercise.gap"))
  end

  def pair_sentence(line, filled: false, plural: false)
    before, after = line["sentence"].to_s.split("___", 2)
    det = line["det"].to_s
    before = before.to_s
    # genitive/dative pairs: the cue is the noun after the gap (Wassers / Wasser), not an article
    if line["noun_cue"].present? && after.to_s.lstrip.start_with?(line["noun_cue"])
      noun = line["noun_cue"]
      rest = after.to_s.lstrip.delete_prefix(noun)
      middle = filled ? content_tag(:span, safe_join([ line["form"].to_s.delete_suffix(line["ending"].to_s), content_tag(:span, line["ending"], class: "pair__ending") ]), class: "pair__adj")
                      : pair_gap(plural)
      return safe_join([ glossed(before.to_s), middle, " ", content_tag(:span, noun, class: "pair__cue", lang: "de"), glossed(rest) ])
    end
    cue = if det.present? && before.rstrip.end_with?(det)
            head = before.rstrip.delete_suffix(det)
            safe_join([ glossed(head), content_tag(:span, det, class: "pair__cue"), " " ])
          else
            safe_join([ glossed(before), content_tag(:span, "∅", class: "pair__cue pair__cue--none", title: t("ui.drill.pair.no_article")), " " ])
          end
    middle = if filled
               stem = line["form"].to_s.delete_suffix(line["ending"].to_s)
               content_tag(:span, safe_join([ stem, content_tag(:span, line["ending"], class: "pair__ending") ]), class: "pair__adj")
             else
               pair_gap(plural)
             end
    safe_join([ cue, middle, glossed(after.to_s) ])
  end

  # which explanation a pair card ends with
  def pair_reason_key(card)
    case card["kind"]
    when "gen-dat" then "strong-gen"
    when "case" then "case-#{card["lines"].first["decl"]}-#{card["gn"]}"
    else card["lines"].map { |l| l["decl"] }.sort.join("-")
    end
  end

  # "Richtig!", "Nicht ganz." or, when the clock ran out, "Zu langsam."
  def drill_result_title(card, correct)
    return t("ui.drill.right") if correct

    card["late"] ? t("ui.drill.too_slow") : t("ui.drill.wrong")
  end

  # The kind of word practised; a retry says nothing about being a retry (omakase, owner 2026-12-02).
  def drill_eyebrow(drill, card)
    case card["drill_kind"] || drill.kind
    when "gender" then t("ui.drill.eyebrow_gender")
    when "plural" then t("ui.drill.eyebrow_plural")
    when "verb" then t("ui.drill.eyebrow_verb")
    when "prep" then t("ui.drill.eyebrow_prep")
    when "adj" then t("ui.drill.eyebrow_adj")
    when "vfinal" then t("ui.drill.eyebrow_vfinal")
    when "prepchoice" then t("ui.drill.eyebrow_prepchoice")
    when "vocab" then t("ui.drill.eyebrow_vocab")
    else t("ui.drill.eyebrow")
    end
  end

  # One line with the answer choices of a case card.
  def case_class_strip(card)
    # The four choices exactly as they were on the buttons ("Dativ + Akkusativ" is ONE choice): the right one green, the learner's pick red.
    # (Splitting "Dativ + Akkusativ" into a red Akkusativ and a green Dativ cell read as "you got one of two right" — owner, 2026-12-02.)
    picked = card["result"] == false ? card["answer"].to_s : nil
    cells = Array(card["options"]).map do |klass|
      state = klass == card["klass"] ? "ok" : (klass == picked ? "bad" : nil)
      sr = { "ok" => t("ui.feedback.right_sr"), "bad" => t("ui.feedback.table_given_sr") }[state]
      content_tag(:li, safe_join([ case_class_label(klass), (content_tag(:span, " #{sr}", class: "vh") if sr) ].compact),
                  class: [ "casebar__c", ("casebar__c--#{state}" if state) ].compact.join(" "))
    end
    content_tag(:ul, safe_join(cells), class: "casebar casebar--words", "aria-label": t("ui.drill.cases_label"))
  end

  # The choices of a gender or plural card as one bar, like the case grid of a sentence: the right one green, the learner's wrong pick red.
  # gender: "der Tisch | die Tisch | das Tisch" with the real article green; plural: the four offered forms.
  # DO NOT REMOVE (owner requirement, 2026-12-09): the declension grid of an adjective card, see word_drills/show.html.erb.
  def drill_adj_table(card)
    return nil unless card["format"] == "adj" && card["decl"] && card["case"] && card["gn"]

    picked = card["result"] == false ? Learning::AdjCards.adj_part(card["answer"], card) : nil
    # the adjective was right and only the noun was wrong ("voller Blume"): no ending to mark as wrong (it marked Nominativ maskulin -er)
    picked = nil if picked && picked == Learning::AdjCards.adj_part(card["form"], card)
    Content::WordExplainer.adj_grid(decl: card["decl"], kase: card["case"], gn: card["gn"], given: picked)
  end

  # When the wrong ending is the one of another article type ("kurzen Schulungen": the -en of "die kurzen Schulungen"), the grid of one
  # article type marks cells that say nothing; this table puts the article types side by side for this gender instead: rows the four
  # cases, columns "no article / viele" | "der, die, alle, diese" | "ein, kein, mein" (singular), the adjective in each (owner, 2026-12-13:
  # "this error should clearly be identified as the strong/weak thing, so don't show the table of endings; show adjective vs not, die / alle").
  def drill_decl_contrast_table(card)
    return nil unless card["format"] == "adj" && card["result"] == false && card["answer"].present?
    return nil unless Learning::AdjCards.declension_slip_answer?(card, card["answer"]) && !Learning::AdjCards.case_slip(card, card["answer"])
    # only when the learner's history shows this confusion (the look-alike pair or the "-en" default missed twice or more), not for
    # every adjective mistake (owner, 2026-12-13)
    return nil unless decl_confusion_known?(card)

    paradigms = Grammar::Registry.current.paradigms
    gn = card["gn"]
    adj = Learning::AdjCards.adj_part(card["form"], card)
    stem = adj.delete_suffix(card["ending"].to_s)
    picked = Learning::AdjCards.adj_part(card["answer"], card).delete_prefix(stem)
    decls = gn == "pl" ? %w[strong weak] : %w[strong weak mixed]
    headers = decls.map { |d| t("ui.drill.decl_table.#{gn == "pl" ? "pl" : "sg"}.#{d}") }
    rows = %w[nom akk dat gen].map do |k|
      cells = decls.map do |d|
        e = paradigms.adj_ending(d, k, gn)
        state = if k == card["case"] && d == card["decl"] then "expected"
                elsif k == card["case"] && e == picked then "given"
                end
        { text: e ? "#{stem}#{e}" : "–", state: state }
      end
      { label: t("ui.drill.adj.case.#{k}"), cells: cells }
    end
    { caption: t("ui.drill.decl_table.caption", gn: t("ui.drill.adj.gn.#{gn}")), headers: headers, rows: rows }
  end

  # The line on top of a card's grid: what was asked, what was picked, what was right. The choices and the sentence are often scrolled
  # away by the time the grids are read, and with two grids it is easy to lose which word was yours (owner, 2026-12-13).
  def drill_table_recall(card)
    return nil unless card["format"] == "adj" && card["case"] && card["gn"]

    asked = [ t("ui.drill.adj.case.#{card["case"]}", default: card["case"]), t("ui.drill.adj.gn.#{card["gn"]}", default: card["gn"]) ].join(" · ")
    { asked: asked, given: (card["answer"].to_s if card["result"] == false), expected: card["form"].to_s, typed: card["typed"] }
  end

  def decl_confusion_known?(card)
    user = respond_to?(:current_user) ? current_user : nil
    return false unless user

    keys = [ Learning::ContrastCards.key_for(card["decl"], card["case"], card["gn"]), "habit:en" ].compact
    WordStat.where(user_id: user.id, kind: "adj", lemma: keys).where("wrong >= 2").exists?
  end

  # The article's own grid on a phrase card ("den neuen Schrank"), above the adjective's: the right form marked, the learner's article red.
  def drill_det_table(card)
    return nil unless card["format"] == "adj" && card["det"].present? && card["det_type"].present?

    picked = card["result"] == false ? card["answer"].to_s.split.first : nil
    picked = nil if picked&.casecmp?(card["det"].to_s)
    Content::WordExplainer.det_grid(det_type: card["det_type"], lemma: card["det_lemma"], kase: card["case"], gn: card["gn"], given: picked)
  end

  def choice_strip(card)
    # a typed card had no choices: not the four options afterwards (owner, 2026-12-27: "this is not an mc"), but the same correction
    # bar, with what was typed (red) and the right form (green) only (owner: "it was good the way it was before")
    if card["typed"]
      typed = card["answer"].to_s
      right = card["form"].to_s
      cells = [ ([ typed, "bad" ] if card["result"] == false && typed.present?), [ right, "ok" ] ].compact.map do |text, state|
        sr = { "ok" => t("ui.feedback.right_sr"), "bad" => t("ui.feedback.table_given_sr") }[state]
        content_tag(:li, safe_join([ text, content_tag(:span, " #{sr}", class: "vh") ]), class: "casebar__c casebar__c--#{state}", lang: "de")
      end
      return content_tag(:ul, safe_join(cells), class: "casebar casebar--words")
    end

    if card["format"] == "gender"
      choices = %w[der die das].map { |a| [ a, "#{a} #{card["lemma"]}" ] }
      right = card["article"]
    elsif card["format"] == "prepchoice"
      choices = Array(card["options"]).map { |o| [ o, o ] }
      right = card["form"]
    elsif %w[adj vocab].include?(card["format"])
      choices = Array(card["options"]).map { |o| [ o, o ] }
      right = card["form"]
    elsif card["format"] == "pron"
      right_case = card["form_case"] || card["klass"]
      other = card["other_case"] || (right_case == "dat" ? "akk" : "dat")
      case_of = ->(o) { card.dig("cases", o) || (o == card["form"] ? right_case : other) }
      # the forms only, no case names: practice, not theory (owner, 2026-12-13)
      choices = Array(card["options"]).map { |o| [ o, o ] }
      right = card["form"]
    else
      choices = Array(card["options"]).map { |o| [ o, "die #{o}" ] }
      right = card["plural"]
    end
    picked = card["answer"].to_s
    cells = choices.map do |value, text|
      state = value == right ? "ok" : (value == picked ? "bad" : nil)
      sr = { "ok" => t("ui.feedback.right_sr"), "bad" => t("ui.feedback.table_given_sr") }[state]
      content_tag(:li, safe_join([ text, (content_tag(:span, " #{sr}", class: "vh") if sr) ].compact),
                  class: [ "casebar__c", ("casebar__c--#{state}" if state) ].compact.join(" "), lang: "de")
    end
    content_tag(:ul, safe_join(cells), class: "casebar casebar--words")
  end

  # "Dativ", "Dativ + Akkusativ", "Wechsel: Akkusativ oder Dativ"
  def case_class_label(klass) = t("ui.drill.klass.#{klass}")

  # "Genitiv maskulin, ohne Artikel: -en" / "Akkusativ Plural, nach „einige“: -e"
  # alle / beide / sämtliche work like "die" (alle fleißigen Kollegen), unlike viele / einige (viele fleißige Kollegen): named, so the
  # two are not confused (owner, 2026-12-13: "this one -en but the viele sentence had -e???")
  ARTICLE_LIKE = %w[alle allen aller beide beiden beider sämtliche sämtlichen sämtlicher].freeze

  def adj_article_like(card)
    before = card["sentence"].to_s.split("___").first.to_s.split(/\s+/).last.to_s.downcase
    ARTICLE_LIKE.include?(before) ? before : nil
  end

  def adj_fact(card)
    q = adj_quantifier(card)
    al = adj_article_like(card)
    decl = if q then t("ui.drill.adj.decl.after", word: q)
           elsif al then t("ui.drill.adj.decl.after_article_like", word: al)
           else t("ui.drill.adj.decl.#{card["decl"]}", default: "")
           end
    t("ui.drill.adj_fact", case: t("ui.drill.adj.case.#{card["case"]}", default: card["case"].to_s), gn: t("ui.drill.adj.gn.#{card["gn"]}", default: card["gn"].to_s),
                           decl: decl, ending: card["ending"])
  end

  # einige / viele / wenige / mehrere ... are not articles: the explanation names the word instead of "ohne Artikel" (owner, 2026-12-09:
  # "einige is already showing the e ending right?"). The list lives in Learning::AdjCards::QUANTIFIERS.
  def adj_quantifier(card) = Learning::AdjCards.quantifier(card)

  DEF_ARTICLE = { "nom" => { "m" => "der", "f" => "die", "n" => "das", "pl" => "die" }, "akk" => { "m" => "den", "f" => "die", "n" => "das", "pl" => "die" },
                  "dat" => { "m" => "dem", "f" => "der", "n" => "dem", "pl" => "den" }, "gen" => { "m" => "des", "f" => "der", "n" => "des", "pl" => "der" } }.freeze

  # Why THIS ending: the one idea behind adjective endings (whoever shows the case - article, adjective or the noun's -s), so -en and -er
  # in the Genitiv stop looking random (owner, 2026-12-06: "I don't understand why adjectives sometimes take -en or -er in the Genitiv").
  def adj_rule(card)
    kase, gn, ending = card["case"].to_s, card["gn"].to_s, card["ending"].to_s
    article = DEF_ARTICLE.dig(kase, gn) or return nil
    if (q = adj_quantifier(card))
      return t("ui.drill.adj.rule.after_quantifier", word: q, ending: ending, example: card["full"].to_s[/#{Regexp.escape(q)} #{Regexp.escape(card["form"].to_s)} [[:alpha:]]+/i] || "#{q} #{card["form"]}")
    end

    case card["decl"]
    when "strong"
      if kase == "gen" then t(%w[m n].include?(gn) ? "ui.drill.adj.rule.strong_gen" : "ui.drill.adj.rule.strong_gen_fpl")
      else t("ui.drill.adj.rule.strong", article: article, ending: ending)
      end
    when "weak" then t("ui.drill.adj.rule.weak")
    when "mixed" then %w[er es].include?(ending) ? t("ui.drill.adj.rule.mixed_strong", article: article, ending: ending) : t("ui.drill.adj.rule.mixed_weak")
    end
  end

  # "mit verlangt den Dativ." / "helfen verlangt den Dativ."
  def case_fact(card) = t("ui.drill.case_fact.#{card["klass"]}", word: card["lemma"])
end
