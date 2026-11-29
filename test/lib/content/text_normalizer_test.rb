require "test_helper"

class ContentTextNormalizerTest < Minitest::Test
  N = Content::TextNormalizer

  def test_normalize_strips_punctuation_and_collapses_whitespace
    assert_equal "dem kleinen Mann", N.normalize("  dem kleinen\t Mann. ")
    assert_equal "dem kleinen Mann", N.normalize("„dem kleinen Mann“")
    assert_equal "dem kleinen Mann", N.normalize("\"dem kleinen Mann\"!")
    assert_equal "Ihr", N.normalize("(Ihr)")
    assert_equal "Nicht-Raucher", N.normalize("Nicht-Raucher"), "inner hyphens stay"
    assert_equal "d'accord", N.normalize("d'accord"), "inner apostrophes stay"
  end

  def test_nfc
    decomposed = "Möbel"
    assert_equal "Möbel", N.normalize(decomposed)
    assert_equal "moebel", N.fold(decomposed)
  end

  def test_tokens_and_blank
    assert_equal %w[dem kleinen Mann], N.tokens(" dem , kleinen   Mann. ")
    assert N.blank?("")
    assert N.blank?("   \t ")
    assert N.blank?(" . ")
    assert N.blank?("„“")
    refute N.blank?("a")
  end

  def test_fold
    assert_equal "schoenen maeusen", N.fold("Schönen Mäusen")
    assert_equal "strasse", N.fold("Straße")
    assert_equal "ueber", N.fold("ÜBER")
    assert_equal "strasse", N.fold("STRASSE")
    refute_equal N.fold("schonen mausen"), N.fold("schönen Mäusen")
  end

  def test_fold_marks_flags_expanded_letters
    folded, marks = N.fold_marks("Mäusen")
    assert_equal "maeusen", folded
    assert_equal [ false, true, true, false, false, false, false ], marks
  end

  def test_digest_text_is_stable
    a = N.digest_text("Wir danken", "dem Kunden", "für die Hilfe .")
    b = N.digest_text("wir  danken", "dem Kunden", "für die Hilfe.")
    assert_equal a, b
  end
end
