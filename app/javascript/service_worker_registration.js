// Registers /service-worker.js (app shell + offline page; see app/views/pwa/service-worker.js.erb).
// Registration never blocks the page and fails silently where service workers are not available
// (http on a non-localhost host, private windows, old browsers).
export function registerServiceWorker() {
  if (!("serviceWorker" in navigator)) return
  const secure = window.isSecureContext
  if (!secure) return
  const register = () => {
    navigator.serviceWorker.register("/service-worker.js", { scope: "/" }).catch(() => {})
  }
  if (document.readyState === "complete") register()
  else window.addEventListener("load", register, { once: true })
}
