require "application_system_test_case"

# Browser checks of the Stimulus behaviour on the dev preview pages (no services needed). Skipped where no matching
# Chrome + chromedriver pair exists (ApplicationSystemTestCase).
class ExerciseFlowTest < ApplicationSystemTestCase
  test "the answer field has focus and an empty Enter shows the German message" do
    visit "/dev/previews/exercise-ready"
    assert_selector "input#answer:focus"
    find("input#answer").send_keys(:enter)
    assert_selector "[role=alert]", text: "Bitte schreib eine Antwort."
  end

  test "Weiter takes the focus after the feedback" do
    visit "/dev/previews/feedback-wrong"
    assert_selector "[data-autofocus]:focus", text: "Weiter"
  end

  test "the theme choice is applied and remembered" do
    visit "/dev/previews/settings-guest"
    find("label", text: "Dunkel").click
    assert_selector "html[data-theme=dark]"
    visit "/dev/previews/settings-guest"
    assert_selector "html[data-theme=dark]"
  end
end
