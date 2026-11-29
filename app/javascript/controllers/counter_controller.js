import { Controller } from "@hotwired/stimulus"

// "Noch 500 Zeichen" under the report note. Updates a text node; the live region is not used (too chatty).
export default class extends Controller {
  static targets = ["input", "output"]
  static values = { max: Number, template: String }

  connect() { this.update() }

  update() {
    const left = Math.max(0, this.maxValue - this.inputTarget.value.length)
    this.outputTarget.textContent = this.templateValue.replace("%{count}", left)
  }
}
