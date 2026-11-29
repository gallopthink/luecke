import { Controller } from "@hotwired/stimulus"

// "Fehler melden" sheet: a <dialog> that Turbo loads into <turbo-frame id="modal"> (docs/03-ux.md section 12).
// Opens modally on connect, focuses the heading, closes on Esc / "Abbrechen" and hands focus back to the link
// that opened it. Without JavaScript the same markup is a normal page (no <dialog> element is rendered there).
export default class extends Controller {
  static targets = ["heading"]
  static values = { returnTo: String }

  connect() {
    if (typeof this.element.showModal === "function" && !this.element.open) this.element.showModal()
    if (this.hasHeadingTarget) this.headingTarget.focus()
    this.onClose = () => this.closed()
    this.element.addEventListener("close", this.onClose)
  }

  disconnect() {
    this.element.removeEventListener("close", this.onClose)
  }

  close(event) {
    event?.preventDefault()
    if (this.element.open) this.element.close()
    else this.closed()
  }

  closed() {
    const frame = this.element.closest("turbo-frame")
    if (frame) frame.innerHTML = ""
    const trigger = this.returnToValue && document.getElementById(this.returnToValue)
    if (trigger) trigger.focus()
  }
}
