import { Controller } from "@hotwired/stimulus"

// Toast notifications — самоудаляются после 4.5 секунд (или клика).
// Используется и для обычных flash, и для server-side ActionCable
// уведомлений. ARIA-роль приходит из шаблона: status / alert.
export default class extends Controller {
  static values = {
    timeout: { type: Number, default: 4500 }
  }

  connect() {
    requestAnimationFrame(() => this.element.classList.add("toast--in"))
    this.dismissTimer = window.setTimeout(() => this.dismiss(), this.timeoutValue)
  }

  disconnect() {
    if (this.dismissTimer) {
      window.clearTimeout(this.dismissTimer)
      this.dismissTimer = null
    }
  }

  dismiss() {
    this.element.classList.remove("toast--in")
    this.element.classList.add("toast--out")
    window.setTimeout(() => this.element.remove(), 250)
  }
}
