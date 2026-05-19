import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

// Фоновый «слушатель» MatchingChannel. Подключается из layout, если
// `current_user.matching?` и юзер сейчас НЕ на странице /matching.
// Когда сервер бродкастит `event: "paired"`, controller строит sticky-
// CTA-тост: «Собеседник найден — Открыть чат». Клик переводит в
// /conversations/:id. Если юзер хочет проигнорировать — toast можно
// закрыть, MatchingChannel сохраняет state благодаря replay-paired
// в `MatchingChannel#subscribed`, так что после refresh CTA вернётся.
export default class extends Controller {
  static values = {
    openLabel: String,
    foundLabel: String,
    hintLabel: String
  }

  connect() {
    this.consumer = createConsumer()
    this.subscription = this.consumer.subscriptions.create("MatchingChannel", {
      received: (data) => {
        if (data.event === "paired" && data.conversation_id) {
          this.showPairedToast(data.conversation_id)
        }
      }
    })
  }

  disconnect() {
    this.subscription?.unsubscribe()
    this.consumer?.disconnect()
    this.toastEl?.remove()
    this.toastEl = null
  }

  showPairedToast(conversationId) {
    if (this.toastEl) this.toastEl.remove()

    const url = `/conversations/${conversationId}`
    const toast = document.createElement("a")
    toast.className = "match-found-toast"
    toast.href = url
    toast.setAttribute("role", "status")
    toast.innerHTML = `
      <span class="match-found-toast__icon" aria-hidden="true">🎉</span>
      <span class="match-found-toast__body">
        <span class="match-found-toast__title"></span>
        <span class="match-found-toast__hint"></span>
      </span>
      <span class="match-found-toast__cta"></span>
    `
    toast.querySelector(".match-found-toast__title").textContent = this.foundLabelValue
    toast.querySelector(".match-found-toast__hint").textContent  = this.hintLabelValue
    toast.querySelector(".match-found-toast__cta").textContent   = this.openLabelValue

    document.body.appendChild(toast)
    this.toastEl = toast
    requestAnimationFrame(() => toast.classList.add("match-found-toast--in"))
  }
}
