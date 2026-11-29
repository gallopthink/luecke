require "test_helper"

class ViewModelTest < ActiveSupport::TestCase
  test "fills defaults and wraps hashes with indifferent access" do
    screen = Ui::RuleCardScreen.new(card: { "id" => "rc_x", variant: { rule: "R" } })
    assert_equal "R", screen.card[:variant]["rule"]
    assert_equal [], screen.cards
    assert screen.practice
  end

  test "rejects unknown attributes" do
    assert_raises(ArgumentError) { Ui::HomeScreen.new(nope: 1) }
  end

  test "catalog entries are well formed and defaults are not shared between instances" do
    Ui::Previews.catalog.each do |name, (template, ivars)|
      assert template.present? && ivars.is_a?(Hash), name
    end
    a = Ui::GroupsScreen.new
    b = Ui::GroupsScreen.new
    refute_same a.groups, b.groups
  end

  # N-1: a stale list must never hide the viewer's own row behind the empty state.
  test "a board with no list entries but a row for the viewer is not empty" do
    me = { rank: 1, user_id: "usr_x", display_name: "Neuling", points: 4, is_me: true }
    assert Ui::BoardScreen.new(board: { entries: [], me: nil }).empty?
    refute Ui::BoardScreen.new(board: { entries: [], me: me }).empty?
  end

  # N-3: untouched topics and rule-contexts are "Neu", never listed with the weaknesses; the phone list is capped.
  test "mastery screen separates practised from new topics and caps the visible list" do
    rc = ->(attempts) { { code: "X", title: "T", state: attempts.zero? ? "new" : "weak", level: attempts.zero? ? 0 : 1, attempts: attempts, correct: 0 } }
    practised = Array.new(11) { |i| { id: "p#{i}", title: "P#{i}", state: "weak", level: 1, rule_contexts: [ rc.(3), rc.(0) ] } }
    fresh = Array.new(3) { |i| { id: "n#{i}", title: "N#{i}", state: "new", level: 0, rule_contexts: [ rc.(0) ] } }
    screen = Ui::MasteryScreen.new(topics: practised + fresh)
    assert_equal 8, screen.visible_topics.size
    assert_equal 3, screen.more_topics.size
    assert_equal %w[n0 n1 n2], screen.new_topics.map { |t| t[:id] }
    assert_equal 1, screen.practised_rcs(practised.first).size
    assert_equal 1, screen.new_rcs(practised.first).size
    assert_equal "p0", screen.open_topic_id
    refute screen.empty?
  end
end
