require "test_helper"

# docs/02-architecture.md 6.1 and AC-1 to AC-9, AC-63, AC-64, AC-75. Table-driven (>= 120 rows).
class ContentAnswerCheckerTest < Minitest::Test
  include GrammarSupport

  MANN = { "type" => "np", "case" => "dat", "number" => "sg", "det" => { "type" => "def" }, "adj" => [ "klein" ], "noun" => "Mann" }.freeze
  FREUNDIN = { "type" => "np", "case" => "akk", "number" => "sg", "det" => { "type" => "poss", "lemma" => "mein" }, "adj" => [], "noun" => "Freundin" }.freeze
  MAEUSE = { "type" => "np", "case" => "dat", "number" => "pl", "det" => { "type" => "def" }, "adj" => [ "schön" ], "noun" => "Maus" }.freeze
  STRASSEN = { "type" => "np", "case" => "akk", "number" => "pl", "det" => { "type" => "def" }, "adj" => [ "groß" ], "noun" => "Straße" }.freeze
  GEN_MANN = { "type" => "np", "case" => "gen", "number" => "sg", "det" => { "type" => "def" }, "adj" => [], "noun" => "Mann" }.freeze
  KUNDEN = { "type" => "np", "case" => "dat", "number" => "pl", "det" => { "type" => "def" }, "adj" => [ "neu" ], "noun" => "Kunde" }.freeze
  KUNDE = { "type" => "np", "case" => "dat", "number" => "sg", "det" => { "type" => "def" }, "adj" => [], "noun" => "Kunde" }.freeze
  BESPRECHUNG = { "type" => "np", "case" => "nom", "number" => "sg", "det" => { "type" => "def" }, "adj" => [ "wichtig" ], "noun" => "Besprechung" }.freeze
  GRUND = { "type" => "np", "case" => "dat", "number" => "pl", "det" => { "type" => "def" }, "adj" => [ "persönlich" ], "noun" => "Grund" }.freeze
  BRUDER = { "type" => "np", "case" => "nom", "number" => "pl", "det" => { "type" => "def" }, "adj" => [], "noun" => "Bruder" }.freeze
  SYMP = { "type" => "np", "case" => "akk", "number" => "pl", "det" => { "type" => "def" }, "adj" => [ "sympathisch" ], "noun" => "Freundin" }.freeze
  PRON_MIR = { "type" => "pron", "pron_type" => "personal", "person" => "1sg", "case" => "dat" }.freeze

  # [gap, typed, expected result]
  ROWS = [
    # --- AC-2 / normalisation: correct --------------------------------------------------------
    [ MANN, "dem kleinen Mann", :correct ],
    [ MANN, "  dem kleinen Mann  ", :correct ],
    [ MANN, "dem   kleinen\tMann", :correct ],
    [ MANN, "dem kleinen Mann", :correct ],
    [ MANN, "dem kleinen Mann.", :correct ],
    [ MANN, "„dem kleinen Mann“", :correct ],
    [ MANN, "\"dem kleinen Mann\"", :correct ],
    [ MANN, "Dem kleinen Mann", :correct ],
    [ MANN, "DEM KLEINEN MANN", :correct ],
    [ MANN, "dem kleinen Mann,", :correct ],
    # --- capitalisation hint (not graded) ------------------------------------------------------
    [ MANN, "dem kleinen mann", :correct, { hint: :capitalization } ],
    [ KUNDEN, "den neuen kunden", :correct, { hint: :capitalization } ],
    [ KUNDEN, "den neuen Kunden", :correct, { hint: nil } ],
    # --- AC-3: wrong endings and words are rejected --------------------------------------------
    [ MANN, "dem kleine Mann", :incorrect ],
    [ MANN, "dem kleinem Mann", :incorrect ],
    [ MANN, "dem kleiner Mann", :incorrect ],
    [ MANN, "den kleinen Mann", :incorrect ],
    [ MANN, "der kleinen Mann", :incorrect ],
    [ MANN, "des kleinen Mann", :incorrect ],
    [ MANN, "dem kleinen Mannes", :incorrect ],
    [ MANN, "dem kleinen Männer", :incorrect ],
    [ MANN, "dem keinen Mann", :incorrect ],
    [ MANN, "dem großen Mann", :incorrect ],
    [ MANN, "dem kleinen Frau", :incorrect ],
    # --- word count / order -------------------------------------------------------------------
    [ MANN, "dem kleinen", :incorrect ],
    [ MANN, "kleinen Mann", :incorrect ],
    [ MANN, "dem kleinen Mann Mann", :incorrect ],
    [ MANN, "dem Mann", :incorrect ],
    [ MANN, "kleinen dem Mann", :incorrect ],
    [ MANN, "Mann kleinen dem", :incorrect ],
    # --- AC-9: blank --------------------------------------------------------------------------
    [ MANN, "", :blank ],
    [ MANN, "   ", :blank ],
    [ MANN, "\t\n", :blank ],
    [ MANN, ".", :blank ],
    [ MANN, "„“", :blank ],
    # --- AC-63 / AC-64: never forgive a real word, short words --------------------------------
    [ MANN, "dem kleinen Man", :incorrect ],
    [ MANN, "dem kleinen man", :incorrect ],
    [ MANN, "dem kleinen Manm", :incorrect ],
    [ MANN, "dem kleinen Mnan", :incorrect ],
    [ MANN, "dm kleinen Mann", :incorrect ],
    [ MANN, "den kleinen Mann", :incorrect ],
    [ MANN, "dem kleine Mann", :incorrect ],
    # --- typo tolerance: stem edits of long, non-word tokens ----------------------------------
    [ MANN, "dem kleiinen Mann", :correct_typo ],
    [ SYMP, "die sympatichen Freundinnen", :correct_typo ], # ending right, stem two letters off: a pass
    [ SYMP, "die sympatichem Freundinnen", :incorrect ],  # wrong ending stays wrong
    [ GRUND, "den persönlichen Grunden", :correct_typo ], # missing umlaut dots in a non-word: a reminder, no mistake
    [ BRUDER, "die Bruder", :incorrect ],            # "Bruder" is a real word (singular): the umlaut is the answer
    [ MANN, "dem kelinen Mann", :correct_typo ],
    [ MANN, "dem kleimen Mann", :correct_typo ],
    [ MANN, "dem kliinen Mann", :correct_typo ],
    [ MANN, "dem kleinn Mann", :incorrect ],
    [ MANN, "dem kleinenn Mann", :incorrect ],
    [ MANN, "dem kleinen Mann", :correct ],
    # two edits / two tokens: no
    [ MANN, "dem kleiinen Manm", :incorrect ],
    [ MANN, "dem kleeiinen Mann", :incorrect ],
    [ MANN, "dne kleiinen Mann", :incorrect ],
    # --- AC-4: Freundin ----------------------------------------------------------------------
    [ FREUNDIN, "meine Freundin", :correct ],
    [ FREUNDIN, "meine Freundinn", :correct_typo ],
    [ FREUNDIN, "meine Freundim", :correct_typo ],
    [ FREUNDIN, "meine Freunin", :correct_typo ],
    [ FREUNDIN, "meine Frundin", :correct_typo ],
    [ FREUNDIN, "meine Freudnin", :correct_typo ],
    [ FREUNDIN, "meine Freundiin", :correct_typo ],
    [ FREUNDIN, "meinen Freundin", :incorrect ],
    [ FREUNDIN, "mein Freundin", :incorrect ],
    [ FREUNDIN, "meiner Freundin", :incorrect ],
    [ FREUNDIN, "meine Freundinnen", :incorrect ],
    [ FREUNDIN, "meine Freunde", :incorrect ],
    [ FREUNDIN, "meine Freund", :incorrect ],
    [ FREUNDIN, "meien Freundin", :incorrect ],
    [ FREUNDIN, "meine freundin", :correct, { hint: :capitalization } ],
    [ FREUNDIN, "meinr Freundin", :incorrect ],
    # --- AC-5: umlauts and transliteration ----------------------------------------------------
    [ MAEUSE, "den schönen Mäusen", :correct ],
    [ MAEUSE, "den schoenen Maeusen", :correct ],
    [ MAEUSE, "den Schönen mäusen", :correct ],
    [ MAEUSE, "den schoenen Mäusen", :correct ],
    [ MAEUSE, "den schönen Maeusen", :correct ],
    [ MAEUSE, "den schonen Mäusen", :correct_typo ], # owner 2026-10: missing umlaut dots in a non-word are only a reminder,
    [ MAEUSE, "den schonen Mausen", :correct_typo ], # owner 2026-10: missing umlaut dots in a non-word are only a reminder,
    [ MAEUSE, "den schoenen Mausen", :correct_typo ], # owner 2026-10: missing umlaut dots in a non-word are only a reminder,
    [ MAEUSE, "den schönen Mausen", :correct_typo ], # owner 2026-10: missing umlaut dots in a non-word are only a reminder,
    [ MAEUSE, "den schünen Mäusen", :incorrect ],
    [ MAEUSE, "den schönen Mäuse", :incorrect ],
    [ MAEUSE, "den schönen Mäusenn", :incorrect ],
    [ MAEUSE, "den schönen Mäusen ", :correct ],
    # --- AC-75: ss for ß -----------------------------------------------------------------------
    [ STRASSEN, "die großen Straßen", :correct, { note: nil } ],
    [ STRASSEN, "die grossen Strassen", :correct_transliterated, { note: { typed: "grossen", expected: "großen", more: [ { typed: "Strassen", expected: "Straßen" } ] } } ], # D-10: both ß tokens
    [ STRASSEN, "die großen Strassen", :correct_transliterated, { note: { typed: "Strassen", expected: "Straßen" } } ],
    [ STRASSEN, "die grossen Straßen", :correct_transliterated, { note: { typed: "grossen", expected: "großen" } } ],
    [ STRASSEN, "die Großen Straßen", :correct ],
    [ STRASSEN, "die großen Strasen", :incorrect ],
    [ STRASSEN, "die grosen Straßen", :incorrect ],
    [ STRASSEN, "die gro0en Straßen", :incorrect ],
    [ STRASSEN, "die grossen Strasen", :incorrect ],
    [ STRASSEN, "die großen Straße", :incorrect ],
    [ STRASSEN, "die große Straßen", :incorrect ],
    [ STRASSEN, "die grossen Strassen.", :correct_transliterated ],
    [ STRASSEN, "die gros Strassen", :incorrect ],
    # --- AC-6 variants ------------------------------------------------------------------------
    [ GEN_MANN, "des Mannes", :correct ],
    [ GEN_MANN, "des Manns", :correct ],
    [ GEN_MANN, "des mannes", :correct, { hint: :capitalization } ],
    [ GEN_MANN, "des Mann", :incorrect ],
    [ GEN_MANN, "den Mannes", :incorrect ],
    [ GEN_MANN, "dem Mannes", :incorrect ],
    [ GEN_MANN, "des Mannss", :incorrect ],
    [ GEN_MANN, "des Männer", :incorrect ],
    [ GEN_MANN, "des Mannesn", :incorrect ],
    # --- n-declension and plural endings are never forgiven -----------------------------------
    [ KUNDEN, "den neuen Kunden", :correct ],
    [ KUNDEN, "den neuen Kunde", :incorrect ],
    [ KUNDEN, "den neuen Kundn", :incorrect ],
    [ KUNDEN, "den neuen Kundne", :incorrect ],
    [ KUNDEN, "den neuen Kundenn", :incorrect ],
    [ KUNDEN, "den neuen Kudnen", :correct_typo ],
    [ KUNDEN, "den neuen Kunnden", :correct_typo ],
    [ KUNDEN, "den neuen Kinden", :correct_typo ],
    [ KUNDEN, "den neue Kunden", :incorrect ],
    [ KUNDEN, "den neuem Kunden", :incorrect ],
    [ KUNDEN, "dem neuen Kunden", :incorrect ],
    [ KUNDEN, "den neuen Kunde", :incorrect ],
    [ KUNDE, "dem Kunden", :correct ],
    [ KUNDE, "dem Kunde", :incorrect ],
    [ KUNDE, "den Kunden", :incorrect ],
    [ KUNDE, "dem Kundn", :incorrect ],
    # --- nominative / adjective -----------------------------------------------------------------
    [ BESPRECHUNG, "die wichtige Besprechung", :correct ],
    [ BESPRECHUNG, "die wichtige Besprechungn", :correct_typo ],
    [ BESPRECHUNG, "die wichtige Besprechungs", :incorrect ], # a genitive -s on a feminine noun is grammar, not a slip ("einer Bestellungs")
    [ BESPRECHUNG, "die wichtige Besprechunge", :incorrect ],
    [ BESPRECHUNG, "die wichtigee Besprechung", :incorrect ],
    [ BESPRECHUNG, "die wichtige Besprechungen", :incorrect ],
    [ BESPRECHUNG, "die wichtige Bespechung", :correct_typo ],
    [ BESPRECHUNG, "die wichtigen Besprechung", :incorrect ],
    [ BESPRECHUNG, "die wichtigr Besprechung", :incorrect ],
    [ BESPRECHUNG, "die wihctige Besprechung", :correct_typo ],
    [ BESPRECHUNG, "der wichtige Besprechung", :incorrect ],
    [ BESPRECHUNG, "die wichtige Besprehcung", :correct_typo ],
    # --- pronouns ------------------------------------------------------------------------------
    [ PRON_MIR, "mir", :correct ],
    [ PRON_MIR, "Mir", :correct ],
    [ PRON_MIR, "mir.", :correct ],
    [ PRON_MIR, "mich", :incorrect ],
    [ PRON_MIR, "mi", :incorrect ],
    [ PRON_MIR, "mier", :incorrect ],
    [ PRON_MIR, "ich", :incorrect ],
    [ PRON_MIR, "mir mir", :incorrect ]
  ].freeze

  def test_table
    failures = []
    ROWS.each_with_index do |(g, typed, expected, extra), i|
      v = grade(g, typed)
      failures << "row #{i} #{typed.inspect}: expected #{expected}, got #{v.result}" unless v.result == expected
      next unless extra

      if extra.key?(:hint)
        got = v.hint&.fetch(:kind)
        failures << "row #{i} #{typed.inspect}: hint #{extra[:hint].inspect} != #{got.inspect}" unless got == extra[:hint]
      end
      failures << "row #{i} #{typed.inspect}: spelling note #{v.spelling_note.inspect}" if extra.key?(:note) && v.spelling_note != extra[:note]
    end
    assert_empty failures
    assert_operator ROWS.size, :>=, 120
  end

  def test_correct_flag_matches_result
    assert grade(MANN, "dem kleinen Mann").correct?
    assert grade(MANN, "dem kleiinen Mann").correct?
    assert grade(STRASSEN, "die grossen Strassen").correct?
    refute grade(MANN, "dem kleine Mann").correct?
    refute grade(MANN, "").correct?
    assert grade(MANN, "").blank?
  end

  def test_typo_hint_text_and_matched_variant
    v = grade(FREUNDIN, "meine Freundinn")
    assert_equal({ kind: :typo, text: "Fast richtig: schreibe „Freundin“." }, v.hint)
    assert_equal "meine Freundin", v.matched_variant
    assert_equal [ "ok", "typo" ], v.token_diff.map { |d| d[:status] }
  end

  def test_matched_variant_prefers_first_and_reports_second
    assert_equal "des Mannes", grade(GEN_MANN, "des Mannes").matched_variant
    assert_equal "des Manns", grade(GEN_MANN, "des Manns").matched_variant
  end

  def test_eszett_note_combines_with_typo
    v = grade(STRASSEN.merge("adj" => [ "groß" ], "noun" => "Straße"), "die grossen Strassn")
    assert_equal :incorrect, v.result, "Strassn is a suffix edit"
    v = grade(STRASSEN, "die grossen Sstrassen")
    assert_equal :correct_typo, v.result
    assert_equal({ typed: "grossen", expected: "großen" }, v.spelling_note)
  end

  def test_eszett_typed_where_ss_expected_is_plain_correct
    v = checker.check(typed: "der Fluß", variants: [ "der Fluss" ], token_info: [])
    assert_equal :correct, v.result
    assert_nil v.spelling_note
  end

  def test_eszett_expected_with_other_token_wrong
    v = grade(STRASSEN, "den grossen Strassen")
    assert_equal :incorrect, v.result
  end

  def test_token_diff_for_wrong_ending
    v = grade(MANN, "dem kleine Mann")
    d = v.token_diff[1]
    assert_equal "wrong", d[:status]
    assert_equal({ common: "kleine", given_tail: "", expected_tail: "n" }, d[:ending_diff])
    assert_equal %w[ok wrong ok], v.token_diff.map { |x| x[:status] }
    assert_equal :substitution, v.diff_kind
  end

  def test_order_error_is_flagged
    v = grade(MANN, "kleinen dem Mann")
    assert_equal :order, v.diff_kind
    assert(v.token_diff.any? { |d| d[:status] == "order" })
  end

  def test_count_error_is_flagged
    v = grade(MANN, "dem kleinen")
    assert_equal :count, v.diff_kind
    assert_equal "missing", v.token_diff.last[:status]
    v = grade(MANN, "dem kleinen Mann Mann")
    assert_equal "extra", v.token_diff.last[:status]
  end

  def test_whole_sentence_is_a_format_error
    v = grade(MANN, "Ich gebe dem kleinen Mann ein Buch.", sentence_before: "Ich gebe", sentence_after: "ein Buch.")
    assert_equal :incorrect, v.result
    assert v.format_error?
    assert_equal({ kind: :format, text: "Schreibe nur die Lücke." }, v.hint)
    refute grade(MANN, "dem kleinen Mann", sentence_before: "Ich gebe", sentence_after: "ein Buch.").format_error?
  end

  def test_osa_distance
    d = Content::AnswerChecker.method(:osa_distance)
    assert_equal 0, d.call("haus", "haus")
    assert_equal 1, d.call("haus", "hauss")
    assert_equal 1, d.call("haus", "has")
    assert_equal 1, d.call("haus", "hous")
    assert_equal 1, d.call("haus", "huas")
    assert_equal 3, d.call("kitten", "sitting")
  end

  def test_without_token_info_the_last_three_letters_are_protected
    v = checker.check(typed: "meine Freundinn", variants: [ "meine Freundin" ])
    assert_equal :incorrect, v.result
    v = checker.check(typed: "meine Fruendin", variants: [ "meine Freundin" ])
    assert_equal :correct_typo, v.result
  end

  # --- property tests over all seeds ---------------------------------------------------------------
  def test_every_seed_answer_is_graded_correct_and_variants_are_all_accepted
    registry.seeds.all.each do |s|
      r = inflector.inflect(s.gap)
      r.variants.each do |variant|
        v = checker.check(typed: variant, variants: r.variants, token_info: r.token_info)
        assert_includes %i[correct correct_transliterated], v.result, "#{s.id} #{variant}"
      end
    end
  end

  # Safety: whatever the mutation, an accepted answer never changes a known form, never touches the
  # inflectional suffix and never edits an umlaut.
  def test_mutation_property_nothing_unsafe_is_forgiven
    seeds = registry.seeds.all
    checked = 0
    accepted_typos = 0
    seeds.each do |s|
      r = inflector.inflect(s.gap)
      info = r.token_info
      variants = r.variants
      tokens = variants.first.split
      tokens.each_with_index do |tok, ti|
        mutations(tok).each do |mut|
          typed = tokens.dup.tap { |t| t[ti] = mut }.join(" ")
          v = checker.check(typed: typed, variants: variants, token_info: info)
          checked += 1
          next unless v.result == :correct_typo

          accepted_typos += 1
          refute inflector.known_form?(mut), "#{s.id}: forgave known form #{mut} for #{tok}"
          assert_operator tok.length, :>=, 5
          matched_tok = v.matched_variant.split[ti]
          folded_exp = Content::TextNormalizer.fold(matched_tok)
          folded_mut = Content::TextNormalizer.fold(mut)
          stem = matched_tok == info[ti]["form"] ? info[ti]["stem_len_fold"] : Grammar::Inflector.stem_length(info[ti]["lemma"], matched_tok)
          assert folded_mut.end_with?(folded_exp[stem..].to_s), "#{s.id}: suffix of #{matched_tok} changed in #{mut}"
          assert_equal 1, Content::AnswerChecker.osa_distance(folded_mut, folded_exp)
        end
      end
    end
    assert_operator checked, :>, 5000
    assert_operator accepted_typos, :>, 100, "the tolerance must not be dead code"
  end

  def test_mutation_property_known_forms_are_always_rejected
    seeds = registry.seeds.all.first(300)
    seeds.each do |s|
      r = inflector.inflect(s.gap)
      tokens = r.variants.first.split
      tokens.each_with_index do |tok, ti|
        mutations(tok).each do |mut|
          next unless inflector.known_form?(mut)
          next if Content::TextNormalizer.fold(mut) == Content::TextNormalizer.fold(tok)

          typed = tokens.dup.tap { |t| t[ti] = mut }.join(" ")
          v = checker.check(typed: typed, variants: r.variants, token_info: r.token_info)
          refute v.correct?, "#{s.id}: #{mut} (known form) accepted for #{tok}"
        end
      end
    end
  end

  def test_stem_substitutions_in_plain_words_are_accepted
    n = 0
    registry.seeds.all.each do |s|
      r = inflector.inflect(s.gap)
      tokens = r.variants.first.split
      tokens.each_with_index do |tok, ti|
        next if tok.length < 5 || tok.match?(/[äöüÄÖÜß]/)

        stem = r.token_info[ti]["stem_len_fold"]
        next if stem < 2

        mut = tok.dup
        mut[0] = mut[0] == "q" ? "w" : "q"
        next if inflector.known_form?(mut)

        typed = tokens.dup.tap { |t| t[ti] = mut }.join(" ")
        v = checker.check(typed: typed, variants: r.variants, token_info: r.token_info)
        assert_equal :correct_typo, v.result, "#{s.id}: #{typed.inspect}"
        n += 1
      end
    end
    assert_operator n, :>, 300
  end

  private

  # deletions, substitutions with a fixed rare letter, adjacent swaps, doublings
  def mutations(tok)
    out = []
    chars = tok.chars
    chars.each_index do |i|
      out << (chars[0...i] + chars[(i + 1)..]).join
      sub = chars.dup
      sub[i] = chars[i].downcase == "x" ? "y" : "x"
      out << sub.join
      out << (chars[0..i] + [ chars[i] ] + chars[(i + 1)..]).join
      next if i + 1 >= chars.size || chars[i] == chars[i + 1]

      sw = chars.dup
      sw[i], sw[i + 1] = sw[i + 1], sw[i]
      out << sw.join
    end
    out.reject { |m| m.empty? || m == tok }.uniq
  end
end
