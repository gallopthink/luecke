require "test_helper"

class AnalysisPageTest < ActionDispatch::IntegrationTest
  test "the dashboard renders for a learner with word memory and quiz cards" do
    user = users(:mara)
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    Learning::WordTracker.record!(user, "Garten", false, kind: "plural")
    Learning::WordTracker.record!(user, "vf:w1", false, kind: "vfinal")
    get "/analyse"
    assert_response :success
    assert_select "h1", "Fehler und Fortschritt"
    assert_match "Plural", response.body
    assert_match "weil … die Nacht kurz war", response.body
  end
end
