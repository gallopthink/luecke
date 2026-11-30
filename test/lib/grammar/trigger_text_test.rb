require "test_helper"

# Owner feedback 2026-10 (B): a trigger text states the general rule for its word, not only the answer for this sentence.
class GrammarTriggerTextTest < ActiveSupport::TestCase
  WECHSEL = %w[an auf hinter in neben über unter vor zwischen].freeze

  def registry = Grammar::Registry.current

  def triggers
    (registry.frames.all.map(&:trigger) + registry.seeds.all.map(&:trigger)).uniq
  end

  test "every Wechselpräposition trigger gives both halves of the rule" do
    # a fixed verb + preposition ("sich gewöhnen an") has one case whatever the meaning, so it explains that instead of Wo?/Wohin?
    # Wechsel use: the text names both halves. Fixed or non-local use ("sich gewöhnen an", "vor Angst"): the text says the case is always the same.
    all = triggers.select { |t| t["kind"] == "prep" && WECHSEL.include?(t["id"]) }
    texts, fixed = all.partition { |t| t["text_de"].include?("Wechselpräposition") }
    fixed.each { |t| assert_match(/immer/, t["text_de"], t.inspect) }
    ids = texts.map { |t| t["id"] }.uniq
    assert_empty ids - WECHSEL
    assert_operator ids.size, :>=, 8, "the Wechselpräpositionen that appear in frames or seeds"
    texts.each do |t|
      text = t["text_de"]
      assert_match(/Wohin\?\)? = Akkusativ/, text, t.inspect)
      assert_match(/Wo\?\)? = Dativ/, text, t.inspect)
      assert_match(/Wo(hin)?\? (Dativ|Akkusativ)\.\z/, text)
      assert_operator text.length, :<=, 200, "fits the trigger_text_de column"
    end
    sample = texts.find { |t| t["id"] == "auf" && t["text_de"].end_with?("Wohin? Akkusativ.") }
    assert_equal "„auf“ ist eine Wechselpräposition: Richtung (Wohin?) = Akkusativ, Ort (Wo?) = Dativ. Hier geht es um eine Bewegung zu einem Ziel: Wohin? Akkusativ.", sample["text_de"]
  end

  test "single-case prepositions say what they always require" do
    by_id = triggers.select { |t| t["kind"] == "prep" && !WECHSEL.include?(t["id"]) }.group_by { |t| t["id"] }
    assert_includes by_id.fetch("mit").map { |t| t["text_de"] }, "„mit“ verlangt immer den Dativ."
    assert_includes by_id.fetch("für").map { |t| t["text_de"] }, "„für“ verlangt immer den Akkusativ."
    assert_includes by_id.fetch("wegen").map { |t| t["text_de"] }, "„wegen“ verlangt den Genitiv."
    by_id.each_value { |list| list.each { |t| assert_match(/\A„[^“]+“ (verlangt|braucht) (immer )?den (Dativ|Akkusativ|Genitiv)\.\z/, t["text_de"]) } }
  end

  test "verb triggers name the verb's case before the role" do
    verbs = triggers.select { |t| t["kind"] == "verb" && t["text_de"].match?(/verlangt|braucht/) }
    assert_operator verbs.size, :>=, 20
    verbs.each { |t| assert_match(/\A„[^“]+“ (verlangt|braucht) (immer )?den (Dativ|Akkusativ|Genitiv)/, t["text_de"]) }
  end
end
