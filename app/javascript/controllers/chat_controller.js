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
    typingLabel: { type: String, default: "Собеседник печатает…" },
    replyToYou: { type: String, default: "Вы" },
    replyToPeer: { type: String, default: "Собеседник" },
    replyPrefix: { type: String, default: "Ответ" },
    suspiciousTitle: { type: String, default: "Подозрительный контент" },
    suspiciousReveal: { type: String, default: "Показать" },
    suspiciousReport: { type: String, default: "Сообщить" },
    suspiciousBlock: { type: String, default: "Заблокировать" }
  }
  static targets = [
    "list", "input", "form", "scroll",
    "moderationBanner", "piiBanner", "typingIndicator",
    "replyPreview", "replyPreviewTitle", "replyPreviewText"
  ]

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

  // E11.2 reply: ставим/снимаем reply-state. Сам payload в `deliver`
  // подцепит mid из `data-reply-to-mid`. Никакого глобального стейта —
  // только DOM-атрибут, чтобы при reload состояние просто исчезло.
  startReply(detail) {
    if (!this.hasReplyPreviewTarget) return
    const mid     = detail.mid
    const sender  = detail.sender
    const preview = detail.preview || ""
    if (!mid) return

    const who = sender === this.selfIdValue ? this.replyToYouValue : this.replyToPeerValue
    this.replyPreviewTitleTarget.textContent = `${this.replyPrefixValue} · ${who}`
    this.replyPreviewTextTarget.textContent  = preview
    this.replyPreviewTarget.dataset.replyToMid = mid
    this.replyPreviewTarget.hidden = false
    this.inputTarget?.focus()
  }

  cancelReply() {
    if (!this.hasReplyPreviewTarget) return
    this.replyPreviewTarget.hidden = true
    this.replyPreviewTarget.dataset.replyToMid = ""
    this.replyPreviewTitleTarget.textContent = ""
    this.replyPreviewTextTarget.textContent  = ""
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
        // E15: если backend знает mid конкретного подозрительного
        // сообщения — маскируем именно его (blur + overlay), а не
        // вешаем общий баннер сверху чата. Старый поведение остаётся
        // fallback'ом для системных предупреждений без mid.
        if (data.mid) {
          this.markSuspicious(data.mid, data.code, data.message)
        } else {
          this.showModerationWarning(data.message)
        }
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

    if (data.event === "message_edited") {
      this.applyEdit(data.mid, data.body)
      return
    }

    if (data.event === "message_deleted") {
      this.applyDelete(data.mid)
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
    const replyToMid = this.hasReplyPreviewTarget ? this.replyPreviewTarget.dataset.replyToMid : ""
    const payload = { message: body }
    if (replyToMid) payload.reply_to_mid = replyToMid
    this.subscription.perform("speak", payload)
    this.inputTarget.value = ""
    this.cancelReply()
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
    li.dataset.controller = "message"
    li.dataset.action = "contextmenu->message#openPicker"

    let quoteHtml = ""
    if (data.reply_to && data.reply_to.mid) {
      const r = data.reply_to
      const who = r.sender === this.selfIdValue ? this.replyToYouValue : this.replyToPeerValue
      quoteHtml = `
        <button type="button"
                class="chat-message__quote"
                data-action="click->message#scrollToOriginal"
                data-reply-to-mid="${this.escape(r.mid)}">
          <span class="chat-message__quote-bar" aria-hidden="true"></span>
          <span class="chat-message__quote-body">
            <span class="chat-message__quote-sender">${this.escape(who)}</span>
            <span class="chat-message__quote-text">${this.escape((r.preview || "").slice(0, 120))}</span>
          </span>
        </button>
      `
    }

    const replyTriggerHtml = mine ? "" : `
      <button type="button"
              class="chat-message__reply-trigger"
              data-action="click->message#startReply">↩</button>
    `

    li.innerHTML = `
      ${quoteHtml}
      <span class="chat-message__body">${this.escape(data.body)}</span>
      <button type="button"
              class="chat-message__react-trigger"
              data-action="click->message#openPicker">+</button>
      ${replyTriggerHtml}
      <ul class="chat-message__reactions" hidden></ul>
    `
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

  // E15: маркирует конкретное сообщение peer'а как «подозрительное».
  // Контент блюрится, оверлей предлагает «Показать всё равно» /
  // «Сообщить» / «Заблокировать». Все три действия — обычные
  // server-side flows, поэтому даже если JS не успел отработать,
  // backend всё равно знает о флаге (FlaggedMessage уже создан).
  markSuspicious(mid, code, hint) {
    if (!mid) return
    const li = this.listTarget.querySelector(`[data-message-id="${this.cssEscape(mid)}"]`)
    if (!li || li.classList.contains("chat-message--suspicious")) return

    li.classList.add("chat-message--suspicious")
    const overlay = document.createElement("div")
    overlay.className = "chat-message__suspicious-overlay"
    overlay.setAttribute("role", "alert")
    const safeHint = this.escape(hint || "")
    const safeCode = this.escape(code || "")
    overlay.innerHTML = `
      <div class="chat-message__suspicious-body">
        <span class="chat-message__suspicious-icon" aria-hidden="true">⚠</span>
        <div class="chat-message__suspicious-text">
          <strong class="chat-message__suspicious-title" data-code="${safeCode}">
            ${this.escape(this.suspiciousTitleValue || "Подозрительный контент")}
          </strong>
          <span class="chat-message__suspicious-hint">${safeHint}</span>
        </div>
      </div>
      <div class="chat-message__suspicious-actions">
        <button type="button" class="btn btn-secondary btn-xs" data-action="chat#revealSuspicious">${this.escape(this.suspiciousRevealValue || "Показать")}</button>
        <button type="button" class="btn btn-secondary btn-xs" data-action="chat#reportSuspicious">${this.escape(this.suspiciousReportValue || "Сообщить")}</button>
        <button type="button" class="btn btn-secondary btn-xs btn-danger" data-action="chat#blockSuspicious">${this.escape(this.suspiciousBlockValue || "Заблокировать")}</button>
      </div>
    `
    li.appendChild(overlay)
  }

  revealSuspicious(event) {
    const li = event.target.closest(".chat-message")
    if (!li) return
    li.classList.remove("chat-message--suspicious")
    li.querySelector(".chat-message__suspicious-overlay")?.remove()
  }

  async reportSuspicious(event) {
    const li = event.target.closest(".chat-message")
    if (!li) return
    await this.submitFormAction("report")
    li.querySelector(".chat-message__suspicious-actions")?.classList.add("chat-message__suspicious-actions--done")
  }

  async blockSuspicious(event) {
    const li = event.target.closest(".chat-message")
    if (!li) return
    await this.submitFormAction("block")
  }

  async submitFormAction(action) {
    const conversationId = this.conversationIdValue
    if (!conversationId) return
    const csrf = document.querySelector("meta[name='csrf-token']")?.content
    try {
      const url = action === "report"
        ? `/conversations/${conversationId}/report`
        : `/conversations/${conversationId}/block`
      const body = new URLSearchParams()
      if (action === "report") body.set("reason", "suspicious")
      await fetch(url, {
        method: "POST",
        credentials: "same-origin",
        headers: {
          "Content-Type": "application/x-www-form-urlencoded",
          "X-CSRF-Token": csrf || "",
          "Accept": "text/html"
        },
        body: body.toString()
      })
      if (action === "block") window.location.href = "/"
    } catch (e) {
      console.warn(`[chat] ${action} failed`, e)
    }
  }

  applyEdit(mid, body) {
    if (!mid) return
    const li = this.listTarget.querySelector(`[data-message-id="${this.cssEscape(mid)}"]`)
    if (!li) return
    const bodyEl = li.querySelector(".chat-message__body")
    if (bodyEl) bodyEl.textContent = body
    if (!li.querySelector(".chat-message__edited")) {
      const tag = document.createElement("span")
      tag.className = "chat-message__edited"
      tag.textContent = "(изменено)"
      bodyEl?.after(tag)
    }
  }

  applyDelete(mid) {
    if (!mid) return
    const li = this.listTarget.querySelector(`[data-message-id="${this.cssEscape(mid)}"]`)
    if (!li) return
    li.classList.add("chat-message--deleted")
    const bodyEl = li.querySelector(".chat-message__body")
    if (bodyEl) bodyEl.textContent = ""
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
