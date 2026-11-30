require "test_helper"

class Content::MockGeneratorTest < ActiveSupport::TestCase
  setup { sync_rule_contexts! }

  def spec(code = "ART.DAT.M.DEF", **kw) = Content::Spec.new(rc_codes: [ code ], cefr: registry.taxonomy.rc(code).cefr, count: 6, seed: 7, **kw)

  test "the same spec yields identical candidates; another seed yields different ones" do
    a = Content::Generators::Mock.new.generate(spec).candidates.map(&:to_h)
    b = Content::Generators::Mock.new.generate(spec).candidates.map(&:to_h)
    c = Content::Generators::Mock.new.generate(spec.with(seed: 8)).candidates.map(&:to_h)
    assert_equal a, b
    assert_not_equal a, c
    assert_equal 6, a.size
  end

  test "costs nothing, needs no network and reports the provider" do
    res = Content::Generators::Mock.new.generate(spec)
    assert_equal 0, res.cost_micros
    assert_equal :mock, res.provider
    assert_equal({ input_tokens: 0, output_tokens: 0 }, res.usage)
  end

  test "every candidate for a sample of rule-contexts targets its rule-context and passes the pipeline" do
    codes = registry.taxonomy.rcs.map(&:code).each_slice(9).map(&:first)
    gen = Content::Generators::Mock.new
    codes.each do |code|
      s = spec(code)
      gen.generate(s).candidates.each do |cand|
        report = run_pipeline(cand, source: :mock, spec: s)
        assert report.ok?, "#{code} #{cand.sentence_with_gap}: #{report.failure.inspect}"
        assert_includes report.derived[:rc_codes], code
      end
    end
  end

  test "pipeline chips of mock candidates carry the noun's own gender in the determiner (feminine -> die/eine/keine)" do
    gen = Content::Generators::Mock.new
    %w[ART.DAT.F.DEF ART.AKK.F.DEF ART.AKK.M.DEF ART.DAT.N.DEF].each do |code|
      s = spec(code)
      gen.generate(s).candidates.each do |cand|
        chips = run_pipeline(cand, source: :mock, spec: s).derived[:chips]
        noun = registry.lexicon.noun(cand.gap["noun"])
        expected = { "m" => "der", "f" => "die", "n" => "das" }.fetch(noun.gender)
        assert_equal expected, chips.first, "#{code} #{cand.sentence_with_gap}"
      end
    end
  end

  test "pronoun candidates (reflexive and personal) carry the nominative personal pronoun as the chip, never sich" do
    gen = Content::Generators::Mock.new
    nom = %w[ich du er sie es wir ihr Sie]
    seen = 0
    registry.taxonomy.rcs.map(&:code).grep(/\APRON\.(REFL|PERS)/).each do |code|
      s = spec(code)
      gen.generate(s).candidates.each do |cand|
        next unless cand.gap["type"] == "pron"

        chips = run_pipeline(cand, source: :mock, spec: s).derived[:chips]
        assert_equal 1, chips.size
        assert_includes nom, chips.first, "#{code} #{cand.sentence_with_gap}"
        assert_equal registry.inflector.paradigms.pronoun(:personal, cand.gap["person"], "nom").first, chips.first
        seen += 1
      end
    end
    assert_operator seen, :>=, 20
  end

  test "the Claude system prompt states the pronoun chip rule and the tool schema offers no chip field" do
    assert_includes Content::Generators::Claude::Prompt::SYSTEM, "nominative personal pronoun"
    assert_no_match(/chip/i, File.read(Rails.root.join("app/services/content/generators/claude/schema.rb")))
  end

  test "the Claude system prompt tells the model that the program derives the chips from the noun gender" do
    assert_includes Content::Generators::Claude::Prompt::SYSTEM, "you never provide chips"
    assert_includes Content::Generators::Claude::Prompt::SYSTEM, "die for Lampe"
  end

  test "candidates in a batch use different frames in a row and respect banned lemmas and frames" do
    gen = Content::Generators::Mock.new
    cands = gen.generate(spec("ART.AKK.M.DEF").with(count: 10)).candidates
    cands.each_cons(2) { |a, b| assert_not_equal a.frame_id, b.frame_id }
    banned = cands.first.gap["noun"]
    again = gen.generate(spec("ART.AKK.M.DEF").with(count: 10, lexical: { "banned_lemmas" => [ banned ], "banned_frame_ids" => [ cands.first.frame_id ] })).candidates
    assert again.none? { |c| c.gap["noun"] == banned }
    assert again.none? { |c| c.frame_id == cands.first.frame_id }
  end

  test "a number-forced cue is declared and found for noun gaps; pronoun gaps are fixed" do
    gen = Content::Generators::Mock.new
    np = gen.generate(spec("ART.DAT.F.DEF")).candidates.first
    assert_equal np.gap["number"], np.number_cue["forces"]
    # the number is either carried by a word of the sentence or shown as a label under the gap (frames without the old tail clauses)
    assert np.number_cue["text"].present? || np.number_cue["kind"] == "label"
    pron = gen.generate(spec("PRON.PERS.DAT.1SG")).candidates.first
    assert_equal({ "kind" => "fixed" }, pron.number_cue)
  end

  test "an unknown or frameless rule-context yields no candidates instead of an error" do
    s = Content::Spec.new(rc_codes: [ "ART.DAT.M.DEF" ], cefr: "A1", frame_id: "nope", count: 2)
    assert_empty Content::Generators::Mock.new.generate(s).candidates
  end

  test "rake pool:fill_mock logic: MockFiller fills rule-contexts, is deterministic and never puts the same frame twice in a row" do
    codes = %w[ART.DAT.M.DEF ART.AKK.F.DEF PRON.PERS.DAT.1SG]
    res = Content::MockFiller.new(per_rc: 12, seed: 3).call(rc_codes: codes)
    assert_operator res.created, :>=, 20
    codes.each do |code|
      rc = RuleContext.find_by!(code: code)
      all_rows = Exercise.where(primary_rule_context_id: rc.id, source: "mock").order(:id).to_a
      rows = all_rows.select(&:status_active?) # frame-quota rejections are kept as `rejected` rows for inspection and never served
      assert_operator rows.size, :>=, 6, code
      rows.each_cons(2) { |a, b| assert_not_equal a.frame_id, b.frame_id, "#{code}: #{a.sentence_before} / #{b.sentence_before}" }
      assert rows.all? { |r| r.unverified }
      assert_equal rows.size, rows.map(&:normalized_digest).uniq.size
    end
    assert GenerationRun.where(provider: "mock", kind: "seed_fill").exists?
    sentences = Exercise.where(source: "mock").order(:id).pluck(:sentence_before, :sentence_after)

    Exercise.where(source: "mock").find_each { |e| ExerciseRuleContext.where(exercise_id: e.id).delete_all }
    Exercise.where(source: "mock").delete_all
    Content::MockFiller.new(per_rc: 12, seed: 3).call(rc_codes: codes)
    assert_equal sentences, Exercise.where(source: "mock").order(:id).pluck(:sentence_before, :sentence_after)
  end

  test "every stored mock exercise has exactly one number reading (flip test), or shows its number as a label" do
    Content::MockFiller.new(per_rc: 8, seed: 5).call(rc_codes: %w[ART.GEN.M.DEF ART.NOM.PL.DEF ADJ.DAT.F.WEAK])
    cue = Content::NumberCue.default
    Exercise.where(source: "mock").find_each do |e|
      next unless e.gap["type"] == "np"

      noun = registry.lexicon.noun(e.gap["noun"])
      sentence = "#{e.sentence_before} ___ #{e.sentence_after}".squish.gsub(/\s+([.,!?;:])/, '\1')
      flipped = e.gap["number"] == "sg" ? "pl" : "sg"
      gender = e.gap["number"] == "pl" ? "pl" : noun.gender
      admitted = cue.admits(sentence, case: e.gap["case"], gender: gender)
      assert_includes admitted, e.gap["number"], sentence
      # a label cue shows the number under the gap; otherwise the sentence alone must exclude the other number
      assert_not_includes admitted, flipped, sentence unless e.validator_results.to_h.dig("number_cue", "kind") == "label"
    end
  end
end
