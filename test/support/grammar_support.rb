# Shared helpers for the grammar core and content pipeline tests (pure, no database).
module GrammarSupport
  def registry = Grammar::Registry.current

  def inflector = registry.inflector

  def checker = (@checker ||= Content::AnswerChecker.new(inflector))

  def gap(h) = h

  def np(kase, number, noun, det: "def", adj: [], det_lemma: nil)
    d = { "type" => det }
    d["lemma"] = det_lemma if det_lemma
    { "type" => "np", "case" => kase, "number" => number, "det" => d, "adj" => adj, "noun" => noun }
  end

  # Verdict for a typed string against a gap spec (variants and token info come from the Inflector).
  def grade(gap_hash, typed, **opts)
    inflected = inflector.inflect(gap_hash)
    checker.check(typed: typed, variants: inflected.variants, token_info: inflected.token_info, **opts)
  end

  # Temporary copy of data/grammar for loader error tests.
  def with_data_copy
    Dir.mktmpdir("grammar-data") do |dir|
      FileUtils.cp_r(Dir.glob(File.join(Grammar::Data.dir, "*")), dir)
      yield dir
    end
  end
end
