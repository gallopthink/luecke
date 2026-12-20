require "test_helper"

class InsightPageTest < ActionDispatch::IntegrationTest
  test "the engine page shows the time rules with the code's numbers and the learner's rules" do
    user = users(:mara)
    post "/anmelden", params: { email: user.email, password: FixtureTokens::PASSWORD }
    Learning::WordTracker.record!(user, "Garten", false, kind: "plural")
    get "/so-entscheidet-luecke"
    assert_response :success
    assert_select "h1", "So entscheidet Lücke"
    assert_match "#{Learning::Repair::GAPS.join(', ')} Tage Abstand", response.body
    assert_match "Plural", response.body
  end
end
