module Content
  # Which verb (or adjective) asks for the preposition in a sentence, so its explanation can name it (owner, 2026-12-20: "Das Verb (oder
  # Adjektiv) hat eine feste Präposition mit Akkusativ: „in Ihre Tochter“ — this explanation makes no sense"). Built when the explanation
  # is read (Exercise#trigger_text_de), from the sentence: the first word that starts like one of these verbs or adjectives with the
  # gap's preposition.
  module PrepVerbs
    LIST = {
      "an" => %w[denken sich_erinnern sich_gewöhnen glauben teilnehmen zweifeln leiden arbeiten sterben sich_beteiligen schreiben sich_wenden interessiert gewöhnt],
      "auf" => %w[warten sich_freuen achten aufpassen sich_verlassen reagieren verzichten sich_konzentrieren sich_vorbereiten hoffen stolz antworten bestehen sich_einigen neugierig böse],
      "für" => %w[sich_interessieren danken sich_bedanken sich_entschuldigen sich_entscheiden kämpfen sich_schämen sich_eignen sorgen sich_engagieren verantwortlich bekannt dankbar halten],
      "in" => %w[sich_verlieben verliebt einsteigen sich_irren geraten verwandeln übersetzen eintreten einziehen],
      "um" => %w[sich_kümmern bitten sich_bewerben sich_sorgen gehen sich_handeln kämpfen beneiden],
      "über" => %w[sich_freuen sich_ärgern sprechen reden sich_beschweren sich_unterhalten nachdenken berichten lachen sich_wundern diskutieren informieren sich_aufregen erzählen schreiben froh traurig glücklich],
      "mit" => %w[reden beginnen anfangen aufhören sich_beschäftigen sprechen telefonieren sich_verabreden sich_treffen rechnen vergleichen zufrieden verheiratet einverstanden fertig sich_streiten],
      "nach" => %w[fragen suchen riechen schmecken sich_erkundigen sich_sehnen],
      "von" => %w[abhängen erzählen halten sich_verabschieden träumen sprechen sich_erholen überzeugt begeistert müde abhängig enttäuscht],
      "vor" => %w[warnen sich_fürchten schützen fliehen Angst_haben sich_hüten],
      "zu" => %w[gehören gratulieren einladen passen führen beitragen sich_entschließen raten zwingen bereit],
      "bei" => %w[sich_bedanken sich_entschuldigen sich_bewerben helfen sich_beschweren],
      "gegen" => %w[kämpfen protestieren sich_wehren verstoßen allergisch],
      "unter" => %w[leiden],
      "aus" => %w[bestehen entstehen]
    }.freeze
    CONTRACT = { "am" => "an", "ans" => "an", "im" => "in", "ins" => "in", "zum" => "zu", "zur" => "zu", "beim" => "bei", "vom" => "von",
                 "aufs" => "auf", "fürs" => "für", "ums" => "um", "übers" => "über" }.freeze
    CASE = { "verb_akk" => "Akkusativ", "verb_dat" => "Dativ" }.freeze

    module_function

    # "„sich verlieben in“ + Akkusativ: „in Ihre Tochter“. …", or nil when no listed verb is found
    def why(kind, answer, sentence)
      kase = CASE[kind.to_s] or return nil
      first = answer.to_s.split.first.to_s.downcase
      prep = CONTRACT.fetch(first, first)
      entry = find(prep, sentence) or return nil
      "„#{entry} #{prep}“ + #{kase}: „#{answer}“. Diese Präposition gehört fest zu „#{entry}“: man lernt sie mit dem Wort zusammen."
    end

    PARTICLES = %w[auf teil nach ein an ab bei aus vor zu].freeze

    def find(prep, sentence)
      words = sentence.to_s.scan(/[[:alpha:]]+/).map(&:downcase)
      Array(LIST[prep]).each do |entry|
        base = entry.split("_").last.downcase
        stem = base.sub(/(en|n|e)\z/, "")
        next if stem.size < 4

        return entry.tr("_", " ") if words.any? { |w| w.start_with?(stem) || w.start_with?("ge#{stem}") }
        # a separable verb split in the sentence: "passt … auf", "nimmt … teil"
        particle = PARTICLES.find { |pt| base.start_with?(pt) && base.size > pt.size + 3 } or next
        root = base.delete_prefix(particle).sub(/(en|n)\z/, "")
        return entry.tr("_", " ") if words.include?(particle) && words.any? { |w| w.start_with?(root[0, 4]) }
      end
      nil
    end
  end
end
