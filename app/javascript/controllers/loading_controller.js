import { Controller } from "@hotwired/stimulus"

// "Weiter": after 200 ms without a response the next-sentence skeleton appears (no flicker for fast answers) and the
// button locks, so a second Enter cannot post twice (docs/03-ux.md section 6; wireframe exercise frame 4).
export default class extends Controller {
  static targets = ["skeleton", "submit"]

  start() {
    if (this.hasSubmitTarget) {
      this.submitTarget.setAttribute("aria-busy", "true")
      this.submitTarget.disabled = true
    }
    this.timer = setTimeout(() => {
      const skeleton = document.getElementById("next-loading")
      if (skeleton) skeleton.hidden = false
    }, 200)
  }

  // The request ended without replacing the page (network error, server restart, 5xx): unlock the button again,
  // otherwise "Weiter" stays dead until the page is reloaded.
  finish(event) {
    if (event && event.detail && event.detail.success) return
    clearTimeout(this.timer)
    const skeleton = document.getElementById("next-loading")
    if (skeleton) skeleton.hidden = true
    if (this.hasSubmitTarget) {
      this.submitTarget.removeAttribute("aria-busy")
      this.submitTarget.disabled = false
    }
  }

  disconnect() {
    clearTimeout(this.timer)
  }
}
