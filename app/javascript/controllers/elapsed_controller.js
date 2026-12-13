import { Controller } from "@hotwired/stimulus"

// Milliseconds from showing a typed quiz card to sending it, so the clock of later cards fits the learner's own typing pace.
export default class extends Controller {
  static targets = ["field"]

  connect() { this.started = performance.now() }

  stamp() { this.fieldTarget.value = Math.round(performance.now() - this.started) }
}
