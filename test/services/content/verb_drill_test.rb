require "test_helper"

# The werden drill: a "verb" gap type (wird / wurde / würde / geworden / worden).
class Content::VerbDrillTest < ActiveSupport::TestCase
  setup do
    sync_rule_contexts!
    Content::SeedLoader.load!
  end

  # werden.001-012 Präsens, 013-024 Präteritum, 025-036 geworden, 037-048 Konjunktiv II, 049-060 worden, 061-100 a second batch (script/grammar/verb_seeds.py)
  def item(id) = Exercise.find_by!(source: "seed", source_ref: "werden.#{id}")

  test "every verb seed is stored with the infinitive as the only chip and one rule-context per form" do
    rows = Exercise.where(source: "seed").where("source_ref LIKE 'werden.%'")
    assert_equal 100, rows.count
    assert rows.all? { |e| e.chips == [ "werden" ] }
    assert_equal %w[VERB.WERDEN.KONJ2 VERB.WERDEN.PART_PASSIV VERB.WERDEN.PART_VOLL VERB.WERDEN.PRAES VERB.WERDEN.PRAET],
                 rows.map { |e| e.primary_rule_context.code }.uniq.sort
  end

  test "the forms are the ones a learner confuses and each is accepted only for its own sentence" do
    wurde = item("013")  # "Gestern ___ es plötzlich kalt."
    assert_equal [ "wurde" ], wurde.answers
    assert Content::Exercises.check(wurde, "wurde").verdict.correct?
    refute Content::Exercises.check(wurde, "würde").verdict.correct?
    refute Content::Exercises.check(wurde, "wurden").verdict.correct?
    refute Content::Exercises.check(wurde, "wird").verdict.correct?
  end

  test "würde may be typed with ue, but wurde is never forgiven as a typo of würde" do
    konj = item("037")
    assert_equal [ "würde" ], konj.answers
    assert_equal :correct, Content::Exercises.check(konj, "wuerde").verdict.result
    assert_equal :incorrect, Content::Exercises.check(konj, "wurde").verdict.result
  end

  test "worden and geworden are told apart with a reason" do
    passiv = item("049")
    assert_equal [ "worden" ], passiv.answers
    c = Content::Exercises.check(passiv, "geworden")
    assert_equal :pattern, c.note.source
    assert_equal "part_voll_for_part_passiv", c.note.error_pattern
    assert_includes c.note.text, "„geworden“"
    assert_includes c.note.explanations.first.text, "Hier braucht man das Partizip im Passiv"
  end

  test "a right form for the wrong person is named as such" do
    wir = item("014")
    assert_equal [ "wurden" ], wir.answers
    c = Content::Exercises.check(wir, "wurde")
    assert_equal "person_for_praet", c.note.error_pattern
    assert_includes c.note.explanations.first.text, "ich, er/sie/es"
  end

  test "no government card and a form-specific heading for verb items" do
    wurde = item("013")
    assert_nil Content::Exercises.government_card(wurde)
    why = Content::Exercises.why_case(wurde)
    assert_includes why["trigger"]["text"], "Präteritum"
    assert_nil why["government_card"]
  end

  test "the rule card is found for every form" do
    %w[PRAES PRAET KONJ2 PART_VOLL PART_PASSIV].each do |f|
      assert_equal "VERB.WERDEN", registry.rule_cards.card_for_rc("VERB.WERDEN.#{f}").id
    end
  end
end
