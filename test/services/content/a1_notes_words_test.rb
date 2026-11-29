require "test_helper"

# AC-30 (D-7): every A1 feedback note uses only words from a1_allowed_words.txt + grammar_glossary.txt (quoted forms excepted).
class Content::A1NotesWordsTest < ActiveSupport::TestCase
  include WordExplainerSupport

  ARTICLES = %w[der die das den dem des ein eine einen einem einer].freeze

  def a1_words = @a1_words ||= Grammar::A1Words.load

  def assert_a1(text, label)
    v = a1_words.violations(text)
    assert_empty v[:unknown_words], "#{label}: words outside the A1 list in #{text.inspect}"
    assert_empty v[:too_long], "#{label}: sentence over #{Grammar::A1Words::MAX_WORDS} words in #{text.inspect}"
  end

  def walk(hash, prefix = "", &block)
    hash.each { |k, v| v.is_a?(Hash) ? walk(v, "#{prefix}#{k}.", &block) : block.call("#{prefix}#{k}", v) }
  end

  test "every note template (except unused det_type labels) is A1 clean" do
    walk(I18n.t("notes", locale: :de).deep_stringify_keys) do |key, text|
      next if key.start_with?("det_type.")

      assert_a1(text.to_s, "notes.#{key}")
    end
  end

  test "word explanation templates and simple wording stay A1 clean" do
    r = ->(gap, typed) { explain_wrong(gap, typed, level: "A1")[:explanations].map(&:text) }
    texts = r.(np("nom", "sg", "neg", [ "rot" ], "Bus"), "keinen rot Bus") + r.(np("dat", "sg", "def", [ "klein" ], "Kind"), "dem kleine Kind") +
            r.(np("nom", "sg", "def", [], "Mann"), "die Mann") + r.(np("dat", "pl", "def", [], "Kind"), "den Kinder")
    texts += r.(pron("personal", "akk", person: "3sg_m"), "ihm") + r.(pron("personal", "akk", person: "2sg"), "du") + r.(pron("reflexive", "akk", person: "1sg"), "sich") +
             r.(pron("reflexive", "akk", person: "1sg"), "mir") + r.(pron("reflexive", "akk", person: "3sg_m"), "ihn")
    texts.each { |text| assert_a1(text, "explanation") }
  end

  test "rendered notes for every error kind over A1 seeds stay inside the A1 word list" do
    load_seed_subset!(take: 400)
    exercises = Exercise.where(status: "active", cefr: "A1").order(:id).to_a
    assert_operator exercises.size, :>=, 20
    checked = 0
    explained = 0
    kinds = Set.new
    exercises.each do |ex|
      toks = ex.answers.first.split
      variants = []
      variants << ([ (ARTICLES - [ toks[0] ]).first ] + toks[1..]).join(" ") if ARTICLES.include?(toks[0])
      variants << (toks[0..-2] + [ "#{toks[-1]}n" ]).join(" ")
      variants << toks[0..-2].push(toks[-1][0..-2]).join(" ") if toks[-1].size > 3
      variants << toks[1..].join(" ") if toks.size > 1
      variants << toks.reverse.join(" ") if toks.size > 1
      variants << "zzz"
      variants.uniq.each do |typed|
        next if ex.answers.include?(typed)

        r = Content::Exercises.check(ex, typed, learner_level: "A1")
        next if r.correct? || r.note.nil?

        kinds << (r.note.kind || r.note.source)
        checked += 1
        assert_a1(r.note.text, "#{ex.public_id} typed #{typed.inspect}")
        r.note.explanations.each { |e| assert_a1(e.text, "#{ex.public_id} typed #{typed.inspect} explanation for #{e.given.inspect}") }
        explained += r.note.explanations.size
      end
    end
    assert_operator checked, :>=, 60
    assert_operator kinds.size, :>=, 3
    assert_operator explained, :>=, 40, "A1 word explanations were checked"
  end
end
