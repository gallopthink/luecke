require "test_helper"

class Reports::ReportsTest < ActiveSupport::TestCase
  include Builders
  include ActiveJob::TestHelper

  setup do
    @ex = exercises(:dat_1)
    @guest = create_guest
    @guest2 = create_guest
    @reg = create_registered
  end

  def report(user, ex = @ex, **kw) = Reports::Create.call(user: user, exercise: ex, category: "wrong_answer", **kw)

  def settings(cap: 20, distinct: 2) = Content::Settings.current.merge(reports: { daily_exclusion_cap: cap, quarantine_distinct_users: distinct })

  test "one guest report hides the sentence for the reporter only; it stays in circulation" do
    res = report(@guest)
    assert res.created?
    assert res.hidden_for_you?
    assert_not res.quarantined?
    assert @ex.reload.status_active?
    assert_equal 1, @ex.reports_count
    assert_includes Learning::Exclusions.exercise_ids_for(@guest), @ex.id
    assert_not_includes Learning::Exclusions.exercise_ids_for(@guest2), @ex.id
  end

  test "two distinct reporters quarantine the sentence for everyone" do
    report(@guest)
    res = report(@guest2)
    assert res.quarantined?
    assert @ex.reload.status_flagged?
    assert_not_nil @ex.flagged_at
    assert_not_includes Exercise.servable, @ex
  end

  test "one report from a registered user quarantines at once" do
    res = report(@reg, note: "Das stimmt so nicht.")
    assert res.quarantined?
    assert @ex.reload.status_flagged?
    assert_equal "registered", res.report.reporter_kind
    assert_equal "Das stimmt so nicht.", res.report.note
  end

  test "a registered account younger than 24 hours does not quarantine alone; two distinct reporters still do" do
    fresh = create_registered(registered_at: 2.hours.ago)
    res = report(fresh)
    assert_not res.quarantined?
    assert @ex.reload.status_active?
    second = report(@guest)
    assert second.quarantined?, "2 distinct reporters quarantine whatever their age"
  end

  test "a registered account older than 24 hours quarantines alone" do
    old = create_registered(registered_at: 25.hours.ago)
    assert report(old).quarantined?
  end

  test "a repeat report by the same user merges and counts once" do
    first = report(@guest)
    again = report(@guest)
    assert_not again.created?
    assert_equal first.report.id, again.report.id
    assert_equal 2, again.report.reload.times_reported
    assert_equal 1, ErrorReport.where(exercise: @ex, user: @guest).count
    assert_equal 1, @ex.reload.reports_count
  end

  test "reporting never erases a miss: the reporter's attempt keeps counting" do
    attempt = create_attempt(@guest, exercise: @ex, correct: false)
    report(@guest)
    assert attempt.reload.counts_for_mastery
    assert_nil attempt.excluded_reason
  end

  test "reports beyond the daily cap are stored but neither hide nor count toward quarantine" do
    other = exercises(:dat_1).dup.tap { |e| e.public_id = "ex_CAPTEST0000001"; e.source_ref = "cap.1"; e.normalized_digest = "cap1"; e.save! }
    report(@guest, @ex, settings: settings(cap: 1))
    res = report(@guest, other, settings: settings(cap: 1))
    assert res.created?
    assert_not res.report.counted
    assert_not res.hidden_for_you?
    assert_not res.quarantined?
    assert_not_includes Learning::Exclusions.exercise_ids_for(@guest), other.id
    assert_equal 0, other.reload.reports_count
    # the same user after the cap cannot quarantine alone, a registered one under the cap can
    assert report(@reg, other, settings: settings(cap: 1)).quarantined?
  end

  test "the cap resets with the Berlin day" do
    other = exercises(:dat_1).dup.tap { |e| e.public_id = "ex_CAPTEST0000002"; e.source_ref = "cap.2"; e.normalized_digest = "cap2"; e.save! }
    travel_to Time.utc(2026, 10, 17, 10) do
      report(@guest, @ex, settings: settings(cap: 1))
      assert_not report(@guest, other, settings: settings(cap: 1)).hidden_for_you?
    end
    third = exercises(:dat_1).dup.tap { |e| e.public_id = "ex_CAPTEST0000003"; e.source_ref = "cap.3"; e.normalized_digest = "cap3"; e.save! }
    travel_to Time.utc(2026, 10, 18, 10) do
      assert report(@guest, third, now: Time.current, settings: settings(cap: 1)).hidden_for_you?
    end
  end

  test "the queue lists quarantined sentences first, then by report count" do
    other = exercises(:dat_1).dup.tap { |e| e.public_id = "ex_QUEUETEST00001"; e.source_ref = "q.1"; e.normalized_digest = "q1"; e.save! }
    report(@guest, other)
    report(@reg)
    entries = Reports::Queue.sentences
    assert_equal [ @ex.id, other.id ], entries.map { |e| e.exercise.id }
    assert_equal 1, entries.first.reports.size
  end

  test "approve re-activates and resolves; the reporters stay hidden from it" do
    report(@reg)
    admin = create_registered
    Reports::Review.approve!(@ex.reload, admin: admin, note: "Satz ist korrekt")
    assert @ex.reload.status_active?
    r = ErrorReport.find_by!(exercise: @ex, user: @reg)
    assert_equal [ "resolved", "sentence_approved", admin.id ], [ r.status, r.resolution, r.reviewed_by_id ]
    assert_includes Learning::Exclusions.exercise_ids_for(@reg), @ex.id
    assert_empty Reports::Queue.sentences
  end

  test "reject retires the sentence, excludes the attempts from mastery and queues a rebuild" do
    attempt = create_attempt(@guest, exercise: @ex, correct: false)
    report(@reg)
    assert_enqueued_with(job: Content::RebuildMasteryJob) { Reports::Review.reject!(@ex.reload, admin: create_registered) }
    assert @ex.reload.status_retired?
    assert_not attempt.reload.counts_for_mastery
    assert_equal "retired", attempt.excluded_reason
    assert_equal "sentence_rejected", ErrorReport.find_by!(exercise: @ex, user: @reg).resolution
  end
end
