import { Controller } from "@hotwired/stimulus"

// Shows the offline strip while the browser reports no connection (docs/03-ux.md, states.html frame 2).
export default class extends Controller {
  connect() {
    this.update = () => { this.element.hidden = navigator.onLine !== false }
    window.addEventListener("online", this.update)
    window.addEventListener("offline", this.update)
    this.update()
  }

  disconnect() {
    window.removeEventListener("online", this.update)
    window.removeEventListener("offline", this.update)
  }
}
