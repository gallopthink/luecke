require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]

  setup do
    skip "no browser available (set CHROME_BIN or install Chromium)" unless BrowserAvailability.available?
  end
end
