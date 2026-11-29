module Learning
  # A servable exercise as the selector sees it: only the fields the variety and scoring rules need (no answers).
  # `rc_codes` are all rule-contexts the exercise is tagged with; `primary_rc` is the one that owns it.
  Candidate = Data.define(:id, :rc_codes, :primary_rc, :frame_id, :head_lemma, :domain, :register, :tier, :cefr,
                          :served_count, :reports_count, :work, :text_key, :sentence_key, :trigger_key) do
    # text_key: normalized sentence text with the gap marker (before + "___" + after); nil when unknown (tests, simulation).
    # sentence_key: digest of the FILLED sentence, shared by exercises cut from one sentence (a different gap in the same sentence is not new to the learner).
    # trigger_key: "verb:helfen" / "prep:mit" / "construction:subjekt" (the word or construction that decides the form); nil when unknown.
    def initialize(text_key: nil, sentence_key: nil, trigger_key: nil, **attrs) = super(text_key: text_key, sentence_key: sentence_key, trigger_key: trigger_key, **attrs)

    def self.build(id:, primary_rc:, frame_id:, tier: 1, rc_codes: nil, head_lemma: nil, domain: nil, register: nil, cefr: "A1",
                   served_count: 0, reports_count: 0, work: false, text_key: nil, sentence_key: nil, trigger_key: nil)
      new(id: id, rc_codes: rc_codes || [ primary_rc ], primary_rc: primary_rc, frame_id: frame_id, head_lemma: head_lemma,
          domain: domain, register: register, tier: tier, cefr: cefr, served_count: served_count, reports_count: reports_count,
          work: work, text_key: text_key, sentence_key: sentence_key, trigger_key: trigger_key)
    end
  end
end
