import { Controller } from "@hotwired/stimulus"

// "Link teilen" uses the system share sheet when there is one; otherwise the button stays hidden
// (the copy buttons next to it still work).
export default class extends Controller {
  static values = { url: String, title: String, text: String }

  connect() {
    if (typeof navigator.share === "function") this.element.hidden = false
  }

  async share(event) {
    event.preventDefault()
    try {
      await navigator.share({ url: this.urlValue, title: this.titleValue, text: this.textValue })
    } catch (_) { /* dismissed by the user */ }
  }
}
