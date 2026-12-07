module Learning
  # One gender card right after an answer that cannot tell gender from ending ("diese Chef": feminine, or "dieser" with its -r dropped?).
  # The card asks der / die / das for that noun and the learner's answer settles it: wrong, a gender miss (and the drill relearns it);
  # right, it was the ending, and the gender memory counts a right answer (owner, 2026-12-07: "add a single MC in the middle to check if the
  # user knows the gender and be sure what the problem is"). Omakase: the card appears between two sentences, without a word about why.
  #
  # Flow: wrong sentence → this card (AnswersController redirects before showing the correction) → its own short feedback → back to the
  # sentence, whose correction is shown then.
  # Stored as a one-card WordDrill with reason "probe": it is not one of the drills between rounds (WordDrillTrigger leaves it out) and
  # after its last card the learner goes straight back to the round (WordDrillsController#recap).
  module GenderProbe
    REASON = "probe"

    module_function

    # The probe for this noun, or nil when the noun has no gender card (not in the lexicon) or a probe is already waiting.
    def create!(user, lemma, at: Time.current)
      return nil if lemma.blank? || pending(user)

      card = GenderWords.find(lemma)&.to_card or return nil
      card = card.merge("drill_kind" => "gender", "new" => false, "result" => nil, "answer" => nil)
      WordDrill.create!(user: user, kind: "gender", cards: [ card ], size: 1, learned_before: 0, reason: REASON, started_at: at)
    end

    def pending(user) = user.word_drills.in_progress.where(reason: REASON).order(:id).last

    def probe?(drill) = drill.reason == REASON
  end
end
