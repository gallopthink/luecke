import { Controller } from "@hotwired/stimulus"

// The level-up screen: confetti from the top of the page when it opens, and a short buzz on phones. Nothing happens with "reduce motion".
const COLORS = [ "#2E7D4B", "#1C4EA6", "#A35F00", "#6B3FA0", "#2F6FDE", "#B3261E", "#F5C518" ]

export default class extends Controller {
  static values = { count: { type: Number, default: 90 } }

  connect() {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    this.timer = setTimeout(() => this.burst(), 350)
  }

  disconnect() {
    clearTimeout(this.timer)
    this.layer?.remove()
  }

  burst() {
    const layer = document.createElement("div")
    layer.className = "confetti"
    layer.setAttribute("aria-hidden", "true")
    for (let i = 0; i < this.countValue; i++) {
      const piece = document.createElement("span")
      piece.className = "confetti__p"
      const set = (name, value) => piece.style.setProperty(name, value)
      set("--x", `${(Math.random() - 0.5) * 95}vw`)
      set("--up", `${20 + Math.random() * 35}vh`)
      set("--fall", `${35 + Math.random() * 50}vh`)
      set("--r", `${(Math.random() - 0.5) * 1100}deg`)
      set("--w", `${6 + Math.random() * 8}px`)
      set("--d", `${Math.random() * 0.5}s`)
      set("--c", COLORS[i % COLORS.length])
      layer.appendChild(piece)
    }
    document.body.appendChild(layer)
    this.layer = layer
    if (navigator.vibrate) navigator.vibrate([ 30, 50, 30, 50, 60 ])
    setTimeout(() => layer.remove(), 3600)
  }
}
