require "test_helper"

# Preposition exercises from the corpus (owner, 2026-12-17): the preposition is the task, the phrase after it is given as chips.
class Content::PrepImporterTest < ActiveSupport::TestCase
  include ContentSupport

  setup { sync_rule_contexts! }

  def importer(lines)
    @tmp = Tempfile.new([ "prep", ".tsv" ])
    @tmp.write("# header\n" + lines.join("\n") + "\n")
    @tmp.flush
    Content::Corpus::PrepImporter.new(file: @tmp.path)
  end

  test "rows become preposition gaps with their rule-context; contractions keep the long form as an alternative" do
    imp = importer([ "1\tverb_akk\tIch warte schon lange\tauf\tden Bus\t.\takk\t", "2\tort_wohin\tIch begleite die Kinder\tzur\tSchule\t.\tdat\tzu der Schule",
                     "3\tzeit_punkt\tDer Kurs beginnt\tam\tMontag\t.\tdat\t", "4\tda\tWir haben lange\tdarüber\t\t nachgedacht.\t\t" ])
    rows = imp.rows
    assert_equal 4, rows.size
    c = imp.candidate(rows[0])
    assert_equal [ "auf den Bus" ], c.claimed_answers
    assert_equal "PREP.VERB.AKK", c.claimed_primary
    c = imp.candidate(rows[1])
    assert_equal [ "zur Schule", "zu der Schule" ], c.claimed_answers
    assert_equal "PREP.ORT.WOHIN", c.claimed_primary
    assert_equal "PREP.ZEIT.PUNKT", imp.candidate(rows[2]).claimed_primary
    c = imp.candidate(rows[3])
    assert_equal [ "darüber" ], c.claimed_answers
    assert_equal "PREP.DA", c.claimed_primary
    res = imp.import!
    assert_equal 4, res.created, res.to_h.inspect
    ex = Exercise.find_by!(source_ref: "tatoeba:1:pp")
    assert_equal %w[der Bus], ex.chips.sort_by { |w| w == "der" ? 0 : 1 }, "the plain determiner as chip, not the declined one (owner, 2026-12-20)"
  end
end
