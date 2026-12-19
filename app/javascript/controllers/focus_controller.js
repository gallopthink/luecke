import { Controller } from "@hotwired/stimulus"

// Moves focus after something was rendered (docs/03-ux.md section 10).
//   data-controller="focus"              focuses [data-autofocus] inside, or the element itself when it carries it
//   data-focus-select-value="true"       also selects the text of an input (used for the answer field after an error)
// Works for content inserted by Turbo Streams (the controller connects when the node appears), so the "Weiter"
// button receives focus right after the feedback panel is rendered, and the answer field after "Weiter".
export default class extends Controller {
  static values = { select: Boolean }

  connect() {
    const target = this.element.matches("[data-autofocus]") ? this.element : this.element.querySelector("[data-autofocus]")
    if (!target) return
    // Wait one frame: the node must be in the document and laid out, and Turbo may still be rendering the body.
    requestAnimationFrame(() => {
      if (!target.isConnected) return
      // preventScroll: focusing the "Weiter" button below a long feedback panel must not scroll the page past the verdict. The page then
      // starts at its top, so the sentence and the verdict are seen first (owner, 2026-12-19: "the answer shows a screen half scrolled
      // down, the top is not visible at first"); Enter still presses the focused "Weiter".
      target.focus({ preventScroll: true })
      if (target.matches("button, input[type=submit]")) window.scrollTo({ top: 0, behavior: "auto" })
      if (this.selectValue && typeof target.select === "function") target.select()
    })
  }
}
