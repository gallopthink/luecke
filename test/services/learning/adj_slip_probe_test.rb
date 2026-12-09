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

  test "both readings: a gender card next, nothing counted yet; right on it -> the case was the slip" do
    P.answer!(@drill, answer: "neuen", card_index: 0)
    @drill.reload
    assert_equal "gender", @drill.cards[1]["format"]
    assert_equal "Gesetz", @drill.cards[1]["lemma"]
    assert_nil WordStat.find_by(user: @user, kind: "gender", lemma: "Gesetz")
    assert_nil WordStat.find_by(user: @user, kind: "prep", lemma: "gegen")

    P.answer!(@drill, answer: @drill.cards[1]["article"], card_index: 1)
    assert_equal 1, WordStat.find_by(user: @user, kind: "prep", lemma: "gegen").wrong
    assert_equal 0, WordStat.find_by(user: @user, kind: "gender", lemma: "Gesetz").wrong
  end
end
