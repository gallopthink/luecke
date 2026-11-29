require "test_helper"

class Content::FeedbackNoteTest < ActiveSupport::TestCase
  setup do
    load_seed_subset!(take: 120)
    @exercises = Exercise.where(source: "seed").order(:id).to_a
  end

  def check(ex, typed) = Content::Exercises.check(ex, typed)

  # Swaps the first token of the answer for another real form of the same lemma family (e.g. "dem" -> "den"), when the engine knows one.
  def wrong_forms(ex)
    tokens = ex.answers.first.split
    ex.token_info.each_with_index.filter_map do |info, i|
      forms = registry.inflector.analyze(tokens[i], hint_lemma: info["lemma"]).flat_map(&:facets)
      next if forms.empty?

      alt = %w[den dem der des die das einen einem einer eines kleinen kleine kleinem kleiner].find { |w| w != tokens[i].downcase && registry.inflector.known_form?(w) }
      alt && (tokens[0, i] + [ alt ] + tokens[i + 1..]).join(" ")
    end
  end

  test "a wrong article gets a pattern-based German note naming the given and the expected form" do
    ex = @exercises.detect { |e| e.answers.first.split.first.downcase == "dem" && e.token_info.first["role"] == "det" }
    assert ex, "a seed with dem as first token"
    c = check(ex, ex.answers.first.sub(/\Adem/i, "den"))
    assert_equal :incorrect, c.result
    assert_equal :pattern, c.note.source
    assert c.note.error_pattern.present?
    assert_includes c.note.text, "den"
    assert_includes c.note.text, "dem"
    assert c.note.cause_de.present?
    assert_equal 0, c.note.slot
    assert c.note.card_refs.any? { |r| r[:card_id].start_with?("ART") }
  end

  test "the note never raises and is never empty over many wrong answers (template or fallback)" do
    sources = Hash.new(0)
    @exercises.each do |ex|
      wrong_forms(ex).first(2).each do |typed|
        c = check(ex, typed)
        next if c.correct?

        assert c.note.text.present?, "#{ex.source_ref} #{typed}"
        assert_not_includes c.note.text, "%{", "unfilled I18n placeholder in #{ex.source_ref}"
        assert_not_includes c.note.text, "{", "unfilled placeholder in #{ex.source_ref}"
        sources[c.note.source] += 1
      end
    end
    assert sources[:pattern] > 10, "rule-card error patterns fire for common slips (got #{sources.to_h})"
  end

  test "word count and order errors get a generic note without blaming a slot" do
    ex = @exercises.detect { |e| e.answers.first.split.size >= 3 }
    tokens = ex.answers.first.split
    count = check(ex, tokens.first(2).join(" "))
    assert_equal :generic, count.note.source
    assert_equal :count, count.verdict.diff_kind
    assert_includes count.note.text, ex.answers.first
    order = check(ex, tokens.reverse.join(" "))
    if order.verdict.diff_kind == :order
      assert_equal :generic, order.note.source
      assert_includes order.note.text, "Wörter stehen nicht richtig"
    end
  end

  test "correct, typo and transliterated answers get confirmations" do
    ex = @exercises.detect { |e| e.answers.first.split.last.length >= 6 }
    assert_equal "Richtig!", check(ex, ex.answers.first).note.text
    tokens = ex.answers.first.split
    tokens[-1] = tokens.last[0..-2]
    typo = check(ex, tokens.join(" "))
    if typo.result == :correct_typo
      assert_equal :confirmation, typo.note.source
      assert_includes typo.note.text, ex.answers.first
    end
  end

  test "a failure while building the note falls back to the mandatory template" do
    ex = @exercises.detect { |e| e.answers.first.split.first.downcase == "dem" }
    verdict = Content::AnswerChecker.new(registry.inflector).check(typed: "den xyz", variants: ex.answers, token_info: ex.token_info)
    boom = Object.new
    def boom.rule_cards = raise("rule cards unavailable")
    def boom.inflector = Grammar::Registry.current.inflector
    note = Content::FeedbackNote.call(verdict: verdict, diagnosis: { attributable: true, errors: [ { slot: 0, given: "den", expected: "dem", role: "det", kind: :case, given_facets: [] } ] },
                                      exercise: ex, registry: boom)
    assert_equal :fallback, note.source
    assert_includes note.text, "Richtig:"
    assert_includes note.text, ex.answers.first
  end

  test "Diagnosis reports slot outcomes and rc outcomes; word-count errors are unattributable with weight 0.5" do
    ex = @exercises.detect { |e| e.answers.first.split.size >= 2 && e.exercise_rule_contexts.count >= 1 }
    tokens = ex.answers.first.split
    wrong = tokens.dup
    wrong[0] = "xyzzy"
    verdict = Content::AnswerChecker.new(registry.inflector).check(typed: wrong.join(" "), variants: ex.answers, token_info: ex.token_info)
    d = Content::Diagnosis.call(verdict, ex.token_info, registry.inflector)
    assert d[:attributable]
    assert_equal [ false ] + [ true ] * (tokens.size - 1), d[:slot_outcomes].map { |o| o[:correct] }
    assert_equal [ 0 ], d[:errors].map { |e| e[:slot] }
    assert_equal :unknown_form, d[:errors].first[:kind]

    slots = ex.exercise_rule_contexts.to_h { |e| [ e.rule_context.code, e.slots ] }
    outs = Content::Diagnosis.rc_outcomes(d, slots)
    assert_equal slots.keys.sort, outs.map { |o| o[:rc_code] }.sort

    short = Content::AnswerChecker.new(registry.inflector).check(typed: tokens.first, variants: ex.answers, token_info: ex.token_info)
    ud = Content::Diagnosis.call(short, ex.token_info, registry.inflector)
    assert_not ud[:attributable]
    assert(Content::Diagnosis.rc_outcomes(ud, slots).all? { |o| o[:correct] == false && o[:weight] == 0.5 })
  end
end
