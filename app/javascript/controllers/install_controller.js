import { Controller } from "@hotwired/stimulus"

// PWA install hint (docs/03-ux.md section 11). The server renders this only for registered users after at least
// one completed round (guests see "Erst Fortschritt speichern" instead). Everything starts hidden:
//   Android/desktop Chrome: shown when `beforeinstallprompt` fires; "Installieren" calls prompt().
//   iOS Safari: no prompt exists, so the share-sheet instruction is shown (unless already standalone).
//   Standalone: the "installed" message is shown instead. "Später" hides the hint for 14 days (localStorage, try/catch).
const KEY = "lucke-install-later"
const DAYS = 14

export default class extends Controller {
  static targets = ["prompt", "ios", "installed", "button"]

  connect() {
    this.deferred = null
    if (this.standalone()) {
      this.show(this.hasInstalledTarget ? this.installedTarget : null)
      return
    }
    if (this.snoozed()) return
    this.onPrompt = (event) => {
      event.preventDefault()
      this.deferred = event
      this.show(this.hasPromptTarget ? this.promptTarget : null)
      if (this.hasButtonTarget) this.buttonTarget.hidden = false
    }
    window.addEventListener("beforeinstallprompt", this.onPrompt)
    this.onInstalled = () => this.show(this.hasInstalledTarget ? this.installedTarget : null, true)
    window.addEventListener("appinstalled", this.onInstalled)
    if (this.isIos() && this.hasIosTarget) this.show(this.iosTarget)
  }

  disconnect() {
    window.removeEventListener("beforeinstallprompt", this.onPrompt)
    window.removeEventListener("appinstalled", this.onInstalled)
  }

  async install(event) {
    event.preventDefault()
    if (!this.deferred) return
    this.deferred.prompt()
    try { await this.deferred.userChoice } catch (_) { /* ignore */ }
    this.deferred = null
    this.hideAll()
  }

  later(event) {
    event.preventDefault()
    try { localStorage.setItem(KEY, String(Date.now() + DAYS * 86400000)) } catch (_) { /* ignore */ }
    this.hideAll()
  }

  show(element, only = false) {
    if (only) this.hideAll()
    if (element) element.hidden = false
    this.element.hidden = false
  }

  hideAll() {
    for (const target of [this.promptTargets, this.iosTargets, this.installedTargets].flat()) target.hidden = true
    if (this.element.dataset.installBanner !== undefined) this.element.hidden = true
  }

  snoozed() {
    try {
      const until = Number(localStorage.getItem(KEY))
      return until > Date.now()
    } catch (_) { return false }
  }

  standalone() {
    return window.matchMedia("(display-mode: standalone)").matches || window.navigator.standalone === true
  }

  isIos() {
    return /iPad|iPhone|iPod/.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1)
  }
}
