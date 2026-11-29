module Learning
  # One exercise that was handed to the learner (a `session_items` row, reduced to what the variety rules compare).
  # `rc_code` is the slot's target rule-context, which is what "for this RC" means in AC-19 to AC-21.
  Served = Data.define(:exercise_id, :rc_code, :frame_id, :head_lemma, :domain, :register, :tier, :slot_kind, :text_key, :sentence_key, :trigger_key) do
    def initialize(text_key: nil, sentence_key: nil, trigger_key: nil, **attrs) = super(text_key: text_key, sentence_key: sentence_key, trigger_key: trigger_key, **attrs)
  end
end
