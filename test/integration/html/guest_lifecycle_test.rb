require "test_helper"

# AC-39 / AC-40: one click, no wall. The guest row and cookie appear at the first state-changing click, never on GET.
class GuestLifecycleTest < ActionDispatch::IntegrationTest
  def set_cookie_header = Array(response.headers["Set-Cookie"]).join("\n")

  test "GET / creates nothing: no user, no token, no identity cookie" do
    assert_no_difference [ "User.count", "AuthToken.count" ] do
      get "/"
    end
    refute_match(/lucke_token/, set_cookie_header)
    assert_response :success
    assert_select "h1", "Deutsch üben, Satz für Satz."
  end

  test "crawlers and prefetchers cannot create guests: HEAD and GET of every public page leave the tables alone" do
    assert_no_difference "User.count" do
      %w[/ /regeln /rangliste /impressum /anmelden /registrieren /passwort/vergessen].each { |path| get path }
      head "/"
    end
  end

  test "the first POST /runden creates a guest and sets the identity cookie" do
    assert_difference [ "User.count", "AuthToken.count" ], 1 do
      post "/runden", params: { translation_language: "no" }
    end
    assert_response :see_other
    assert_match %r{\A#{Regexp.escape(request.base_url)}/runden/ses_\w+/uebung\z}, response.location
    assert_match(/lucke_token=/, set_cookie_header)
    guest = User.order(:id).last
    assert guest.guest?
    assert AuthToken.order(:id).last.purpose_guest?
    assert_equal "web", AuthToken.order(:id).last.client
  end

  test "the guest cookie is HttpOnly, SameSite=Lax and long-lived (AC-39)" do
    post "/runden", params: { translation_language: "no" }
    cookie = set_cookie_header.lines.find { |l| l.start_with?("lucke_token=") }
    assert_match(/httponly/i, cookie)
    assert_match(/samesite=lax/i, cookie)
    expires = Time.httpdate(cookie[/expires=([^;]+)/i, 1])
    assert_in_delta 400.days.from_now.to_f, expires.to_f, 1.day.to_f
  end

  test "the Secure flag is set in production" do
    Rails.env.stub :production?, true do
      post "/runden", params: { translation_language: "no" }, headers: { "HTTPS" => "on" }
    end
    cookie = set_cookie_header.lines.find { |l| l.start_with?("lucke_token=") }
    assert_match(/; secure/i, cookie)
  end

  test "the cookie is signed: a forged or tampered value is not an identity" do
    cookies[:lucke_token] = raw_token(:mara)
    get "/konto"
    assert_redirected_to "/"
    cookies[:lucke_token] = "tampered--signature"
    get "/konto"
    assert_redirected_to "/"
  end

  test "a second POST /runden reuses the same guest" do
    post "/runden", params: { translation_language: "no" }
    assert_no_difference [ "User.count", "AuthToken.count" ] do
      post "/runden", params: { translation_language: "no" }
    end
  end

  test "the identity persists across requests (AC-40): /konto knows the guest" do
    post "/runden", params: { translation_language: "no" }
    get "/konto"
    assert_response :success
    assert_select "h1", "Konto"
    assert_select "form[action='/konto/name']"
    assert_select "form[action='/registrieren']", false, "guests are asked to save progress first"
    assert_select "a[href='/registrieren']"
  end

  test "a revoked or expired cookie token is dropped and the next click creates a fresh guest" do
    post "/runden", params: { translation_language: "no" }
    AuthToken.order(:id).last.update_columns(revoked_at: Time.current)
    get "/konto"
    assert_redirected_to "/"
    assert_difference "User.count", 1 do
      post "/runden", params: { translation_language: "no" }
    end
  end

  test "the page cookie inventory contains only the three functional cookies" do
    post "/runden", params: { translation_language: "no" }
    names = Array(response.headers["Set-Cookie"]).map { |c| c[/\A([^=]+)=/, 1] }.uniq
    assert_empty names - %w[lucke_token _lucke_session lucke_pending_merge]
  end
end
