# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_05_160000) do
  create_table "attempt_rule_contexts", force: :cascade do |t|
    t.integer "attempt_id", null: false
    t.integer "rule_context_id", null: false
    t.boolean "correct", null: false
    t.float "weight", default: 1.0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["attempt_id", "rule_context_id"], name: "index_attempt_rule_contexts_unique_pair", unique: true
    t.index ["rule_context_id"], name: "index_attempt_rule_contexts_on_rule_context_id"
    t.check_constraint "weight >= 0", name: "attempt_rule_contexts_weight_check"
  end

  create_table "attempts", force: :cascade do |t|
    t.string "public_id", limit: 24, null: false
    t.integer "user_id", null: false
    t.integer "exercise_id", null: false
    t.integer "session_item_id", null: false
    t.string "client_attempt_id", limit: 36, null: false
    t.string "raw_answer", limit: 200
    t.string "normalized_answer", limit: 200
    t.string "verdict", limit: 22, null: false
    t.boolean "correct", null: false
    t.string "matched_variant", limit: 200
    t.json "diagnosis"
    t.json "feedback"
    t.integer "time_ms"
    t.boolean "counts_for_mastery", default: true, null: false
    t.string "excluded_reason", limit: 20
    t.datetime "answered_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exercise_id"], name: "index_attempts_on_exercise_id"
    t.index ["public_id"], name: "index_attempts_on_public_id", unique: true
    t.index ["session_item_id"], name: "index_attempts_on_session_item_id", unique: true
    t.index ["user_id", "answered_at"], name: "index_attempts_on_user_id_and_answered_at"
    t.index ["user_id", "client_attempt_id"], name: "index_attempts_on_user_id_and_client_attempt_id", unique: true
    t.check_constraint "excluded_reason IS NULL OR excluded_reason = 'retired'", name: "attempts_excluded_reason_check"
    t.check_constraint "time_ms IS NULL OR (time_ms >= 0 AND time_ms <= 3600000)", name: "attempts_time_ms_check"
    t.check_constraint "verdict IN ('correct','correct_typo','correct_transliterated','incorrect')", name: "attempts_verdict_check"
  end

  create_table "auth_tokens", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "token_digest", limit: 64, null: false
    t.string "purpose", limit: 8, null: false
    t.string "client", limit: 16
    t.string "user_agent", limit: 255
    t.datetime "last_used_at"
    t.datetime "expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_auth_tokens_on_expires_at"
    t.index ["token_digest"], name: "index_auth_tokens_on_token_digest", unique: true
    t.index ["user_id", "revoked_at"], name: "index_auth_tokens_on_user_id_and_revoked_at"
    t.check_constraint "purpose IN ('guest','session')", name: "auth_tokens_purpose_check"
  end

  create_table "error_reports", force: :cascade do |t|
    t.string "public_id", limit: 24, null: false
    t.string "kind", limit: 8, default: "sentence", null: false
    t.integer "exercise_id"
    t.integer "reported_user_id"
    t.integer "user_id", null: false
    t.integer "session_item_id"
    t.string "category", limit: 14, null: false
    t.text "note"
    t.string "status", limit: 8, default: "open", null: false
    t.string "resolution", limit: 18
    t.boolean "counted", default: true, null: false
    t.string "reporter_kind", limit: 10, null: false
    t.integer "times_reported", default: 1, null: false
    t.integer "reviewed_by_id"
    t.datetime "reviewed_at"
    t.text "review_note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exercise_id"], name: "index_error_reports_on_exercise_id"
    t.index ["kind", "exercise_id", "user_id"], name: "index_error_reports_unique_sentence_report", unique: true
    t.index ["kind", "reported_user_id", "user_id"], name: "index_error_reports_unique_name_report", unique: true
    t.index ["public_id"], name: "index_error_reports_on_public_id", unique: true
    t.index ["reported_user_id"], name: "index_error_reports_on_reported_user_id"
    t.index ["reviewed_by_id"], name: "index_error_reports_on_reviewed_by_id"
    t.index ["session_item_id"], name: "index_error_reports_on_session_item_id"
    t.index ["status", "created_at"], name: "index_error_reports_on_status_and_created_at"
    t.index ["user_id", "created_at"], name: "index_error_reports_on_user_id_and_created_at"
    t.check_constraint "(kind = 'sentence' AND exercise_id IS NOT NULL) OR (kind = 'name' AND reported_user_id IS NOT NULL)", name: "error_reports_target_check"
    t.check_constraint "category IN ('wrong_answer','unnatural','ambiguous','other','inappropriate','impersonation')", name: "error_reports_category_check"
    t.check_constraint "kind IN ('sentence','name')", name: "error_reports_kind_check"
    t.check_constraint "reporter_kind IN ('guest','registered')", name: "error_reports_reporter_kind_check"
    t.check_constraint "resolution IS NULL OR resolution IN ('sentence_approved','sentence_rejected','name_ok','name_renamed','name_locked')", name: "error_reports_resolution_check"
    t.check_constraint "status IN ('open','resolved')", name: "error_reports_status_check"
    t.check_constraint "times_reported >= 1", name: "error_reports_times_reported_check"
  end

  create_table "exercise_rule_contexts", force: :cascade do |t|
    t.integer "exercise_id", null: false
    t.integer "rule_context_id", null: false
    t.string "role", limit: 9, null: false
    t.json "slots", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exercise_id", "rule_context_id"], name: "index_exercise_rule_contexts_unique_pair", unique: true
    t.index ["exercise_id"], name: "index_exercise_rule_contexts_one_primary", unique: true, where: "role = 'primary'"
    t.index ["rule_context_id", "exercise_id"], name: "idx_on_rule_context_id_exercise_id_7dddda3af9"
    t.check_constraint "role IN ('primary','secondary')", name: "exercise_rule_contexts_role_check"
  end

  create_table "exercises", force: :cascade do |t|
    t.string "public_id", limit: 24, null: false
    t.string "status", limit: 10, default: "candidate", null: false
    t.string "source", limit: 8, null: false
    t.string "source_ref", limit: 80
    t.string "frame_id", limit: 80, null: false
    t.text "sentence_before", null: false
    t.text "sentence_after", default: "", null: false
    t.json "chips", null: false
    t.json "gap", null: false
    t.json "answers", null: false
    t.json "token_info", null: false
    t.string "head_lemma", limit: 80
    t.json "lemmas", default: [], null: false
    t.string "domain", limit: 40
    t.string "register", limit: 10
    t.string "cefr", limit: 2, null: false
    t.integer "tier", null: false
    t.boolean "trap", default: false, null: false
    t.string "trigger_key", limit: 80
    t.string "trigger_text_de", limit: 200
    t.integer "primary_rule_context_id", null: false
    t.integer "points_band", null: false
    t.string "normalized_digest", limit: 64, null: false
    t.json "spec"
    t.json "validator_results"
    t.boolean "unverified", default: false, null: false
    t.integer "generation_run_id"
    t.integer "served_count", default: 0, null: false
    t.integer "answered_count", default: 0, null: false
    t.integer "correct_count", default: 0, null: false
    t.integer "reports_count", default: 0, null: false
    t.datetime "activated_at"
    t.datetime "flagged_at"
    t.datetime "retired_at"
    t.integer "content_version", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "text_digest", limit: 64
    t.string "sentence_key", limit: 64
    t.index ["domain"], name: "index_exercises_on_domain"
    t.index ["frame_id"], name: "index_exercises_on_frame_id"
    t.index ["generation_run_id"], name: "index_exercises_on_generation_run_id"
    t.index ["head_lemma"], name: "index_exercises_on_head_lemma"
    t.index ["normalized_digest"], name: "index_exercises_on_normalized_digest", unique: true
    t.index ["public_id"], name: "index_exercises_on_public_id", unique: true
    t.index ["sentence_key"], name: "index_exercises_on_sentence_key"
    t.index ["source", "source_ref"], name: "index_exercises_on_source_and_source_ref", unique: true, where: "source_ref IS NOT NULL"
    t.index ["status", "primary_rule_context_id", "cefr", "tier"], name: "index_exercises_pool_query"
    t.index ["text_digest"], name: "index_exercises_on_text_digest"
    t.check_constraint "cefr IN ('A1','A2','B1','B2','C1')", name: "exercises_cefr_check"
    t.check_constraint "points_band BETWEEN 1 AND 3", name: "exercises_points_band_check"
    t.check_constraint "register IS NULL OR register IN ('informal','neutral','formal')", name: "exercises_register_check"
    t.check_constraint "served_count >= 0 AND answered_count >= 0 AND correct_count >= 0 AND reports_count >= 0", name: "exercises_counters_check"
    t.check_constraint "source IN ('seed','mock','claude','manual','corpus')", name: "exercises_source_check"
    t.check_constraint "status IN ('candidate','active','flagged','retired','rejected')", name: "exercises_status_check"
    t.check_constraint "tier BETWEEN 1 AND 5", name: "exercises_tier_check"
  end

  create_table "friend_groups", force: :cascade do |t|
    t.string "public_id", limit: 24, null: false
    t.string "name", limit: 40, null: false
    t.string "invite_code", limit: 10, null: false
    t.datetime "invite_expires_at"
    t.integer "owner_id", null: false
    t.datetime "archived_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["invite_code"], name: "index_friend_groups_on_invite_code", unique: true
    t.index ["owner_id"], name: "index_friend_groups_on_owner_id"
    t.index ["public_id"], name: "index_friend_groups_on_public_id", unique: true
  end

  create_table "generation_runs", force: :cascade do |t|
    t.string "provider", limit: 8, null: false
    t.string "model", limit: 64
    t.integer "rule_context_id"
    t.string "kind", limit: 10, default: "topup", null: false
    t.json "spec"
    t.string "status", limit: 16, default: "running", null: false
    t.integer "requested", default: 0, null: false
    t.integer "generated", default: 0, null: false
    t.integer "accepted", default: 0, null: false
    t.integer "rejected", default: 0, null: false
    t.json "rejection_reasons"
    t.integer "input_tokens", default: 0, null: false
    t.integer "output_tokens", default: 0, null: false
    t.bigint "cost_micros", default: 0, null: false
    t.date "budget_day", null: false
    t.string "error", limit: 500
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["budget_day", "status"], name: "index_generation_runs_on_budget_day_and_status"
    t.index ["rule_context_id"], name: "index_generation_runs_on_rule_context_id"
    t.check_constraint "cost_micros >= 0", name: "generation_runs_cost_check"
    t.check_constraint "kind IN ('topup','manual','seed_fill','generate','verify','polish')", name: "generation_runs_kind_check"
    t.check_constraint "provider IN ('claude','mock')", name: "generation_runs_provider_check"
    t.check_constraint "status IN ('running','succeeded','failed','skipped_budget')", name: "generation_runs_status_check"
  end

  create_table "group_memberships", force: :cascade do |t|
    t.integer "friend_group_id", null: false
    t.integer "user_id", null: false
    t.string "role", limit: 6, default: "member", null: false
    t.datetime "joined_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["friend_group_id", "user_id"], name: "index_group_memberships_on_friend_group_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_group_memberships_on_user_id"
    t.check_constraint "role IN ('owner','member')", name: "group_memberships_role_check"
  end

  create_table "identities", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "provider", limit: 16, null: false
    t.string "uid", limit: 254, null: false
    t.string "email", limit: 254
    t.string "password_digest", limit: 255
    t.datetime "verified_at"
    t.datetime "last_login_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "uid"], name: "index_identities_on_provider_and_uid", unique: true
    t.index ["user_id", "provider"], name: "index_identities_on_user_id_and_provider", unique: true
  end

  create_table "learning_sessions", force: :cascade do |t|
    t.string "public_id", limit: 24, null: false
    t.integer "user_id", null: false
    t.string "status", limit: 11, default: "in_progress", null: false
    t.integer "size", default: 10, null: false
    t.boolean "placement", default: false, null: false
    t.json "plan"
    t.integer "answered_count", default: 0, null: false
    t.integer "correct_count", default: 0, null: false
    t.integer "points_earned", default: 0, null: false
    t.json "recap"
    t.datetime "started_at"
    t.datetime "last_activity_at"
    t.datetime "completed_at"
    t.datetime "abandoned_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["public_id"], name: "index_learning_sessions_on_public_id", unique: true
    t.index ["status", "last_activity_at"], name: "index_learning_sessions_on_status_and_last_activity_at"
    t.index ["user_id", "started_at"], name: "index_learning_sessions_on_user_id_and_started_at"
    t.index ["user_id"], name: "index_learning_sessions_one_open_per_user", unique: true, where: "status = 'in_progress'"
    t.check_constraint "size > 0", name: "learning_sessions_size_check"
    t.check_constraint "status IN ('in_progress','completed','abandoned')", name: "learning_sessions_status_check"
  end

  create_table "masteries", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "rule_context_id", null: false
    t.float "evidence_succ", default: 0.0, null: false
    t.float "evidence_fail", default: 0.0, null: false
    t.integer "n_attempts", default: 0, null: false
    t.integer "n_correct", default: 0, null: false
    t.string "recent_results", limit: 8, default: "", null: false
    t.integer "consecutive_correct", default: 0, null: false
    t.float "stability_days", default: 1.0, null: false
    t.datetime "last_seen_at"
    t.datetime "due_at"
    t.integer "current_tier", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["rule_context_id"], name: "index_masteries_on_rule_context_id"
    t.index ["user_id", "due_at"], name: "index_masteries_on_user_id_and_due_at"
    t.index ["user_id", "last_seen_at"], name: "index_masteries_on_user_id_and_last_seen_at"
    t.index ["user_id", "rule_context_id"], name: "index_masteries_on_user_id_and_rule_context_id", unique: true
    t.check_constraint "current_tier BETWEEN 1 AND 5", name: "masteries_current_tier_check"
    t.check_constraint "evidence_succ >= 0 AND evidence_fail >= 0", name: "masteries_evidence_check"
  end

  create_table "points_event_topics", force: :cascade do |t|
    t.integer "points_event_id", null: false
    t.integer "user_id", null: false
    t.string "grammar_topic", limit: 32, null: false
    t.string "week_key", limit: 8, null: false
    t.integer "points", null: false
    t.datetime "occurred_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["grammar_topic", "user_id"], name: "index_points_event_topics_on_grammar_topic_and_user_id"
    t.index ["grammar_topic", "week_key", "user_id"], name: "idx_on_grammar_topic_week_key_user_id_8b368b451d"
    t.index ["points_event_id", "grammar_topic"], name: "index_points_event_topics_unique_pair", unique: true
    t.index ["user_id"], name: "index_points_event_topics_on_user_id"
    t.check_constraint "points >= 0", name: "points_event_topics_points_check"
  end

  create_table "points_events", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "attempt_id"
    t.integer "points", null: false
    t.integer "base_points", null: false
    t.integer "band", null: false
    t.string "week_key", limit: 8, null: false
    t.datetime "occurred_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "word_drill_id"
    t.integer "card_index"
    t.index ["attempt_id"], name: "index_points_events_on_attempt_id", unique: true
    t.index ["user_id", "occurred_at"], name: "index_points_events_on_user_id_and_occurred_at"
    t.index ["week_key", "user_id"], name: "index_points_events_on_week_key_and_user_id"
    t.index ["word_drill_id", "card_index"], name: "index_points_events_on_word_drill_id_and_card_index", unique: true, where: "word_drill_id IS NOT NULL"
    t.index ["word_drill_id"], name: "index_points_events_on_word_drill_id"
    t.check_constraint "band BETWEEN 1 AND 3", name: "points_events_band_check"
    t.check_constraint "points >= 0 AND base_points >= 0", name: "points_events_points_check"
  end

  create_table "progress_snapshots", force: :cascade do |t|
    t.integer "user_id", null: false
    t.date "day", null: false
    t.string "level", limit: 2
    t.float "level_score", default: 0.0, null: false
    t.integer "attempts", default: 0, null: false
    t.json "mastery", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "day"], name: "index_progress_snapshots_on_user_id_and_day", unique: true
    t.index ["user_id"], name: "index_progress_snapshots_on_user_id"
  end

  create_table "rule_contexts", force: :cascade do |t|
    t.string "code", limit: 64, null: false
    t.string "rule_code", limit: 64, null: false
    t.string "grammar_topic", limit: 32, null: false
    t.string "cefr", limit: 2, null: false
    t.integer "points_band", null: false
    t.float "difficulty_weight", default: 1.0, null: false
    t.string "title_de", limit: 120
    t.string "parent_code", limit: 64
    t.json "prerequisites", default: [], null: false
    t.json "attrs", default: {}, null: false
    t.integer "position", default: 0, null: false
    t.string "rulecard_id", limit: 64
    t.boolean "active", default: true, null: false
    t.string "taxonomy_version", limit: 32
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cefr", "position"], name: "index_rule_contexts_on_cefr_and_position"
    t.index ["code"], name: "index_rule_contexts_on_code", unique: true
    t.index ["grammar_topic"], name: "index_rule_contexts_on_grammar_topic"
    t.index ["rule_code"], name: "index_rule_contexts_on_rule_code"
    t.check_constraint "cefr IN ('A1','A2','B1','B2','C1')", name: "rule_contexts_cefr_check"
    t.check_constraint "points_band BETWEEN 1 AND 3", name: "rule_contexts_points_band_check"
  end

  create_table "session_items", force: :cascade do |t|
    t.string "public_id", limit: 24, null: false
    t.integer "learning_session_id", null: false
    t.integer "user_id", null: false
    t.integer "exercise_id", null: false
    t.integer "rule_context_id", null: false
    t.integer "position", null: false
    t.string "slot_kind", limit: 10, null: false
    t.integer "target_tier"
    t.json "chip_order", null: false
    t.string "status", limit: 8, default: "served", null: false
    t.datetime "served_at"
    t.datetime "answered_at"
    t.string "replaced_reason", limit: 20
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["exercise_id"], name: "index_session_items_on_exercise_id"
    t.index ["learning_session_id", "position"], name: "index_session_items_position_unique_unless_replaced", unique: true, where: "status <> 'replaced'"
    t.index ["public_id"], name: "index_session_items_on_public_id", unique: true
    t.index ["rule_context_id"], name: "index_session_items_on_rule_context_id"
    t.index ["user_id", "exercise_id"], name: "index_session_items_on_user_id_and_exercise_id"
    t.index ["user_id", "served_at"], name: "index_session_items_on_user_id_and_served_at"
    t.check_constraint "position >= 1", name: "session_items_position_check"
    t.check_constraint "slot_kind IN ('drill','frontier','review','placement')", name: "session_items_slot_kind_check"
    t.check_constraint "status IN ('served','answered','replaced')", name: "session_items_status_check"
  end

  create_table "solid_queue_batch_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "batch_id", null: false
    t.datetime "created_at", null: false
    t.index ["batch_id"], name: "index_solid_queue_batch_executions_on_batch_id"
    t.index ["job_id"], name: "index_solid_queue_batch_executions_on_job_id", unique: true
  end

  create_table "solid_queue_batches", force: :cascade do |t|
    t.string "active_job_batch_id"
    t.string "description"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_failure"
    t.text "metadata"
    t.integer "total_jobs", default: 0, null: false
    t.integer "completed_jobs", default: 0, null: false
    t.integer "failed_jobs", default: 0, null: false
    t.datetime "enqueued_at"
    t.datetime "finished_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_batch_id"], name: "index_solid_queue_batches_on_active_job_batch_id", unique: true
    t.index ["finished_at"], name: "index_solid_queue_batches_on_finished_at"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "batch_id"
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["batch_id"], name: "index_solid_queue_jobs_on_batch_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "user_merges", force: :cascade do |t|
    t.integer "source_user_id", null: false
    t.integer "target_user_id", null: false
    t.json "stats"
    t.datetime "merged_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["source_user_id"], name: "index_user_merges_on_source_user_id", unique: true
    t.index ["target_user_id"], name: "index_user_merges_on_target_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "public_id", limit: 24, null: false
    t.string "kind", limit: 12, default: "guest", null: false
    t.string "role", limit: 8, default: "user", null: false
    t.string "display_name", limit: 20
    t.string "display_name_key", limit: 40
    t.string "level_estimate", limit: 2
    t.float "level_score", default: 0.0, null: false
    t.datetime "placement_completed_at"
    t.integer "attempts_count", default: 0, null: false
    t.integer "correct_count", default: 0, null: false
    t.integer "points_total", default: 0, null: false
    t.integer "merged_into_id"
    t.datetime "registered_at"
    t.datetime "last_seen_at"
    t.string "locale", limit: 5, default: "de", null: false
    t.boolean "name_locked", default: false, null: false
    t.integer "name_reports_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "celebrated_level", limit: 2
    t.string "translation_language", limit: 2
    t.index ["display_name_key"], name: "index_users_on_display_name_key", unique: true, where: "display_name_key IS NOT NULL"
    t.index ["kind", "last_seen_at"], name: "index_users_on_kind_and_last_seen_at"
    t.index ["merged_into_id"], name: "index_users_on_merged_into_id"
    t.index ["points_total"], name: "index_users_on_points_total_named", where: "display_name IS NOT NULL"
    t.index ["public_id"], name: "index_users_on_public_id", unique: true
    t.check_constraint "attempts_count >= 0 AND correct_count >= 0 AND points_total >= 0", name: "users_counters_check"
    t.check_constraint "display_name IS NULL OR (length(display_name) >= 2 AND length(display_name) <= 20)", name: "users_display_name_length_check"
    t.check_constraint "kind IN ('guest','registered')", name: "users_kind_check"
    t.check_constraint "level_estimate IS NULL OR level_estimate IN ('A1','A2','B1','B2','C1')", name: "users_level_estimate_check"
    t.check_constraint "role = 'user' OR kind = 'registered'", name: "users_admin_requires_registered_check"
    t.check_constraint "role IN ('user','admin')", name: "users_role_check"
  end

  create_table "word_drills", force: :cascade do |t|
    t.string "public_id", limit: 24, null: false
    t.integer "user_id", null: false
    t.string "status", limit: 12, default: "in_progress", null: false
    t.json "cards", null: false
    t.integer "size", null: false
    t.integer "position", default: 0, null: false
    t.integer "correct_count", default: 0, null: false
    t.integer "learned_before", default: 0, null: false
    t.integer "learned_after"
    t.string "reason", limit: 12
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "kind", limit: 8, default: "ndecl", null: false
    t.index ["public_id"], name: "index_word_drills_on_public_id", unique: true
    t.index ["user_id", "status"], name: "index_word_drills_on_user_id_and_status"
  end

  create_table "word_stats", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "lemma", limit: 80, null: false
    t.integer "attempts", default: 0, null: false
    t.integer "wrong", default: 0, null: false
    t.integer "streak", default: 0, null: false
    t.date "streak_started_on"
    t.date "last_correct_on"
    t.float "ewma_error", default: 0.3, null: false
    t.boolean "last_result"
    t.datetime "last_seen_at"
    t.datetime "due_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "kind", limit: 8, default: "word", null: false
    t.index ["user_id", "kind", "lemma"], name: "index_word_stats_on_user_id_and_kind_and_lemma", unique: true
  end

  add_foreign_key "attempt_rule_contexts", "attempts"
  add_foreign_key "attempt_rule_contexts", "rule_contexts"
  add_foreign_key "attempts", "exercises"
  add_foreign_key "attempts", "session_items"
  add_foreign_key "attempts", "users"
  add_foreign_key "auth_tokens", "users"
  add_foreign_key "error_reports", "exercises"
  add_foreign_key "error_reports", "session_items"
  add_foreign_key "error_reports", "users"
  add_foreign_key "error_reports", "users", column: "reported_user_id"
  add_foreign_key "error_reports", "users", column: "reviewed_by_id"
  add_foreign_key "exercise_rule_contexts", "exercises"
  add_foreign_key "exercise_rule_contexts", "rule_contexts"
  add_foreign_key "exercises", "generation_runs"
  add_foreign_key "exercises", "rule_contexts", column: "primary_rule_context_id"
  add_foreign_key "friend_groups", "users", column: "owner_id"
  add_foreign_key "generation_runs", "rule_contexts"
  add_foreign_key "group_memberships", "friend_groups"
  add_foreign_key "group_memberships", "users"
  add_foreign_key "identities", "users"
  add_foreign_key "learning_sessions", "users"
  add_foreign_key "masteries", "rule_contexts"
  add_foreign_key "masteries", "users"
  add_foreign_key "points_event_topics", "points_events"
  add_foreign_key "points_event_topics", "users"
  add_foreign_key "points_events", "attempts"
  add_foreign_key "points_events", "users"
  add_foreign_key "points_events", "word_drills"
  add_foreign_key "progress_snapshots", "users"
  add_foreign_key "session_items", "exercises"
  add_foreign_key "session_items", "learning_sessions"
  add_foreign_key "session_items", "rule_contexts"
  add_foreign_key "session_items", "users"
  add_foreign_key "solid_queue_batch_executions", "solid_queue_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "user_merges", "users", column: "source_user_id"
  add_foreign_key "user_merges", "users", column: "target_user_id"
  add_foreign_key "users", "users", column: "merged_into_id"
end
