require "test_helper"

# Verbs and prepositions: a few at a time come back several times per round, then the next ones follow.
class Learning::TriggerFocusSessionTest < ActiveSupport::TestCase
  include LearningFactory

  TRIGGERS = %w[verb:helfen prep:mit verb:danken prep:bei verb:geben prep:nach].freeze

  setup do
    isolate_rule_contexts!
    @rcs = %w[A.B.1 A.B.2 A.B.3 A.B.4].each_with_index.map { |c, i| create_rc(c, cefr: "A1", rule: "A.B", position: i + 1) }
    @rcs.each do |rc|
      create_exercises(rc, count: 30, frames: 14).each_with_index { |ex, i| ex.update_columns(trigger_key: TRIGGERS[i % TRIGGERS.size]) }
    end
    Learning::CatalogCache.reset!
    @user = User.create!(public_id: "usr_SIMTEST000000002", kind: "guest", role: "user", attempts_count: 30, level_estimate: "A1")
    @grader = FakeGrader.new
    @t0 = Time.utc(2026, 3, 2, 10)
  end

  def play_round(now, right: true)
    started = Learning::Session.start(@user, now: now)
    item = started.item
    items = []
    10.times do
      items << item
      Learning::Session.submit(item: item, answer: right ? item.exercise.answers.first : "falsch", client_attempt_id: SecureRandom.uuid, grader: @grader, now: now)
      item = Learning::Session.next_item(started.session, now: now) if item.learning_session.reload.in_progress?
    end
    items
  end

  test "a round of a learner past placement carries trigger slots from three focus words, each more than once" do
    items = play_round(@t0)
    keys = items.map { |i| i.exercise.trigger_key }
    focus = keys.tally.select { |_, n| n >= 2 }.keys
    assert_operator focus.size, :>=, 2, "at least two focus words come back inside one round: #{keys.tally}"
    assert_operator keys.tally.values.max, :>=, 2
  end

  test "the same focus words continue in the next round until they are learned, then new ones follow" do
    first = play_round(@t0).map { |i| i.exercise.trigger_key }.tally.select { |_, n| n >= 2 }.keys
    second = play_round(@t0 + 3600).map { |i| i.exercise.trigger_key }.tally.select { |_, n| n >= 2 }.keys
    assert_operator (first & second).size, :>=, 1, "unfinished words stay: #{first} / #{second}"
    rounds = Array.new(4) { |i| play_round(@t0 + (i + 2) * 3600).map { |i| i.exercise.trigger_key } }
    seen = ([ first ] + rounds.map(&:uniq)).flatten.uniq
    assert_operator seen.size, :>=, 4, "learned words give way to new ones: #{seen}"
  end

  test "the focus is derived from the attempts, nothing stored" do
    play_round(@t0)
    focus = Learning::StateLoader.call(@user.reload, now: @t0 + 60).focus_triggers
    assert_operator focus.size, :<=, 3
    assert_empty Learning::StateLoader.call(User.create!(public_id: "usr_SIMTEST000000003", kind: "guest", role: "user", attempts_count: 5), now: @t0).focus_triggers,
                 "no focus during placement"
  end
end
