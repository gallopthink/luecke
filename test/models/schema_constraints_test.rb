require "test_helper"

# The database enforces what the architecture promises (docs/02-architecture.md 5.2): check constraints, partial
# unique indexes, FKs. Tests bypass model validations on purpose (insert_all / update_columns / raw SQL).
class SchemaConstraintsTest < ActiveSupport::TestCase
  # A violated constraint aborts the surrounding transaction on PostgreSQL; run each expected violation in a savepoint so the
  # test can go on (SQLite does not care either way).
  def assert_raises(*expected, &block) = super(*expected) { ActiveRecord::Base.transaction(requires_new: true, &block) }

  def insert_user(**attrs)
    now = Time.current
    User.insert_all!([ { public_id: "usr_#{SecureRandom.hex(8)}", kind: "guest", role: "user", created_at: now, updated_at: now }.merge(attrs) ])
  end

  test "fixtures load and satisfy every constraint" do
    assert_equal 6, User.count
    assert_equal 3, RuleContext.count
    assert User.all.all?(&:valid?), "all fixture users valid"
  end

  test "users.kind and users.role are limited to their enums" do
    assert_raises(ActiveRecord::StatementInvalid) { insert_user(kind: "visitor") }
    assert_raises(ActiveRecord::StatementInvalid) { insert_user(role: "root") }
  end

  test "a guest can never be an admin (check constraint)" do
    assert_raises(ActiveRecord::StatementInvalid) { insert_user(kind: "guest", role: "admin") }
    insert_user(kind: "registered", role: "admin")
  end

  test "users.public_id is unique" do
    insert_user(public_id: "usr_DUPLICATE0000001")
    assert_raises(ActiveRecord::RecordNotUnique) { insert_user(public_id: "usr_DUPLICATE0000001") }
  end

  test "display_name_key is unique only where present (partial unique index)" do
    insert_user(display_name: "Anna", display_name_key: "anna")
    assert_raises(ActiveRecord::RecordNotUnique) { insert_user(display_name: "ANNA", display_name_key: "anna") }
    insert_user(display_name_key: nil)
    insert_user(display_name_key: nil) # many unnamed users are fine
  end

  test "display name length and counters are checked" do
    assert_raises(ActiveRecord::StatementInvalid) { insert_user(display_name: "A", display_name_key: "a") }
    assert_raises(ActiveRecord::StatementInvalid) { insert_user(points_total: -1) }
    assert_raises(ActiveRecord::StatementInvalid) { insert_user(level_estimate: "D9") }
  end

  test "identities are unique per (provider, uid) and per (user, provider)" do
    mara = users(:mara)
    assert_raises(ActiveRecord::RecordNotUnique) do
      Identity.insert_all!([ { user_id: users(:tom).id, provider: "password", uid: "mara@example.org", created_at: Time.current, updated_at: Time.current } ])
    end
    assert_raises(ActiveRecord::RecordNotUnique) do
      Identity.insert_all!([ { user_id: mara.id, provider: "password", uid: "other@example.org", created_at: Time.current, updated_at: Time.current } ])
    end
  end

  test "auth token purpose is limited and digests are unique" do
    token = auth_tokens(:mara)
    assert_raises(ActiveRecord::StatementInvalid) { token.update_columns(purpose: "forever") }
    clone = AuthToken.find(token.id).dup
    assert_raises(ActiveRecord::RecordNotUnique) { clone.save!(validate: false) }
  end

  test "foreign keys are enforced" do
    assert_raises(ActiveRecord::InvalidForeignKey) do
      AuthToken.new(user_id: 0, token_digest: "a" * 64, purpose: "guest", expires_at: 1.day.from_now).save!(validate: false)
    end
  end

  test "exactly one open learning session per user (partial unique index)" do
    user = users(:tom)
    LearningSession.create!(user: user, status: "in_progress", size: 10)
    second = LearningSession.new(user: user, status: "in_progress", size: 10, public_id: "ses_SECOND000000001A")
    assert_raises(ActiveRecord::RecordNotUnique) { second.save!(validate: false) }
    LearningSession.create!(user: user, status: "completed", size: 10) # many closed ones are fine
  end

  test "session item positions are unique unless the item was replaced" do
    session = learning_sessions(:mara_done)
    existing = session_items(:mi_1)
    dup = existing.dup.tap { |i| i.public_id = "itm_DUPLICATEPOS00001" }
    assert_raises(ActiveRecord::RecordNotUnique) { dup.save!(validate: false) }
    existing.update_columns(status: "replaced")
    assert dup.save!(validate: false), "a replaced item frees its position"
    assert_equal session.id, dup.learning_session_id
  end

  test "an attempt is unique per session item and per (user, client_attempt_id)" do
    attempt = attempts(:m1)
    again = attempt.dup.tap { |a| a.public_id = "att_AGAIN00000000001" }
    assert_raises(ActiveRecord::RecordNotUnique) { again.save!(validate: false) } # same session_item
    other_item = SessionItem.create!(learning_session: learning_sessions(:mara_done), user: users(:mara), exercise: exercises(:dat_1),
                                     rule_context: rule_contexts(:art_dat_m_def), position: 9, slot_kind: "drill", chip_order: [ "x" ])
    again.session_item = other_item
    assert_raises(ActiveRecord::RecordNotUnique) { again.save!(validate: false) } # same (user, client_attempt_id)
    again.client_attempt_id = SecureRandom.uuid
    assert again.save!(validate: false)
  end

  test "attempt verdict and time are checked" do
    assert_raises(ActiveRecord::StatementInvalid) { attempts(:m1).update_columns(verdict: "maybe") }
    assert_raises(ActiveRecord::StatementInvalid) { attempts(:m1).update_columns(time_ms: 4_000_000) }
  end

  test "one points event per attempt" do
    event = points_events(:m1)
    dup = event.dup
    assert_raises(ActiveRecord::RecordNotUnique) { dup.save!(validate: false) }
  end

  test "points are never negative" do
    assert_raises(ActiveRecord::StatementInvalid) { points_events(:m1).update_columns(points: -1) }
  end

  test "an exercise has exactly one primary rule context (partial unique index)" do
    extra = ExerciseRuleContext.new(exercise: exercises(:dat_1), rule_context: rule_contexts(:art_akk_m_def), role: "primary", slots: [])
    assert_raises(ActiveRecord::RecordNotUnique) { extra.save!(validate: false) }
    extra.role = "secondary"
    assert extra.save!
  end

  test "an exercise rule context pair is unique" do
    dup = exercise_rule_contexts(:dat_1_secondary).dup
    assert_raises(ActiveRecord::RecordNotUnique) { dup.save!(validate: false) }
  end

  test "exercise status, tier, cefr and digest uniqueness are enforced" do
    exercise = exercises(:dat_1)
    assert_raises(ActiveRecord::StatementInvalid) { exercise.update_columns(status: "draft") }
    assert_raises(ActiveRecord::StatementInvalid) { exercise.update_columns(tier: 6) }
    assert_raises(ActiveRecord::StatementInvalid) { exercise.update_columns(cefr: "Z9") }
    assert_raises(ActiveRecord::RecordNotUnique) { exercise.update_columns(normalized_digest: exercises(:dat_2).normalized_digest) }
  end

  test "seed exercises are unique per (source, source_ref) but ref-less rows are not constrained" do
    assert_raises(ActiveRecord::RecordNotUnique) { exercises(:dat_2).update_columns(source_ref: exercises(:dat_1).source_ref) }
    exercises(:dat_1).update_columns(source_ref: nil)
    exercises(:dat_2).update_columns(source_ref: nil)
  end

  test "masteries are unique per (user, rule context)" do
    dup = masteries(:mara_dat).dup
    assert_raises(ActiveRecord::RecordNotUnique) { dup.save!(validate: false) }
  end

  test "group membership is unique and roles are limited" do
    dup = group_memberships(:mara_in_kurs).dup
    assert_raises(ActiveRecord::RecordNotUnique) { dup.save!(validate: false) }
    assert_raises(ActiveRecord::StatementInvalid) { group_memberships(:guest_in_kurs).update_columns(role: "king") }
  end

  test "invite codes are unique" do
    other = FriendGroup.new(public_id: "grp_OTHER00000000001", name: "Andere", invite_code: "K7M2QX9R", owner_id: users(:tom).id)
    assert_raises(ActiveRecord::RecordNotUnique) { other.save!(validate: false) }
  end

  test "error reports are unique per reporter and target, and need a target" do
    attrs = { public_id: "rep_ONE0000000000001", kind: "sentence", exercise: exercises(:dat_1), user: users(:tom), category: "ambiguous", reporter_kind: "registered" }
    ErrorReport.create!(attrs)
    again = ErrorReport.new(attrs.merge(public_id: "rep_TWO0000000000001"))
    assert_raises(ActiveRecord::RecordNotUnique) { again.save!(validate: false) }

    without_target = ErrorReport.new(attrs.merge(public_id: "rep_THREE00000000001", exercise: nil, user: users(:mara)))
    assert_raises(ActiveRecord::StatementInvalid) { without_target.save!(validate: false) }
  end

  test "a retired guest is merged only once (user_merges.source_user_id unique)" do
    now = Time.current
    UserMerge.create!(source_user: users(:guest_new), target_user: users(:mara), stats: {}, merged_at: now)
    assert_raises(ActiveRecord::RecordNotUnique) do
      UserMerge.new(source_user: users(:guest_new), target_user: users(:tom), stats: {}, merged_at: now).save!(validate: false)
    end
  end

  test "generation runs keep money as non-negative integer micros" do
    run = GenerationRun.create!(provider: "mock", budget_day: Date.current, cost_micros: 10)
    assert_raises(ActiveRecord::StatementInvalid) { run.update_columns(cost_micros: -1) }
    assert_raises(ActiveRecord::StatementInvalid) { run.update_columns(status: "exploded") }
  end

  test "json columns round-trip as structured data" do
    exercise = exercises(:dat_1)
    assert_equal [ "klein", "der", "Mann" ], exercise.chips
    assert_equal({ "type" => "np", "case" => "dat", "number" => "sg" }, exercise.gap)
    assert_equal [ "ART.DAT.M.DEF" ], rule_contexts(:adj_dat_m_weak).prerequisites
  end

  test "the schema only uses portable column types (ADR-3)" do
    forbidden = %w[jsonb uuid citext hstore inet array enum]
    schema = Rails.root.join("db/schema.rb").read
    forbidden.each do |type|
      refute_match(/t\.#{type}\s/, schema, "db/schema.rb must not use #{type} columns")
    end
    refute_match(/enable_extension/, schema)
  end
end
