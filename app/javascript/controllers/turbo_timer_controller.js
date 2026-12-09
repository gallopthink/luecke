import { Controller } from "@hotwired/stimulus"

// Turbo round countdown (Learning::Turbo): the bar on the turbo banner shrinks over `seconds` for each sentence and stops when the answer
// is sent. At zero it turns red and pulses; nothing is submitted for the learner (owner, 2026-12-09: "the countdown as a reducing bar on
// the turbo banner").
export default class extends Controller {
  static targets = ["bar"]
  static values = { seconds: Number, running: Boolean }

  connect() {
    if (!this.runningValue) { this.element.classList.add("is-stopped"); return }
    this.stop = this.stop.bind(this)
    document.addEventListener("turbo:submit-start", this.stop)
    this.started = performance.now()
    this.tick = this.tick.bind(this)
    this.frame = requestAnimationFrame(this.tick)
  }

  disconnect() {
    cancelAnimationFrame(this.frame)
    document.removeEventListener("turbo:submit-start", this.stop)
  }

  tick(now) {
    const left = Math.max(0, 1 - (now - this.started) / (this.secondsValue * 1000))
    this.barTarget.style.transform = `scaleX(${left})`
    this.element.classList.toggle("is-hurry", left < 0.25)
    if (left === 0) { this.element.classList.add("is-out"); return }
    this.frame = requestAnimationFrame(this.tick)
  }

  stop() {
    cancelAnimationFrame(this.frame)
    this.element.classList.add("is-stopped")
  }
}
