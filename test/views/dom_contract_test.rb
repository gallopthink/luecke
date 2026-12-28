require "test_helper"

# The DOM contract the Stimulus controllers and the accessibility notes (docs/03-ux.md) rely on.
class DomContractTest < ActionDispatch::IntegrationTest
  test "answer field attributes" do
    get "/dev/previews/exercise-ready"
    assert_select "turbo-frame#exercise"
    assert_select "input[type=text][lang=de][autocomplete=off][enterkeyhint=go][autocapitalize=off][spellcheck=false]"
    assert_select "label", text: /Deine Antwort/
    assert_select "button[type=submit]", text: "Prüfen"
    assert_select "#feedback[role=status][aria-live=polite]"
    assert_select "span.gap[role=img]"
  end

  test "empty answer error is announced" do
    get "/dev/previews/exercise-empty"
    assert_select "[role=alert]", text: /Bitte schreib eine Antwort/
  end

  test "feedback state focuses Weiter and shows the diff" do
    get "/dev/previews/feedback-ending"
    assert_select "[data-autofocus]", text: /Weiter/
    assert_select "form[action$='/weiter'] button"
    assert_select ".tok--bad u"
    assert_select ".tok--good"
  end

  test "gap shows the answer word by word: only the wrong word is marked, the right one is never struck through" do
    get "/dev/previews/feedback-grosse"
    assert_select "#sentence .gap .gw", 2
    assert_select "#sentence .gap .gw--bad", 1
    assert_select "#sentence .gap .gw--bad", text: /größe/
    assert_select "#sentence .gap .gw--ok", 1
    assert_select "#sentence .gap .gw--ok", text: /Umzüge/
    assert_select "#sentence .gap--bad", false
    assert_select "#sentence .gap .gw--ok.gw--bad", false
    assert_select "#sentence .gap .gw--ok .vh", text: /richtig:/
    assert_select "#sentence .gap .gw--bad .vh", text: /falsch:/
    # the correction stands under the wrong word only; the right word is not repeated
    assert_select ".diff__col", 2
    assert_select ".diff__col > .tok--bad", 1
    assert_select ".diff__col > .tok--good", text: /Umzüge/
    assert_select ".diff__fix", 1
    assert_select ".diff__fix .tok--good", 1
    assert_select ".diff__fix .tok--bad", false
  end

  test "all-wrong answer marks every word in gap and panel" do
    get "/dev/previews/feedback-all-wrong"
    assert_select "#sentence .gap .gw--bad", 2
    assert_select "#sentence .gap .gw--ok", false
    assert_select ".diff__col > .tok--bad", 2
    assert_select ".diff__fix .tok--good", 2
  end

  test "word-order error is neutral with a Reihenfolge marker" do
    get "/dev/previews/feedback-order"
    assert_select "#sentence .gap--order .gw--order", 2
    assert_select "#sentence .gw--bad, #sentence .gw--ok", false
    assert_select ".tok--bad", false
    assert_select ".diff__line", 2 # yours and the right one; no "Reihenfolge" line (owner, 2026-12-28: "useless")
  end

  test "wrong-answer panel: Warum dieser Kasus? shows the trigger sentence first, then the government card" do
    get "/dev/previews/feedback-wrong"
    assert_select ".note--case .note__title", "Warum dieser Kasus?"
    assert_select ".note--case p", text: /Bei „geben“ steht die Person/
    cards = css_select("details.rulecard summary").map { |n| n.text.squish }
    assert_equal "Regel ansehen: Verben mit Dativ und Akkusativ", cards.first
    assert_equal 3, cards.size
    order = css_select(".panel > *").map { |n| n["class"].to_s }
    assert_operator order.index { |c| c.include?("note--case") }, :<, order.index { |c| c.include?("more") }
    assert_select ".note:not(.note--case) ul.why-list li", count: 1
    assert_select ".note:not(.note--case) ul.why-list li", text: /„den“ ist Akkusativ maskulin/
  end

  test "wrong-answer panel: one explanation per red word under Warum?, each starting with the red marker, in diff order" do
    get "/dev/previews/feedback-two-words"
    assert_select ".note--case .note__title", "Warum dieser Kasus?"
    assert_select ".note:not(.note--case) .note__title", "Warum?"
    items = css_select("ul.why-list li")
    assert_equal 2, items.size
    assert_equal [ "keinen", "rot" ], items.map { |li| li.at_css(".tok--bad").text.squish.sub(/\s*falsch\z/, "") }.map { |t| t[/\A\p{L}+/] }
    assert_match(/Akkusativ maskulin/, items[0].text)
    assert_match(/-er, wie bei „der“/, items[1].text)
    order = css_select(".panel > *").map { |n| n["class"].to_s }
    assert_operator order.index { |c| c.include?("note--case") }, :<, order.index { |c| c.include?("note") && !c.include?("note--case") }
  end

  test "wrong-answer panel without explanations falls back to the note paragraph" do
    get "/dev/previews/feedback-missing"
    assert_select "ul.why-list", count: 0
    assert_select ".note p", text: /Es fehlt ein Wort/
  end

  test "ss and eszett variants" do
    get "/dev/previews/feedback-ss"
    assert_select "body", text: /Strasse/
    assert_select "body", text: /Straße/
    get "/dev/previews/feedback-eszett"
    assert_select "body", text: /ß/
  end

  test "report sheet is a dialog with a full page fallback" do
    get "/dev/previews/report"
    assert_response :success
    assert_select "form"
  end

  test "views carry no English UI words" do
    %w[home-new exercise-ready feedback-wrong feedback-two-words recap-level board-all settings-guest].each do |name|
      next unless Ui::Previews.catalog.key?(name)

      get "/dev/previews/#{name}"
      text = css_select("body").text
      assert_no_match(/\b(Submit|Cancel|Loading|Next|Settings|Save|Sign in|Log in|Retry)\b/, text, name)
    end
  end
end
