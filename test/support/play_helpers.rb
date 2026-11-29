# Helpers for the end-to-end play tests: a real (seed-bank) sentence pool in the test database and shortcuts to answer
# served items correctly or wrongly through the HTML (Turbo) flow or the JSON API.
module PlayHelpers
  TURBO = { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }.freeze

  # Rule-contexts + the first `take` seed sentences (about 1 s). The fixtures' own sentences stay in the pool.
  def load_playable_pool!(take: 150, extra: [])
    load_seed_subset!(take: take, extra: extra)
    Learning::CatalogCache.reset!
  end

  def exercise_for(public_id) = Exercise.find_by!(public_id: public_id)

  def expected_answer(exercise_public_id) = exercise_for(exercise_public_id).answers.first

  # A string that is certainly wrong for any gap: no valid form, no typo of one.
  WRONG = "zzzz".freeze

  # A wrong answer with the same number of words, so the checker blames the slot rather than the word count.
  def wrong_same_length(exercise_public_id)
    exercise_for(exercise_public_id).answers.first.split.map { "zzz" }.join(" ")
  end

  # ---- HTML ---------------------------------------------------------------------------------------------------------

  def start_round_html(abandon: false)
    post "/runden", params: abandon ? { abandon_current: "1" } : { translation_language: "no" }
    assert_response :see_other
    follow_redirect!
    assert_response :success
    round_id_from(request.path)
  end

  def round_id_from(path) = path[%r{/runden/(ses_\w+)}, 1]

  # [item_id, client_attempt_id] of the form on the current exercise page.
  def form_fields
    [ css_select("input[name=item]").first["value"], css_select("input[name=client_attempt_id]").first["value"] ]
  end

  def answer_html(round_id, text, item: nil, attempt_id: nil)
    form_item, form_attempt = form_fields unless item
    post "/runden/#{round_id}/antworten", params: { item: item || form_item, answer: text, client_attempt_id: attempt_id || form_attempt }, headers: TURBO
  end

  # Item payload of the exercise page: the item id and the exercise id inferred from the stored session item.
  def current_exercise_id(item_id) = SessionItem.find_by!(public_id: item_id).exercise.public_id

  # Plays one full round in HTML. `plan` is a proc (index) -> :right | :wrong. Returns [round_id, answers].
  def play_round_html(plan: ->(_i) { :right })
    round_id = start_round_html
    10.times do |i|
      item_id, = form_fields
      text = plan.call(i) == :right ? expected_answer(current_exercise_id(item_id)) : wrong_same_length(current_exercise_id(item_id))
      answer_html(round_id, text)
      assert_response :success, "answer #{i + 1}"
      post "/runden/#{round_id}/weiter"
      assert_response :see_other
      follow_redirect!
    end
    round_id
  end

  # ---- API ---------------------------------------------------------------------------------------------------------

  def api_guest_token
    api_post "/api/v1/auth/guest"
    assert_response :created
    json_body["token"]
  end

  def api_start(token, abandon: false)
    api_post "/api/v1/sessions", (abandon ? { abandon_current: true } : nil), token: token
    assert_response :created
    assert_conforms_to_openapi
    json_body
  end

  def api_answer(token, item, text, attempt_id: SecureRandom.uuid)
    api_post "/api/v1/items/#{item['id']}/answer", { answer: text, client_attempt_id: attempt_id, time_ms: 1200 }, token: token
  end

  # Plays a whole round through the API. Returns [session_id, [feedback...]].
  def play_round_api(token, plan: ->(_i) { :right })
    started = api_start(token)
    session_id = started["session"]["id"]
    item = started["item"]
    feedbacks = []
    10.times do |i|
      key = exercise_for(item["exercise"]["id"]).answers.first
      text = plan.call(i) == :right ? key : wrong_same_length(item["exercise"]["id"])
      api_answer(token, item, text)
      assert_response :success
      assert_conforms_to_openapi
      feedbacks << json_body
      break if json_body["session_complete"]

      api_post "/api/v1/sessions/#{session_id}/next_item", nil, token: token
      assert_response :success
      assert_conforms_to_openapi
      item = json_body["item"]
    end
    [ session_id, feedbacks ]
  end
end

class ActionDispatch::IntegrationTest
  include PlayHelpers
end
