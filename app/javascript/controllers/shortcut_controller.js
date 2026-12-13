import { Controller } from "@hotwired/stimulus"

// Keyboard shortcuts of the word drill. An answer button carries data-shortcut-target="key" and data-key="j" (the key is shown inside the
// button); the "Weiter" button carries data-shortcut-target="next" and answers to Enter and Space. Keys are ignored while the learner types in a
// field, with Ctrl/Cmd/Alt held, and while a key is held down (so one press never answers two cards).
export default class extends Controller {
  static targets = [ "key", "next" ]

  connect() {
    this.onKeydown = this.onKeydown.bind(this)
    window.addEventListener("keydown", this.onKeydown)
  }

  disconnect() {
    window.removeEventListener("keydown", this.onKeydown)
  }

  onKeydown(event) {
    if (event.repeat || event.ctrlKey || event.metaKey || event.altKey) return
    if (event.target.closest("textarea, select, [contenteditable], input:not([type=radio])")) return

    if ((event.key === "Enter" || event.key === " ") && this.hasNextTarget) {
      event.preventDefault() // Space must not scroll the page
      this.nextTarget.click()
      return
    }

    const key = event.key.toLowerCase()
    const target = this.keyTargets.find((el) => el.dataset.key === key)
    if (target && !target.disabled) {
      event.preventDefault()
      target.click()
      // a pair card (keys 1-4 and 5-8): sent once both sentences have a pick
      if (target.type === "radio" && target.form) {
        const groups = new Set([ ...target.form.querySelectorAll("input[type=radio]") ].map((r) => r.name))
        if ([ ...groups ].every((name) => target.form.querySelector(`input[type=radio][name="${CSS.escape(name)}"]:checked`))) target.form.requestSubmit()
      }
    }
  }
}
