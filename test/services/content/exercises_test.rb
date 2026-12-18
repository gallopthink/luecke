require "test_helper"

class Content::ExercisesTest < ActiveSupport::TestCase
  setup do
    load_seed_subset!(extra: %w[seed.0208])
    @ex = Exercise.where(source: "seed").detect { |e| e.answers.first.split.size == 3 && e.chips.size >= 3 && e.answers.first !~ /ß/ }
  end

  def wrong_answer(ex) = ex.answers.first.split.then { |t| (t[0, t.size - 1] + [ "xyzzy" ]).join(" ") }

  test "serve returns the api item payload with scrambled chips that never equal the answer order" do
    payload = Content::Exercises.serve(@ex)
    assert_equal %i[id sentence_before sentence_after gap_marker chips cefr tier has_umlaut domain register number_label gap_words].sort, payload.keys.sort
    assert_equal @ex.public_id, payload[:id]
    assert_equal "___", payload[:gap_marker]
    assert_equal @ex.chips.sort, payload[:chips].sort
    assert_not_equal @ex.chips, payload[:chips]
    assert_equal payload[:chips], Content::Exercises.serve(@ex)[:chips], "deterministic"
  end

  test "serve keeps a persisted chip order" do
    order = @ex.chips.reverse
    assert_equal order, Content::Exercises.serve(@ex, chip_order: order)[:chips]
  end

  test "check: correct answer has no note, points inputs and rule cards for the optional link" do
    checked = Content::Exercises.check(@ex, @ex.answers.first)
    assert_equal :correct, checked.result
    assert checked.correct?
    assert_not checked.show_rule_cards?
    assert_equal({ correct: true, band: @ex.points_band, eszett_typed: false }, checked.points_inputs)
    assert checked.recordable
    assert_equal :confirmation, checked.note.source
    assert checked.rule_cards.any?
    assert_equal %i[api_url card_id rc_code reviewed slug summary title url], checked.rule_cards.first.keys.sort
  end

  test "check: wrong answer gives a German note, a diff and rule cards" do
    checked = Content::Exercises.check(@ex, wrong_answer(@ex))
    assert_equal :incorrect, checked.result
    assert checked.show_rule_cards?
    assert_not checked.points_inputs[:correct]
    assert checked.note.text.present?
    assert_includes %i[pattern generic fallback], checked.note.source
    assert checked.verdict.token_diff.any? { |d| !d[:ok] }
  end

  test "check: blank is not recordable, whole sentence typed is a format hint and not recordable" do
    blank = Content::Exercises.check(@ex, "  ")
    assert blank.blank?
    assert_not blank.recordable
    assert_nil blank.note
    whole = Content::Exercises.check(@ex, [ @ex.sentence_before, @ex.answers.first, @ex.sentence_after ].join(" "))
    assert_not whole.recordable
    assert_equal :format, whole.hint[:kind]
  end

  test "check: eszett typed earns the bonus input, ss is transliterated without it" do
    ex = Exercise.where(source: "seed").detect { |e| e.answers.first.include?("ß") }
    assert ex, "the subset carries a seed with ß"
    typed = Content::Exercises.check(ex, ex.answers.first)
    assert typed.points_inputs[:eszett_typed]
    ss = Content::Exercises.check(ex, ex.answers.first.gsub("ß", "ss"))
    assert_equal :correct_transliterated, ss.result
    assert_not ss.points_inputs[:eszett_typed]
    assert ss.spelling_note
    assert ex.answers.first.match?(/ß/) && Content::Exercises.umlaut?(ex)
  end

  test "end to end through Learning::Session with the content grader and the content feedback builder" do
    user = User.create!(kind: "guest", last_seen_at: Time.current)
    started = Learning::Session.start(user)
    item = started.item
    chips = Content::Exercises.serve(item.exercise, chip_order: item.chip_order)[:chips]
    assert_not_equal item.exercise.chips, chips if item.exercise.chips.uniq.size > 1

    wrong = Learning::Session.submit(item: item, answer: wrong_answer(item.exercise), client_attempt_id: SecureRandom.uuid,
                                     grader: Content::Exercises.grader, feedback_builder: Content::Exercises.method(:feedback))
    fb = wrong.feedback
    assert_equal "incorrect", fb["verdict"]
    assert fb.dig("note", "text").present?
    assert fb["rule_cards"].first.key?("summary")
    assert fb["show_rule_cards"]

    item2 = Learning::Session.next_item(started.session)
    right = Learning::Session.submit(item: item2, answer: item2.exercise.answers.first, client_attempt_id: SecureRandom.uuid,
                                     grader: Content::Exercises.grader, feedback_builder: Content::Exercises.method(:feedback))
    assert right.grading.correct
    assert_nil right.feedback["note"]
    assert right.points[:awarded].positive?
  end
end
