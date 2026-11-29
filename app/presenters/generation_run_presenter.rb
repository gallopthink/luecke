# JSON shapes of components/schemas/GenerationRun and Budget (admin pool and runs pages).
class GenerationRunPresenter
  def self.call(run)
    {
      id: "run_#{run.id}", provider: run.provider, model: run.model, rc_code: run.rule_context&.code, kind: run.kind, status: run.status,
      requested: run.requested, accepted: run.accepted, rejected: run.rejected, rejection_reasons: run.rejection_reasons || {},
      input_tokens: run.input_tokens, output_tokens: run.output_tokens, cost_usd: run.cost_micros / 1_000_000.0,
      started_at: (run.started_at || run.created_at).utc.iso8601, finished_at: run.finished_at&.utc&.iso8601
    }
  end

  def self.budget(budget = Content::Budget.new)
    { day: budget.day.iso8601, limit_usd: budget.cap_micros / 1_000_000.0, spent_usd: budget.spent_micros / 1_000_000.0,
      remaining_usd: budget.remaining_usd }
  end
end
