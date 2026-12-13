import { Controller } from "@hotwired/stimulus"

// Countdown of a quiz card under the clock (Learning::VerbFinal, stress checks of well-known words). The bar shrinks over `seconds`; at
// zero the card's form is sent as it stands with timeout=1, and the server counts it as too slow (owner, 2026-12-13: "add stress").
export default class extends Controller {
  static targets = ["bar"]
  static values = { seconds: Number }

  connect() {
    this.started = performance.now()
    this.tick = this.tick.bind(this)
    this.stop = this.stop.bind(this)
    document.addEventListener("turbo:submit-start", this.stop)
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
