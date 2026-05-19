import { Controller } from "@hotwired/stimulus"

// Lightweight modal: toggled via data-action="modal#open" / "modal#close",
// renders a dialog with the matching `[data-modal-target="dialog"]`.
// Closes on backdrop click, Escape key, and any element with
// data-action="modal#close".
export default class extends Controller {
  static targets = ["dialog"]
  static values = { open: Boolean }

  connect() {
    this.boundKeyHandler = (event) => {
      if (event.key === "Escape" && this.openValue) this.close()
    }
    document.addEventListener("keydown", this.boundKeyHandler)
  }

  disconnect() {
    document.removeEventListener("keydown", this.boundKeyHandler)
  }

  open(event) {
    event?.preventDefault()
    if (!this.hasDialogTarget) return
    this.openValue = true
    this.dialogTarget.hidden = false
    document.body.classList.add("body-modal-open")
    const focusable = this.dialogTarget.querySelector(
      "[autofocus], button, [href], input, select, textarea"
    )
    focusable?.focus()
  }

  close(event) {
    event?.preventDefault()
    if (!this.hasDialogTarget) return
    this.openValue = false
    this.dialogTarget.hidden = true
    document.body.classList.remove("body-modal-open")
  }

  backdrop(event) {
    if (event.target === event.currentTarget) this.close()
  }
}
