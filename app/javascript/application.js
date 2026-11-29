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
