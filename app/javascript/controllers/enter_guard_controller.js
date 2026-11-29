import { Controller } from "@hotwired/stimulus"

// "Weiter" must not be triggered by a held Enter key or by the Enter press that submitted the answer:
// keyboard activation is ignored while the key repeats and during the first 150 ms after the panel appeared
// (docs/03-ux.md section 6, AC-7). Mouse and touch clicks are never blocked.
// Enter also works when focus was lost (a click on empty page area, a text selection): the controller then presses
// the "Weiter" button itself, so the key never falls on nothing.
export default class extends Controller {
  static values = { delay: { type: Number, default: 150 } }

  connect() {
    this.shownAt = performance.now()
    this.block = (event) => {
      if (event.type === "click" && event.detail !== 0) return // pointer click
      if (event.type !== "click" && event.key !== "Enter" && event.key !== " ") return
      if (event.repeat || performance.now() - this.shownAt < this.delayValue) {
        event.preventDefault()
        event.stopPropagation()
      }
    }
    this.rescue = (event) => {
      if (event.key !== "Enter" || event.repeat || event.defaultPrevented) return
      if (performance.now() - this.shownAt < this.delayValue) return
      const tag = document.activeElement && document.activeElement.tagName
      if (["BUTTON", "A", "INPUT", "TEXTAREA", "SELECT", "SUMMARY"].includes(tag)) return
      const button = this.element.querySelector("button[type=submit]:not([disabled]), input[type=submit]:not([disabled])")
      if (!button) return
      event.preventDefault()
      button.focus({ preventScroll: true })
      button.click()
    }
    for (const type of ["keydown", "keyup", "click"]) this.element.addEventListener(type, this.block, true)
    document.addEventListener("keydown", this.rescue)
  }

  disconnect() {
    for (const type of ["keydown", "keyup", "click"]) this.element.removeEventListener(type, this.block, true)
    document.removeEventListener("keydown", this.rescue)
  }
}
