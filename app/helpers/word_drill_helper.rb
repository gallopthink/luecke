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

  def drill_eyebrow(drill, card)
    return t("ui.drill.eyebrow_retry") if card["retry"]

    case card["drill_kind"] || drill.kind
    when "gender" then t("ui.drill.eyebrow_gender")
    when "plural" then t("ui.drill.eyebrow_plural")
    when "verb" then t("ui.drill.eyebrow_verb")
    when "prep" then t("ui.drill.eyebrow_prep")
    else t("ui.drill.eyebrow")
    end
  end

  CASES_OF = { "akk" => %w[akk], "dat" => %w[dat], "gen" => %w[gen], "datakk" => %w[dat akk], "wechsel" => %w[akk dat] }.freeze

  # One line with the four cases: the case(s) the word takes green, the case(s) the learner picked instead red, the rest grey.
  def case_class_strip(card)
    right = CASES_OF.fetch(card["klass"], [])
    wrong = card["result"] == false ? CASES_OF.fetch(card["answer"].to_s, []) - right : []
    cells = %w[nom akk dat gen].map do |kase|
      state = right.include?(kase) ? "ok" : (wrong.include?(kase) ? "bad" : nil)
      sr = { "ok" => t("ui.feedback.right_sr"), "bad" => t("ui.feedback.table_given_sr") }[state]
      content_tag(:li, safe_join([ t("grammar_terms.case.#{kase}"), (content_tag(:span, " #{sr}", class: "vh") if sr) ].compact),
                  class: [ "casebar__c", ("casebar__c--#{state}" if state) ].compact.join(" "))
    end
    content_tag(:ul, safe_join(cells), class: "casebar", "aria-label": t("ui.drill.cases_label"))
  end

  # "Dativ", "Dativ + Akkusativ", "Wechsel: Akkusativ oder Dativ"
  def case_class_label(klass) = t("ui.drill.klass.#{klass}")

  # "mit verlangt den Dativ." / "helfen verlangt den Dativ."
  def case_fact(card) = t("ui.drill.case_fact.#{card["klass"]}", word: card["lemma"])
end
