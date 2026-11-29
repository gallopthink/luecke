require "test_helper"

class LevelUpTest < ActionDispatch::IntegrationTest
  test "pending level-up predicate" do
    u = User.new(level_estimate: "A2", attempts_count: User::PLACEMENT_TARGET, celebrated_level: "A1")
    assert u.level_up_pending?
    u.celebrated_level = "A2"
    refute u.level_up_pending?
    u.celebrated_level = nil
    refute u.level_up_pending?
  end

  test "the level-up page renders once, then acknowledges" do
    post "/anmelden", params: { email: "mara@example.org", password: FixtureTokens::PASSWORD }
    user = Identity.find_by_email("mara@example.org").user
    user.update!(attempts_count: User::PLACEMENT_TARGET, level_estimate: "A2", celebrated_level: "A1")
    get "/niveau"
    assert_response :success
    assert_select "h1", /A2/
    assert_equal "A2", user.reload.celebrated_level # shown once
    get "/niveau"
    assert_redirected_to "/"
  end

  test "a Turbo preload on hover does not use up the celebration" do
    post "/anmelden", params: { email: "mara@example.org", password: FixtureTokens::PASSWORD }
    user = Identity.find_by_email("mara@example.org").user
    user.update!(attempts_count: User::PLACEMENT_TARGET, level_estimate: "A2", celebrated_level: "A1")
    get "/niveau", headers: { "X-Sec-Purpose" => "prefetch" }
    assert_response :success
    assert_equal "A1", user.reload.celebrated_level
    get "/niveau"
    assert_response :success
    assert_equal "A2", user.reload.celebrated_level
  end

  test "the strengths page draws the trend chart once two days exist" do
    post "/anmelden", params: { email: "mara@example.org", password: FixtureTokens::PASSWORD }
    user = Identity.find_by_email("mara@example.org").user
    ProgressSnapshot.where(user_id: user.id).delete_all
    ProgressSnapshot.create!(user_id: user.id, day: Date.current - 3, level: "A1", level_score: 1.2, attempts: 20, mastery: {})
    get "/staerken?zeitraum=monat"
    assert_response :success
    assert_select "svg.trendchart polyline"
    assert_select ".trend__tab[aria-current]", text: "Monat"
  end
end
