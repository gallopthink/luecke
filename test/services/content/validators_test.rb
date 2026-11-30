require "test_helper"

# One deliberately broken candidate per validator, plus the good path.
class Content::ValidatorsTest < ActiveSupport::TestCase
  setup { sync_rule_contexts! }

  def good = candidate_from_seed("seed.0001")

  def reason(candidate, **opts) = run_pipeline(candidate, **opts).reason

  test "a seed candidate passes the whole pipeline and derives answers, chips, tags, tier and digest" do
    report = run_pipeline(good, source: :seed)
    assert report.ok?, report.failure.inspect
    d = report.derived
    assert_equal [ "der Chef" ], d[:answers]
    assert_equal %w[der Chef], d[:chips]
    assert_equal [ "ART.NOM.M.DEF" ], d[:rc_codes]
    assert_equal "ART.NOM.M.DEF", d[:primary_rc]
    assert_equal 64, d[:digest].size
    assert_includes 1..5, d[:tier]
    assert_equal 11, report.results.size
  end

  test "Schema rejects malformed candidates" do
    assert_equal "schema_gap_marker", reason(candidate_from_seed("seed.0001", sentence_before: "Heute ___ schreibt"))
    assert_equal "schema_sentence_before", reason(candidate_from_seed("seed.0001", sentence_before: " "))
    assert_equal "schema_gap", reason(candidate_from_seed("seed.0001", gap: { "type" => "np", "case" => "nom" }))
    assert_equal "schema_cefr", reason(candidate_from_seed("seed.0001", cefr: "Z9"))
    assert_equal "schema_trigger", reason(candidate_from_seed("seed.0001", trigger: nil))
    assert_equal "schema_claimed_answers", reason(candidate_from_seed("seed.0001", claimed_answers: "der Chef"))
    long = "Heute schreibt " + ([ "sehr" ] * 15).join(" ") + " schnell"
    assert_equal "schema_sentence_too_long", reason(candidate_from_seed("seed.0001", sentence_before: long, cefr: "A1"))
    assert_equal "schema_domain", reason(candidate_from_seed("seed.0001", domain: "nope"))
  end

  test "FrameConformance keeps a conforming frame and derives a family id for a deviating candidate" do
    mock = Content::Generators::Mock.new
    spec = Content::Spec.new(rc_codes: [ "ART.DAT.M.DEF" ], cefr: "A2", count: 1, seed: 2)
    cand = mock.generate(spec).candidates.first
    ok = run_pipeline(cand, spec: spec)
    assert_equal cand.frame_id, ok.derived[:frame_id]

    odd = cand.dup
    odd.trigger = odd.trigger.merge("id" => "danken") # no frame has this sentence with "danken": the candidate deviates
    report = Content::Validators::Pipeline.run(odd, ctx(spec: spec))
    assert_equal "llm:#{odd.trigger['kind']}:#{odd.trigger['id']}:dat", report.derived[:frame_id]
    assert_equal false, report.results.find { |r| r.name == "frame_conformance" }.details[:conforming]
  end

  test "LexiconLevel rejects hard gap nouns, banned lemmas and over-ceiling vocabulary (claude text)" do
    hard = registry.lexicon.nouns.find { |n| n.cefr == "C1" && !n.plural_only && !n.singular_only }
    gap = good.gap.merge("noun" => hard.id, "det" => { "type" => "def" })
    assert_equal "lexicon_noun_too_hard", reason(candidate_from_seed("seed.0001", gap: gap, claimed_answers: [], cefr: "A1"), source: :seed)
    spec = Content::Spec.new(rc_codes: [ "ART.NOM.M.DEF" ], cefr: "A1", lexical: { "banned_lemmas" => [ "Chef" ] })
    assert_equal "lexicon_banned_lemma", reason(good, source: :seed, spec: spec)
    hard_word = registry.lexicon.nouns.find { |n| n.cefr == "C1" }.lemma
    c = candidate_from_seed("seed.0001", sentence_after: "mir wegen #{hard_word} eine E-Mail.")
    assert_equal "lexicon_vocab_above_ceiling", reason(c, source: :claude)
  end

  test "LexiconLevel rejects sentences with too many unknown words (claude text)" do
    c = candidate_from_seed("seed.0001", sentence_before: "Xyzzy plugh florb blargh", sentence_after: "quux zork wibble.")
    assert_equal "lexicon_too_many_unknown_words", reason(c, source: :claude)
  end

  test "Cliche rejects banned frames and Profanity rejects blocked terms" do
    mann = good.gap.merge("noun" => "Mann")
    c = candidate_from_seed("seed.0001", sentence_before: "Im Zug", sentence_after: "liest die Zeitung.", gap: mann, claimed_answers: [ "der Mann" ], claimed_rc_codes: [])
    assert_equal "cliche_banned_frame", reason(c, source: :seed)
    p = candidate_from_seed("seed.0001", sentence_before: "Heute schreibt der Scheiß", sentence_after: "mir eine E-Mail.")
    assert_equal "blocked_term", reason(p, source: :seed)
  end

  test "AnswerKey rejects a wrong key, wrong tags, a trigger that does not govern the case and an off-target spec" do
    assert_equal "answer_mismatch", reason(candidate_from_seed("seed.0001", claimed_answers: [ "den Chef" ]), source: :seed)
    assert_equal "tag_mismatch", reason(candidate_from_seed("seed.0001", claimed_rc_codes: [ "ART.AKK.M.DEF" ]), source: :seed)
    geben = candidate_from_seed("seed.0001", trigger: { "kind" => "verb", "id" => "helfen", "text_de" => "x" },
                                             gap: good.gap.merge("case" => "gen"), claimed_answers: [], claimed_rc_codes: [], frame_id: nil)
    assert_equal "trigger_mismatch", reason(geben, source: :seed)
    unknown = candidate_from_seed("seed.0001", gap: good.gap.merge("noun" => "Nichtwort"), claimed_answers: [], claimed_rc_codes: [])
    assert_equal "lexicon_unknown_noun", reason(unknown, source: :seed)
    spec = Content::Spec.new(rc_codes: [ "ART.DAT.M.DEF" ], cefr: "A1")
    assert_equal "off_target", reason(good, source: :seed, spec: spec)
  end

  test "Ambiguity rejects an open number, a two-way preposition without direction and an unfilled second slot" do
    akk = good.gap.merge("case" => "akk")
    open_number = candidate_from_seed("seed.0001", sentence_before: "Ich sehe", sentence_after: "im Büro.", gap: akk, claimed_answers: [], claimed_rc_codes: [],
                                                   trigger: { "kind" => "verb", "id" => "sehen", "text_de" => "x" }, number_cue: { "kind" => "antecedent" }, frame_id: nil)
    assert_equal "number_ambiguous", reason(open_number, source: :seed)
    no_cue = candidate_from_seed("seed.0001", number_cue: nil)
    assert_equal "number_cue_missing", reason(no_cue, source: :seed)
    wrong_forces = candidate_from_seed("seed.0001", number_cue: { "kind" => "verb_agreement", "text" => "schreibt", "forces" => "pl" })
    assert_equal "number_cue_wrong_number", reason(wrong_forces, source: :seed)
    # seed.0701 itself carries a "Wo ...?" cue; without it ("in" + dative, no direction) the preposition is ambiguous
    no_direction = candidate_from_seed("seed.0701", sentence_before: "Wir wohnen in", frame_id: nil)
    assert_equal "ambiguous_case", reason(no_direction, source: :seed)
    assert_nil reason(candidate_from_seed("seed.0701"), source: :seed)
  end

  test "Ambiguity rejects a double-object verb whose other slot is not filled elsewhere in the sentence" do
    dat = { "type" => "np", "case" => "dat", "number" => "sg", "det" => { "type" => "def" }, "adj" => [], "noun" => "Kollege" }
    c = Content::Candidate.new(sentence_before: "Ich gebe", sentence_after: "gern, weil er fleißig ist.", gap: dat,
                               trigger: { "kind" => "verb", "id" => "geben", "text_de" => "Bei „geben“ steht die Person im Dativ." }, cefr: "A2",
                               number_cue: { "kind" => "antecedent" }, domain: "arbeit_team", register: "neutral")
    assert_equal "ambiguous_case", reason(c, source: :seed)
    filled = Content::Candidate.new(**c.to_h.merge(sentence_after: "ein Buch, weil er fleißig ist."))
    assert run_pipeline(filled, source: :seed).ok?
  end

  test "Dedup refuses exact duplicates, near duplicates and the same frame+lemma+answer; FrameQuota caps a frame" do
    ex = Content::Pool.insert!(good, run_pipeline(good, source: :seed), source: :seed, source_ref: "x.1")
    view = Content::PoolView.new
    assert_equal "duplicate", reason(good, source: :seed, view: view)

    punct = candidate_from_seed("seed.0001", sentence_before: "Heute schreibt", sentence_after: "mir eine E-Mail!", frame_id: nil)
    assert_equal "near_duplicate", reason(punct, source: :seed, view: view)
    similar = candidate_from_seed("seed.0001", sentence_before: "Morgen schreibt", sentence_after: "mir eine E-Mail.")
    assert_equal "same_frame_lemma_answer", reason(similar, source: :seed, view: view)
    assert ex.frame_id.present?
  end

  test "FrameQuota rejects a frame that would exceed its share and lets a fresh frame through" do
    view = Struct.new(:counts) do
      def digest?(_) = false
      def items_for_rc(_) = []
      def frame_counts(_) = counts
    end.new({ "f.full" => 2, "f.other" => 8 })
    context = Content::Validators::Context.new(registry: registry, source: :mock, view: view)
    context.derived = { primary_rc: "ART.NOM.M.DEF", frame_id: "f.full" }
    assert_not Content::Validators::FrameQuota.new.call(nil, context).ok?
    context.derived[:frame_id] = "f.new"
    assert Content::Validators::FrameQuota.new.call(nil, context).ok?
    context.source = :seed
    context.derived[:frame_id] = "f.full"
    assert Content::Validators::FrameQuota.new.call(nil, context).ok?, "seeds are checked by grammar:check, not by the quota"
  end

  test "SecondPass is skipped (unverified) for mock and seed, and judges claude output" do
    mock = run_pipeline(good, source: :mock)
    assert mock.ok?
    assert mock.derived[:unverified]

    agree = ->(_c, _d) { { "grammatical" => true, "natural" => true, "unambiguous" => true, "other_valid_answers" => [], "level_ok" => true, "issues" => [] } }
    report = run_pipeline(good, source: :claude, verifier: agree)
    assert report.ok?, report.failure.inspect
    assert_equal false, report.derived[:unverified]

    unnatural = ->(_c, _d) { { "grammatical" => true, "natural" => false, "unambiguous" => true, "other_valid_answers" => [], "level_ok" => true, "issues" => [ "klingt komisch" ] } }
    assert_equal "second_pass_rejected", reason(good, source: :claude, verifier: unnatural)
    extra = ->(_c, _d) { { "grammatical" => true, "natural" => true, "unambiguous" => true, "other_valid_answers" => [ "den Chef" ], "level_ok" => true } }
    assert_equal "second_pass_rejected", reason(good, source: :claude, verifier: extra)
    broke = ->(_c, _d) { raise Content::Budget::Exhausted, "cap" }
    assert_equal "second_pass_unavailable", reason(good, source: :claude, verifier: broke)
  end

  test "the pipeline stops at the first failure and reports the validator" do
    report = run_pipeline(candidate_from_seed("seed.0001", sentence_before: " "), source: :seed)
    assert_not report.ok?
    assert_equal "schema", report.failure.name
    assert_equal 1, report.results.size
  end
end
