require "test_helper"

# Fehler melden end to end (hide, replacement, quarantine, cap, mastery untouched), the admin review actions and the
# authorization of every admin endpoint.
class ReportAndAdminFlowTest < ActionDispatch::IntegrationTest
  setup { load_playable_pool! }

  def admin = raw_token(:admin)
  def mara = raw_token(:mara)

  def call_api(verb, path, token = nil)
    verb == :get ? api_get(path, token: token) : send("api_#{verb}", path, nil, token: token)
  end

  def started_session_id(token)
    api_get "/api/v1/sessions/current", token: token
    json_body["session"]["id"]
  end

  def report(token, item, category: "wrong_answer", note: nil)
    api_post "/api/v1/items/#{item['id']}/report", { category: category, note: note }.compact, token: token
  end

  test "reporting an answered item hides the sentence for the reporter and never erases the attempt" do
    token = api_guest_token
    item = api_start(token)["item"]
    api_answer(token, item, wrong_same_length(item["exercise"]["id"]))
    user = User.order(:id).last
    attempts, points = user.attempts_count, user.points_total
    report(token, item, note: "Der Satz klingt komisch.")
    assert_response :created
    assert_conforms_to_openapi
    body = json_body
    assert body["hidden_for_you"]
    assert_not body["quarantined"], "one guest alone does not quarantine"
    assert body["message"].present?
    replacement = body["replacement"]
    assert replacement, "AC-60: the learner receives a replacement for the answered, reported exercise"
    assert_equal item["position"] + 1, replacement["item"]["position"]
    assert_not_equal item["exercise"]["id"], replacement["item"]["exercise"]["id"]
    assert_equal SessionItem.find_by!(public_id: item["id"]).rule_context_id, SessionItem.find_by!(public_id: replacement["item"]["id"]).rule_context_id,
                 "same rule-context"
    assert_equal "answered", SessionItem.find_by!(public_id: item["id"]).status, "the attempt and its item stay"
    assert_equal attempts, user.reload.attempts_count
    assert_equal points, user.points_total
    assert Attempt.where(user: user).last.counts_for_mastery? if Attempt.method_defined?(:counts_for_mastery?)

    # "Weiter" leads to the replacement, not to a second newer item
    api_post "/api/v1/sessions/#{started_session_id(token)}/next_item", nil, token: token
    assert_equal replacement["item"]["id"], json_body["item"]["id"]

    # the same user is never served the sentence again
    exercise = exercise_for(item["exercise"]["id"])
    started = api_start(token, abandon: true)
    session_id = started["session"]["id"]
    served = [ started["item"]["exercise"]["id"] ]
    9.times do
      api_post "/api/v1/sessions/#{session_id}/next_item", nil, token: token
      break unless json_body["item"]
      served << json_body["item"]["exercise"]["id"]
      api_answer(token, json_body["item"], "dem")
    end
    assert_not_includes served, exercise.public_id

    # repeat by the same user merges (200)
    report(token, item, category: "unnatural")
    assert_response :success
    assert_equal 2, json_body["report"]["times_reported"]
  end

  test "an unanswered item is replaced by another one of the same rule-context" do
    token = api_guest_token
    item = api_start(token)["item"]
    report(token, item, category: "ambiguous")
    assert_response :created
    assert_conforms_to_openapi
    replacement = json_body["replacement"]
    assert replacement, "unanswered items come with a replacement"
    assert_equal item["position"], replacement["item"]["position"]
    assert_not_equal item["exercise"]["id"], replacement["item"]["exercise"]["id"]
  end

  test "quarantine after two distinct users, or one registered user; then admin reject and approve" do
    a = api_guest_token
    item_a = api_start(a)["item"]
    exercise = exercise_for(item_a["exercise"]["id"])
    report(a, item_a)
    assert_equal "active", exercise.reload.status

    b = api_guest_token
    # force the same sentence into B's first item
    item_b = api_start(b)["item"]
    SessionItem.find_by!(public_id: item_b["id"]).update!(exercise: exercise, rule_context: exercise.primary_rule_context)
    report(b, item_b)
    assert_response :created
    assert json_body["quarantined"]
    assert_equal "flagged", exercise.reload.status

    api_get "/api/v1/admin/reports", token: admin
    assert_response :success
    assert_conforms_to_openapi
    assert_includes json_body["entries"].map { |e| e.dig("exercise", "id") || e["exercise_id"] }, exercise.public_id

    api_get "/api/v1/admin/exercises/#{exercise.public_id}", token: admin
    assert_response :success
    assert_conforms_to_openapi
    api_post "/api/v1/admin/exercises/#{exercise.public_id}/approve", { review_note: "passt" }, token: admin
    assert_response :success
    assert_conforms_to_openapi
    assert_equal "active", exercise.reload.status

    api_post "/api/v1/admin/exercises/#{exercise.public_id}/reject", {}, token: admin
    assert_api_error 409, "not_flagged"
  end

  test "admin reject: the sentence leaves the pool and the queue; attempts stay, mastery is rebuilt" do
    token = api_guest_token
    item = api_start(token)["item"]
    api_answer(token, item, wrong_same_length(item["exercise"]["id"]))
    exercise = exercise_for(item["exercise"]["id"])
    user = User.order(:id).last
    registered = mara
    mitem = api_start(registered)["item"]
    SessionItem.find_by!(public_id: mitem["id"]).update!(exercise: exercise, rule_context: exercise.primary_rule_context)
    report(registered, mitem)
    assert_equal "flagged", exercise.reload.status
    assert_enqueued_with(job: Content::RebuildMasteryJob) do
      api_post "/api/v1/admin/exercises/#{exercise.public_id}/reject", { review_note: "falsch" }, token: admin
    end
    assert_response :success
    assert_conforms_to_openapi
    assert_equal "retired", exercise.reload.status
    assert_equal 1, Attempt.where(user: user).count, "attempts stay recorded"
    api_get "/api/v1/admin/reports", token: admin
    assert_empty json_body["entries"].select { |e| (e.dig("exercise", "id") || e["exercise_id"]) == exercise.public_id }
  end

  test "one report from a registered user quarantines at once" do
    item = api_start(mara)["item"]
    exercise = exercise_for(item["exercise"]["id"])
    report(mara, item)
    assert json_body["quarantined"]
    assert_equal "flagged", exercise.reload.status
  end

  test "the daily cap: after 20 counted exclusions further reports are stored but neither hide nor quarantine" do
    noon = Time.use_zone("Europe/Berlin") { Time.zone.now.change(hour: 12) }
    token = api_guest_token
    user = User.order(:id).last
    started = api_start(token)
    session_id = started["session"]["id"]
    item = started["item"]
    results = []
    travel_to(noon) do
      20.times do |i|
        report(token, item, category: "other")
        assert_response :created, "report #{i + 1}"
        assert json_body["hidden_for_you"]
        results << json_body
        item = json_body.dig("replacement", "item") || begin
          api_post "/api/v1/sessions/#{session_id}/next_item", nil, token: token
          json_body["item"]
        end
      end
    end
    travel_to(noon + 90.minutes) do
      report(token, item, category: "other")
      assert_response :created
      assert_not json_body["hidden_for_you"], "over the cap nothing is hidden"
      assert_not json_body["quarantined"]
    end
    assert_equal 20, ErrorReport.where(user: user, counted: true).count
    assert_equal 21, ErrorReport.where(user: user).count
  end

  test "report validation: unknown category, long note, foreign item" do
    token = api_guest_token
    item = api_start(token)["item"]
    report(token, item, category: "bogus")
    assert_api_error 422, "validation_failed"
    report(token, item, note: "x" * 501)
    assert_api_error 422, "validation_failed"
    report(api_guest_token, item)
    assert_api_error 404, "not_found"
  end

  test "every admin endpoint: anonymous 401, guest and normal user 403, admin allowed" do
    exercise = Exercise.status_active.first
    endpoints = [
      [ :get, "/api/v1/admin/reports" ], [ :get, "/api/v1/admin/exercises/#{exercise.public_id}" ],
      [ :post, "/api/v1/admin/exercises/#{exercise.public_id}/approve" ], [ :post, "/api/v1/admin/exercises/#{exercise.public_id}/reject" ],
      [ :post, "/api/v1/admin/topup" ], [ :get, "/api/v1/admin/pool" ], [ :get, "/api/v1/admin/generation_runs" ],
      [ :patch, "/api/v1/admin/users/#{User.find_by!(display_name: 'Mara').public_id}" ]
    ]
    endpoints.each do |verb, path|
      call_api(verb, path)
      assert_api_error 401, "unauthenticated"
      [ raw_token(:guest_new), raw_token(:tom), mara ].each do |token|
        call_api(verb, path, token)
        assert_api_error 403, "forbidden"
      end
      call_api(verb, path, admin)
      assert_includes [ 200, 202, 204, 409, 422 ], response.status, "#{verb} #{path} as admin (409/422 = authorized, input rejected)"
      assert_conforms_to_openapi
    end
  end

  test "top-up from the admin enqueues a job and reports the budget; the mock provider fills the pool" do
    rc = RuleContext.find_by!(code: exercise_for(Exercise.status_active.first.public_id).primary_rule_context.code)
    assert_enqueued_with(job: Content::TopUpJob) do
      api_post "/api/v1/admin/topup", { rc_code: rc.code, count: 8, provider: "mock" }, token: admin
    end
    assert_response :accepted
    assert_conforms_to_openapi
    assert json_body["enqueued"].positive?
    api_get "/api/v1/admin/pool", token: admin
    assert_conforms_to_openapi
    api_get "/api/v1/admin/generation_runs", token: admin
    assert_conforms_to_openapi
  end
end
