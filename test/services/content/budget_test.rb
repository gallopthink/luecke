require "test_helper"

class Content::BudgetTest < ActiveSupport::TestCase
  def budget(usd: "0.50", prices: PRICES) = ClimateControl.modify("GENERATION_DAILY_BUDGET_USD" => usd, "LLM_PRICES" => JSON.generate(prices)) { Content::Budget.new }
  PRICES = ContentSupport::PRICES
  MODEL = "claude-sonnet-5-5".freeze

  test "the cap defaults to 0.50 USD and comes from config or env" do
    assert_equal 500_000, Content::Budget.new.cap_micros
    assert_equal 2_000_000, budget(usd: "2").cap_micros
  end

  test "cost is tokens times the per-model price in micro-dollars, rounded up" do
    b = budget
    assert_equal 3 * 1000 + 15 * 500, b.cost_micros(MODEL, input_tokens: 1000, output_tokens: 500)
    assert_equal 4, b.cost_micros(MODEL, input_tokens: 1, output_tokens: 1) - 14
  end

  test "a model without a price is never called" do
    b = budget
    assert_raises(Content::Budget::NoPrice) { b.cost_micros("claude-unknown", input_tokens: 1, output_tokens: 1) }
    assert_no_difference "GenerationRun.count" do
      assert_raises(Content::Budget::NoPrice) { b.reserve!(kind: "generate", model: "claude-unknown", estimate_micros: 1) }
    end
  end

  test "with_reservation reserves before the block, then settles to the real usage" do
    b = budget
    seen = nil
    run = b.with_reservation(kind: "generate", model: MODEL, estimate_micros: 100_000) do |r|
      seen = r.reload.attributes.slice("status", "cost_micros")
      { input_tokens: 2000, output_tokens: 1000 }
    end
    assert_equal({ "status" => "running", "cost_micros" => 100_000 }, seen)
    assert_equal "succeeded", run.status
    assert_equal 21_000, run.cost_micros
    assert_equal 2000, run.input_tokens
    assert_equal 479_000, b.remaining_micros
  end

  test "a failure keeps the reservation as the cost and re-raises" do
    b = budget
    assert_raises(RuntimeError) { b.with_reservation(kind: "verify", model: MODEL, estimate_micros: 40_000) { raise "timeout" } }
    run = GenerationRun.order(:id).last
    assert_equal "failed", run.status
    assert_equal 40_000, run.cost_micros
    assert_match(/timeout/, run.error)
    assert_equal 460_000, b.remaining_micros
  end

  test "reservation is refused once the estimate no longer fits and records skipped_budget without cost" do
    b = budget(usd: "0.10")
    b.with_reservation(kind: "generate", model: MODEL, estimate_micros: 60_000) { { input_tokens: 10_000, output_tokens: 2000 } } # 60_000 actual
    error = assert_raises(Content::Budget::Exhausted) { b.reserve!(kind: "verify", model: MODEL, estimate_micros: 50_000) }
    assert_match(/daily budget/, error.message)
    skipped = GenerationRun.where(status: "skipped_budget").last
    assert_equal 0, skipped.cost_micros
    assert_equal 40_000, b.remaining_micros
    assert_not b.exhausted?
    b.reserve!(kind: "verify", model: MODEL, estimate_micros: 40_000)
    assert b.exhausted?
  end

  test "every paid kind is reserved, the topup umbrella row is not double counted" do
    b = budget
    b.reserve!(kind: "verify", model: MODEL, estimate_micros: 1000)
    GenerationRun.create!(provider: "claude", kind: "topup", status: "succeeded", budget_day: b.day, cost_micros: 999_999)
    assert_equal 1000, b.spent_micros
    assert_raises(ArgumentError) { b.reserve!(kind: "topup", model: MODEL, estimate_micros: 1) }
    assert_raises(ArgumentError, "polish was removed") { b.reserve!(kind: "polish", model: MODEL, estimate_micros: 1) }
  end

  test "yesterday's spending does not count today" do
    b = budget
    GenerationRun.create!(provider: "claude", model: MODEL, kind: "generate", status: "succeeded", budget_day: Date.yesterday, cost_micros: 400_000)
    assert_equal 500_000, b.remaining_micros
  end

  test "the reaper fails stale reservations but keeps their cost" do
    b = budget
    stale = b.reserve!(kind: "generate", model: MODEL, estimate_micros: 70_000)
    stale.update!(started_at: 20.minutes.ago)
    fresh = b.reserve!(kind: "generate", model: MODEL, estimate_micros: 10_000)
    assert_equal 1, Content::Budget.reap!
    assert_equal "failed", stale.reload.status
    assert_match(/reaped/, stale.error)
    assert_equal "running", fresh.reload.status
    assert_equal 80_000, b.spent_micros
    assert_equal 0, Content::Budget.reap!
  end
end
