require "test_helper"

# Owner feedback 2026-10 (C): "something happens because they are nett" makes no sense. A second clause needs a concrete logical relation to the
# main clause; generic praise ("denn sie ist sehr nett", "weil es nicht teuer ist") is filler, and a pronoun in the tail must agree with its noun.
class Content::TailSenseTest < ActiveSupport::TestCase
  setup do
    @reg = Grammar::Registry.current
    @audit = Content::TailAudit
  end

  def fill_text(ex) = "#{ex.sentence_before} ___ #{ex.sentence_after}".gsub(/\s+/, " ").gsub(" ___ ,", " ___,").gsub(/ ___ ([.!?;:])/, ' ___\1')

  test "bland predicate adjectives after denn, weil, obwohl and aber are filler" do
    [ "Die Ärztin erklärt ___ alles genau, denn sie sind sehr nett.", "Wir fahren mit ___ zur Arbeit, denn er ist nicht teuer.",
      "Die Firma bestellt ___ noch heute, denn es ist nicht teuer.", "Im Mai stellen wir ___ ein, denn sie ist sehr nett.",
      "Wir kaufen ___, weil er sehr praktisch ist.", "Ich nehme ___, weil es bequem ist.", "Wir lesen ___, obwohl sie wichtig ist." ].each do |s|
      assert @audit.bland_problem(s), s
    end
  end

  test "a real cause, consequence or contrast is not filler" do
    [ "Ich helfe ___ im Haus, weil er krank ist.", "Ich schicke ___ ein Foto, weil sie bald Geburtstag hat.", "Ich fahre nicht mit ___, weil er oft voll ist.",
      "Wir packen ___ ein, denn er ist ziemlich groß.", "Der Chef lädt ___ ein, weil sie gute Unterlagen hat.", "Ich bin müde, aber ___ ruft schon wieder an." ].each do |s|
      assert_nil @audit.bland_problem(s), s
    end
  end

  test "a pronoun in the tail agrees in gender and number with the gap noun" do
    assert_nil @audit.agreement_problem("Wir helfen ___, denn sie ist neu.", "f")
    assert_match(/number_mismatch/, @audit.agreement_problem("Die Ärztin hilft ___, denn sie sind krank.", "f"))
    assert_match(/pronoun_mismatch/, @audit.agreement_problem("Wir kaufen ___, weil es krank ist.", "m"))
    assert_match(/relative_mismatch/, @audit.agreement_problem("Wir sehen ___, die dort steht.", "m"))
    assert_nil @audit.agreement_problem("Wir sehen ___, der dort steht.", "m")
    assert_nil @audit.agreement_problem("Wir sehen ___, die hier wohnen.", "pl")
  end

  test "the plausibility rules reject a bland denn tail and a mismatching pronoun" do
    rules = Content::Plausibility.new(lexicon: @reg.lexicon, tails: @reg.tails)
    gap = { "type" => "np", "noun" => "Ärztin", "adj" => [], "det" => "def", "number" => "sg", "case" => "akk" }
    assert_match(/tail_bland_reason/, rules.tail_problem(gap, "Wir fragen ___, denn sie ist sehr nett."))
    assert_match(/number_mismatch/, rules.tail_problem(gap, "Wir fragen ___, denn sie sind krank."))
    assert_match(/relative_mismatch/, rules.tail_problem(gap, "Wir fragen ___, der krank ist."))
  end

  test "no seed sentence carries a bland reason clause or a disagreeing tail pronoun" do
    bad = @reg.seeds.seeds.filter_map do |s|
      problems = @audit.problems(s.sentence, gap: s.gap, lexicon: @reg.lexicon)
      "#{s.id} #{problems.first}: #{s.sentence}" if problems.any?
    end
    assert_empty bad.first(10)
  end

  test "no frame offers a denn tail, a bland reason or a relative pronoun that disagrees with the keyed gender" do
    bad = []
    @reg.frames.all.each do |f|
      tails = f.slots["tail"] or next
      tails.each do |gn, options|
        options.each do |opt|
          text = f.text.sub("{tail}", opt)
          bad << "#{f.id} #{gn}: #{opt}" if opt.start_with?(", denn") || @audit.bland_problem(text) || @audit.agreement_problem(text, gn)
        end
      end
    end
    assert_empty bad.first(10)
  end

  test "a mock fill of 300 items has no filler tail and no number disagreement" do
    sync_rule_contexts!
    Content::MockFiller.new(per_rc: 3, seed: 11).call
    items = Exercise.where(source: "mock").order(:id).limit(300).to_a
    assert_equal 300, items.size
    bad = items.filter_map do |ex|
      text = fill_text(ex)
      problems = @audit.problems(text, gap: ex.gap, lexicon: @reg.lexicon)
      "#{ex.public_id} #{problems.first}: #{text}" if problems.any? || text.include?(", denn ")
    end
    assert_empty bad.first(10)
  end
end
