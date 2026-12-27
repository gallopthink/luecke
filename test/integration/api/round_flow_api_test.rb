require "test_helper"

# The same MUST flows as the HTML round tests, through /api/v1 with a bearer token, validated against docs/openapi.yaml.
class RoundFlowApiTest < ActionDispatch::IntegrationTest
  setup { load_playable_pool! }

  test "a guest plays a 10-exercise round with a bearer token, then reads the recap, progress and mastery" do
    token = api_guest_token
    session_id, feedbacks = play_round_api(token)
    assert_equal 10, feedbacks.size
    assert feedbacks.all? { |f| f["correct"] && f["verdict"] == "correct" }
    assert feedbacks.last["session_complete"]
    assert_equal 10, feedbacks.last["progress"]["answered"]

    api_post "/api/v1/sessions/#{session_id}/next_item", nil, token: token
    assert_api_error 409, "session_completed"

    api_get "/api/v1/sessions/#{session_id}/recap", token: token
    assert_response :success
    assert_conforms_to_openapi
    recap = json_body
    assert_equal 10, recap["correct"]
    assert recap["perfect"]
    assert_empty recap["mistakes"]
    assert recap["points_earned"].positive?

    api_get "/api/v1/me/progress", token: token
    assert_response :success
    assert_conforms_to_openapi
    assert_equal 1, json_body["sessions_completed"]

    api_get "/api/v1/me/mastery", token: token
    assert_response :success
    assert_conforms_to_openapi
    assert json_body["topics"].any?

    api_get "/api/v1/sessions/current", token: token
    assert_conforms_to_openapi
  end

  test "five rounds in a row" do
    token = api_guest_token
    5.times { play_round_api(token) }
    assert_equal 50, User.order(:id).last.attempts_count
  end

  test "an anonymous call to a session endpoint is 401, a foreign item is 404" do
    api_post "/api/v1/sessions"
    assert_api_error 401, "unauthenticated"
    a = api_guest_token
    item = api_start(a)["item"]
    b = api_guest_token
    api_answer(b, item, "dem")
    assert_api_error 404, "not_found"
  end

  test "wrong answers produce the diff, a German note and rule cards (AC-28/29)" do
    token = api_guest_token
    started = api_start(token)
    item = started["item"]
    api_answer(token, item, wrong_same_length(item["exercise"]["id"]))
    assert_response :success
    assert_conforms_to_openapi
    fb = json_body
    assert_equal "incorrect", fb["verdict"]
    assert_not fb["correct"]
    assert fb["note"].present?
    assert fb["show_rule_cards"]
    assert fb["rule_cards"].any?
    assert fb["diff"].any? { |d| d["status"] == "wrong" }
    assert_equal 0, fb["points"]["awarded"] if fb["points"].key?("awarded")
    assert_equal exercise_for(item["exercise"]["id"]).answers.first, fb["answer"]["expected"]
  end

  test "an empty answer is 422 empty_answer and records nothing" do
    token = api_guest_token
    item = api_start(token)["item"]
    assert_no_difference "Attempt.count" do
      api_answer(token, item, "  ")
    end
    assert_api_error 422, "empty_answer"
  end

  test "AC-75: ss for ß is correct_transliterated without the ß bonus; ß typed earns it" do
    load_playable_pool!(extra: [ "seed.0208" ])
    exercise = Exercise.status_active.detect { |e| e.answers.first.include?("ß") }
    token = api_guest_token
    started = api_start(token)
    session_id = started["session"]["id"]
    item = started["item"]
    SessionItem.find_by!(public_id: item["id"]).update!(exercise: exercise, rule_context: exercise.primary_rule_context)
    api_answer(token, item, exercise.answers.first.gsub("ß", "ss"))
    assert_response :success
    assert_conforms_to_openapi
    assert_equal "correct_transliterated", json_body["verdict"]
    assert json_body["correct"]
    assert_equal 0, json_body["points_breakdown"]["bonus"]
    assert json_body["spelling_note"].present?
    base = json_body["points_breakdown"]["awarded"]

    api_post "/api/v1/sessions/#{session_id}/next_item", nil, token: token
    item = json_body["item"]
    SessionItem.find_by!(public_id: item["id"]).update!(exercise: exercise, rule_context: exercise.primary_rule_context)
    api_answer(token, item, exercise.answers.first)
    assert_equal "correct", json_body["verdict"]
    assert_equal base, json_body["points_breakdown"]["awarded"], "no extra point for ß (owner, 2026-12-20)"
  end

  test "AC-49: a repeat with the same client_attempt_id replays the stored feedback; another id is 409 already_answered" do
    token = api_guest_token
    item = api_start(token)["item"]
    text = expected_answer(item["exercise"]["id"])
    id = SecureRandom.uuid
    api_answer(token, item, text, attempt_id: id)
    first = json_body
    assert_no_difference [ "Attempt.count", "PointsEvent.count" ] do
      api_answer(token, item, text, attempt_id: id)
    end
    assert_response :success
    assert_equal first.except("replayed"), json_body.except("replayed")
    assert json_body["replayed"]
    api_answer(token, item, text)
    error = assert_api_error 409, "already_answered"
    assert error["details"]["feedback"].present?
  end

  test "an answer over 200 characters and a bad client_attempt_id are validation errors" do
    token = api_guest_token
    item = api_start(token)["item"]
    api_answer(token, item, "a" * 201)
    assert_api_error 422, "validation_failed"
    api_answer(token, item, "dem", attempt_id: "x")
    assert_api_error 422, "validation_failed"
  end

  test "POST /sessions twice: 409 session_in_progress with the id, abandon_current starts anew" do
    token = api_guest_token
    first = api_start(token)["session"]["id"]
    api_post "/api/v1/sessions", nil, token: token
    error = assert_api_error 409, "session_in_progress"
    assert_equal first, error["details"]["session_id"]
    second = api_start(token, abandon: true)["session"]["id"]
    assert_not_equal first, second
    api_get "/api/v1/sessions/#{first}", token: token
    assert_equal "abandoned", json_body["session"]["status"]
  end

  test "next_item is idempotent: the same item with the same chip order" do
    token = api_guest_token
    started = api_start(token)
    api_post "/api/v1/sessions/#{started['session']['id']}/next_item", nil, token: token
    assert_equal started["item"], json_body["item"]
  end

  test "topics and rule cards (public, cacheable, German)" do
    api_get "/api/v1/topics", token: api_guest_token
    assert_response :success
    assert_conforms_to_openapi
    api_get "/api/v1/rule_cards"
    assert_response :success
    assert_conforms_to_openapi
    code = json_body["rule_cards"].first["code"] rescue json_body["items"].first["code"]
    api_get "/api/v1/rule_cards/#{code}"
    assert_response :success
    assert_conforms_to_openapi
    etag = response.headers["ETag"]
    assert etag.present?
    get "/api/v1/rule_cards/#{code}", headers: api_headers.merge("If-None-Match" => etag)
    assert_response :not_modified
  end

  test "D-11: control characters (NUL...) and non-string answers are 422, never 500" do
    load_playable_pool!
    token = api_guest_token
    item = api_start(token)["item"]
    [ "a\u0000b", "\u0001", "ab\u007Fc", "x\u0085" ].each do |bad|
      assert_no_difference "Attempt.count" do
        api_answer(token, item, bad)
      end
      assert_api_error 422, "validation_failed"
    end
    api_post "/api/v1/items/#{item['id']}/answer", { answer: [ "dem" ], client_attempt_id: SecureRandom.uuid }, token: token
    assert_api_error 422, "empty_answer"
    api_post "/api/v1/items/#{item['id']}/answer", { answer: { a: 1 }, client_attempt_id: SecureRandom.uuid }, token: token
    assert_api_error 422, "empty_answer"
    # tab and newline are whitespace, not control input
    api_answer(token, item, "#{expected_answer(item['exercise']['id'])}\n")
    assert_response :success
  end
end
