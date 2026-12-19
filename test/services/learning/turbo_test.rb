require "test_helper"

# Turbo (Learning::Turbo): a rule practised often and still weak gets a whole round; not twice in a row, not without sentences.
class Learning::TurboTest < ActiveSupport::TestCase
  test "no turbo for a fresh learner, and not right after another turbo round" do
    user = User.create!(kind: "guest", last_seen_at: Time.current)
    params = Learning::Config.params
    state = Learning::StateLoader.call(user, now: Time.current, params: params)
    assert_nil Learning::Turbo.pick(user, state, params)

    user.learning_sessions.create!(status: "completed", size: 10, plan: { "slots" => [], "turbo" => "ART.DAT.PL.DEF" }, started_at: 1.minute.ago,
                                   completed_at: Time.current)
    assert_nil Learning::Turbo.pick(user, state, params)
  end

  test "a learner without misses in the rule: no word to pin, the usual selection fills the slot" do
    user = User.create!(kind: "guest", last_seen_at: Time.current)
    session = user.learning_sessions.create!(status: "in_progress", size: 10, plan: { "slots" => [], "turbo" => "PRON.REFL.DAT.2SG" }, started_at: Time.current)
    assert_empty Learning::Turbo.missed_words(user, "PRON.REFL.DAT.2SG")
    assert_nil Learning::Turbo.missed_word_exercise(user, session, "PRON.REFL.DAT.2SG")
  end
end
