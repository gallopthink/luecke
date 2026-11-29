module Ui
  # Static pages: /impressum, /datenschutz, /offline, errors (404, 500, 403) and the shared empty/error states.
  class PageScreen < ViewModel
    attribute :kind, default: :imprint              # :imprint | :privacy | :offline | :not_found | :error | :forbidden | :too_old
    attribute :cookies, default: -> { Ui::PageScreen::COOKIES }  # privacy: [{ name, purpose_key, duration_key | duration }]

    COOKIES = [
      { name: "_lucke_session", purpose: "session", duration: "session" },
      { name: "lucke_token", purpose: "token", duration: "placeholder" },
      { name: "lucke_pending_merge", purpose: "merge", duration: "thirty_minutes" }
    ].freeze
  end
end
