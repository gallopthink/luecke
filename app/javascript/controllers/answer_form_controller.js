import { Controller } from "@hotwired/stimulus"

// The exercise form: German empty-input message without a request (AC-9), button locked while the request runs
// (AC-49; the server is idempotent by client_attempt_id anyway) and a polite "checking" message for screen readers.
export default class extends Controller {
  static targets = ["input", "submit", "field", "status"]
  static values = { empty: String, busy: String, checking: String }

  connect() {
    this.idleLabel = this.hasSubmitTarget ? this.submitTarget.textContent.trim() : ""
  }

  validate(event) {
    if (this.inputTarget.value.trim() !== "") return
    event.preventDefault()
    this.showError(this.emptyValue)
    this.inputTarget.focus()
  }

  showError(message) {
    let error = this.element.querySelector("#answer-error")
    if (!error) {
      error = document.createElement("p")
      error.id = "answer-error"
      error.className = "field__error"
      error.setAttribute("role", "alert")
      this.fieldTarget.appendChild(error)
    }
    error.textContent = message
    this.fieldTarget.classList.add("field--invalid")
    this.inputTarget.setAttribute("aria-invalid", "true")
    const describedby = (this.inputTarget.getAttribute("aria-describedby") || "").split(/\s+/).filter(Boolean)
    if (!describedby.includes("answer-error")) describedby.push("answer-error")
    this.inputTarget.setAttribute("aria-describedby", describedby.join(" "))
  }

  clearError() {
    const error = this.element.querySelector("#answer-error")
    if (!error) return
    error.remove()
    this.fieldTarget.classList.remove("field--invalid")
    this.inputTarget.removeAttribute("aria-invalid")
    const rest = (this.inputTarget.getAttribute("aria-describedby") || "").split(/\s+/).filter((id) => id && id !== "answer-error")
    this.inputTarget.setAttribute("aria-describedby", rest.join(" "))
  }

  start() {
    this.clearError()
    if (!this.hasSubmitTarget) return
    this.submitTarget.disabled = true
    this.submitTarget.setAttribute("aria-busy", "true")
    this.submitTarget.textContent = this.busyValue
    if (this.hasStatusTarget) this.statusTarget.textContent = this.checkingValue
  }

  finish() {
    if (!this.hasSubmitTarget || !this.submitTarget.isConnected) return
    this.submitTarget.disabled = false
    this.submitTarget.removeAttribute("aria-busy")
    this.submitTarget.textContent = this.idleLabel
    if (this.hasStatusTarget) this.statusTarget.textContent = ""
  }
}
