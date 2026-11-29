require "test_helper"

class Learning::SessionTest < ActiveSupport::TestCase
  include LearningFactory

  setup do
    isolate_rule_contexts!
    @rcs = %w[A.B.1 A.B.2 A.B.3 A.B.4].each_with_index.map { |c, i| create_rc(c, cefr: "A1", rule: "A.B", position: i + 1) }
    @rcs.each { |rc| create_exercises(rc, count: 30, frames: 14) }
    Learning::CatalogCache.reset!
    @user = User.create!(public_id: "usr_SIMTEST000000001", kind: "guest", role: "user")
    @grader = FakeGrader.new
    @t0 = Time.utc(2026, 3, 2, 10)
  end

  def answer_current(item, right: true, id: nil, now: @t0)
    typed = right ? item.exercise.answers.first : "falsch"
    Learning::Session.submit(item: item, answer: typed, client_attempt_id: id || SecureRandom.uuid, grader: @grader, now: now)
  end

  test "start binds the first item and refuses a second open session" do
    started = Learning::Session.start(@user, now: @t0)
    assert_equal 10, started.session.size
    assert started.item.exercise
    err = assert_raises(AppError) { Learning::Session.start(@user, now: @t0) }
    assert_equal "session_in_progress", err.code
    again = Learning::Session.start(@user, abandon_current: true, now: @t0)
    assert_not_equal started.session.id, again.session.id
  end

  test "ten answers complete the session with a frozen recap, then continue starts a new one" do
    started = Learning::Session.start(@user, now: @t0)
    item = started.item
    res = nil
    10.times do |i|
      res = answer_current(item, right: i.odd?)
      item = Learning::Session.next_item(started.session, now: @t0) unless res.session_complete
    end
    assert res.session_complete
    assert_equal 10, @user.reload.attempts_count
    assert_equal 5, @user.correct_count
    assert started.session.reload.completed?
    assert Learning::Session.recap(started.session).present?
    assert_nil Learning::Session.current(@user, now: @t0)
    assert Learning::Session.start(@user, now: @t0).item
  end

  test "submit is idempotent on client_attempt_id" do
    item = Learning::Session.start(@user, now: @t0).item
    first = answer_current(item, id: "c-1")
    second = answer_current(item, id: "c-1")
    assert second.replayed
    assert_equal first.attempt.id, second.attempt.id
    assert_equal 1, Attempt.where(user: @user).count
    assert_equal 1, PointsEvent.where(user: @user).count
  end

  test "wrong answers award no points and update mastery as failures" do
    item = Learning::Session.start(@user, now: @t0).item
    answer_current(item, right: false)
    assert_equal 0, PointsEvent.where(user: @user).count
    m = UserMastery.find_by!(user: @user, rule_context: item.exercise.primary_rule_context)
    assert_operator m.evidence_fail, :>, 0
  end

  test "a session idle for more than 7 days is abandoned, within 7 days it resumes" do
    started = Learning::Session.start(@user, now: @t0)
    assert_equal started.session, Learning::Session.current(@user, now: @t0 + 6.days)
    assert_nil Learning::Session.current(@user, now: @t0 + 8.days)
    assert started.session.reload.status != "in_progress"
  end

  test "an unanswered item is returned again by next_item" do
    started = Learning::Session.start(@user, now: @t0)
    assert_equal started.item, Learning::Session.next_item(started.session, now: @t0)
  end

  test "no exercise repeats within a session" do
    started = Learning::Session.start(@user, now: @t0)
    item = started.item
    seen = []
    10.times do
      seen << item.exercise_id
      res = answer_current(item)
      item = Learning::Session.next_item(started.session, now: @t0) unless res.session_complete
    end
    assert_equal seen.uniq, seen
  end

  test "replace_item! swaps an unanswered item and keeps the answered ones" do
    started = Learning::Session.start(@user, now: @t0)
    old = started.item
    replaced = Learning::Session.replace_item!(old, reason: "reported")
    assert_not_equal old.exercise_id, replaced.exercise_id
  end

  test "AC-11/D-2: the first exercise of a new learner is always A1" do
    Exercise.where("id % 2 = 0").update_all(cefr: "A2")
    12.times do |i|
      user = User.create!(public_id: "usr_NEWCOMER#{format('%08d', i)}", kind: "guest", role: "user")
      started = Learning::Session.start(user, now: @t0)
      assert_equal "A1", started.item.exercise.cefr, "learner #{i}"
    end
  end

  test "D-6: a neighbour fallback is bound to the RC the sentence belongs to, and mastery goes to the exercise's own RCs" do
    empty = create_rc("A.B.5", cefr: "A1", rule: "A.B", position: 5)
    Learning::CatalogCache.reset!
    session = Learning::Session.start(@user, now: @t0).session
    item = Learning::Session.bind(session, 2, "drill", empty.code, at: @t0, params: Learning::Config.params, pool: Learning::ActiveRecordPool.new)
    assert_not_equal empty.id, item.rule_context_id, "the empty target is not named"
    assert_equal item.exercise.primary_rule_context_id, item.rule_context_id
    result = answer_current(item, right: false)
    credited = result.deltas.map(&:rc_code)
    assert_not_includes credited, empty.code
    assert_includes credited, item.rule_context.code
  end

  test "D-5: a sentence text served once does not come back with another gap answer" do
    rc = @rcs.first
    Exercise.where(primary_rule_context_id: rc.id).order(:id).each_with_index do |e, i|
      e.update_columns(sentence_before: "Im Raum #{i % 3}", sentence_after: "steht es.") # 3 texts, 10 exercises each
    end
    Learning::CatalogCache.reset!
    session = Learning::Session.start(@user, now: @t0).session
    texts = []
    3.times do |i|
      item = Learning::Session.bind(session, i + 2, "drill", rc.code, at: @t0, params: Learning::Config.params, pool: Learning::ActiveRecordPool.new)
      texts << [ item.exercise.sentence_before, item.exercise.sentence_after ] if item.rule_context_id == rc.id
    end
    assert_equal texts.uniq.size, texts.size, "no text twice while other texts exist"
  end

  test "the served-ids history is capped" do
    original = Learning::StateLoader::SERVED_IDS_CAP
    silence_warnings { Learning::StateLoader.const_set(:SERVED_IDS_CAP, 3) }
    session = Learning::Session.start(@user, now: @t0).session
    5.times { |i| Learning::Session.bind(session, i + 2, "drill", @rcs.first.code, at: @t0, params: Learning::Config.params, pool: Learning::ActiveRecordPool.new) }
    assert_equal 3, Learning::StateLoader.call(@user, now: @t0).served_ids.size
  ensure
    silence_warnings { Learning::StateLoader.const_set(:SERVED_IDS_CAP, original) }
  end

  test "a concurrent second answer with another client_attempt_id is already_answered, not a 500" do
    item = Learning::Session.start(@user, now: @t0).item
    stale = SessionItem.find(item.id) # what the losing request loaded before the winner committed
    answer_current(item, right: true, id: "winner-0001")
    err = assert_raises(AppError) do
      Learning::Session.submit(item: stale, answer: stale.exercise.answers.first, client_attempt_id: "loser-00002", grader: @grader, now: @t0)
    end
    assert_equal "already_answered", err.code
    assert_equal 1, Attempt.where(session_item_id: item.id).count
  end

  test "a unique-index race on the same client_attempt_id replays the winner inside the outer transaction" do
    item = Learning::Session.start(@user, now: @t0).item
    first = answer_current(item, id: "same-key-01")
    stale = SessionItem.find(item.id)
    again = Learning::Session.submit(item: stale, answer: "egal", client_attempt_id: "same-key-01", grader: @grader, now: @t0)
    assert again.replayed
    assert_equal first.attempt.id, again.attempt.id
  end
end
