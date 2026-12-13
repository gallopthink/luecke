import { Controller } from "@hotwired/stimulus"

// Verb-final clauses as word cards: tap them in order (each tap adds the word to the box) or type. The box is the one answer either way;
// a card is hidden while its word is in the box. Under the clock, cards get the short time and typing the long one: the first real
// keystroke gives the clock its full length (answer-timer#extend). On a touch screen the box starts read-only, so no keyboard covers the
// cards; tapping the box switches to typing. A clause built from the cards sends no elapsed_ms (it is not typing speed).
export default class extends Controller {
  static targets = ["input", "tile", "back", "elapsed"]

  connect() {
    this.typing = false
    if (window.matchMedia("(pointer: coarse)").matches) {
      this.inputTarget.readOnly = true
      this.inputTarget.removeAttribute("autofocus")
      this.inputTarget.blur()
    }
    // a disabled field is not sent, whatever order the submit listeners run in
    this.element.addEventListener("submit", () => { this.elapsedTarget.disabled = !this.typing })
    this.sync()
  }

  pick(event) {
    const word = event.currentTarget.dataset.word
    const now = this.inputTarget.value.trim()
    this.inputTarget.value = now ? `${now} ${word}` : word
    this.sync()
    if (this.tileTargets.every((t) => t.classList.contains("is-used"))) this.element.querySelector("[type=submit]")?.focus()
  }

  back() {
    const words = this.inputTarget.value.trim().split(/\s+/).filter(Boolean)
    words.pop()
    this.inputTarget.value = words.join(" ")
    this.sync()
  }

  activate() {
    if (!this.inputTarget.readOnly) return
    this.inputTarget.readOnly = false
    this.inputTarget.focus()
  }

  typed(event) {
    if (event.key.length !== 1 || event.metaKey || event.ctrlKey) return // letters and spaces only: Enter, Backspace, arrows are not typing
    if (this.typing) return
    this.typing = true
    document.dispatchEvent(new CustomEvent("answer-timer:extend"))
  }

  // hide the cards whose words are already in the box (counting repeats: "es nicht" + "nicht" twice)
  sync() {
    const left = {}
    this.inputTarget.value.toLowerCase().split(/\s+/).filter(Boolean).forEach((w) => { left[w] = (left[w] || 0) + 1 })
    this.tileTargets.forEach((tile) => {
      const w = tile.dataset.word.toLowerCase()
      const used = left[w] > 0
      if (used) left[w] -= 1
      tile.classList.toggle("is-used", used)
    })
    this.backTarget.hidden = this.inputTarget.value.trim() === ""
  }
}
