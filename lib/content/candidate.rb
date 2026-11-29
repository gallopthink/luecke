module Content
  # Generator output before validation (docs/02-architecture.md 4.1).
  Candidate = Struct.new(:sentence_before, :sentence_after, :gap, :claimed_answers, :trigger, :lemmas, :frame_id, :claimed_rc_codes,
                         :number_cue, :cefr, :domain, :register, :claimed_primary, :source_meta, keyword_init: true) do
    def initialize(**kw)
      super
      self.claimed_answers ||= []
      self.lemmas ||= []
      self.claimed_rc_codes ||= []
      self.source_meta ||= {}
      self.sentence_after ||= ""
    end

    def self.from_h(h)
      h = h.to_h.transform_keys(&:to_s)
      new(sentence_before: h["sentence_before"], sentence_after: h["sentence_after"], gap: h["gap"], claimed_answers: h["claimed_answers"],
          trigger: h["trigger"], lemmas: h["lemmas"], frame_id: h["frame_id"], claimed_rc_codes: h["claimed_rc_codes"], number_cue: h["number_cue"],
          cefr: h["cefr"], domain: h["domain"], register: h["register"], claimed_primary: h["claimed_primary"], source_meta: h["source_meta"])
    end

    # The sentence as displayed with the gap marker, e.g. "Ich gebe ___ ein Buch."
    def sentence_with_gap
      [ sentence_before.to_s, "___", sentence_after.to_s ].reject(&:empty?).join(" ").gsub(/\s+([.,!?;:])/, '\1')
    end

    def sentence_with(answer)
      [ sentence_before.to_s, answer, sentence_after.to_s ].reject(&:empty?).join(" ").gsub(/\s+([.,!?;:])/, '\1')
    end

    def sentence_text = sentence_with_gap
  end
end
