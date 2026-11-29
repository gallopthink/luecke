import { Controller } from "@hotwired/stimulus"

// Darstellung: "Wie mein Gerät" / "Hell" / "Dunkel". Stored in localStorage (try/catch: private windows, blocked
// storage), applied as <html data-theme>. The inline head script in the layout applies the stored value before the
// first paint; this controller keeps the radios in sync and handles changes.
const KEY = "lucke-theme"

export default class extends Controller {
  static targets = ["option"]

  connect() {
    const stored = this.read()
    for (const option of this.optionTargets) option.checked = option.value === (stored || "system")
  }

  change(event) {
    const value = event.target.value
    this.write(value)
    const root = document.documentElement
    if (value === "light" || value === "dark") root.setAttribute("data-theme", value)
    else root.removeAttribute("data-theme")
  }

  read() {
    try { return localStorage.getItem(KEY) } catch (_) { return null }
  }

  write(value) {
    try {
      if (value === "system") localStorage.removeItem(KEY)
      else localStorage.setItem(KEY, value)
    } catch (_) { /* storage blocked: the choice lasts until the page closes */ }
  }
}
