require "test_helper"

class AccountsFlowTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  def sign_in(email: "mara@example.org", password: FixtureTokens::PASSWORD)
    post "/anmelden", params: { email: email, password: password }
  end

  def guest_with_cookie
    post "/runden", params: { translation_language: "no" }
    User.order(:id).last
  end

  # ---- registration --------------------------------------------------------------------------------------

  test "sign-up form renders in German" do
    get "/registrieren"
    assert_response :success
    assert_select "html[lang=de]"
    assert_select "form[action='/registrieren'] input[type=email][name=email]"
    assert_select "input[type=password][name=password][autocomplete=new-password]"
  end

  test "a guest who signs up is promoted in place and stays signed in with all progress" do
    guest = guest_with_cookie
    create_attempt(guest, points: 1)
    assert_no_difference "User.count" do
      post "/registrieren", params: { email: "neu@example.org", password: "a long enough password" }
    end
    assert_redirected_to "/"
    assert_equal 303, response.status
    assert guest.reload.registered?
    assert_equal 1, guest.attempts.count
    assert_equal 1, guest.points_total
    get "/konto"
    assert_response :success
    assert_select "p", /neu@example\.org/
  end

  test "sign-up errors re-render the form with 422 and generic wording" do
    post "/registrieren", params: { email: "mara@example.org", password: "a long enough password" }
    assert_response :unprocessable_entity
    assert_select "[role=alert] li", "E-Mail ist ungültig oder bereits vergeben"
    post "/registrieren", params: { email: "x@example.org", password: "kurz" }
    assert_response :unprocessable_entity
    assert_select "[role=alert] li", "Passwort ist zu kurz (mindestens 10 Zeichen)" # D-8: the summary names the field
  end

  test "a signed-in registered user is sent to the account page instead of the sign-up form" do
    sign_in
    get "/registrieren"
    assert_redirected_to "/konto"
  end

  # ---- login / logout ------------------------------------------------------------------------------------

  test "valid login sets the cookie and shows the account" do
    sign_in
    assert_redirected_to "/"
    get "/konto"
    assert_response :success
    assert_select "p", /Mara@Example\.org/
  end

  test "invalid login re-renders with the generic message, 422 and no cookie" do
    sign_in(password: "wrong wrong wrong")
    assert_response :unprocessable_entity
    assert_select "[role=alert] li", "E-Mail oder Passwort stimmt nicht."
    refute_match(/lucke_token/, Array(response.headers["Set-Cookie"]).join)
  end

  test "logout revokes the token and clears the cookie; the old token is dead" do
    sign_in
    token_count = AuthToken.where(revoked_at: nil).count
    delete "/abmelden"
    assert_redirected_to "/"
    assert_equal token_count - 1, AuthToken.where(revoked_at: nil).count
    get "/konto"
    assert_redirected_to "/"
  end

  test "logout without any identity is harmless" do
    delete "/abmelden"
    assert_redirected_to "/"
  end

  # ---- merge pending ----------------------------------------------------------------------------------------

  test "guest with progress logging into an account with progress lands on the confirmation screen" do
    guest = guest_with_cookie
    create_attempt(guest, points: 2)
    sign_in
    assert_redirected_to "/konto/zusammenfuehren"
    assert_match(/lucke_pending_merge=/, Array(response.headers["Set-Cookie"]).join("\n"))
    assert_equal 0, UserMerge.count, "nothing moves before confirmation"
    assert_equal 3, users(:mara).reload.points_total

    follow_redirect!
    assert_response :success
    assert_select "strong", "2 + 3 = 5 Punkte"
  end

  test "confirming merges once; the pending cookie is spent" do
    guest = guest_with_cookie
    create_attempt(guest, points: 2)
    sign_in
    post "/konto/zusammenfuehren", params: { confirm: "1" }
    assert_redirected_to "/"
    assert_equal 5, users(:mara).reload.points_total
    assert_equal 5, users(:mara).attempts_count
    assert_equal users(:mara).id, guest.reload.merged_into_id

    get "/konto/zusammenfuehren"
    assert_redirected_to "/", "nothing pending any more"
    post "/konto/zusammenfuehren", params: { confirm: "1" }
    assert_equal 5, users(:mara).reload.points_total, "replaying is a no-op"
  end

  test "declining leaves both sides untouched" do
    guest = guest_with_cookie
    create_attempt(guest, points: 2)
    sign_in
    post "/konto/zusammenfuehren", params: { confirm: "0" }
    assert_redirected_to "/"
    assert_equal 3, users(:mara).reload.points_total
    assert_equal 1, guest.reload.attempts_count
    assert_nil guest.merged_into_id
    assert_equal 0, UserMerge.count
  end

  test "the pending cookie lives 30 minutes" do
    guest = guest_with_cookie
    create_attempt(guest, points: 2)
    sign_in
    travel 31.minutes do
      get "/konto/zusammenfuehren"
      assert_redirected_to "/"
    end
  end

  test "the confirmation screen needs a registered, signed-in user" do
    get "/konto/zusammenfuehren"
    assert_redirected_to "/"
    guest_with_cookie
    get "/konto/zusammenfuehren"
    assert_response :forbidden
  end

  test "a guest with progress logging into an empty account is merged silently" do
    guest = guest_with_cookie
    create_attempt(guest, points: 2)
    sign_in(email: "tom@example.org")
    assert_redirected_to "/"
    assert_equal 2, users(:tom).reload.points_total
  end

  # ---- password reset ----------------------------------------------------------------------------------------

  test "forgot-password always shows the same confirmation" do
    get "/passwort/vergessen"
    assert_response :success
    post "/passwort/vergessen", params: { email: "ghost@example.org" }
    assert_redirected_to "/anmelden"
    assert_enqueued_jobs 0
    post "/passwort/vergessen", params: { email: "mara@example.org" }
    assert_redirected_to "/anmelden"
    assert_enqueued_jobs 1
    follow_redirect!
    assert_select "[role=status]", /Eine Stunde|eine Stunde/
  end

  test "the emailed link opens the form; submitting sets the password; the link is single use" do
    perform_enqueued_jobs { post "/passwort/vergessen", params: { email: "mara@example.org" } }
    link = ActionMailer::Base.deliveries.last.text_part.body.to_s[%r{/passwort/zuruecksetzen/\S+}]
    get link
    assert_response :success
    assert_select "form input[type=password][name=password]"

    token = link.split("/").last
    patch "/passwort/zuruecksetzen", params: { token: token, password: "a completely new secret" }
    assert_redirected_to "/anmelden"
    sign_in(password: "a completely new secret")
    assert_redirected_to "/"

    get link
    assert_response :unprocessable_entity
    assert_select "h1", "Der Link gilt nicht mehr"
  end

  test "a weak new password re-renders the form with an error" do
    token = identities(:mara).generate_token_for(:password_reset)
    patch "/passwort/zuruecksetzen", params: { token: token, password: "short" }
    assert_response :unprocessable_entity
    assert_select "[role=alert] li", /zu kurz/
  end

  # ---- account ------------------------------------------------------------------------------------------------

  test "display name can be set and conflicts are shown" do
    sign_in(email: "tom@example.org")
    patch "/konto/name", params: { display_name: "Tommy" }
    assert_redirected_to "/konto"
    assert_equal "Tommy", users(:tom).reload.display_name
    patch "/konto/name", params: { display_name: "Mara" }
    assert_response :unprocessable_entity
    assert_select "[role=alert] li", "Anzeigename ist schon vergeben"
  end

  test "change password needs the current password" do
    sign_in
    patch "/konto/passwort", params: { current_password: "nope nope nope", new_password: "new password for mara" }
    assert_response :unprocessable_entity
    patch "/konto/passwort", params: { current_password: FixtureTokens::PASSWORD, new_password: "new password for mara" }
    assert_redirected_to "/konto"
    assert identities(:mara).reload.authenticate("new password for mara")
    get "/konto"
    assert_response :success, "the current session survives"
  end

  test "guests cannot change a password" do
    guest_with_cookie
    patch "/konto/passwort", params: { current_password: "x", new_password: "new password for guest" }
    assert_response :forbidden
  end

  test "deleting an account re-authenticates, erases everything and clears the cookie" do
    sign_in
    delete "/konto", params: { password: "wrong wrong wrong" }
    assert_response :unprocessable_entity
    assert User.exists?(users(:mara).id)
    id = users(:mara).id
    delete "/konto", params: { password: FixtureTokens::PASSWORD }
    assert_redirected_to "/"
    refute User.exists?(id)
    get "/konto"
    assert_redirected_to "/"
  end

  test "a guest deletes after ticking the confirmation box" do
    guest = guest_with_cookie
    delete "/konto", params: { confirm: "0" }
    assert_response :unprocessable_entity
    delete "/konto", params: { confirm: "1" }
    assert_redirected_to "/"
    refute User.exists?(guest.id)
  end

  test "account pages require an identity" do
    get "/konto"
    assert_redirected_to "/"
    delete "/konto"
    assert_redirected_to "/"
  end
end
