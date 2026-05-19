import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

// Фоновый «слушатель» MatchingChannel. Подключается из layout, если
// `current_user.matching?` и юзер сейчас НЕ на /matching и НЕ внутри
// /conversations/*. Когда сервер бродкастит `event: "paired"`,
// controller строит sticky-CTA-тост: «Собеседник найден — Открыть
// чат». Клик ведёт в /conversations/:id, авто-dismiss через 15 секунд.
// Дубликаты гасятся через localStorage: один paired_<id> токен
// предотвращает повторный показ при перезагрузке и при переходах
// между вкладками приложения.
const AUTO_DISMISS_MS = 15000
const SEEN_PREFIX     = "amurva:paired_seen:"
const SEEN_TTL_MS     = 30 * 60 * 1000 // 30 минут

export default class extends Controller {
  static values = {
    openLabel: String,
    foundLabel: String,
    hintLabel: String,
    closeLabel: { type: String, default: "Скрыть" }
  }

  connect() {
    this.consumer = createConsumer()
    this.subscription = this.consumer.subscriptions.create("MatchingChannel", {
      received: (data) => {
        if (data.event !== "paired" || !data.conversation_id) return
        if (this.alreadySeen(data.conversation_id)) return
        if (this.onSameConversationPage(data.conversation_id)) return
        this.showPairedToast(data.conversation_id)
      }
    })
  }

  disconnect() {
    this.subscription?.unsubscribe()
    this.consumer?.disconnect()
    this.hideToast()
    if (this.autoDismissTimer) clearTimeout(this.autoDismissTimer)
  }

  onSameConversationPage(conversationId) {
    return window.location.pathname === `/conversations/${conversationId}`
  }

  alreadySeen(conversationId) {
    try {
      const key = SEEN_PREFIX + conversationId
      const raw = window.localStorage.getItem(key)
      if (!raw) return false
      const ts = parseInt(raw, 10)
      if (!Number.isFinite(ts)) return false
      if (Date.now() - ts > SEEN_TTL_MS) {
        window.localStorage.removeItem(key)
        return false
      }
      return true
    } catch (_e) {
      return false
    }
  }

  markSeen(conversationId) {
    try {
      window.localStorage.setItem(SEEN_PREFIX + conversationId, String(Date.now()))
    } catch (_e) { /* private mode */ }
  }

  hideToast() {
    if (!this.toastEl) return
    this.toastEl.classList.remove("match-found-toast--in")
    const el = this.toastEl
    this.toastEl = null
    setTimeout(() => el.remove(), 200)
  }

  showPairedToast(conversationId) {
    this.hideToast()

    const url = `/conversations/${conversationId}`
    const toast = document.createElement("div")
    toast.className = "match-found-toast"
    toast.setAttribute("role", "status")
    toast.innerHTML = `
      <a class="match-found-toast__link" href="${url}">
        <span class="match-found-toast__icon" aria-hidden="true">🎉</span>
        <span class="match-found-toast__body">
          <span class="match-found-toast__title"></span>
          <span class="match-found-toast__hint"></span>
        </span>
        <span class="match-found-toast__cta"></span>
      </a>
      <button type="button" class="match-found-toast__close" aria-label=""></button>
    `
    toast.querySelector(".match-found-toast__title").textContent = this.foundLabelValue
    toast.querySelector(".match-found-toast__hint").textContent  = this.hintLabelValue
    toast.querySelector(".match-found-toast__cta").textContent   = this.openLabelValue

    const closeBtn = toast.querySelector(".match-found-toast__close")
    closeBtn.setAttribute("aria-label", this.closeLabelValue)
    closeBtn.textContent = "×"
    closeBtn.addEventListener("click", (e) => {
      e.preventDefault()
      e.stopPropagation()
      this.markSeen(conversationId)
      this.hideToast()
    })

    // Клик по ссылке = тoast выполнил миссию, гасим и помечаем seen.
    toast.querySelector(".match-found-toast__link").addEventListener("click", () => {
      this.markSeen(conversationId)
      this.hideToast()
    })

    document.body.appendChild(toast)
    this.toastEl = toast
    requestAnimationFrame(() => toast.classList.add("match-found-toast--in"))

    if (this.autoDismissTimer) clearTimeout(this.autoDismissTimer)
    this.autoDismissTimer = setTimeout(() => {
      this.markSeen(conversationId)
      this.hideToast()
    }, AUTO_DISMISS_MS)
  }
}
