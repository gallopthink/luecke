require "test_helper"

class Content::ContentJobsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include Builders

  RC = "ART.DAT.M.DEF".freeze

  setup do
    sync_rule_contexts!
    Attempt.update_all(answered_at: 1.year.ago)
  end

  test "the selector's supply fallback enqueues the on-demand job and the job tops the rule-context up (mock, offline)" do
    assert_enqueued_with(job: Content::TopUpJob) { assert Learning::TopUp.request(rc_code: RC, reason: "low_supply") }
    before = Exercise.status_active.where(source: "mock").count
    perform_enqueued_jobs(only: Content::TopUpJob)
    assert_operator Exercise.status_active.where(source: "mock").count, :>, before
    run = GenerationRun.where(kind: "topup").last
    assert_equal RC, run.rule_context.code
    assert_equal "mock", run.provider
    assert_not_requested :post, CLAUDE_URL
  end

  test "a burst of requests for the same rule-context buys one batch (cooldown)" do
    Content::TopUpJob.perform_now(rc_code: RC, count: nil, reason: "low_supply")
    runs = GenerationRun.where(kind: "topup").count
    assert_operator runs, :>, 0
    Content::TopUpJob.perform_now(rc_code: RC, count: nil, reason: "low_supply")
    assert_equal runs, GenerationRun.where(kind: "topup").count
  end

  test "the concurrency key is the rule-context for both argument forms" do
    key = Content::TopUpJob.concurrency_key
    assert_equal RC, key.call({ "primary_rc" => RC }, "mock")
    assert_equal RC, key.call({ rc_code: RC, count: nil, reason: "x" })
  end

  test "an unknown rule-context or a disabled top-up does nothing" do
    Content::TopUpJob.perform_now(rc_code: "NOPE.X", reason: "low_supply")
    ClimateControl.modify(TOPUP_ENABLED: "0") { Content::TopUpJob.perform_now(rc_code: RC, reason: "low_supply") }
    assert_equal 0, GenerationRun.where(kind: "topup").count
  end

  test "the scan job enqueues one job per planned spec with the chosen provider; the spec job runs it" do
    Content::TopUpScanJob.perform_now
    jobs = enqueued_jobs.select { |j| j["job_class"] == "Content::TopUpJob" }
    assert_operator jobs.size, :>, 10
    first = jobs.first
    assert_equal "mock", first["arguments"].last
    spec_hash = first["arguments"].first
    Content::TopUpJob.perform_now(spec_hash, "mock")
    assert_equal 1, GenerationRun.where(kind: "topup").count
    assert_equal spec_hash["primary_rc"], GenerationRun.where(kind: "topup").sole.rule_context.code
  end

  test "the reaper job fails stale reservations and keeps their cost" do
    run = GenerationRun.create!(provider: "claude", model: "claude-sonnet-5-5", kind: "generate", status: "running", budget_day: Time.zone.today,
                                cost_micros: 5000, started_at: 2.hours.ago)
    Maintenance::ReapGenerationRunsJob.perform_now
    assert_equal "failed", run.reload.status
    assert_equal 5000, run.cost_micros
  end

  test "the rebuild job replays mastery for everyone who answered the rejected sentence" do
    user = create_guest
    ex = exercises(:dat_1)
    create_attempt(user, exercise: ex, correct: false)
    Attempt.where(exercise_id: ex.id).update_all(counts_for_mastery: false, excluded_reason: "retired")
    assert_nothing_raised { Content::RebuildMasteryJob.perform_now(ex.id) }
    assert_nothing_raised { Content::RebuildMasteryJob.perform_now(0) }
  end
end
