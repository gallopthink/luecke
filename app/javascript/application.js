import "@hotwired/turbo-rails"
import "controllers"
import { registerServiceWorker } from "service_worker_registration"

// Turbo's progress bar injects one inline <style> (allowed: style-src carries the per-request nonce, see
// config/initializers/content_security_policy.rb). Pages are fast and server-rendered, so the bar itself stays switched off.
if (window.Turbo) {
  if (Turbo.config?.drive) Turbo.config.drive.progressBarDelay = 2147483647
  else if (typeof Turbo.setProgressBarDelay === "function") Turbo.setProgressBarDelay(2147483647)
}

// Native shells (Hotwire Native) drop the chrome through this class.
try {
  if (/Turbo Native/.test(navigator.userAgent)) document.body.classList.add("is-native")
} catch (_) { /* ignore */ }

registerServiceWorker()

// An answer inside the exercise frame can lead to a whole page (the gender check of the quiz, 2026-12-13: "Content missing"). When the
// response has no matching frame, show that page in full instead of Turbo's "Content missing".
document.addEventListener("turbo:frame-missing", (event) => {
  const { response, visit } = event.detail
  if (!response) return
  event.preventDefault()
  visit(response.url)
})

// Word translations (.gl, UiHelper#glossed): open on click or Enter, close on a second click / Escape / a click elsewhere. The first
// opening of a word on a page is sent to /nachschlagen, which makes it a word to learn (owner, 2026-12-13).
const looked = new Set()
const closeGlosses = (except) => document.querySelectorAll(".gl.is-open").forEach((el) => { if (el !== except) el.classList.remove("is-open") })
const openGloss = (el) => {
  const open = !el.classList.contains("is-open")
  closeGlosses(el)
  el.classList.toggle("is-open", open)
  const lemma = el.dataset.lemma
  if (!open || !lemma || looked.has(lemma)) return
  looked.add(lemma)
  const token = document.querySelector('meta[name="csrf-token"]')?.content
  fetch("/nachschlagen", { // api-parity: reviewed (HTML-side look-up record, LookupsController)
                           method: "POST", headers: { "Content-Type": "application/json", "X-CSRF-Token": token || "" },
                           body: JSON.stringify({ lemma, word: el.textContent }) }).catch(() => {})
}
document.addEventListener("click", (event) => {
  const el = event.target.closest(".gl")
  if (el) { event.preventDefault(); openGloss(el) } else closeGlosses(null)
})
document.addEventListener("keydown", (event) => {
  const el = event.target.closest?.(".gl")
  if (el && (event.key === "Enter" || event.key === " ")) { event.preventDefault(); openGloss(el) }
  if (event.key === "Escape") closeGlosses(null)
})
document.addEventListener("turbo:load", () => looked.clear())
