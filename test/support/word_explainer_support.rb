# Builds a DB-free exercise from a gap and runs the real checker, diagnosis and explainer (Content::WordExplainer).
module WordExplainerSupport
  ExerciseDouble = Struct.new(:gap, :answers, :token_info, :trigger_key, :trigger_text_de, :head_lemma, :sentence_before, :sentence_after, keyword_init: true)

  def np(kase, number, det, adj, noun, lemma: nil)
    { "type" => "np", "case" => kase, "number" => number, "det" => { "type" => det }.merge(lemma ? { "lemma" => lemma } : {}), "adj" => adj, "noun" => noun }
  end

  def pron(type, kase, **rest) = { "type" => "pron", "pron_type" => type, "case" => kase }.merge(rest.transform_keys(&:to_s))

  def exercise_double(gap, trigger: "construction:subjekt")
    inflected = registry.inflector.inflect(gap, trap: false)
    ExerciseDouble.new(gap: gap, answers: inflected.variants, token_info: inflected.token_info, trigger_key: trigger, trigger_text_de: "Trigger.",
                       head_lemma: inflected.head_lemma, sentence_before: "Heute sehe ich", sentence_after: "im Büro.")
  end

  # -> { exercise:, verdict:, diagnosis:, explanations: [Explanation], note: Note }
  def explain_wrong(gap, typed, trigger: "construction:subjekt", level: "A2")
    ex = exercise_double(gap, trigger: trigger)
    verdict = Content::AnswerChecker.new(registry.inflector).check(typed: typed, variants: ex.answers, token_info: ex.token_info,
                                                                    sentence_before: ex.sentence_before, sentence_after: ex.sentence_after)
    diagnosis = Content::Diagnosis.call(verdict, ex.token_info, registry.inflector)
    explanations = Content::WordExplainer.call(exercise: ex, errors: diagnosis[:errors], learner_level: level, registry: registry)
    note = Content::FeedbackNote.call(verdict: verdict, diagnosis: diagnosis, exercise: ex, learner_level: level, slots_by_rc: {}, rc_cards: [], registry: registry)
    { exercise: ex, verdict: verdict, diagnosis: diagnosis, explanations: explanations, note: note }
  end
end
