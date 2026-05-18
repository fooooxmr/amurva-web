import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

const PII_PATTERNS = [
  /(?:\+?7|8)?[\s-]?\(?\d{3}\)?[\s-]?\d{3}[\s-]?\d{2}[\s-]?\d{2}/,
  /@[\w._]{2,}/,
  /https?:\/\//i
]

export default class extends Controller {
  static values = { conversationId: String, selfId: String, ended: Boolean, piiWarning: String }
  static targets = ["list", "input", "form", "scroll", "moderationBanner"]

  connect() {
    if (this.endedValue) return
    this.consumer = createConsumer()
    this.subscription = this.consumer.subscriptions.create(
      {
        channel: "ConversationChannel",
        conversation_id: this.conversationIdValue
      },
      {
        received: (data) => this.received(data),
        connected: () => this.element.classList.add("chat--live")
      }
    )
    this.scrollToBottom()
  }

  disconnect() {
    this.subscription?.unsubscribe()
    this.consumer?.disconnect()
  }

  submit(event) {
    event.preventDefault()
    const body = this.inputTarget.value.trim()
    if (!body) return

    if (this.containsPii(body) && !window.confirm(this.piiWarningValue)) {
      return
    }

    this.clearEmptyState()
    this.subscription.perform("speak", { message: body })
    this.inputTarget.value = ""
  }

  useIcebreaker(event) {
    if (this.endedValue) return
    const prompt = event.params.prompt
    if (!prompt) return

    this.inputTarget.value = prompt
    this.inputTarget.focus()
  }

  received(data) {
    if (data.event === "ended") {
      if (data.actor_anon_id && data.actor_anon_id === this.selfIdValue) {
        return
      }
      window.location.reload()
      return
    }

    if (data.event === "error") {
      this.showSendError(data.code)
      return
    }

    if (data.event === "moderation_warning") {
      if (data.target === this.selfIdValue) {
        this.showModerationWarning(data.message)
      }
      return
    }

    if (data.event === "message") {
      this.appendMessage(data)
    }
  }

  appendMessage(data) {
    this.clearEmptyState()

    const li = document.createElement("li")
    const mine = data.sender === this.selfIdValue
    li.className = mine ? "chat-message chat-message--mine" : "chat-message chat-message--theirs"
    li.innerHTML = `<span class="chat-message__body">${this.escape(data.body)}</span>`
    this.listTarget.appendChild(li)
    this.scrollToBottom()
  }

  showModerationWarning(message) {
    if (!this.hasModerationBannerTarget) return

    this.moderationBannerTarget.textContent = message
    this.moderationBannerTarget.hidden = false
  }

  showSendError(code) {
    const messages = {
      blocked: "Сообщение заблокировано правилами безопасности.",
      banned: "Доступ ограничен.",
      blank: "Введите сообщение.",
      too_long: "Сообщение слишком длинное.",
      conversation_ended: "Разговор уже завершён.",
      forbidden: "Нельзя отправить сообщение в этот чат."
    }
    window.alert(messages[code] || "Не удалось отправить сообщение.")
  }

  containsPii(text) {
    return PII_PATTERNS.some((pattern) => pattern.test(text))
  }

  clearEmptyState() {
    this.element.querySelector(".chat-empty")?.remove()
  }

  scrollToBottom() {
    const el = this.hasScrollTarget ? this.scrollTarget : this.listTarget
    el.scrollTop = el.scrollHeight
  }

  escape(text) {
    const div = document.createElement("div")
    div.textContent = text
    return div.innerHTML
  }
}
