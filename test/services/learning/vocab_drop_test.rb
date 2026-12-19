require "test_helper"

# "Nicht mehr üben" on a looked-up word's card: the word leaves the word memory and this quiz (owner, 2026-12-19).
class VocabDropTest < ActiveSupport::TestCase
  test "the word, its later repeats and its memory go; other cards stay" do
    user = User.create!(kind: "guest", last_seen_at: Time.current)
    WordStat.create!(user: user, kind: "vocab", lemma: "Wegweiser", attempts: 1, wrong: 1, last_result: false, due_at: Time.current)
    vocab = { "format" => "vocab", "lemma" => "Wegweiser", "word" => "Wegweiser", "options" => %w[a b], "form" => "a", "result" => nil }
    other = { "format" => "vocab", "lemma" => "Ufer", "word" => "Ufer", "options" => %w[a b], "form" => "a", "result" => nil }
    drill = user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "in_progress", cards: [ vocab, other, vocab.merge("retry" => true) ],
                                     size: 3, kind: "mixed", started_at: Time.current)
    assert Learning::WordDrillPlay.drop_vocab!(drill, 0)
    drill.reload
    assert_equal [ "Ufer" ], drill.cards.map { |c| c["lemma"] }
    assert_equal 1, drill.size
    refute WordStat.exists?(user: user, kind: "vocab", lemma: "Wegweiser")
    refute Learning::WordDrillPlay.drop_vocab!(drill, 1), "only the card being asked"
  end
end
