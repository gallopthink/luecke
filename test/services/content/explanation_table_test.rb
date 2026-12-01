require "test_helper"

# The "Warum?" grid: case x gender with the learner's cell(s) and the right cell marked.
class Content::ExplanationTableTest < ActiveSupport::TestCase
  include WordExplainerSupport

  setup { load_seed_subset!(take: 150) }

  def explanations_for(exercise, typed) = Content::Exercises.check(exercise, typed).note.explanations

  test "an adjective with a wrong ending shows the declension grid: all cells of the given ending red, the right one green" do
    e = explain_wrong(np("dat", "pl", "none", [ "neu" ], "Weg"), "neue Wegen", trigger: "prep:nach")[:explanations].find { |x| x.expected == "neuen" }
    table = e.to_h[:table]
    assert_equal %w[maskulin neutral feminin Plural], table["headers"]
    assert_equal %w[Nominativ Akkusativ Dativ Genitiv], table["rows"].map { |r| r["label"] }
    assert_equal({ "text" => "-en", "state" => "expected" }, table["rows"][2]["cells"][3])
    given = table["rows"].flat_map { |r| r["cells"] }.select { |c| c["state"] == "given" }
    assert_equal table["rows"].flat_map { |r| r["cells"] }.count { |c| c["text"] == "-e" }, given.size
    assert given.all? { |c| c["text"] == "-e" }
    assert_includes table["caption"], "Ohne Artikel"
  end

  test "a misspelled adjective still marks the cells of the ending that was typed" do
    e = explain_wrong(np("nom", "pl", "neg", [ "schwierig" ], "Kollegin"), "keine schierige Kolleginnen")[:explanations].find { |x| x.expected == "schwierigen" }
    cells = e.to_h[:table]["rows"].flat_map { |r| r["cells"] }
    assert_equal 1, cells.count { |c| c["state"] == "expected" }
    assert_operator cells.count { |c| c["state"] == "given" }, :>=, 1
    assert cells.select { |c| c["state"] == "given" }.all? { |c| c["text"] == "-e" }
  end

  # Regression guard (lost twice): EVERY cell the learner's form fits is red, in every column, not only the one the noun suggests.
  test "every cell of the given form is red: dieses marks neutral AND masculine (Nom/Akk n, Gen m/n)" do
    e = explain_wrong(np("dat", "sg", "dem", [], "Thema", lemma: "dieser"), "dieses Thema", trigger: "prep:gegenüber")[:explanations].find { |x| x.table }
    rows = e.to_h[:table]["rows"]
    given = rows.each_with_index.flat_map { |r, ri| r["cells"].each_with_index.select { |c, _| c["state"] == "given" }.map { |_, ci| [ ri, ci ] } }
    every = rows.each_with_index.flat_map { |r, ri| r["cells"].each_with_index.select { |c, _| c["text"] == "dieses" && c["state"] != "expected" }.map { |_, ci| [ ri, ci ] } }
    assert_equal every.sort, given.sort
    assert_includes given, [ 3, 0 ], "Genitiv maskulin is red too"
  end

  test "every cell of the given adjective ending is red, in all columns (schnellen for schnelles: Akk m, Dat pl, Gen m/n)" do
    e = explain_wrong(np("akk", "sg", "none", [ "schnell" ], "Internet"), "schnellen Internet", trigger: "prep:ohne")[:explanations].find { |x| x.table }
    rows = e.to_h[:table]["rows"]
    red = rows.flat_map { |r| r["cells"] }.select { |c| c["state"] == "given" }
    all_en = rows.flat_map { |r| r["cells"] }.count { |c| c["text"] == "-en" }
    assert_equal all_en, red.size
    assert red.all? { |c| c["text"] == "-en" }
  end

  test "an adjective without any ending (das neu Gesetz) names the typed word under the grid" do
    e = explain_wrong(np("akk", "sg", "def", [ "neu" ], "Gesetz"), "das neu Gesetz", trigger: "prep:gegen")[:explanations].find { |x| x.expected == "neue" }
    assert_equal "neu", e.to_h[:table]["unmatched"]
  end

  test "an article shows the forms of its kind with the wrong and the right cell" do
    helfen = Exercise.find_by!(source_ref: "seed.0074")
    ex_ = explanations_for(helfen, "den Vater").find { |e| e.table }
    table = ex_.table
    assert_equal "Bestimmter artikel".sub("artikel", "Artikel"), table["caption"]
    assert_equal "dem", table["rows"][2]["cells"][0]["text"]
    assert_equal "expected", table["rows"][2]["cells"][0]["state"]
    assert_equal "given", table["rows"][1]["cells"][0]["state"], "den = Akkusativ maskulin"
  end

  test "a possessive pronoun gets the grid with its own forms (deinem for deinen)" do
    e = explain_wrong(pron("possessive", "akk", "lemma" => "dein", "gn" => "m"), "deinem").dig(:explanations)&.find { |x| x.table }
    table = e.to_h[:table]
    assert_equal "Possessivpronomen", table["caption"]
    assert_equal({ "text" => "deinen", "state" => "expected" }, table["rows"][1]["cells"][0])
    assert_equal "given", table["rows"][2]["cells"][0]["state"]
  end

  test "a demonstrative pronoun (Den Bericht? Ja, der lese ich heute noch) gets a filled grid, den green, der red" do
    e = explain_wrong(pron("demonstrative", "akk", "gn" => "m"), "der").dig(:explanations)&.find { |x| x.table }
    cells = e.to_h[:table]["rows"].flat_map { |r| r["cells"] }
    assert_equal "den", cells.find { |c| c["state"] == "expected" }["text"]
    assert_equal 0, cells.count { |c| c["text"] == "–" }, "no empty cells"
    assert_includes cells.select { |c| c["state"] == "given" }.map { |c| c["text"] }, "der"
  end

  test "pronouns and nouns have no grid, and the explanation hash only carries a table when there is one" do
    refute_nil Content::WordExplainer::Explanation.new(slot: 0, given: "a", expected: "b", text: "t", table: { "x" => 1 }).to_h[:table]
    assert_nil Content::WordExplainer::Explanation.new(slot: 0, given: "a", expected: "b", text: "t").to_h[:table]
  end
end
