require "test_helper"
require "rake"

class Content::RechipTest < ActiveSupport::TestCase
  setup do
    load_seed_subset!(extra: %w[seed.0592])
    @ex = Exercise.find_by!(source: "seed", source_ref: "seed.0592")
  end

  # the generic fixture rows have placeholder gaps without a noun; the task reports and skips them
  def fixture_ids = Exercise.where("source_ref LIKE 'seed.fixture.%'").pluck(:id)

  test "seed 0592 (hinter ___ Lampe) is loaded with the gender-matching chip" do
    assert_equal %w[die Lampe], @ex.chips
  end

  test "recomputes stale chips, renames persisted chip orders, and is idempotent" do
    @ex.update_columns(chips: %w[der Lampe])
    user = create_registered
    session = LearningSession.create!(user: user, status: "in_progress", size: 10, started_at: Time.current)
    item = SessionItem.create!(learning_session: session, user: user, exercise: @ex, rule_context: @ex.primary_rule_context,
                               position: 1, slot_kind: "drill", chip_order: %w[Lampe der], status: "served", served_at: Time.current)

    first = Content::Rechip.call
    assert_operator first.updated, :>=, 1
    assert_equal %w[die Lampe], @ex.reload.chips
    assert_equal %w[Lampe die], item.reload.chip_order

    again = Content::Rechip.call
    assert_equal 0, again.updated
    assert_equal 0, again.session_items
    assert_empty again.failed.reject { |f| fixture_ids.include?(f[:id]) }
  end

  test "reflexive and personal pronoun exercises are re-chipped to the nominative personal pronoun (sich -> ich)" do
    load_seed_subset!(extra: Grammar::Registry.current.seeds.all.select { |x| x.gap["pron_type"] == "reflexive" }.first(6).map(&:id))
    refl = Exercise.where(source: "seed").select { |e| e.gap["pron_type"] == "reflexive" }
    assert_operator refl.size, :>=, 1
    refl.each { |e| e.update_columns(chips: %w[sich]) }
    Content::Rechip.call
    refl.each do |e|
      assert_equal [ Grammar::Registry.current.inflector.paradigms.pronoun(:personal, e.gap["person"], "nom").first ], e.reload.chips
      assert_not_equal %w[sich], e.chips
    end
  end

  test "rake exercises:rechip runs and grammar:seed invokes it" do
    @ex.update_columns(chips: %w[der Lampe])
    Rails.application.load_tasks unless Rake::Task.task_defined?("exercises:rechip")
    Rake::Task["exercises:rechip"].reenable
    out = capture_io { Rake::Task["exercises:rechip"].invoke }.first
    assert_match(/rechip: \{.*:updated=>1/, out)
    assert_equal %w[die Lampe], @ex.reload.chips
    assert_includes Rake::Task["grammar:seed"].actions.first.source_location.first, "grammar.rake"
    assert_includes File.read(Rails.root.join("lib/tasks/grammar.rake")), 'Rake::Task["exercises:rechip"].invoke'
  end

  test "a stored relative-clause row follows its frame's trigger text (the verb that causes the dative)" do
    frame = Grammar::Registry.current.frames.find("rel.dat.raten.01")
    assert_includes frame.trigger["text_de"], "„raten“"
    @ex.update_columns(frame_id: frame.id, trigger_text_de: "Das Relativpronomen steht im Relativsatz im Dativ. Genus und Numerus kommen vom Bezugswort.")
    Content::Rechip.call
    assert_equal frame.trigger["text_de"], @ex.reload.trigger_text_de
  end
end
