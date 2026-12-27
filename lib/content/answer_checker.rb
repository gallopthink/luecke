module Content
  # Grades a typed gap answer (docs/02-architecture.md 6.1, AC-1 to AC-9, AC-63, AC-64, AC-75). Pure.
  #
  #   checker = Content::AnswerChecker.new(inflector)
  #   verdict = checker.check(typed: "dem kleinen Man", variants: ["dem kleinen Mann"], token_info: [...])
  #   verdict.result # => :correct | :correct_typo | :correct_transliterated | :incorrect | :blank
  class AnswerChecker
    Verdict = Struct.new(:result, :matched_variant, :token_diff, :hint, :normalized, :spelling_note, :diff_kind, :format_error,
                         keyword_init: true) do
      def correct? = %i[correct correct_typo correct_transliterated].include?(result)

      def blank? = result == :blank

      def format_error? = format_error == true
    end
    Graded = Struct.new(:result, :variant, :expected, :diff, :hint, :spelling_note, :mismatches, :diff_kind, keyword_init: true)

    RANK = { correct: 0, correct_transliterated: 1, correct_typo: 2, incorrect: 3 }.freeze

    attr_reader :inflector, :min_len, :max_tokens

    def initialize(inflector, min_len: 5, max_tokens: 1)
      @inflector = inflector
      @min_len = min_len
      @max_tokens = max_tokens
    end

    # typed: String. variants: all valid full-gap strings. token_info: Inflector::Token#to_info per answer token
    # (string or symbol keys). sentence_before/after (optional) enable the "type only the gap" guard.
    def check(typed:, variants:, token_info: [], sentence_before: nil, sentence_after: nil)
      normalized = TextNormalizer.normalize(typed)
      typed_tokens = TextNormalizer.tokens(typed)
      return Verdict.new(result: :blank, token_diff: [], normalized: normalized) if typed_tokens.empty?

      variants = Array(variants)
      info = Array(token_info).map { |i| i.to_h.transform_keys(&:to_s) }
      if (guard = whole_sentence?(typed_tokens, variants, sentence_before, sentence_after))
        return Verdict.new(result: :incorrect, matched_variant: nil, token_diff: [], normalized: normalized, format_error: true,
                           hint: { kind: :format, text: "Schreibe nur die Lücke." }, diff_kind: :format)
      end

      graded = variants.map { |v| grade(typed_tokens, v, info) }
      best = graded.each_with_index.min_by { |g, i| [ RANK.fetch(g.result), g.mismatches, i ] }.first
      Verdict.new(result: best.result, matched_variant: best.result == :incorrect ? nil : best.variant, token_diff: best.diff,
                  hint: best.hint, normalized: normalized, spelling_note: best.spelling_note, diff_kind: best.diff_kind)
    end

    # One insertion, deletion, substitution or adjacent transposition (optimal string alignment distance).
    def self.osa_distance(a, b)
      a = a.chars
      b = b.chars
      d = Array.new(a.size + 1) { Array.new(b.size + 1, 0) }
      (0..a.size).each { |i| d[i][0] = i }
      (0..b.size).each { |j| d[0][j] = j }
      (1..a.size).each do |i|
        (1..b.size).each do |j|
          cost = a[i - 1] == b[j - 1] ? 0 : 1
          d[i][j] = [ d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost ].min
          d[i][j] = [ d[i][j], d[i - 2][j - 2] + 1 ].min if i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]
        end
      end
      d[a.size][b.size]
    end

    # { common:, given_tail:, expected_tail: } on the folded-free surface strings (for the diff display).
    def self.ending_diff(given, expected)
      n = 0
      n += 1 while n < given.length && n < expected.length && given[n].downcase == expected[n].downcase
      { common: expected[0, n], given_tail: given[n..].to_s, expected_tail: expected[n..].to_s }
    end

    private

    def whole_sentence?(typed_tokens, variants, before, after)
      return false if before.to_s.strip.empty? && after.to_s.strip.empty?

      folded = typed_tokens.map { |t| TextNormalizer.fold(t) }
      variants.any? do |v|
        full = TextNormalizer.tokens("#{before} #{v} #{after}").map { |t| TextNormalizer.fold(t) }
        full.size > TextNormalizer.tokens(v).size && folded == full
      end
    end

    def grade(typed_tokens, variant, info)
      exp = TextNormalizer.tokens(variant)
      return Graded.new(result: :incorrect, variant: variant, expected: exp, diff: count_diff(typed_tokens, exp), mismatches: 99, diff_kind: :count) if exp.size != typed_tokens.size

      mism = typed_tokens.each_index.reject { |i| TextNormalizer.fold(typed_tokens[i]) == TextNormalizer.fold(exp[i]) }
      note = spelling_note(typed_tokens, exp)
      slips = mism.select { |i| umlaut_dropped?(typed_tokens[i], exp[i]) && !@inflector.known_form?(typed_tokens[i]) } # a real word (Bruder for Brüder) stays wrong
      if slips.any? && slips.size == mism.size
        # A missing umlaut dot (Grunden for Gründen) is no mistake, only a reminder on the success page.
        return Graded.new(result: :correct_typo, variant: variant, expected: exp, diff: diff(typed_tokens, exp, [], typo: slips),
                          hint: { kind: :umlaut, text: "Mit Umlaut: #{slips.map { |i| "„#{exp[i]}“" }.join(", ")}." }, spelling_note: note, mismatches: 0)
      end
      if mism.empty?
        result = note ? :correct_transliterated : :correct
        return Graded.new(result: result, variant: variant, expected: exp, diff: diff(typed_tokens, exp, []), hint: capitalization_hint(typed_tokens, exp, info),
                          spelling_note: note, mismatches: 0)
      end
      if mism.size <= max_tokens && mism.all? { |i| typo?(typed_tokens[i], exp[i], info[i]) }
        i = mism.first
        return Graded.new(result: :correct_typo, variant: variant, expected: exp, diff: diff(typed_tokens, exp, [], typo: mism),
                          hint: { kind: :typo, text: "Fast richtig: schreibe „#{exp[i]}“." }, spelling_note: note, mismatches: 1)
      end
      kind = order_only?(typed_tokens, exp) ? :order : :substitution
      Graded.new(result: :incorrect, variant: variant, expected: exp, diff: diff(typed_tokens, exp, mism, order: kind == :order), mismatches: mism.size, diff_kind: kind)
    end

    # ß rule (owner decision): expected has ß, typed has ss -> correct_transliterated with a spelling note.
    # Every token that was typed with ss for ß is listed (D-10): {typed:, expected:} of the first one, plus `more:` with the others when there are any.
    def spelling_note(typed_tokens, exp)
      words = typed_tokens.each_index.filter_map do |i|
        next unless exp[i].downcase.include?("ß") && !typed_tokens[i].downcase.include?("ß")
        next unless TextNormalizer.fold(typed_tokens[i]) == TextNormalizer.fold(exp[i])

        { typed: typed_tokens[i], expected: exp[i] }
      end
      return nil if words.empty?

      words.size == 1 ? words.first : words.first.merge(more: words.drop(1))
    end

    def capitalization_hint(typed_tokens, exp, info)
      typed_tokens.each_index do |i|
        next unless exp[i].match?(/\A\p{Lu}/) && typed_tokens[i].match?(/\A\p{Ll}/)

        role = info.dig(i, "role")
        return { kind: :capitalization, text: role.nil? || role == "noun" ? "Nomen schreibt man groß." : "Schreibe „#{exp[i]}“ groß." }
      end
      nil
    end

    # Same word, but ä/ö/ü typed as a/o/u (any case): "Grunden" for "Gründen".
    def umlaut_dropped?(typed, expected)
      return false unless typed.length == expected.length

      base = { "ä" => "a", "ö" => "o", "ü" => "u" }
      dropped = false
      typed.downcase.each_char.zip(expected.downcase.each_char) do |t, e|
        next if t == e
        return false unless base[e] == t

        dropped = true
      end
      dropped
    end

    # Typo tolerance for ONE differing token (rules a-e of section 6.1).
    def typo?(typed, expected, info)
      return false if expected.length < min_len                                    # (a)

      a, amarks = TextNormalizer.fold_marks(typed)
      b, bmarks = TextNormalizer.fold_marks(expected)
      return false unless self.class.osa_distance(a, b) == 1 || ending_right_stem_close?(a, b, info) # (b)
      return false if @inflector.known_form?(typed)                                # (c) never forgive a real word
      return false if umlaut_slip?(a, amarks, b, bmarks)                           # (e)

      ending_right_stem_close?(a, b, info) || edit_outside_suffix?(a, b, suffix_start(expected, b, info)) # (d)
    end

    # The grammar part is right: a long word with its ending intact and a stem two letters off ("sympatichen" for "sympathischen") passes as a typo.
    def ending_right_stem_close?(a, b, info)
      return false if b.length < 8

      stem = suffix_start(nil, b, info)
      ending = b[stem..].to_s
      return false if ending.length < 2 || !a.end_with?(ending) || a.length < ending.length + 3

      self.class.osa_distance(a[0...(a.length - ending.length)], b[0...stem]) <= 2
    end

    # The edit touches letters that stem from ä/ö/ü/ß in either word (or their ae/oe/ue/ss spelling).
    def umlaut_slip?(a, amarks, b, bmarks)
      p = 0
      p += 1 while p < a.length && p < b.length && a[p] == b[p]
      s = 0
      s += 1 while s < a.length - p && s < b.length - p && a[a.length - 1 - s] == b[b.length - 1 - s]
      region_a = (p...(a.length - s)).to_a
      region_b = (p...(b.length - s)).to_a
      region_a.any? { |i| amarks[i] } || region_b.any? { |i| bmarks[i] } || edge_marked?(amarks, p, a.length - s) || edge_marked?(bmarks, p, b.length - s)
    end

    # An insertion/deletion exactly at the edge of an expanded pair (e.g. missing "e" of "oe") also counts.
    def edge_marked?(marks, from, to)
      (from > 0 && marks[from - 1] && marks[from]) || (to < marks.length && to > 0 && marks[to - 1] && marks[to])
    end

    # Length (in folded characters) of the part of the expected token that is not inflectional suffix.
    def suffix_start(_expected, folded_expected, info)
      stem = nil
      if info
        same_form = info["form"].nil? || TextNormalizer.fold(info["form"]) == folded_expected
        if info["stem_len_fold"] && same_form
          stem = info["stem_len_fold"]
        elsif info["lemma"]
          stem = Grammar::Inflector.stem_length(info["lemma"], folded_expected)
        end
      end
      stem ||= [ folded_expected.length - 3, 0 ].max # no token info: be conservative, protect the last 3 letters
      stem.clamp(0, folded_expected.length)
    end

    # True when the single edit lies in the stem (not in the inflectional suffix zone).
    def edit_outside_suffix?(a, b, suffix_start)
      suffix = b.length - suffix_start
      if a.length == b.length
        diffs = (0...a.length).reject { |i| a[i] == b[i] }
        if diffs.size == 1
          diffs.first < suffix_start
        elsif diffs.size == 2 && diffs[1] == diffs[0] + 1 && a[diffs[0]] == b[diffs[1]] && a[diffs[1]] == b[diffs[0]]
          diffs[1] < suffix_start
        else
          false
        end
      elsif a.length == b.length + 1
        # a letter added at the very END that makes an ending is grammar, never a typo ("Bestellungs" for "Bestellung", "kleiner" for "kleine")
        positions = (0...a.length).select { |p| a[0...p] + a[(p + 1)..] == b }.reject { |p| p == a.length - 1 && ending_letter?(a) }
        positions.any? && (suffix.zero? || positions.all? { |p| p < suffix_start })
      elsif a.length + 1 == b.length
        # ... and so is such a letter missing at the end ("Bewerber" for "Bewerbers")
        positions = (0...b.length).select { |j| b[0...j] + b[(j + 1)..] == a }.reject { |j| j == b.length - 1 && ending_letter?(b) }
        positions.any? && positions.all? { |j| j < suffix_start }
      else
        false
      end
    end

    # The last letter of `word` would be an inflectional ending: -s or -e, or -n / -r / -m after an e (Bestellungs, Kunden, kleiner, kleinem).
    # "Besprechungn" is no German ending, so an extra n there stays a typo.
    def ending_letter?(word)
      last = word[-1]
      %w[s e].include?(last) || (%w[n r m].include?(last) && word[-2] == "e")
    end

    def order_only?(typed_tokens, exp)
      t = typed_tokens.map { |x| TextNormalizer.fold(x) }
      e = exp.map { |x| TextNormalizer.fold(x) }
      t != e && t.sort == e.sort
    end

    def diff(typed_tokens, exp, wrong, typo: [], order: false)
      misplaced = order ? [] : misplaced_indices(typed_tokens, exp, wrong)
      typed_tokens.each_index.map do |i|
        status = if misplaced.include?(i) then "misplaced"
        elsif wrong.include?(i) then order ? "order" : "wrong"
        elsif typo.include?(i) then "typo"
        else "ok"
        end
        { index: i, given: typed_tokens[i], expected: exp[i], status: status, ok: status == "ok" || status == "typo",
          ending_diff: wrong.include?(i) && !order && !misplaced.include?(i) ? self.class.ending_diff(typed_tokens[i], exp[i]) : nil }
      end
    end

    # A wrong slot whose word is right but belongs in another wrong slot ("zeich euch sie gleich" for "zeige sie euch gleich": euch and sie
    # are swapped, only "zeich" is a wrong word). Without this a typo elsewhere turned the swap into two "wrong words" ("Auch bei „euch"
    # stimmt die Endung nicht", owner 2026-12-27).
    def misplaced_indices(typed_tokens, exp, wrong)
      pool = Hash.new(0)
      wrong.each { |j| pool[TextNormalizer.fold(exp[j].to_s)] += 1 if exp[j] }
      wrong.select do |i|
        key = TextNormalizer.fold(typed_tokens[i].to_s)
        next false unless pool[key].positive? && key != TextNormalizer.fold(exp[i].to_s)

        pool[key] -= 1
        true
      end
    end

    def count_diff(typed_tokens, exp)
      [ typed_tokens.size, exp.size ].max.times.map do |i|
        given = typed_tokens[i]
        expected = exp[i]
        status = if given.nil? then "missing"
        elsif expected.nil? then "extra"
        elsif TextNormalizer.fold(given) == TextNormalizer.fold(expected) then "ok"
        else "wrong"
        end
        { index: i, given: given, expected: expected, status: status, ok: status == "ok", ending_diff: nil }
      end
    end
  end
end
