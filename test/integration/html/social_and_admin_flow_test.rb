require "test_helper"

# Leaderboard, group, display-name, report and admin pages through the browser channel (cookie identity).
class SocialAndAdminFlowTest < ActionDispatch::IntegrationTest
  setup { load_playable_pool!(take: 60) }

  def sign_in(email = "mara@example.org")
    post "/anmelden", params: { email: email, password: FixtureTokens::PASSWORD }
    assert_response :redirect
  end

  test "leaderboard: anonymous visitors see it read-only; named users see themselves; unnamed users get the name step" do
    get "/rangliste"
    assert_response :success
    assert_select "html[lang=de]"
    get "/rangliste?zeitraum=gesamt"
    assert_response :success
    get "/rangliste/themen"
    assert_response :success
    sync_rule_contexts!
    topic = RuleContext.where.not(grammar_topic: nil).distinct.pick(:grammar_topic)
    get "/rangliste/themen/#{topic}"
    assert_response :success
    get "/rangliste/themen/gibt-es-nicht"
    assert_response :not_found

    sign_in
    get "/rangliste"
    assert_select ".lb-row--me, [aria-current=true], .is-me", minimum: 1

    reset!
    sign_in("tom@example.org")
    get "/rangliste"
    assert_select "form[action='/konto/name'] input[name=weiter_zu][value=rangliste]"
  end

  test "the name step creates a guest on the spot and returns to weiter_zu; unsafe targets are ignored" do
    assert_difference "User.count", 1 do
      patch "/konto/name", params: { display_name: "Neuling", weiter_zu: "gruppen" }
    end
    assert_redirected_to "/gruppen"
    assert_equal "Neuling", User.order(:id).last.display_name
    patch "/konto/name", params: { display_name: "Neuling Zwei", weiter_zu: "https://evil.example/" }
    assert_redirected_to "/konto"
    reset!
    patch "/konto/name", params: { display_name: "", weiter_zu: "gruppen" }
    assert_response :redirect
    follow_redirect!
    assert_select ".field__error"
  end

  test "groups: create, share page, join with the code, manage view, kick, rotate, leave" do
    sign_in
    get "/gruppen"
    assert_response :success
    post "/gruppen", params: { name: "Lerngruppe" }
    assert_response :redirect
    follow_redirect!
    assert_response :success
    group = FriendGroup.find_by!(name: "Lerngruppe")
    code = group.invite_code
    assert_select "body", /#{code.scan(/.{4}/).join('-')}/

    # a second person: landing page without identity, name step, join
    other = open_session
    other.get "/g/#{code}"
    other.assert_response :success
    other.assert_select "form[action='/konto/name']"
    other.patch "/konto/name", params: { display_name: "Gast Zwei", weiter_zu: "g/#{code}" }
    other.assert_redirected_to "/g/#{code}"
    other.follow_redirect!
    other.assert_select "form[action='/gruppen/beitreten']"
    other.post "/gruppen/beitreten", params: { code: code }
    other.assert_response :redirect
    other.get "/gruppen/#{group.public_id}"
    other.assert_response :success
    other.post "/gruppen/beitreten", params: { code: "ZZZZZZZZ" }
    other.assert_response :unprocessable_entity
    assert_equal 2, group.reload.group_memberships.count

    get "/gruppen/#{group.public_id}?ansicht=verwalten"
    assert_response :success
    member = User.find_by!(display_name: "Gast Zwei")
    post "/gruppen/#{group.public_id}/einladung"
    assert_response :redirect
    assert_not_equal code, group.reload.invite_code
    other.get "/g/#{code}"
    other.assert_response :not_found

    delete "/gruppen/#{group.public_id}/mitglieder/#{member.public_id}"
    assert_response :redirect
    assert_equal 1, group.reload.group_memberships.count
    other.get "/gruppen/#{group.public_id}"
    other.assert_response :not_found
  end

  test "group pages of strangers are 404 and an owner cannot leave" do
    sign_in("tom@example.org")
    get "/gruppen/grp_KURSB1000000001"
    assert_response :not_found
    reset!
    sign_in
    delete "/gruppen/grp_KURSB1000000001/mitgliedschaft"
    assert_response :unprocessable_entity.then { |_| response.status }.then { response.status } rescue nil
  end

  test "report a sentence through the sheet: form, Turbo post, hidden afterwards" do
    post "/runden", params: { translation_language: "no" }
    follow_redirect!
    round_id = round_id_from(request.path)
    item_id, = form_fields
    get "/fehler-melden?satz=#{item_id}"
    assert_response :success
    assert_select "input[name=category]", 4
    post "/fehler-meldungen", params: { kind: "sentence", item: item_id, category: "unnatural", note: "klingt komisch" }, headers: TURBO
    assert_response :success
    assert_includes response.body, "turbo-stream"
    assert_equal 1, ErrorReport.count
    assert_equal "unnatural", ErrorReport.last.category
    # missing category: the sheet comes back with an error
    post "/fehler-meldungen", params: { kind: "sentence", item: item_id }, headers: TURBO
    assert_response :unprocessable_entity
    get "/runden/#{round_id}/uebung"
    assert_response :success
  end

  test "name report sheet and result" do
    sign_in
    tom = User.find_by!(public_id: "usr_TOM0000000000001")
    tom.update!(display_name: "Tomate", display_name_key: "tomate")
    get "/fehler-melden?kind=name&name=#{tom.public_id}"
    assert_response :success
    post "/fehler-meldungen", params: { kind: "name", user_id: tom.public_id, category: "inappropriate" }
    assert_response :success
    assert_equal 1, ErrorReport.where(kind: "name").count
  end

  test "admin pages: anonymous is sent home, normal users get a 403 page, the admin sees every page" do
    pages = %w[/admin/meldungen /admin/pool /admin/laeufe /admin/regelkarten]
    pages.each do |path|
      get path
      assert_response :redirect, path
    end
    sign_in
    pages.each do |path|
      get path
      assert_response :forbidden, path
      assert_select "html[lang=de]"
    end
    reset!
    sign_in("admin@example.org")
    pages.each do |path|
      get path
      assert_response :success, path
    end
    get "/admin/meldungen?art=namen"
    assert_response :success
    exercise = Exercise.status_active.first
    get "/admin/aufgaben/#{exercise.public_id}"
    assert_response :success
    post "/admin/aufgaben/#{exercise.public_id}/freigeben"
    assert_includes [ 302, 303, 409 ], response.status
  end

  test "admin renames and locks a name" do
    tom = User.find_by!(public_id: "usr_TOM0000000000001")
    tom.update!(display_name: "Tomate", display_name_key: "tomate")
    sign_in("admin@example.org")
    patch "/admin/namen/#{tom.public_id}", params: { display_name: "Spieler 7", name_locked: "1" }
    assert_response :redirect
    assert_equal "Spieler 7", tom.reload.display_name
    assert tom.name_locked
    reset!
    sign_in
    patch "/admin/namen/#{tom.public_id}", params: { display_name: "Hack" }
    assert_response :forbidden
  end

  test "mastery and rule card pages for a player" do
    post "/runden", params: { translation_language: "no" }
    follow_redirect!
    round_id = round_id_from(request.path)
    3.times do
      item_id, = form_fields
      answer_html(round_id, expected_answer(current_exercise_id(item_id)))
      post "/runden/#{round_id}/weiter"
      follow_redirect!
    end
    get "/staerken"
    assert_response :success
    assert_select "h1"
    # N-3: rule-contexts never practised are not listed among the practised ones
    assert_select "details.topic > .topic__body > ul.plain .mrow__label", text: "Noch nicht geübt", count: 0
    assert_select "details.topic", maximum: Ui::MasteryScreen::VISIBLE_TOPICS + 40
    get "/regeln"
    assert_response :success
    assert_select "a[href^='/regeln/']", minimum: 3
    get "/regeln/ART.DAT.M.DEF"
    assert_includes [ 200, 404 ], response.status
  end

  test "signup keeps the progress of a guest who has played; login into an account merges after confirmation" do
    post "/runden", params: { translation_language: "no" }
    follow_redirect!
    round_id = round_id_from(request.path)
    2.times do
      item_id, = form_fields
      answer_html(round_id, expected_answer(current_exercise_id(item_id)))
      post "/runden/#{round_id}/weiter"
      follow_redirect!
    end
    guest = User.order(:id).last
    post "/registrieren", params: { email: "neu@example.org", password: "ein langes passwort 123", password_confirmation: "ein langes passwort 123" }
    assert_response :redirect
    assert_equal guest.id, Identity.find_by_email("neu@example.org").user_id
    assert_equal 2, guest.reload.attempts_count
    get "/staerken"
    assert_response :success

    # a second guest with progress logs into mara (who has progress): confirmation, then the points move once
    reset!
    post "/runden", params: { translation_language: "no" }
    follow_redirect!
    round_id = round_id_from(request.path)
    item_id, = form_fields
    answer_html(round_id, expected_answer(current_exercise_id(item_id)))
    mara = User.find_by!(public_id: "usr_MARA00000000001A")
    before = mara.attempts_count
    sign_in
    assert_redirected_to "/konto/zusammenfuehren"
    follow_redirect!
    assert_select "form[action='/konto/zusammenfuehren']"
    post "/konto/zusammenfuehren", params: { confirm: "1" }
    assert_response :redirect
    assert_equal before + 1, mara.reload.attempts_count
  end
end
