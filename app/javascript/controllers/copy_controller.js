import { Controller } from "@hotwired/stimulus"

// Copies a code or link and says so in a polite live region ("Link kopiert.", docs/03-ux.md section 8).
//   <button data-controller="copy" data-copy-text-value="..." data-copy-done-value="Link kopiert." data-copy-failed-value="...">
// The status element is the nearest [data-copy-status] (the region exists in the DOM before it is filled).
export default class extends Controller {
  static values = { text: String, done: String, failed: String }

  async copy(event) {
    event.preventDefault()
    let ok = false
    try {
      await navigator.clipboard.writeText(this.textValue)
      ok = true
    } catch (_) {
      ok = this.legacyCopy()
    }
    this.announce(ok ? this.doneValue : this.failedValue)
  }

  legacyCopy() {
    try {
      const area = document.createElement("textarea")
      area.value = this.textValue
      area.setAttribute("readonly", "")
      area.className = "vh"
      document.body.appendChild(area)
      area.select()
      const ok = document.execCommand("copy")
      area.remove()
      this.element.focus()
      return ok
    } catch (_) {
      return false
    }
  }

  announce(message) {
    const region = document.querySelector("[data-copy-status]")
    if (!region) return
    region.textContent = ""
    // A second tick makes screen readers announce an identical repeated message again.
    setTimeout(() => { region.textContent = message }, 30)
  }
}
