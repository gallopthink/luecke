module Content
  # GET /admin/pool and the admin pool page: per rule-context counts of active, flagged and retired sentences plus today's budget.
  module PoolSummary
    module_function

    def call(budget: Budget.new)
      counts = ::Exercise.group(:primary_rule_context_id, :status).count
      rows = ::RuleContext.active.order(:position, :id).pluck(:id, :code).map do |id, code|
        { rc_code: code, active: counts[[ id, "active" ]].to_i, flagged: counts[[ id, "flagged" ]].to_i, retired: counts[[ id, "retired" ]].to_i }
      end
      { rule_contexts: rows, budget: GenerationRunPresenter.budget(budget) }
    end
  end
end
