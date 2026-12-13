import { Controller } from "@hotwired/stimulus"

// Countdown of a quiz card under the clock (Learning::VerbFinal, stress checks of well-known words). The bar shrinks over `seconds`; at
// zero the card's form is sent as it stands with timeout=1, and the server counts it as too slow (owner, 2026-12-13: "add stress").
export default class extends Controller {
  static targets = ["bar"]
  static values = { seconds: Number, cards: Number }

  // With word cards on the page (verb-final) the clock starts short (tapping is quicker than typing); the first keystroke gives it its
  // full length, timed from when the card appeared (owner, 2026-12-13: "reduce the time for the card option, if the user starts typing
  // we give more time").
  connect() {
    this.started = performance.now()
    this.total = this.secondsValue
    if (this.cardsValue > 0) this.total = Math.min(this.secondsValue, Math.max(this.secondsValue * 0.6, this.cardsValue * 1.3 + 3))
    this.tick = this.tick.bind(this)
    this.stop = this.stop.bind(this)
    this.extend = this.extend.bind(this)
    document.addEventListener("turbo:submit-start", this.stop)
    document.addEventListener("answer-timer:extend", this.extend)
    this.frame = requestAnimationFrame(this.tick)
  }

  disconnect() {
    cancelAnimationFrame(this.frame)
    document.removeEventListener("turbo:submit-start", this.stop)
    document.removeEventListener("answer-timer:extend", this.extend)
  }

  extend() { this.total = this.secondsValue }

  tick(now) {
    const left = Math.max(0, 1 - (now - this.started) / (this.total * 1000))
    this.barTarget.style.transform = `scaleX(${left})`
    this.element.classList.toggle("is-hurry", left < 0.25)
    if (left === 0) { this.timeUp(); return }
    this.frame = requestAnimationFrame(this.tick)
  }

  stop() {
    this.stopped = true
    cancelAnimationFrame(this.frame)
  }

  timeUp() {
    if (this.stopped) return
    this.stopped = true
    this.element.classList.add("is-out")
    const form = document.querySelector("form.drill__type, form.drill__choices")
    if (!form) return
    const flag = document.createElement("input")
    flag.type = "hidden"; flag.name = "timeout"; flag.value = "1"
    form.appendChild(flag)
    form.requestSubmit()
  }
}
