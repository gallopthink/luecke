require "test_helper"
require "open3"

# Owner feedback 2026-10: "den Chefs ... denn sie haben viel Erfahrung" sounds odd because a boss is normally ONE person. Nouns carry
# plural_affinity (high | normal | low); a plural gap of a low noun needs an explicit numeral/quantifier outside the gap (docs/data-formats.md section 13).
class Content::PluralNaturalnessTest < ActiveSupport::TestCase
  setup { sync_rule_contexts! }

  def lexicon = registry.lexicon

  def cue = registry.plural_cue

  def pl_gap(noun, det: "def", kase: "dat", adj: []) = { "type" => "np", "case" => kase, "number" => "pl", "det" => { "type" => det }, "adj" => adj, "noun" => noun }

  # the owner's example, sentence split around the gap
  def chefs(before: "Heute antworten wir", after: "per E-Mail, denn sie haben viel Erfahrung.", gap: pl_gap("Chef"), **extra)
    Content::Candidate.new(sentence_before: before, sentence_after: after, gap: gap, trigger: { "kind" => "verb", "id" => "antworten", "text_de" => "x" },
                           cefr: "A2", number_cue: { "kind" => "antecedent" }, domain: "arbeit_team", register: "neutral", **extra)
  end

  def verdict(candidate, source: :mock) = Content::Validators::Plausibility.new.call(candidate, ctx(source: source))

  test "every noun carries a valid plural_affinity and the three classes are used" do
    lexicon.nouns.each { |n| assert_includes %w[high normal low], n.plural_affinity, "#{n.id} has no plural_affinity" }
    counts = lexicon.nouns.map(&:plural_affinity).tally
    assert_operator counts.fetch("low"), :>=, 60
    assert_operator counts.fetch("high"), :>=, 60
    assert_operator counts.fetch("normal"), :>, counts.fetch("low")
    %w[Chef Chefin Arzt Vermieter Mutter Vater Sofa Heizung Hausmeister Bürgermeister Partner].each { |id| assert_equal "low", lexicon.noun(id).plural_affinity, id }
    %w[Kollege Kind Freund Kunde Gast Nachbar Student Mieter Schuh Unterlage Hausaufgabe Auge].each { |id| assert_equal "high", lexicon.noun(id).plural_affinity, id }
    %w[Buch Termin Frage E-Mail Problem Lehrer].each { |id| assert_equal "normal", lexicon.noun(id).plural_affinity, id }
  end

  test "the plural cue algorithm passes the shared fixture" do
    YAML.safe_load_file(File.join(Grammar::Data.dir, "plural_cue_cases.yaml"))["cases"].each do |c|
      c["cue"] ? assert_equal(c["cue"], cue.explicit(c["sentence"]), c["sentence"]) : assert_nil(cue.explicit(c["sentence"]), c["sentence"])
    end
  end

  test "the owner's example is rejected: plural Chefs with only verb agreement and a pronoun tail" do
    c = chefs
    assert_equal "plural_unnatural", cue.problem(c.gap, c.sentence_with_gap, lexicon)
    %i[mock claude].each do |source|
      res = verdict(c, source: source)
      assert_not res.ok?, source.to_s
      assert_equal "plural_unnatural", res.reason
    end
  end

  test "a numeral or quantifier outside the gap makes the plural of a low noun acceptable" do
    bare = pl_gap("Chef", det: "none")
    [ "Heute antworten wir zwei", "Heute antworten wir mehreren", "Heute antworten wir vielen", "Heute antworten wir allen" ].each do |before|
      c = chefs(before: before, gap: bare, after: "per E-Mail, denn sie haben viel Erfahrung.")
      assert verdict(c, source: :claude).ok?, before
      assert_nil cue.problem(c.gap, c.sentence_with_gap, lexicon), before
      assert_not_equal "plural_unnatural", verdict(c, source: :mock).reason, before
    end
    assert verdict(chefs(before: "In unserer Firma gibt es mehrere", after: "die viel Erfahrung haben.", gap: pl_gap("Chefin", det: "none", kase: "nom")), source: :claude).ok?
    assert_not_equal "plural_unnatural", verdict(chefs(before: "Wie viele", after: "arbeiten hier?", gap: pl_gap("Arzt", det: "none", kase: "nom")), source: :mock).reason
  end

  test "a quantifier that belongs to another noun does not count" do
    c = chefs(before: "Wir haben zwei Termine mit", after: "vereinbart, denn sie haben viel Erfahrung.", gap: pl_gap("Chef"))
    assert_equal "plural_unnatural", verdict(c).reason
    seasonal = chefs(before: "Seit zwei Jahren antworten wir", after: "per E-Mail.")
    assert_equal "plural_unnatural", verdict(seasonal).reason
  end

  test "singular gaps of a low noun, and high or normal nouns with plain agreement, stay fine" do
    sg = chefs(before: "Heute antworten wir", after: "per E-Mail, denn er hat viel Erfahrung.", gap: pl_gap("Chef").merge("number" => "sg"))
    assert verdict(sg).ok?
    %w[Kollege Termin].each do |noun| # high keeps today's rules, normal needs only the usual number cue
      assert verdict(chefs(gap: pl_gap(noun)), source: :claude).ok?, noun
      assert_not_equal "plural_unnatural", verdict(chefs(gap: pl_gap(noun))).reason, noun
    end
  end

  test "seeds are exempt from the validator (the seed bank is swept separately)" do
    assert verdict(chefs, source: :seed).ok?
  end

  test "seed bank: no plural gap of a low-affinity noun without an explicit plural cue" do
    bad = registry.seeds.all.select do |s|
      g = s.gap
      g["type"] == "np" && g["number"] == "pl" && lexicon.noun(g["noun"]).low_plural_affinity? && !cue.explicit?(s.sentence)
    end
    assert_empty bad.map { |s| "#{s.id}: #{s.sentence}" }
    assert registry.seeds.all.any? { |s| s.gap["number"] == "pl" && lexicon.noun(s.gap["noun"]).low_plural_affinity? }, "sweep must see at least one cued low-noun seed"
  end

  test "frames: a plural frame without an explicit cue in its text offers no low-affinity noun" do
    plural = registry.frames.all.select { |f| f.np? && f.number == "pl" }
    assert_operator plural.size, :>, 300
    plural.each do |f|
      nouns = Grammar::GapEnumerator.frame_nouns(f, lexicon)
      assert_operator nouns.size, :>=, 5, f.id
      next if f.plural_cue?

      assert_empty nouns.select(&:low_plural_affinity?).map(&:id), f.id
      listed = f.gap["nouns"].to_a.select { |id| lexicon.noun(id)&.low_plural_affinity? }
      assert_empty listed, "#{f.id} lists #{listed} in frames.yaml"
    end
  end

  test "mock sweep: 300 plural items contain zero violations" do
    gen = Content::Generators::Mock.new
    planner = Content::SpecPlanner.new(registry: registry, view: Content::Validators::EmptyView.new)
    plural_codes = registry.taxonomy.rcs.map(&:code).select { |code| code.include?(".PL") }
    items = []
    plural_codes.cycle.with_index do |code, i|
      break if items.size >= 300 || i > 600

      spec = planner.for_rc(code, specs: 1, count: 6, seed: 9000 + i).first or next
      items.concat(gen.generate(spec).candidates.select { |c| c.gap["type"] == "np" && c.gap["number"] == "pl" })
    end
    assert_operator items.size, :>=, 300
    violations = items.select { |c| cue.problem(c.gap, c.sentence_with_gap, lexicon) }
    assert_empty violations.map(&:sentence_with_gap)
    items.first(60).each do |c|
      res = Content::Validators::Plausibility.new.call(c, ctx(source: :mock))
      assert res.ok?, "#{c.sentence_with_gap}: #{res.reason}" unless res.reason.to_s.start_with?("implausible") && res.details.to_h[:problem].to_s.match?(/tail|adjective/)
    end
  end

  test "claude prompt tells the model to keep individual roles singular unless a numeral or quantifier is present" do
    assert_match(/Plural only for things that naturally come in groups/, Content::Generators::Claude::Prompt::SYSTEM)
    assert_match(/numeral or quantifier/, Content::Generators::Claude::Prompt::SYSTEM)
    frame = registry.frames.all.find { |f| f.np? && f.number == "pl" && !f.plural_cue? }
    spec = Content::Spec.new(rc_codes: [ registry.frames.rc_codes(frame.id).first ], cefr: "B1", count: 2, seed: 1, frame_id: frame.id)
    prompt = Content::Generators::Claude::Prompt.build(spec, frame, registry: registry)
    assert_match(/choose only nouns that naturally come in groups/, prompt[:user])
  end

  test "python validate_all.py is green" do
    skip "python3 not installed" unless system("python3 --version", out: File::NULL, err: File::NULL)
    out, status = Open3.capture2e("python3", Rails.root.join("script/grammar/validate_all.py").to_s)
    assert status.success?, out.lines.last(15).join
    assert_match(/errors: 0/, out)
  end
end
