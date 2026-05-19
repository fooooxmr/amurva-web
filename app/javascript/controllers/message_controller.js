import { Controller } from "@hotwired/stimulus"

// E11 reactions: per-message «+» / long-press / right-click открывает
// emoji-picker и шлёт POST в `/conversations/:id/reactions` с `mid`.
// Snapshot реакций приходит обратно через ActionCable как событие
// `reaction_updated` и обрабатывается в chat_controller#received.
const EMOJI_PICKER_LIST = ["👍", "❤️", "😂", "🔥", "😢", "🙏"]

export default class extends Controller {
  static targets = ["trigger", "reactions"]

  connect() {
    // Mobile long-press → открыть picker. 380ms — компромисс между
    // случайным тапом и удобством для людей со «своим» темпом.
    this.touchTimer = null
    this.element.addEventListener("touchstart", this.onTouchStart, { passive: true })
    this.element.addEventListener("touchend",   this.onTouchEnd,   { passive: true })
    this.element.addEventListener("touchmove",  this.onTouchEnd,   { passive: true })

    // Делегированный клик на готовых snapshot-чипах — toggle того же emoji.
    this.element.addEventListener("click", this.onChipClick)
  }

  disconnect() {
    this.element.removeEventListener("touchstart", this.onTouchStart)
    this.element.removeEventListener("touchend",   this.onTouchEnd)
    this.element.removeEventListener("touchmove",  this.onTouchEnd)
    this.element.removeEventListener("click",      this.onChipClick)
    this.closePicker()
  }

  onTouchStart = (event) => {
    if (event.target.closest(".chat-message__react-trigger")) return
    if (event.target.closest(".chat-reaction")) return
    this.touchTimer = setTimeout(() => this.openPicker(event), 380)
  }

  onTouchEnd = () => {
    if (this.touchTimer) clearTimeout(this.touchTimer)
    this.touchTimer = null
  }

  onChipClick = (event) => {
    const chip = event.target.closest(".chat-reaction")
    if (!chip) return
    event.preventDefault()
    this.toggle(chip.dataset.emoji)
  }

  openPicker(event) {
    if (event && typeof event.preventDefault === "function") event.preventDefault()

    if (this.pickerEl) {
      this.closePicker()
      return
    }

    const picker = document.createElement("div")
    picker.className = "chat-reaction-picker"
    picker.setAttribute("role", "menu")
    picker.innerHTML = EMOJI_PICKER_LIST.map((e) =>
      `<button type="button" class="chat-reaction-picker__btn" data-emoji="${e}" role="menuitem">${e}</button>`
    ).join("")
    picker.addEventListener("click", (ev) => {
      const btn = ev.target.closest(".chat-reaction-picker__btn")
      if (!btn) return
      this.toggle(btn.dataset.emoji)
      this.closePicker()
    })
    this.element.appendChild(picker)
    this.pickerEl = picker

    // Закрыть по клику вне picker'а.
    this.outsideListener = (ev) => {
      if (!this.pickerEl) return
      if (this.pickerEl.contains(ev.target)) return
      this.closePicker()
    }
    setTimeout(() => document.addEventListener("click", this.outsideListener), 0)
  }

  closePicker() {
    if (this.pickerEl) {
      this.pickerEl.remove()
      this.pickerEl = null
    }
    if (this.outsideListener) {
      document.removeEventListener("click", this.outsideListener)
      this.outsideListener = null
    }
  }

  async toggle(emoji) {
    const mid = this.element.dataset.messageId
    if (!mid) return

    const conversationId = this.element.closest("[data-controller~='chat']")
                                       ?.dataset.chatConversationIdValue
    if (!conversationId) return

    const csrf = document.querySelector("meta[name='csrf-token']")?.content
    try {
      await fetch(`/conversations/${conversationId}/reactions`, {
        method: "POST",
        credentials: "same-origin",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrf || "",
          "Accept": "application/json"
        },
        body: JSON.stringify({ mid, emoji })
      })
      // Дальнейшее обновление UI приходит через ActionCable broadcast,
      // чтобы оба собеседника увидели согласованное состояние.
    } catch (e) {
      // Молча — следующий клик попробует ещё раз. Без модалок.
      console.warn("[message] reaction toggle failed", e)
    }
  }
}
