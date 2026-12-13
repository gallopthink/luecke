module Learning
  # Everything the pure selector needs to know about one learner at one moment. Immutable; the DB loader and the
  # simulation both build it, and `with` produces the next one.
  #
  #   states         {rc_code => Mastery::State}
  #   level          internal level estimate ("A1".."C1" or nil)
  #   attempts_count total attempts (placement ends at 20)
  #   results        chronological correctness booleans (only needed while in placement)
  #   served_ids     Set of every exercise id ever served to the learner
  #   recent_served  newest-first Array<Served>
  #   excluded_ids   Set of exercise ids hidden for this learner (counted reports, AC-59/60 policy)
  LearnerState = Data.define(:catalog, :states, :level, :attempts_count, :results, :served_ids, :recent_served, :excluded_ids, :now, :focus_triggers, :due_words) do
    # focus_triggers: the few verbs / prepositions ("verb:helfen", "prep:mit") the learner is learning right now (Learning::TriggerFocus).
    # due_words: words of the quiz's word memory that are missed or due ("Limit", "verb:helfen"): sentences with them are preferred, so a
    # word is practised in the sentence rounds too, not only on its quiz card (owner, 2026-12-13: "no orphan word or concept").
    def initialize(focus_triggers: [], due_words: Set.new, **attrs) = super(focus_triggers: focus_triggers, due_words: due_words, **attrs)

    def estimator(params) = Estimator.new(catalog: catalog, states: states, level: level, params: params)

    def placement?(params) = attempts_count < params.placement_target
  end
end
