require "test_helper"

# The cause matrix (Learning::ErrorCause): each reasonable wrong answer is tied to its likely cause.
class Learning::ErrorCauseTest < ActiveSupport::TestCase
  INF = Grammar::Registry.current.inflector

  def info(answer, *facets)
    words = answer.split
    roles = facets.map { |f| f[:role] }
    words.each_with_index.map do |w, i|
      { "role" => roles[i].to_s, "lemma" => facets[i][:lemma], "form" => w, "facets" => Array(facets[i][:facets]) }
    end
  end

  def causes(raw, token_info) = Learning::ErrorCause.call(token_info: token_info, raw_answer: raw, inflector: INF)[:causes].map { |c| c[:cause] }

  def np(det, adj, noun, kase, gn, decl, det_type: "def", det_lemma: "der", adj_lemma: nil, noun_facets: [])
    words = [ det, adj, noun ].compact
    facets = []
    facets << { role: :det, lemma: det_lemma, facets: [ { "word_class" => "art", "det_type" => det_type, "case" => kase, "gn" => gn } ] } if det
    facets << { role: :adj, lemma: adj_lemma, facets: [ { "word_class" => "adj", "decl" => decl, "case" => kase, "gn" => gn } ] } if adj
    facets << { role: :noun, lemma: noun, facets: noun_facets }
    info(words.join(" "), *facets)
  end

  test "the right gender in another case is a case mistake; the right case with another gender is a gender mistake" do
    rathaus = np("das", nil, "Rathaus", "akk", "n", nil)
    assert_equal [ :gender ], causes("den Rathaus", rathaus)
    tisch = np("den", nil, "Tisch", "akk", "m", nil)
    assert_equal [ :case ], causes("dem Tisch", tisch)
  end

  test "an article with its ending cut off is a dropped ending" do
    assert_equal [ :ending_dropped ], causes("diese Tisch", np("dieser", nil, "Tisch", "nom", "m", nil, det_type: "dem", det_lemma: "dieser"))
  end

  test "noun endings: Dativ plural -n, Genitiv -s, n-Deklination" do
    haaren = np("den", nil, "Haaren", "dat", "pl", nil, noun_facets: [ { "phenomenon" => "plural_formation" }, { "phenomenon" => "dat_pl_n" } ])
    haaren[1]["lemma"] = "Haar"
    assert_equal [ :dat_pl_n ], causes("den Haare", haaren)
  end

  test "a wrong number of words is one cause for the whole answer" do
    assert_equal [ :word_count ], causes("den", np("den", nil, "Tisch", "akk", "m", nil))
  end

  test "an ending added to a noun whose article stays singular is not a plural mistake" do
    minute = np("einer", nil, "Minute", "dat", "f", nil, det_type: "indef", det_lemma: "ein")
    assert_equal [ :ending_added ], causes("einer Minuten", minute)
  end
end
