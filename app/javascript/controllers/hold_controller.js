import { Controller } from "@hotwired/stimulus"

// After a WRONG answer the "Weiter" button stays locked for a moment, so the correction is actually looked at before it is clicked away
// (owner, 2026-12-02: "I'm too fast at clicking away the answer"). Every way of pressing it (click, tap, Enter, Space, the drill shortcut)
// is swallowed until the time is up; a bar fills inside the button meanwhile. A right answer gets no lock (the view simply does not attach
// this controller).
export default class extends Controller {
  // quiet: no filling bar, the button is simply greyed until released (the Fokus screen, owner 2026-12-20: "the timer is very
  // distracting … grey out the button for 3 seconds … so the time pressure doesn't interfere with reading")
  static values = { ms: { type: Number, default: 2500 }, quiet: { type: Boolean, default: false } }

  connect() {
    this.button = this.element.matches("a, button") ? this.element : this.element.querySelector("a, button, input[type=submit]")
    if (!this.button) return
    this.locked = true
    this.button.classList.add(this.quietValue ? "btn--waiting" : "btn--hold")
    this.button.style.setProperty("--hold-ms", `${this.msValue}ms`)
    this.button.setAttribute("aria-disabled", "true")
    this.swallow = (event) => {
      if (!this.locked) return
      if (event.type === "keydown" && !["Enter", " "].includes(event.key)) return
      event.preventDefault()
      event.stopImmediatePropagation()
    }
    for (const type of [ "click", "keydown" ]) this.button.addEventListener(type, this.swallow, true)
    this.element.addEventListener("submit", this.swallow, true)
    this.timer = setTimeout(() => this.release(), this.msValue)
  }

  release() {
    this.locked = false
    if (!this.button) return
    this.button.classList.remove("btn--hold", "btn--waiting")
    this.button.removeAttribute("aria-disabled")
  }

  disconnect() {
    clearTimeout(this.timer)
    if (!this.button) return
    for (const type of [ "click", "keydown" ]) this.button.removeEventListener(type, this.swallow, true)
    this.element.removeEventListener("submit", this.swallow, true)
  }
}
