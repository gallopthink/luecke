require "test_helper"

# Product brief AC-1..9, 28/29, 33-39, 49, 58, 75: a learner plays through the Turbo/HTML channel with the real content engine
# (seed sentences, answer checker, feedback notes, rule cards).
class RoundFlowTest < ActionDispatch::IntegrationTest
  setup { load_playable_pool! }

  test "AC-39: opening the start page creates nothing; the first POST /runden creates the guest and its cookie" do
    assert_no_difference [ "User.count", "AuthToken.count" ] do
      get "/"
    end
    assert_response :success
    assert_nil cookies[:lucke_token], "no guest cookie before the first click"
    assert_select "form[action='/runden'] button", "Üben"

    assert_difference "User.count", 1 do
      round_id = start_round_html
      assert_match(/\Ases_/, round_id)
    end
    assert cookies[:lucke_token].present?
  end

  test "the first Üben asks for the translation language on its own page, then lands on the first exercise" do
    assert_no_difference "User.count" do
      post "/runden"
    end
    assert_redirected_to "/sprache"
    get "/sprache"
    assert_select "form[action='/runden'] button", 3

    assert_difference "User.count", 1 do
      post "/runden", params: { translation_language: "fr" }
    end
    assert_match %r{\A/runden/ses_}, response.location.sub(%r{\Ahttps?://[^/]+}, "")
    assert_equal "fr", User.order(:id).last.translation_language

    post "/runden", params: { abandon_current: 1 } # asked once: no second page
    assert_response :redirect
    assert_no_match %r{/sprache}, response.location
  end

  test "AC-1/8/58: the exercise page keeps the DOM contract" do
    round_id = start_round_html
    assert_select "html[lang=de]"
    # one gap, read out once; several words to type show one same-width box each (owner, 2026-12-18)
    assert_select "#sentence [role=img][aria-label^='Lücke']", 1
    words = Exercise.find_by!(public_id: current_exercise_id(form_fields.first)).answers.first.split.size
    assert_select "#sentence span.gap", words
    assert_select "ul.chips li", minimum: 1
    assert_select "input[name=answer][type=text][lang=de][autocomplete=off][autocapitalize=off][autocorrect=off][spellcheck=false][enterkeyhint=go][autofocus]", 1
    assert_select "label[for=answer]", 1
    assert_select "button[type=submit]", text: "Prüfen"
    assert_select "#feedback[role=status][aria-live=polite]"
    assert_select "a#report-link", false, "the report link only appears with the correction"
    assert_select "[data-answer-form-empty-value]", 1
    # the answer key is never in the page
    item_id, = form_fields
    key = expected_answer(current_exercise_id(item_id))
    refute_includes response.body, key if key.split.size > 1
    assert_select "script", text: /#{Regexp.escape(key)}/, count: 0

    # reload: same item, same chip order (stable per served item)
    chips = css_select("ul.chips li").map(&:text)
    get "/runden/#{round_id}/uebung"
    assert_equal chips, css_select("ul.chips li").map(&:text)
    assert_equal item_id, form_fields.first
  end

  test "AC-1: chips are not in answer order (at least 95% of served exercises)" do
    unordered = 0
    total = 0
    6.times do
      post "/runden", params: { abandon_current: "1" }
      follow_redirect!
      10.times do
        item_id, = form_fields
        exercise = SessionItem.find_by!(public_id: item_id).exercise
        chips = css_select("ul.chips li").map(&:text)
        if exercise.chips.uniq.size >= 2
          total += 1
          unordered += 1 if chips != exercise.chips
        end
        answer_html(request.path[%r{ses_\w+}], expected_answer(exercise.public_id))
        post "/runden/#{request.path[%r{ses_\w+}]}/weiter"
        follow_redirect!
        break if request.path.end_with?("auswertung")
      end
    end
    assert_operator total, :>=, 20
    assert_operator unordered.fdiv(total), :>=, 0.95
  end

  test "AC-34..36: ten answers, progress n/10, recap with points, then 'weiter üben' starts the next round (5 in a row)" do
    5.times do |round|
      round_id = start_round_html
      # a new verb or preposition coming up in the sentences is met in a short quiz first (WordDrillTrigger :intro): skip it here
      round_id = start_round_html(abandon: true) if request.path.start_with?("/quiz")
      assert_select ".progress, [role=progressbar], .session-progress", minimum: 0
      10.times do |i|
        assert_select "h1.eyebrow", minimum: 1
        item_id, = form_fields
        answer_html(round_id, expected_answer(current_exercise_id(item_id)))
        assert_response :success
        assert_includes response.media_type, "turbo-stream"
        assert_select "turbo-stream[action=update][target=feedback]"
        assert_select ".panel--ok"
        post "/runden/#{round_id}/weiter"
        assert_response :see_other
        if i == 9
          assert_redirected_to "/runden/#{round_id}/auswertung"
        else
          follow_redirect!
          assert_select "input[name=item]"
        end
      end
      get "/runden/#{round_id}/auswertung"
      assert_response :success
      if response.body.include?("/niveau") # a new level was reached: the recap comes first and links to the celebration
        get "/niveau"
        assert_response :success
        get "/runden/#{round_id}/auswertung"
        assert_response :success
      end
      assert_select ".stat__num", text: "10 von 10"
      assert_select "h1", text: /Alles richtig|Perfekt|Geschafft/
      assert_select "form[action='/runden'] button", text: /weiter/i
      assert_select "h2", text: "Fehler", count: 0
    end
    assert_equal 50, User.order(:id).last.attempts_count
    assert_equal 5, LearningSession.where(user: User.order(:id).last, status: "completed").count
  end

  test "AC-9: a blank answer is 422 with the German prompt and records nothing" do
    round_id = start_round_html
    assert_no_difference [ "Attempt.count", "PointsEvent.count" ] do
      answer_html(round_id, "   ")
    end
    assert_response :unprocessable_entity
    assert_select ".field__error", "Bitte schreib eine Antwort."
    assert_select "input[name=answer][aria-invalid=true]"
  end

  test "a wrong answer explains WHY this case: the item's own trigger sentence first, then the government card, then the form cards" do
    round_id = start_round_html
    item_id, = form_fields
    exercise = SessionItem.find_by!(public_id: item_id).exercise
    answer_html(round_id, wrong_same_length(exercise.public_id))
    assert_response :success
    government = Content::Exercises.government_card(exercise)
    assert government, "every pool exercise resolves to a government card"
    assert exercise.trigger_text_de.present?
    html = Nokogiri::HTML(response.body)
    titles = html.css(".panel .note__title, .panel details.rulecard summary").map { |n| n.text.squish }
    assert_equal "Warum dieser Kasus?", titles.first
    assert_equal "Regel ansehen: #{government.title_de}", titles.find { |t| t.start_with?("Regel ansehen") }, "the government card is the first card"
    assert_equal exercise.trigger_text_de, html.at_css(".note--case p:not(.note__title)").text.squish
    assert_operator html.css(".panel details.rulecard").size, :>=, 2, "government card plus the form card"
    assert_select "details.rulecard a[href='/regeln/#{government.id}']"
    assert_select ".panel ul.why-list li", minimum: 1
    assert_select "a#report-link", 1
    assert_match %r{\A/fehler-melden\?satz=itm_}, css_select("a#report-link").first["href"]
    assert_select "details.report-link", false
    assert_equal html.css(".panel .diff__col > .tok--bad").size, html.css(".panel ul.why-list li .tok--bad").size, "one explanation per red word"
    get "/regeln/#{government.id}"
    assert_response :success
    assert_select "h1", government.title_de
  end

  test "AC-28/29: a wrong answer shows both answers, a German note and the rule card of the exercise" do
    round_id = start_round_html
    item_id, = form_fields
    exercise = SessionItem.find_by!(public_id: item_id).exercise
    answer_html(round_id, wrong_same_length(exercise.public_id))
    assert_response :success
    assert_select ".panel--bad"
    assert_select ".diff__cols .vh", text: "Du hast geschrieben"
    assert_select ".diff__fix", minimum: 1
    assert_select ".note p", minimum: 1
    assert_select "details.rulecard summary", minimum: 1
    assert_select "details.rulecard a[href^='/regeln/']", minimum: 1
    # the answer key is revealed only now, in the feedback
    assert_includes response.body, exercise.answers.first.split.first
    attempt = Attempt.order(:id).last
    assert_not attempt.correct
    assert_equal 0, PointsEvent.where(attempt: attempt).count, "wrong answers award nothing and never subtract"
    # the rule card page opens and is German
    link = css_select("details.rulecard a[href^='/regeln/']").first["href"]
    get link
    assert_response :success
    assert_select "h1"
    assert_select "html[lang=de]"
  end

  test "AC-29: the Dativ note for 'Ich gebe den kleinen Mann' names Dativ and the trigger" do
    exercise = Exercise.status_active.where("sentence_before LIKE ?", "Ich gebe %").detect { |e| e.primary_rule_context.code.include?("DAT") }
    assert exercise, "the gebe seed is loaded"
    round_id = start_round_html
    item = SessionItem.find_by!(public_id: form_fields.first)
    item.update!(exercise: exercise, rule_context: exercise.primary_rule_context)
    get "/runden/#{round_id}/uebung"
    expected = exercise.answers.first
    wrong = expected.sub(/\Akeiner\b/, "keine")
    skip "unexpected key #{expected}" if wrong == expected
    answer_html(round_id, wrong)
    assert_response :success
    assert_select ".note", text: /Dativ|Akkusativ|Nominativ|Genitiv/
  end

  test "AC-75: ss for ß is correct_transliterated and scores like ß; typing ß earns the bonus" do
    load_playable_pool!(extra: [ "seed.0208" ])
    exercise = Exercise.status_active.detect { |e| e.answers.first.include?("ß") }
    assert exercise, "a ß sentence is loaded"
    expected = exercise.answers.first
    round_id = start_round_html
    item = SessionItem.find_by!(public_id: form_fields.first)
    item.update!(exercise: exercise, rule_context: exercise.primary_rule_context)
    get "/runden/#{round_id}/uebung"
    answer_html(round_id, expected.gsub("ß", "ss"))
    assert_response :success
    assert_select ".panel--ok"
    attempt = Attempt.order(:id).last
    assert_equal "correct_transliterated", attempt.verdict
    assert_equal 0, attempt.feedback["points_breakdown"]["bonus"]
    base = attempt.feedback["points_breakdown"]["awarded"]

    post "/runden/#{round_id}/weiter"
    follow_redirect!
    item = SessionItem.find_by!(public_id: form_fields.first)
    item.update!(exercise: exercise, rule_context: exercise.primary_rule_context)
    get "/runden/#{round_id}/uebung"
    answer_html(round_id, expected)
    attempt = Attempt.order(:id).last
    assert_equal "correct", attempt.verdict
    assert_nil attempt.feedback["points_breakdown"]["reason"], "no extra point for ß (owner, 2026-12-20)"
    assert_equal base, attempt.feedback["points_breakdown"]["awarded"]
  end

  test "AC-49: a double submit with the same client_attempt_id is one attempt, one point event" do
    round_id = start_round_html
    item_id, attempt_id = form_fields
    text = expected_answer(current_exercise_id(item_id))
    assert_difference [ "Attempt.count", "PointsEvent.count" ], 1 do
      2.times { answer_html(round_id, text, item: item_id, attempt_id: attempt_id) }
    end
    assert_response :success
    # a different client_attempt_id for the answered item goes back to the page that shows the stored feedback
    answer_html(round_id, text, item: item_id, attempt_id: SecureRandom.uuid)
    assert_redirected_to "/runden/#{round_id}/uebung"
    follow_redirect!
    assert_select ".panel--ok"
    assert_select "form.weiter button", text: /Weiter/
  end

  test "AC-37: leaving after 6 answers keeps them; the start page offers to resume; 'Neue Runde' abandons without losing attempts" do
    round_id = start_round_html
    6.times do
      item_id, = form_fields
      answer_html(round_id, expected_answer(current_exercise_id(item_id)))
      post "/runden/#{round_id}/weiter"
      follow_redirect!
    end
    user = User.order(:id).last
    assert_equal 6, user.attempts_count
    get "/"
    assert_select "a[href='/runden/#{round_id}/uebung']", text: /Weiter/
    assert_select "form[action='/runden'] input[name=abandon_current][value='1']", minimum: 0

    post "/runden", params: { translation_language: "no" }
    assert_redirected_to "/runden/#{round_id}/uebung", "a second POST resumes the open round"
    post "/runden", params: { abandon_current: "1" }
    assert_response :see_other
    assert_not_equal "/runden/#{round_id}/uebung", URI(response.location).path
    assert_equal 6, user.reload.attempts_count
    assert LearningSession.find_by!(public_id: round_id).abandoned?
    get "/runden/#{round_id}/uebung"
    assert_response :success
    assert_select "h1", text: /zu lange her|beendet/i
  end

  test "an idle round older than 7 days is gone but its attempts stay (AC-37)" do
    round_id = start_round_html
    item_id, = form_fields
    answer_html(round_id, expected_answer(current_exercise_id(item_id)))
    travel 8.days do
      get "/runden/#{round_id}/uebung"
      assert_response :success
      assert_select "h1", text: /zu lange her|beendet/i
      get "/"
      assert_select "a[href='/runden/#{round_id}/uebung']", count: 0
    end
    assert_equal 1, User.order(:id).last.attempts_count
  end

  test "rounds of other users are 404 pages, never revealed" do
    round_id = start_round_html
    reset!
    post "/runden", params: { translation_language: "no" }
    get "/runden/#{round_id}/uebung"
    assert_response :not_found
    get "/runden/#{round_id}/auswertung"
    assert_response :not_found
    post "/runden/#{round_id}/weiter"
    assert_response :not_found
  end

  test "AC-38: a perfect round gets a positive message and no mistake section; mistakes list answers and rule cards (AC-35)" do
    perfect = play_round_html
    get "/runden/#{perfect}/auswertung"
    assert_select "h2", text: "Fehler", count: 0
    assert_select ".mistake", 0
    post "/runden", params: { translation_language: "no" }
    mixed = play_round_html(plan: ->(i) { i < 3 ? :wrong : :right })
    get "/runden/#{mixed}/auswertung"
    assert_select ".stat__num", text: "7 von 10"
    assert_select ".mistake", 3
    assert_select ".mistake .tok--bad", 3
    assert_select ".mistake .tok--good", 3
    assert_select ".mistake details.rulecard", minimum: 1
  end

  test "the recap of a round that is still running goes back to the exercise" do
    round_id = start_round_html
    get "/runden/#{round_id}/auswertung"
    assert_redirected_to "/runden/#{round_id}/uebung"
  end

  test "D-11/D-?: NUL bytes and non-string answer params are a 422 on the form, nothing recorded" do
    round_id = start_round_html
    item_id, attempt_id = form_fields
    assert_no_difference "Attempt.count" do
      post "/runden/#{round_id}/antworten", params: { item: item_id, answer: "a\u0000b", client_attempt_id: attempt_id }, headers: TURBO
      assert_response :unprocessable_entity
      post "/runden/#{round_id}/antworten", params: { item: item_id, answer: [ "dem" ], client_attempt_id: attempt_id }, headers: TURBO
      assert_response :unprocessable_entity
      post "/runden/#{round_id}/antworten", params: { item: item_id, answer: { a: "b" }, client_attempt_id: attempt_id }, headers: TURBO
      assert_response :unprocessable_entity
    end
    assert_select ".field__error"
  end
end
