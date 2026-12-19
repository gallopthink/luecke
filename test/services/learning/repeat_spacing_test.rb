require "test_helper"

# A right in-quiz repeat is not counted as recalled, but the next quiz minutes later does not ask the word again (relearned: hours later); any card whose article shows the gender updates the noun's gender memory.
class RepeatSpacingTest < ActiveSupport::TestCase
  P = Learning::WordDrillPlay

  setup { @user = User.create!(kind: "guest", last_seen_at: Time.current) }

  test "das Limit / die Gärten: missed, then right a few cards later -> the miss stays, the next look waits hours, not the next quiz" do
    word = Learning::GenderWords.all.first
    card = word.to_card.merge("drill_kind" => "gender", "new" => false, "result" => nil, "answer" => nil)
    drill = @user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card ], size: 1, kind: "mixed", started_at: Time.current)
    wrong = (%w[der die das] - [ card["article"] ]).first
    P.answer!(drill, answer: wrong, card_index: 0)
    drill.reload
    repeat = drill.cards[drill.position]
    assert repeat&.dig("retry"), "a repeat was queued"
    P.answer!(drill, answer: repeat["article"], card_index: drill.position)
    st = WordStat.find_by(user_id: @user.id, kind: "gender", lemma: word.lemma)
    assert_equal false, st.last_result, "the right repeat did not overwrite the miss"
    assert_equal 1, st.attempts
    now = Time.current
    refute P.needed?(st, now + 10.minutes), "not in the next quiz minutes later (owner, 2026-12-19: die Gärten)"
    assert P.needed?(st, now + Learning::WordMemory::RELEARNED_HOLD_HOURS.hours + 1.minute), "back after the hold"
  end

  test "a miss never relearned in the quiz (every repeat wrong) stays due at once" do
    st = WordStat.new(attempts: 2, wrong: 2, streak: 0, ewma_error: 0.6, last_result: false, due_at: Time.current)
    assert P.needed?(st, Time.current + 1.minute)
  end

  test "a phrase card with the noun's own article counts for its gender; another gender's article against it" do
    card = { "format" => "adj", "noun" => "Mitglied", "det" => "dieses", "gn" => "n",
             "phrase_cases" => { "dieses neuen Mitglieds" => "gen", "diesem neuen Mitglied" => "dat", "dieser neuen Mitglieds" => "gen" },
             "phrase_genders" => { "dieser neuen Mitglieds" => "f" } }
    assert_equal true, P.gender_reading(card, "diesem neuen Mitglied")
    assert_equal false, P.gender_reading(card, "dieser neuen Mitglieds")
    assert_nil P.gender_reading(card.merge("gn" => "pl"), "diesem neuen Mitglied")
  end
end
