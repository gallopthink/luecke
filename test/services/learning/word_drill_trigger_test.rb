require "test_helper"

# The gender cards come back often: case endings cannot be right while the gender is wrong.
class Learning::WordDrillTriggerTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(kind: "guest", last_seen_at: Time.current)
    @now = Time.current
  end

  def drill!(at) = @user.word_drills.create!(public_id: "wdr_#{SecureRandom.hex(8)}", status: "completed", cards: [], size: 1, kind: "mixed",
                                             started_at: at, completed_at: at)

  def round!(at) = @user.learning_sessions.create!(public_id: "ses_#{SecureRandom.hex(8)}", status: "completed", completed_at: at)

  def gender!(lemma, last_result:, streak: 0, at: @now - 1.minute, kind: "gender", wrong: nil)
    WordStat.create!(user_id: @user.id, lemma: lemma, kind: kind, attempts: 2, wrong: wrong || (last_result ? 0 : 1), streak: streak,
                     last_result: last_result, last_seen_at: at, due_at: at)
  end

  test "one missed gender is enough for a drill" do
    gender!("Gesetz", last_result: false)
    assert_equal :mistakes, Learning::WordDrillTrigger.call(@user, at: @now)&.last
  end

  test "never two quizzes in a row: a round comes between them (owner, 2026-12-19)" do
    round!(@now - 2.hours)
    gender!("Gesetz", last_result: false)
    assert_equal :mistakes, Learning::WordDrillTrigger.call(@user, at: @now)&.last
    drill!(@now - 10.minutes)
    assert_nil Learning::WordDrillTrigger.call(@user, at: @now), "a quiz just now: a round first"
    round!(@now - 5.minutes)
    assert_equal :mistakes, Learning::WordDrillTrigger.call(@user, at: @now)&.last
  end

  test "the chance follows what is due and the share of quiz in recent practice" do
    t = Learning::WordDrillTrigger
    one = [ [ "gender", :review, nil ] ]
    assert_equal 1.0, t.chance(one, 0.0), "far below the share: catch up"
    assert_equal 0.0, t.chance(one, 0.5), "far above: none"
    assert_in_delta 0.4, t.chance(one, 0.2)
    assert_operator t.chance(one + [ [ "plural", :mistakes, nil ] ], 0.2), :>, t.chance(one, 0.2), "more due, new mistakes: likelier"
    assert_operator t.chance(one, 0.4), :<, t.chance(one, 0.3), "above the share: less likely"
  end

  test "nouns whose gender is not learned yet and due again bring the drill back without a new mistake" do
    drill!(@now - 2.days)
    round!(@now - 1.day)
    %w[Gesetz Thema Internet].each { |l| gender!(l, last_result: true, streak: 1, at: @now - 3.days, wrong: 1) }
    assert_equal :review, Learning::WordDrillTrigger.call(@user, at: @now)&.last
  end

  test "nothing due: no drill" do
    drill!(@now - 1.hour)
    round!(@now - 30.minutes)
    assert_nil Learning::WordDrillTrigger.call(@user, at: @now)
  end

  test "verbs and prepositions come back for review by their spacing, learned ones too, without a new mistake" do
    drill!(@now - 5.days)
    round!(@now - 4.days)
    %w[helfen einladen danken].each { |l| gender!(l, last_result: true, streak: 4, at: @now - 9.days, kind: "verb", wrong: 2) }
    assert_equal :review, Learning::WordDrillTrigger.call(@user, at: @now)&.last
    assert_equal [ "verb" ], Learning::WordDrillTrigger.due_kinds(@user, at: @now).map(&:first)
  end

  test "words only ever answered right are never reviewed, however due" do
    drill!(@now - 5.days)
    round!(@now - 4.days)
    %w[Tisch Lampe Auto Stuhl].each { |l| gender!(l, last_result: true, streak: 1, at: @now - 9.days) }
    assert_nil Learning::WordDrillTrigger.call(@user, at: @now)
  end

  test "a new verb or preposition the sentences are about to bring is met in the drill first" do
    Learning::StateLoader.stub(:focus_triggers, [ "prep:gegenüber", "verb:helfen" ]) do
      Learning::StateLoader.stub(:trigger_stats, { "verb:helfen" => { n: 2 } }) do
        assert_equal [ [ "prep", "gegenüber" ] ], Learning::WordDrillTrigger.intro_words(@user, @now)
        assert_equal :intro, Learning::WordDrillTrigger.call(@user, at: @now)&.last
        drill = Learning::WordDrillPlay.start_mixed(@user, reason: :intro, at: @now)
        assert_equal %w[gegenüber], drill.cards.map { |c| c["lemma"] }.uniq
        assert_equal 4, drill.cards.first["options"].size, "four article forms"
      end
    end
  end
end
