require "test_helper"

class SecurityAndPagesTest < ActionDispatch::IntegrationTest
  test "HTML responses carry the strict security headers" do
    get "/anmelden"
    csp = response.headers["Content-Security-Policy"]
    assert_includes csp, "default-src 'self'"
    assert_includes csp, "frame-ancestors 'none'"
    assert_includes csp, "object-src 'none'"
    assert_includes csp, "style-src 'self'"
    refute_includes csp, "unsafe-inline"
    refute_includes csp, "unsafe-eval"
    assert_match(/script-src 'self' 'nonce-[A-Za-z0-9+\/=]+'/, csp)
    assert_equal "DENY", response.headers["X-Frame-Options"]
    assert_equal "nosniff", response.headers["X-Content-Type-Options"]
    assert_equal "same-origin", response.headers["Referrer-Policy"]
    assert_includes response.headers["Permissions-Policy"], "geolocation=()"
  end

  test "the CSP nonce changes per request and tags the importmap script" do
    get "/anmelden"
    first = response.headers["Content-Security-Policy"][/nonce-([^']+)/, 1]
    assert_select "script[type=importmap][nonce='#{first}']"
    get "/anmelden"
    second = response.headers["Content-Security-Policy"][/nonce-([^']+)/, 1]
    refute_equal first, second
  end

  test "API responses carry the security headers too" do
    api_get "/api/v1/health"
    assert_equal "nosniff", response.headers["X-Content-Type-Options"]
    assert_equal "DENY", response.headers["X-Frame-Options"]
  end

  test "layout is German, mobile-ready and has no inline styles" do
    get "/anmelden"
    assert_select "html[lang=de]"
    assert_select "meta[name=viewport][content*='width=device-width']"
    assert_select "[style]", false
    assert_select "style", false
  end

  test "state-changing HTML requests need the CSRF token (403 without)" do
    with_forgery_protection do
      post "/anmelden", params: { email: "mara@example.org", password: FixtureTokens::PASSWORD }
      assert_response :forbidden
      assert_equal "Sicherheitsprüfung fehlgeschlagen. Bitte lade die Seite neu.", response.body
      token = csrf_token_from_page("/anmelden")
      post "/anmelden", params: { email: "mara@example.org", password: FixtureTokens::PASSWORD, authenticity_token: token }
      assert_redirected_to "/"
    end
  end

  test "a round page without identity goes home; the first POST /runden starts a round" do
    get "/runden/ses_X/uebung"
    assert_redirected_to "/"
    post "/runden", params: { translation_language: "no" }
    assert_response :see_other
    assert_match %r{/runden/ses_\w+/uebung\z}, response.location
  end

  test "pages that need an identity redirect anonymous visitors home instead of creating one" do
    assert_no_difference "User.count" do
      get "/rangliste"
      assert_response :success, "the board is readable without an identity"
      %w[/staerken /gruppen /runden/ses_X/uebung /runden/ses_X/auswertung].each do |path|
        get path
        assert_redirected_to "/", path
      end
      post "/runden/ses_X/weiter"
      assert_redirected_to "/"
      post "/runden/ses_X/antworten"
      assert_redirected_to "/"
    end
  end

  test "with an identity the board, group and strengths pages render" do
    post "/anmelden", params: { email: "mara@example.org", password: FixtureTokens::PASSWORD }
    %w[/staerken /staerken?zeitraum=monat /rangliste /rangliste/themen /gruppen].each do |path|
      get path
      assert_response :success, path
    end
  end

  test "rule cards and invite landings need no identity and create none" do
    assert_no_difference "User.count" do
      %w[/regeln /regeln/ART.DAT].each do |path|
        get path
        assert_response :success, path
      end
      get "/g/K7M2QX9R"
      assert_response :success, "a live invite code shows its landing page"
      get "/g/ZZZZZZZZ"
      assert_response :not_found
      assert_select "h1", "Dieser Einladungscode ist ungültig."
    end
  end

  test "legal and offline pages are real pages without an identity" do
    assert_no_difference "User.count" do
      { "/impressum" => "Impressum", "/datenschutz" => "Datenschutz", "/offline" => "Du bist offline." }.each do |path, heading|
        get path
        assert_response :success, path
        assert_select "h1", heading
      end
    end
  end

  test "admin HTML: anonymous visitors are sent home, non-admins get the 403 page, admins reach the pages" do
    paths = %w[/admin/pool /admin/meldungen /admin/laeufe /admin/regelkarten /admin/aufgaben/ex_X]
    get "/admin/pool"
    assert_redirected_to "/"
    post "/anmelden", params: { email: "mara@example.org", password: FixtureTokens::PASSWORD }
    paths.each do |path|
      get path
      assert_response :forbidden, path
      assert_select "h1", "Hier darfst du nicht hin."
    end
    delete "/abmelden"
    post "/anmelden", params: { email: "admin@example.org", password: FixtureTokens::PASSWORD }
    paths.first(4).each do |path|
      get path
      assert_response :success, path
    end
    get "/admin/aufgaben/ex_X"
    assert_response :not_found
  end

  test "unknown pages render the German 404" do
    env = Rails.application.env_config
    env["action_dispatch.show_detailed_exceptions"] = false
    get "/gibt-es-nicht"
    assert_response :not_found
    assert_select "h1", "Seite nicht gefunden."
    get "/gibt-es-nicht", headers: { "Accept" => "application/json" }
    assert_response :not_found
    assert_equal "Nicht gefunden.", response.body
  ensure
    env["action_dispatch.show_detailed_exceptions"] = true
  end

  test "Hotwire Native path configuration is static JSON" do
    get "/configurations/ios_v1.json"
    assert_response :success
    assert_equal "modal", json_body["rules"].last["properties"]["context"]
    get "/configurations/windows_v1.json"
    assert_response :not_found
  end

  test "PWA routes exist" do
    get "/manifest.json"
    assert_response :success
    get "/service-worker.js"
    assert_response :success
  end

  test "the mailer link host follows the configured default_url_options" do
    token = identities(:mara).generate_token_for(:password_reset)
    travel 2.seconds
    mail = PasswordResetMailer.with(identity: identities(:mara)).reset
    assert_includes mail.text_part.body.to_s, "www.example.com/passwort/zuruecksetzen/"
    assert_equal [ "Mara@Example.org" ], mail.to
    refute_includes mail.text_part.body.to_s, token, "each mail mints its own token"
  end
end
