module Ui
  # Sample payloads in the exact JSON shape of docs/openapi.yaml, used by the dev previews (/dev/previews/*), the view
  # tests and the visual checks. Nothing here talks to the database or to a service.
  module Samples
    module_function

    def exercise(overrides = {})
      { id: "ex_K9D2", sentence_before: "Ich gebe", sentence_after: "ein Buch.", gap_marker: "___",
        chips: %w[klein Mann der], cefr: "A1", tier: 2, has_umlaut: false, domain: "alltag", register: "neutral" }.merge(overrides)
    end

    def item(position: 3, status: "served", exercise: self.exercise)
      { id: "itm_M4Q7", position: position, of: 10, status: status, exercise: exercise }
    end

    def ready(overrides = {})
      ExerciseScreen.new(round_id: "ses_5N2C", state: :ready, item: item, client_attempt_id: "5b1c3a1e-2d37-4f55-b1a3-0cf6c1f3a111", **overrides)
    end

    def rule_card_ref(title: "Dativ: maskulin und neutral", slug: "ART.DAT")
      { rc_code: "ART.DAT.M.DEF", card_id: slug, slug: slug, title: title, summary: "Wem gebe ich etwas? Die Person steht im Dativ.", url: "/regeln/#{slug}" }
    end

    def feedback_correct(overrides = {})
      { attempt_id: "att_B7C1", verdict: "correct", correct: true,
        answer: { given: "dem kleinen Mann", expected: "dem kleinen Mann", accepted_variants: [ "dem kleinen Mann" ], full_sentence: "Ich gebe dem kleinen Mann ein Buch." },
        diff: [ tok(0, "dem", "dem", "ok"), tok(1, "kleinen", "kleinen", "ok"), tok(2, "Mann", "Mann", "ok") ],
        hint: nil, note: nil, show_rule_cards: false, rule_cards: [ rule_card_ref ], mastery: [],
        points: { awarded: 2, session: 5, total: 14 }, points_breakdown: { base: 2, bonus: 0, awarded: 2, reason: nil },
        spelling_note: nil, progress: { answered: 3, of: 10, correct: 3 }, session_complete: false, recap_url: nil, replayed: false }.merge(overrides)
    end

    def feedback_wrong(overrides = {})
      { attempt_id: "att_B7C2", verdict: "incorrect", correct: false,
        answer: { given: "den kleinen Mann", expected: "dem kleinen Mann", accepted_variants: [ "dem kleinen Mann" ], full_sentence: "Ich gebe dem kleinen Mann ein Buch." },
        diff: [ tok(0, "den", "dem", "wrong", ending: { common: "de", given_tail: "n", expected_tail: "m" }), tok(1, "kleinen", "kleinen", "ok"), tok(2, "Mann", "Mann", "ok") ],
        hint: nil,
        note: { text: "„**geben**“ braucht den **Dativ**: *Wem* gebe ich das Buch? „Mann“ ist **maskulin**. Dativ maskulin heißt **dem**. Du hast **den** geschrieben. Das ist Akkusativ.", source: "template", error_pattern: "akk_for_dat" },
        explanations: [ { slot: 0, given: "den", expected: "dem", text: "„den“ ist Akkusativ maskulin (auch: Dativ Plural). Bei „geben“ steht der Dativ. Dativ maskulin: „dem“." } ],
        trigger: { kind: "verb", id: "geben", text: "Bei „geben“ steht die Person (Empfänger) im Dativ." },
        government_card: { card_id: "GOV.VERB.DATAKK", slug: "GOV.VERB.DATAKK", title: "Verben mit Dativ und Akkusativ", url: "/regeln/GOV.VERB.DATAKK", reviewed: false,
                           summary: "Einige Verben haben zwei Objekte." },
        show_rule_cards: true, rule_cards: [ rule_card_ref, rule_card_ref(title: "Adjektiv nach „der/dem/den“", slug: "ADJ.DAT") ], mastery: [],
        points: { awarded: 0, session: 0, total: 14 }, points_breakdown: { base: 0, bonus: 0, awarded: 0, reason: nil },
        spelling_note: nil, progress: { answered: 3, of: 10, correct: 2 }, session_complete: false, recap_url: nil, replayed: false }.merge(overrides)
    end

    def tok(index, given, expected, status, ending: nil)
      { index: index, given: given, expected: expected, status: status, ok: %w[ok typo_forgiven].include?(status), ending_diff: ending }
    end

    def answered(feedback, given: nil, **overrides)
      ExerciseScreen.new(round_id: "ses_5N2C", state: :answered, item: item(status: "answered"), feedback: feedback, **overrides)
    end

    def recap(overrides = {})
      { session: { id: "ses_5N2C", status: "completed", size: 10, answered: 10, correct: 8, points_earned: 14, placement: true, started_at: "2026-10-15T18:04:12Z", completed_at: "2026-10-15T18:09:40Z" },
        correct: 8, of: 10, points_earned: 14, perfect: false, placement: { level: nil, reliable: false }, message: "Geschafft! 8 von 10 richtig.",
        mistakes: [
          { item_id: "itm_M4Q7", position: 1, sentence_before: "Ich gebe", sentence_after: "ein Buch.", full_sentence: "Ich gebe dem kleinen Mann ein Buch.", given: "den kleinen Mann", expected: "dem kleinen Mann", rc_codes: [ "ART.DAT.M.DEF" ], note: nil },
          { item_id: "itm_M4Q8", position: 4, sentence_before: "Sie wohnt bei", sentence_after: ".", full_sentence: "Sie wohnt bei ihren Eltern.", given: "ihr Eltern", expected: "ihren Eltern", rc_codes: [ "POSS.DAT.PL" ], note: nil }
        ],
        rule_cards: [ rule_card_ref, rule_card_ref(title: "Possessivartikel im Dativ Plural", slug: "POSS.DAT").merge(rc_code: "POSS.DAT.PL", summary: "Dativ Plural: **-en** am Artikel und **-n** am Nomen.") ],
        improved: [], weakened: [], continue: { method: "POST", path: "/api/v1/sessions" } }.merge(overrides)
    end

    def mastery_topics
      rc = ->(code, title, state, level, attempts, correct, cefr = "A1") { { code: code, title: title, cefr: cefr, state: state, level: level, attempts: attempts, correct: correct, due: false } }
      [
        { id: "adjektivendungen", title: "Adjektivendungen", state: "weak", level: 1, rule_contexts: [
          rc.("ADJ.NOM.WEAK", "Nominativ · schwache Deklination", "weak", 1, 9, 3), rc.("ADJ.DAT.F", "Dativ · feminin · bestimmter Artikel", "mid", 2, 10, 6),
          rc.("ADJ.AKK.M", "Akkusativ · maskulin · ein-Wort", "good", 3, 9, 8), rc.("ADJ.GEN.MIX", "Genitiv · gemischte Deklination", "new", 0, 0, 0, "B2") ] },
        { id: "artikel", title: "Artikel", state: "good", level: 3, rule_contexts: [
          rc.("ART.DAT.M", "Dativ · maskulin · bestimmter Artikel", "mid", 2, 8, 5), rc.("ART.AKK.F", "Akkusativ · feminin · bestimmter Artikel", "secure", 4, 12, 12) ] },
        { id: "pronomen", title: "Pronomen", state: "mid", level: 2, rule_contexts: [
          rc.("PRON.DAT", "Personalpronomen · Dativ", "mid", 2, 7, 4), rc.("PRON.REFL", "Reflexivpronomen · Akkusativ", "new", 0, 0, 0, "B1") ] },
        { id: "nomen", title: "Nomen-Endungen", state: "new", level: 0, rule_contexts: [ rc.("NOUN.DAT.PL", "Dativ · Plural · Nomen auf -n", "new", 0, 0, 0, "A2") ] }
      ]
    end

    def rule_card
      { id: "ART.DAT", title: "Dativ: maskulin und neutral", reviewed: true, rc_codes: [ "ART.DAT.M.DEF" ], url: "/regeln/ART.DAT",
        variant: { cefr_min: "A1", rule: "Der Dativ antwortet auf die Frage **Wem?**\n\nMaskulin und neutral haben im Dativ den Artikel **dem**.",
                   table: { headers: [ "", "Nominativ", "Dativ" ], rows: [ [ "maskulin", "der Mann", "**dem** Mann" ], [ "neutral", "das Kind", "**dem** Kind" ], [ "feminin", "die Frau", "**der** Frau" ], [ "Plural", "die Leute", "**den** Leuten" ] ] },
                   examples: [ "Ich gebe **dem** Mann ein Buch.", "Wir helfen **dem** Kind." ], mistake: nil, hook: "Nach **mit, bei, von, zu, aus, nach** steht immer der Dativ." } }
    end

    def entry(rank, name, points, me: false, id: nil)
      { rank: rank, user_id: id || "usr_#{name.upcase.delete('^A-Z').ljust(16, 'X')[0, 16]}", display_name: name, points: points, is_me: me, achieved_at: "2026-10-14T09:12:03Z" }
    end

    def leaderboard(entries: nil, me: nil, scope: "global", period: "week", total: 940, needs_name: false)
      entries ||= [ entry(1, "Mara_B", 482), entry(2, "Jonas K.", 455), entry(3, "Tom", 431), entry(3, "Selin", 431), entry(5, "Lena R.", 402) ]
      { scope: scope, period: period, topic: nil, group_id: nil, week_key: (period == "week" ? "2026-W42" : nil), period_start: nil, period_end: nil,
        total_participants: total, needs_display_name: needs_name, generated_at: "2026-10-15T18:10:00Z", entries: entries, me: me }
    end

    def group(overrides = {})
      { id: "grp_T3AMB3RL1N000000", name: "Team Berlin", member_count: 5, role: "owner", invite_code: "K7M2-QX9R", invite_url: "https://example.org/g/K7M2QX9R",
        created_at: "2026-10-15T18:00:00Z", invite_expires_at: "2026-11-14T18:00:00Z" }.merge(overrides)
    end

    def admin_exercise
      { id: "ex_ADM1", status: "flagged", source: "claude", sentence_before: "Wir schicken", sentence_after: "eine Nachricht.", chips: %w[Kollegin die], answers: [ "der Kollegin" ],
        rc_codes: [ "ART.DAT.F.DEF" ], cefr: "A1", tier: 2, unverified: true }
    end
  end
end
