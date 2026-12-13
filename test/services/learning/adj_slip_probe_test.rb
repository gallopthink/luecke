require "test_helper"

# "ein neuen Gesetz": -en fits a masculine Akkusativ AND a neuter Dativ. Neither is counted; a gender card for the noun comes next.
class Learning::AdjSlipProbeTest < ActiveSupport::TestCase
  P = Learning::WordDrillPlay

  setup do
    @user = User.create!(kind: "guest", last_seen_at: Time.current)
    adj = { "format" => "adj", "drill_kind" => "adj", "lemma" => "ex:x:1", "word" => "neu", "sentence" => "Wir demonstrieren gegen ein ___ Gesetz.",
            "form" => "neues", "ending" => "es", "options" => %w[neue neuen neuer neues], "case" => "akk", "gn" => "n", "decl" => "mixed",
            "noun" => "Gesetz", "trigger" => "prep:gegen", "result" => nil, "answer" => nil }
    other = Learning::PronounCards.card_for("helfen", rng: Random.new(1)).merge("drill_kind" => "verb")
    @drill = @user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ adj, other ], size: 2,
                                       kind: "mixed", started_at: Time.current)
  end

  test "both readings: one quick question per belief (gender card, then a card of the preposition), each counts for itself" do
    P.answer!(@drill, answer: "neuen", card_index: 0)
    @drill.reload
    assert_equal [ "gender", "pron" ], @drill.cards[1..2].map { |c| c["format"] }
    assert_equal "Gesetz", @drill.cards[1]["lemma"]
    assert_equal "gegen", @drill.cards[2]["lemma"]
    assert_nil WordStat.find_by(user: @user, kind: "gender", lemma: "Gesetz")
    assert_nil WordStat.find_by(user: @user, kind: "prep", lemma: "gegen")

    P.answer!(@drill, answer: @drill.cards[1]["article"], card_index: 1)
    assert_equal 0, WordStat.find_by(user: @user, kind: "gender", lemma: "Gesetz").wrong
    prep = @drill.reload.cards[2]
    P.answer!(@drill, answer: (prep["options"] - [ prep["form"] ]).first, card_index: 2)
    assert_equal 1, WordStat.find_by(user: @user, kind: "prep", lemma: "gegen").wrong
  end

  test "a case slip on a phrase card is retried with a card of the preposition, and the adjective's own memory is not charged" do
    card = { "format" => "adj", "drill_kind" => "adj", "lemma" => "ex:y:1", "word" => "neu", "sentence" => "Wir laufen durch ___.",
             "form" => "den neuen Park", "ending" => "en", "options" => [ "dem neuen Park", "den neue Park", "den neuen Park", "der neue Park" ],
             "case" => "akk", "gn" => "m", "decl" => "weak", "noun" => "Park", "trigger" => "prep:durch", "adj_index" => 1,
             "phrase_cases" => { "den neuen Park" => "akk", "den neue Park" => "akk", "dem neuen Park" => "dat", "der neue Park" => "nom" },
             "result" => nil, "answer" => nil }
    other = Learning::PronounCards.card_for("helfen", rng: Random.new(1)).merge("drill_kind" => "verb")
    drill = @user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ card, other ], size: 2,
                                      kind: "mixed", started_at: Time.current)
    P.answer!(drill, answer: "dem neuen Park", card_index: 0)
    drill.reload
    assert_equal 1, WordStat.find_by(user: @user, kind: "prep", lemma: "durch").wrong
    assert_nil WordStat.find_by(user: @user, kind: "adj", lemma: "ex:y:1")
    retry_card = drill.cards.find { |c| c["retry"] }
    assert retry_card, "a retry card was inserted"
    assert_equal "prep", retry_card["drill_kind"]
    assert_equal "durch", retry_card["lemma"]
  end
end
