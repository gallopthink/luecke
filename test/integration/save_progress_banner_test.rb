require "test_helper"

# Guests see what they would lose and one button to keep it (owner, 2026-12-13: "try harder to convince users to register").
class SaveProgressBannerTest < ActionView::TestCase
  test "a guest sees the stakes in their own numbers; a registered learner sees nothing" do
    guest = User.create!(kind: "guest", last_seen_at: Time.current, points_total: 42)
    Learning::WordTracker.record!(guest, "Garten", false, kind: "plural")
    view.define_singleton_method(:current_user) { guest }
    html = render(partial: "shared/save_progress")
    assert_includes html, "42 Punkte"
    assert_includes html, "1 Wort und"
    assert_includes html, "/registrieren"
    registered = users(:mara)
    view.define_singleton_method(:current_user) { registered }
    assert_equal "", render(partial: "shared/save_progress").strip
  end
end
