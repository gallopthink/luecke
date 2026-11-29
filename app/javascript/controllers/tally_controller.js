import { Controller } from "@hotwired/stimulus"

// End of a round, played as a short show. The server already renders the final state, so without JavaScript or with "reduce motion" the
// screen is simply correct; this only replays it from zero on one clock (milliseconds):
//   stage 0  one block per sentence lights up in turn (green = right, red = wrong) while "6 von 10" counts with them
//   stage 1  the points number swells and its bar surges with a shine
//   stage 2  the way to the next level and the total fill up
// Every card jumps and slams its number the moment ITS bar looks full (an eased bar looks full at LAND of its span), and the next stage
// starts at that same moment, so there is no dead time between bars. Confetti flies when the last card lands
// (data-tally-confetti-value: the more the better the round). A perfect round (data-tally-grand-value) gets a fanfare instead: three waves of
// confetti from the left, the middle and the right, gold pieces among them, and a longer buzz.
const SEG_STEP = 75      // ms between two blocks lighting up
const SPAN = 900         // ms a bar needs from empty to its end
const LAND = 0.72        // share of SPAN after which an ease-out bar looks full
const OVERLAP = 180      // ms the next bar starts BEFORE the previous one has landed
const MAX_STAGE = 2      // stage 0 = the blocks, 1 = points, 2 = the biggest gain and the total
const COLORS = [ "#2E7D4B", "#1C4EA6", "#A35F00", "#6B3FA0", "#2F6FDE", "#B3261E" ]
const GOLD = [ "#F5C518", "#FFD84D", "#E8A900" ]
const WAVES = [ [ 0, "50%" ], [ 350, "20%" ], [ 700, "80%" ], [ 1250, "50%" ], [ 1700, "30%" ], [ 1700, "70%" ] ]

export default class extends Controller {
  static targets = [ "number", "fill", "percent", "seg", "card" ]
  static values = { delay: { type: Number, default: 350 }, confetti: { type: Number, default: 0 }, grand: { type: Boolean, default: false } }

  connect() {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    this.playing = false
    this.finished = false
    this.timeline()
    this.render(0)
    this.timer = setTimeout(() => this.play(), this.delayValue)
  }

  disconnect() {
    clearTimeout(this.timer)
    cancelAnimationFrame(this.frame)
    this.waves?.forEach(clearTimeout)
    this.layers?.forEach((l) => l.remove())
  }

  // stage 0 runs while the blocks light up; each next stage starts the moment the previous card lands
  timeline() {
    const segEnd = Math.max(this.segTargets.length, 1) * SEG_STEP
    this.stages = [ { start: 0, span: segEnd, land: segEnd + 40 } ]
    for (let k = 1; k <= MAX_STAGE; k++) {
      const start = this.stages[k - 1].land - OVERLAP
      this.stages.push({ start, span: SPAN, land: start + LAND * SPAN })
    }
    this.segEnd = segEnd
    // the show ends with the last stage that has a card on this screen (the word drill has two, the round recap three)
    const top = Math.max(0, ...this.cardTargets.map((c) => Number(c.dataset.stage || 0)))
    this.lastLand = this.stages[top].land
    this.endAt = top === 0 ? this.stages[0].land + 150 : this.stages[top].start + SPAN
  }

  play() {
    this.playing = true
    const started = performance.now()
    const step = (now) => {
      const ms = now - started
      this.render(ms)
      if (!this.finished && ms >= this.lastLand) this.finish()
      if (ms < this.endAt) {
        this.frame = requestAnimationFrame(step)
      } else {
        this.render(this.endAt)
      }
    }
    this.frame = requestAnimationFrame(step)
  }

  render(ms) {
    let lit = 0
    this.segTargets.forEach((el, i) => {
      const on = this.playing && ms >= i * SEG_STEP
      const wasOff = el.classList.contains("seg--off")
      el.classList.toggle("seg--off", !on)
      if (on && wasOff) {
        el.classList.remove("seg--pop")
        void el.offsetWidth // restart the pop animation
        el.classList.add("seg--pop")
      }
      if (on && el.classList.contains("seg--ok")) lit += 1
    })

    this.numberTargets.forEach((el) => {
      const value = el.dataset.sync === "segs" ? lit : this.count(el, ms)
      el.textContent = value.toLocaleString("de-DE")
      if (el.dataset.big) {
        const local = this.local(el, ms)
        el.style.transform = local < 1 ? `scale(${1 + 0.16 * local})` : ""
      }
    })
    this.fillTargets.forEach((el) => {
      const max = Number(el.dataset.max) || 1
      // the unrounded value: whole numbers would move a small bar in visible steps
      // data-base: the part that was already there (drawn separately in grey); this bar only grows by what the round added
      const base = Number(el.dataset.base || 0)
      el.style.width = `${Math.min(100, (Math.max(0, this.exact(el, ms) - base) / max) * 100).toFixed(2)}%`
    })
    this.percentTargets.forEach((el) => { el.textContent = this.count(el, ms) })
    this.cardTargets.forEach((el) => this.cardState(el, ms))
  }

  // filling -> shine; landed -> jump once (restarted when the show restarts), the big number slams
  cardState(card, ms) {
    const stage = this.stages[Number(card.dataset.stage || 0)]
    card.classList.toggle("rbar--filling", this.playing && ms > stage.start && ms < stage.land)
    const landed = this.playing && ms >= stage.land
    if (landed && !card.classList.contains("rbar--landed")) {
      card.classList.add("rbar--landed")
      card.querySelectorAll("[data-big]").forEach((el) => {
        el.style.transform = ""
        el.classList.remove("slam")
        void el.offsetWidth
        el.classList.add("slam")
      })
    } else if (!landed) {
      card.classList.remove("rbar--landed")
    }
  }

  // 0..1 progress of one element, eased out (fast start, slow landing)
  local(el, ms) {
    if (el.dataset.sync === "segs") return Math.min(1, ms / this.segEnd)

    const stage = this.stages[Number(el.dataset.stage || 0)]
    const raw = Math.min(1, Math.max(0, (ms - stage.start) / stage.span))
    return 1 - Math.pow(1 - raw, 3)
  }

  // A counter that shows every whole number on the way (1, 2, 3, 4 ...) at an even pace and arrives exactly when the card lands.
  count(el, ms) {
    const from = Number(el.dataset.from)
    const to = Number(el.dataset.to)
    // the same ease-out as the bar next to it (so number and bar agree), scaled so that the last whole number is reached when the card lands
    const lin = Math.min(1, this.local(el, ms) / (1 - Math.pow(1 - LAND, 3)))
    if (to === from) return to
    const steps = Math.abs(to - from)
    const step = Math.min(steps, Math.floor(lin * (steps + 1)))
    return from + Math.sign(to - from) * step
  }

  exact(el, ms) {
    const from = Number(el.dataset.from)
    const to = Number(el.dataset.to)
    return from + (to - from) * this.local(el, ms)
  }

  mix(el, ms) { return Math.round(this.exact(el, ms)) }

  finish() {
    this.finished = true
    this.element.classList.add("tally--done")
    if (this.grandValue) {
      this.element.classList.add("tally--grand")
      this.waves = WAVES.map(([ at, origin ]) => setTimeout(() => this.burst(70, origin, true), at))
      if (navigator.vibrate) navigator.vibrate([ 40, 60, 40, 60, 40, 60, 120, 80, 200 ])
    } else if (this.confettiValue > 0) {
      this.burst(this.confettiValue)
      if (navigator.vibrate) navigator.vibrate([ 25, 40, 25 ])
    }
  }

  burst(count, origin = "50%", gold = false) {
    this.layers ||= []
    const layer = document.createElement("div")
    layer.className = "confetti"
    layer.setAttribute("aria-hidden", "true")
    for (let i = 0; i < count; i++) {
      const piece = document.createElement("span")
      piece.className = "confetti__p"
      const set = (name, value) => piece.style.setProperty(name, value)
      set("--x", `${(Math.random() - 0.5) * 90}vw`)
      set("--up", `${18 + Math.random() * 30}vh`)
      set("--fall", `${30 + Math.random() * 45}vh`)
      set("--r", `${(Math.random() - 0.5) * 1000}deg`)
      set("--w", `${6 + Math.random() * 7}px`)
      set("--d", `${Math.random() * 0.3}s`)
      set("--c", gold && i % 3 === 0 ? GOLD[i % GOLD.length] : COLORS[i % COLORS.length])
      if (origin !== "50%") set("--ox", origin)
      layer.appendChild(piece)
    }
    document.body.appendChild(layer)
    this.layers.push(layer)
    setTimeout(() => layer.remove(), 3200)
  }
}
