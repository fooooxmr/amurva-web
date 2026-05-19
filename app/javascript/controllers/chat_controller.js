import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

const PII_PATTERNS = [
  /(?:\+?7|8)?[\s-]?\(?\d{3}\)?[\s-]?\d{3}[\s-]?\d{2}[\s-]?\d{2}/,
  /@[\w._]{2,}/,
  /https?:\/\//i
]

const TOAST_TTL_MS = 4500
// typing throttle: не чаще одного `typing` события в 2 секунды;
// peer-сторона прячет индикатор спустя 4 секунды без нового пинка.
const TYPING_THROTTLE_MS = 2000
const TYPING_HIDE_MS     = 4000

export default class extends Controller {
  static values = {
    conversationId: String,
    selfId: String,
    ended: Boolean,
    sendErrors: Object,
    piiTitle: String,
    piiHint: String,
    piiSendAnyway: String,
    piiEdit: String,
    promotedTitle: String,
    promotedHint: String,
    promotedCta: String,
    typingLabel: { type: String, default: "Собеседник печатает…" }
  }
  static targets = ["list", "input", "form", "scroll", "moderationBanner", "piiBanner", "typingIndicator"]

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
    if (this.toastTimer)      clearTimeout(this.toastTimer)
    if (this.typingHideTimer) clearTimeout(this.typingHideTimer)
  }

  // Локальный input listener — шлёт `typing` peer'у не чаще
  // одного раза в TYPING_THROTTLE_MS. Реализован руками (без
  // lodash) ради zero-dep.
  onInput() {
    if (this.endedValue) return
    const now = Date.now()
    if (this.lastTypingSentAt && (now - this.lastTypingSentAt) < TYPING_THROTTLE_MS) return
    this.lastTypingSentAt = now
    try { this.subscription?.perform("typing") } catch (_e) { /* no-op */ }
  }

  submit(event) {
    event.preventDefault()
    const body = this.inputTarget.value.trim()
    if (!body) return

    if (this.containsPii(body)) {
      this.showPiiBanner(body)
      return
    }

    this.deliver(body)
  }

  useIcebreaker(event) {
    if (this.endedValue) return
    const prompt = event.params.prompt
    if (!prompt) return

    this.inputTarget.value = prompt
    this.inputTarget.focus()
  }

  confirmPii() {
    const body = this.pendingPiiBody
    this.hidePiiBanner()
    if (body) this.deliver(body)
  }

  cancelPii() {
    this.hidePiiBanner()
    this.inputTarget?.focus()
  }

  received(data) {
    if (data.event === "ended") {
      if (data.actor_anon_id && data.actor_anon_id === this.selfIdValue) {
        return
      }
      window.location.reload()
      return
    }

    if (data.event === "promoted_to_persistent") {
      this.showPromotedBanner()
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
      this.hideTypingIndicator()
      return
    }

    if (data.event === "reaction_updated") {
      this.updateReactions(data.mid, data.reactions || {})
      return
    }

    if (data.event === "typing") {
      if (data.from && data.from !== this.selfIdValue) {
        this.showTypingIndicator()
      }
    }
  }

  showTypingIndicator() {
    if (!this.hasTypingIndicatorTarget) return
    const target = this.typingIndicatorTarget
    target.textContent = this.typingLabelValue
    target.hidden = false
    target.classList.add("chat-typing--visible")
    if (this.typingHideTimer) clearTimeout(this.typingHideTimer)
    this.typingHideTimer = setTimeout(() => this.hideTypingIndicator(), TYPING_HIDE_MS)
  }

  hideTypingIndicator() {
    if (!this.hasTypingIndicatorTarget) return
    this.typingIndicatorTarget.hidden = true
    this.typingIndicatorTarget.classList.remove("chat-typing--visible")
    if (this.typingHideTimer) clearTimeout(this.typingHideTimer)
    this.typingHideTimer = null
  }

  showPromotedBanner() {
    if (this.promotedBannerEl) return
    const banner = document.createElement("div")
    banner.className = "chat-promoted-banner"
    banner.setAttribute("role", "status")
    banner.innerHTML = `
      <span class="chat-promoted-banner__icon" aria-hidden="true">★★</span>
      <span class="chat-promoted-banner__body">
        <span class="chat-promoted-banner__title"></span>
        <span class="chat-promoted-banner__hint"></span>
      </span>
      <a class="chat-promoted-banner__cta" href="/favorites"></a>
    `
    banner.querySelector(".chat-promoted-banner__title").textContent = this.promotedTitleValue || "Чат сохранён в Избранном"
    banner.querySelector(".chat-promoted-banner__hint").textContent  = this.promotedHintValue  || "Продолжайте общение оттуда"
    banner.querySelector(".chat-promoted-banner__cta").textContent   = this.promotedCtaValue   || "Открыть Избранное →"
    this.element.prepend(banner)
    this.promotedBannerEl = banner
  }

  deliver(body) {
    this.clearEmptyState()
    this.subscription.perform("speak", { message: body })
    this.inputTarget.value = ""
  }

  appendMessage(data) {
    this.clearEmptyState()

    // Дедупликация: если сервер уже прислал нам сообщение, которое
    // мы успели увидеть (рендер на сервере + WebSocket-echo), не
    // дублируем. Адресуем через `data-message-id`. Тот же механизм
    // потом позволит реактивно обновлять реакции/edit/delete на
    // конкретный <li> без перерисовки всего списка.
    const mid = data.mid || data.id
    if (mid && this.listTarget.querySelector(`[data-message-id="${this.cssEscape(mid)}"]`)) {
      return
    }

    const li = document.createElement("li")
    const mine = data.sender === this.selfIdValue
    li.className = mine ? "chat-message chat-message--mine" : "chat-message chat-message--theirs"
    if (mid) li.dataset.messageId = mid
    li.innerHTML = `<span class="chat-message__body">${this.escape(data.body)}</span>`
    this.listTarget.appendChild(li)
    this.scrollToBottom()
  }

  // Перерисовывает чипы реакций под конкретным сообщением. Источник
  // правды — серверный snapshot (Hash<emoji, count>); мы НЕ пытаемся
  // мерджить локальное состояние, чтобы не разойтись с peer'ом.
  updateReactions(mid, reactions) {
    if (!mid) return
    const li = this.listTarget.querySelector(`[data-message-id="${this.cssEscape(mid)}"]`)
    if (!li) return
    const ul = li.querySelector(".chat-message__reactions")
    if (!ul) return

    const entries = Object.entries(reactions)
    if (entries.length === 0) {
      ul.hidden = true
      ul.innerHTML = ""
      return
    }

    ul.hidden = false
    ul.innerHTML = entries.map(([emoji, count]) => `
      <li class="chat-reaction" data-emoji="${this.escape(emoji)}">
        <span class="chat-reaction__emoji" aria-hidden="true">${this.escape(emoji)}</span>
        <span class="chat-reaction__count">${count}</span>
      </li>
    `).join("")
  }

  cssEscape(value) {
    // CSS.escape доступен везде, кроме совсем старых браузеров,
    // которые мы уже отсекаем `allow_browser :modern`.
    return window.CSS && CSS.escape ? CSS.escape(value) : String(value).replace(/["\\]/g, "\\$&")
  }

  showModerationWarning(message) {
    if (!this.hasModerationBannerTarget) return

    this.moderationBannerTarget.textContent = message
    this.moderationBannerTarget.hidden = false
  }

  showPiiBanner(body) {
    this.pendingPiiBody = body
    if (!this.hasPiiBannerTarget) {
      if (window.confirm(this.piiHintValue)) this.deliver(body)
      return
    }
    this.piiBannerTarget.hidden = false
  }

  hidePiiBanner() {
    this.pendingPiiBody = null
    if (this.hasPiiBannerTarget) this.piiBannerTarget.hidden = true
  }

  showSendError(code) {
    const messages = this.sendErrorsValue || {}
    const message = messages[code] || messages.generic || ""
    if (!message) {
      console.warn("[chat] no send-error i18n for", code, messages)
      return
    }
    this.showToast(message)
  }

  showToast(message) {
    if (this.toastEl) this.toastEl.remove()
    const toast = document.createElement("div")
    toast.className = "chat-toast"
    toast.setAttribute("role", "status")
    toast.setAttribute("tabindex", "0")
    toast.textContent = message
    const dismiss = () => {
      toast.remove()
      this.toastEl = null
      if (this.toastTimer) clearTimeout(this.toastTimer)
    }
    toast.addEventListener("click", dismiss)
    this.element.appendChild(toast)
    this.toastEl = toast
    if (this.toastTimer) clearTimeout(this.toastTimer)
    this.toastTimer = setTimeout(dismiss, TOAST_TTL_MS)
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
