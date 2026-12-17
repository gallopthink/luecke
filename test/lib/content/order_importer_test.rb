require "test_helper"

# Word-order exercises from the corpus (owner, 2026-12-17): the file's lines become order gaps with the right rule-context.
class Content::OrderImporterTest < ActiveSupport::TestCase
  include ContentSupport

  setup { sync_rule_contexts! }

  def importer(lines)
    f = Tempfile.new([ "order", ".tsv" ])
    f.write("# header\n" + lines.join("\n") + "\n")
    f.flush
    @tmp = f
    Content::Corpus::OrderImporter.new(file: f.path)
  end

  test "rows become order gaps; the same frame with other words is another exercise" do
    imp = importer([ "1\tns_konj\tIch bleibe zu Hause,\tweil ich krank bin\t.", "2\tklammer\tIch\thabe das Buch gelesen\t.",
                     "3\tklammer\tIch\tbin spät nach Hause gekommen\t.", "4\tfrage\t\thast du das Ticket\t gebucht?" ])
    rows = imp.rows
    assert_equal 4, rows.size
    assert_equal "Kurze Frage:", rows.last[:before]
    c = imp.candidate(rows.first)
    assert_equal [ "weil ich krank bin" ], c.claimed_answers
    assert_equal "WO.NS.KONJ", c.claimed_primary
    assert_equal "WO.KLAMMER", imp.candidate(rows[1]).claimed_primary
    assert_equal "WO.FRAGE.VERB", imp.candidate(rows.last).claimed_primary
    res = imp.import!
    assert_equal 4, res.created, res.to_h.inspect
    assert_equal 0, importer([ "1\tns_konj\tIch bleibe zu Hause,\tweil ich krank bin\t." ]).import!.created # idempotent
  end
end
