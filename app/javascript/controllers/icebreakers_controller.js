import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["list"]
  static values = { pool: Array, batchSize: { type: Number, default: 4 } }

  shuffle(event) {
    event?.preventDefault()
    if (!this.hasListTarget || !this.poolValue?.length) return

    const picks = this.pickN(this.poolValue, this.batchSizeValue)
    this.listTarget.innerHTML = ""
    for (const prompt of picks) {
      const li = document.createElement("li")
      const btn = document.createElement("button")
      btn.type = "button"
      btn.className = "icebreaker-chip"
      btn.dataset.action = "click->chat#useIcebreaker"
      btn.dataset.chatPromptParam = prompt
      btn.textContent = prompt
      li.appendChild(btn)
      this.listTarget.appendChild(li)
    }
  }

  pickN(pool, n) {
    const copy = pool.slice()
    for (let i = copy.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1))
      ;[copy[i], copy[j]] = [copy[j], copy[i]]
    }
    return copy.slice(0, Math.min(n, copy.length))
  }
}
