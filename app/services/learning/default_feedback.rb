module Learning
  # Stores the feedback body that makes an answer replayable (attempts.feedback) and that the API returns, following the
  # shape of docs/api-contract.md 2.4. The German note (Content::FeedbackNote) and the reviewed rule-card texts are filled
  # in by the integration pass through a different `feedback_builder:`; this one needs nothing from the content engine.
  module DefaultFeedback
    module_function

    def call(result)
      g = result.grading
      ex = result.exercise
      expected = g.matched_variant.presence || Array(ex.answers).first.to_s
      codes = g.outcomes.map(&:rc_code)
      {
        "attempt_id" => result.attempt.public_id,
        "verdict" => g.verdict,
        "correct" => g.correct,
        "answer" => { "given" => result.attempt.raw_answer, "expected" => expected, "accepted_variants" => Array(ex.answers),
                      "full_sentence" => RecapBuilder.full_sentence(ex, expected) },
        "diff" => g.diagnosis[:token_diff] || [],
        "hint" => g.hint,
        "note" => nil,
        "explanations" => [],
        "show_rule_cards" => !g.correct,
        "rule_cards" => RuleCardRefs.for(codes),
        "mastery" => result.deltas.map { |d| { "rc_code" => d.rc_code, "mastery" => d.after.round(2), "delta" => (d.after - d.before).round(2), "correct" => d.correct } },
        "points" => { "awarded" => result.points[:awarded], "session" => result.points[:session], "total" => result.points[:total] },
        "points_breakdown" => result.points.slice(:base, :bonus, :awarded, :reason).transform_keys(&:to_s),
        "spelling_note" => g.spelling_note,
        "progress" => result.progress.transform_keys(&:to_s),
        "session_complete" => result.session_complete,
        "recap_url" => result.session_complete ? "/api/v1/sessions/#{result.session.public_id}/recap" : nil,
        "replayed" => false
      }
    end
  end
end
