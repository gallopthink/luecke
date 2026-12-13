# The owner's debug view in plain tables (owner, 2026-12-13: "always expanded, a readable table, not JSON").
module OwnerDebugHelper
  KIND_NAMES = { "gender" => "Genus", "plural" => "Plural", "verb" => "Verb (Fall)", "prep" => "Präposition", "adj" => "Adjektiv",
                 "vfinal" => "Satzbau", "vocab" => "Wortschatz", "word" => "Wort im Satz" }.freeze
  CAUSE_NAMES = AnalysesHelper::CAUSE_NAMES

  def dbg_bool(value)
    return "–" if value.nil?

    value ? content_tag(:span, "✓ ja", class: "yes") : content_tag(:span, "✗ nein", class: "no")
  end

  def dbg_result(ok) = ok ? content_tag(:span, "✓ richtig", class: "yes") : content_tag(:span, "✗ falsch", class: "no")

  def dbg_time(iso)
    return "–" if iso.blank?

    time = iso.is_a?(String) ? Time.zone.parse(iso) : iso
    time ? l(time, format: "%d.%m. %H:%M") : "–"
  end

  def dbg_kind(kind) = KIND_NAMES.fetch(kind.to_s, kind.to_s)

  # A memory key in words: "ex:<exercise>:<slot>" (an adjective card: the exercise's id and the adjective's position) shows as its phrase
  # ("dieser neuen Wohnung"), not the raw id (owner, 2026-12-13: "what is this ex:ex_T7F5…?"). The raw key stays in the tooltip.
  def dbg_lemma(lemma)
    label = Learning::Dashboard.label_for(nil, lemma)
    content_tag(:b, label, lang: "de", title: (lemma.to_s if label.to_s != lemma.to_s))
  rescue StandardError
    content_tag(:b, lemma, lang: "de")
  end

  # "wird geübt" / "im Gedächtnis" / "gelernt" from a DebugLog.stat_line
  def dbg_state(line)
    return "neu (noch kein Eintrag)" if line.blank?
    return "gelernt (aus dem Quiz)" if line["learned"] || line["settled"]

    line["needed"] ? "wird geübt (fällig oder falsch)" : "im Gedächtnis (wartet auf die Wiederholung)"
  end

  # Why a quiz card is in the drill, in words.
  def dbg_why(card, drill)
    return "Kurzfrage vor der Korrektur von Karte #{card["probe_for"].to_i + 1} (welcher Grund passt?)" if card["probe_for"]
    return "Zeitdruck-Check eines gelernten Worts (#{card["seconds"]} s)" if card["stress"]
    return "Kontrolle: nach einem Fehler richtig, noch einmal später" if card["check"]
    return "Wiederholung nach einem Fehler in diesem Quiz" if card["retry"]
    return "Neu: noch nie geübt" if card["new"]
    return "Satzbau-Übung (läuft in jedem Quiz mit)" if card["format"] == "vfinal"

    "Fällig: im Wortgedächtnis falsch oder zur Wiederholung dran (Quiz: #{drill.reason.presence || "normal"})"
  end

  def dbg_memory_rows(line)
    return [ [ "Eintrag", "noch keiner" ] ] if line.blank?

    [ [ "Versuche / falsch", "#{line["attempts"]} / #{line["wrong"]}" ], [ "Serie richtig", line["streak"].to_s ],
      [ "Fehlerquote (gleitend)", "#{(line["ewma"].to_f * 100).round} %" ], [ "Zuletzt", line["last"].nil? ? "–" : dbg_result(line["last"]) ],
      [ "Nächste Wiederholung", dbg_time(line["due"]) ], [ "Zustand", dbg_state(line) ], [ "Fehlerrisiko", "#{(line["risk"].to_f * 100).round} %" ] ]
  end
end
