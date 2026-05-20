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
    this.element.addEventListener("touchend",   this.onTouchEnd,   { passive: false })
    this.element.addEventListener("touchmove",  this.onTouchMove,  { passive: false })
    this.element.addEventListener("touchcancel", this.onTouchEnd,  { passive: true })

    // Делегированный клик на готовых snapshot-чипах — toggle того же emoji.
    this.element.addEventListener("click", this.onChipClick)
  }

  disconnect() {
    this.element.removeEventListener("touchstart", this.onTouchStart)
    this.element.removeEventListener("touchend",   this.onTouchEnd)
    this.element.removeEventListener("touchmove",  this.onTouchMove)
    this.element.removeEventListener("touchcancel", this.onTouchEnd)
    this.element.removeEventListener("click",      this.onChipClick)
    this.closePicker()
  }

  // E13 mobile UX:
  //   • long-press (380ms) → emoji picker
  //   • свайп ВПРАВО ≥ 60px на чужом сообщении → startReply
  // Свайп влево не используем — он часто конфликтует с back-gesture
  // браузера на iOS, ломая навигацию.
  onTouchStart = (event) => {
    if (event.target.closest(".chat-message__react-trigger")) return
    if (event.target.closest(".chat-message__owner-actions")) return
    if (event.target.closest(".chat-reaction")) return

    const touch = event.touches?.[0]
    if (!touch) return

    this.swipeStartX = touch.clientX
    this.swipeStartY = touch.clientY
    this.swipeOffset = 0
    this.swipeActive = false

    this.touchTimer = setTimeout(() => this.openPicker(event), 380)
  }

  onTouchMove = (event) => {
    if (this.swipeStartX == null) return

    const touch = event.touches?.[0]
    if (!touch) return

    const dx = touch.clientX - this.swipeStartX
    const dy = touch.clientY - this.swipeStartY

    // Считаем горизонтальным жестом, только если X-сдвиг доминирует
    // над Y и сам больше порога: иначе скролл странички ломаем.
    if (Math.abs(dx) > 12 && Math.abs(dx) > Math.abs(dy) * 1.4) {
      // Сначала отменяем long-press: пользователь явно делает свайп.
      if (this.touchTimer) {
        clearTimeout(this.touchTimer)
        this.touchTimer = null
      }
      const isPeerMsg = this.element.classList.contains("chat-message--theirs")
      if (isPeerMsg && dx > 0) {
        this.swipeActive = true
        this.swipeOffset = Math.min(dx, 90)
        this.element.style.transform = `translateX(${this.swipeOffset}px)`
        this.element.style.transition = "none"
        event.preventDefault()
      }
    }
  }

  onTouchEnd = () => {
    if (this.touchTimer) {
      clearTimeout(this.touchTimer)
      this.touchTimer = null
    }
    if (this.swipeActive) {
      const triggered = this.swipeOffset >= 60
      this.element.style.transition = "transform 180ms cubic-bezier(.2,.7,.2,1)"
      this.element.style.transform = "translateX(0)"
      this.swipeActive = false
      this.swipeStartX = null
      this.swipeStartY = null
      if (triggered) this.startReply({ preventDefault: () => {} })
    } else {
      this.swipeStartX = null
      this.swipeStartY = null
    }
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

  // E11.2: «↩» на чужом сообщении — поднимаем preview в chat-controller'е.
  // Передаём только то, что уже видно в DOM: mid, sender, превью текста.
  startReply(event) {
    if (event && typeof event.preventDefault === "function") event.preventDefault()
    const mid = this.element.dataset.messageId
    if (!mid) return

    const isMine = this.element.classList.contains("chat-message--mine")
    const body = this.element.querySelector(".chat-message__body")?.textContent || ""
    const chat = this.element.closest("[data-controller~='chat']")
    if (!chat) return

    const ctrl = this.application?.getControllerForElementAndIdentifier(chat, "chat")
    if (!ctrl || typeof ctrl.startReply !== "function") return

    ctrl.startReply({
      mid,
      sender: isMine ? ctrl.selfIdValue : "peer",
      preview: body.slice(0, 120)
    })
  }

  // E11.3 edit: превращает body-узел в input, шлёт PATCH при Enter,
  // отменяет правку при Escape или blur без изменений. Edit-window
  // проверяет backend; при просрочке возвращает 422, UI показывает toast.
  startEdit(event) {
    if (event) event.preventDefault?.()
    const mid = this.element.dataset.messageId
    if (!mid) return
    if (this.editingNode) return

    const body = this.element.querySelector(".chat-message__body")
    if (!body) return

    const original = body.textContent
    const input = document.createElement("input")
    input.type = "text"
    input.className = "chat-message__edit-input"
    input.value = original
    body.replaceWith(input)
    input.focus()
    input.select()
    this.editingNode = input

    const cleanup = () => {
      if (!this.editingNode) return
      const replacement = document.createElement("span")
      replacement.className = "chat-message__body"
      replacement.dataset.messageTarget = "body"
      replacement.textContent = this.editingNode.value || original
      this.editingNode.replaceWith(replacement)
      this.editingNode = null
    }

    input.addEventListener("keydown", (ev) => {
      if (ev.key === "Enter") {
        ev.preventDefault()
        const newBody = input.value.trim()
        if (newBody && newBody !== original) {
          this.submitEdit(mid, newBody)
        }
        cleanup()
      } else if (ev.key === "Escape") {
        ev.preventDefault()
        input.value = original
        cleanup()
      }
    })

    input.addEventListener("blur", cleanup, { once: true })
  }

  async submitEdit(mid, body) {
    const conversationId = this.element.closest("[data-controller~='chat']")?.dataset.chatConversationIdValue
    if (!conversationId) return
    const csrf = document.querySelector("meta[name='csrf-token']")?.content
    try {
      await fetch(`/conversations/${conversationId}/messages/${mid}`, {
        method: "PATCH",
        credentials: "same-origin",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrf || "",
          "Accept": "application/json"
        },
        body: JSON.stringify({ body })
      })
    } catch (e) {
      console.warn("[message] edit failed", e)
    }
  }

  // E11.3 delete: открывает мини-меню «удалить для себя / для всех»
  // прямо рядом с сообщением. Без модалок (раз ругают модалки), без
  // confirm'ов — backend всё равно валидирует окно и владельца.
  openDeleteMenu(event) {
    if (event) event.preventDefault?.()
    if (this.deleteMenuEl) {
      this.closeDeleteMenu()
      return
    }
    const menu = document.createElement("div")
    menu.className = "chat-delete-menu"
    menu.setAttribute("role", "menu")
    const labels = this.deleteLabels()
    menu.innerHTML = `
      <button type="button" class="chat-delete-menu__btn" data-scope="self" role="menuitem">${labels.self}</button>
      <button type="button" class="chat-delete-menu__btn chat-delete-menu__btn--danger" data-scope="all" role="menuitem">${labels.all}</button>
    `
    menu.addEventListener("click", (ev) => {
      const btn = ev.target.closest(".chat-delete-menu__btn")
      if (!btn) return
      this.submitDelete(btn.dataset.scope)
      this.closeDeleteMenu()
    })
    this.element.appendChild(menu)
    this.deleteMenuEl = menu

    this.deleteOutside = (ev) => {
      if (this.deleteMenuEl && !this.deleteMenuEl.contains(ev.target)) this.closeDeleteMenu()
    }
    setTimeout(() => document.addEventListener("click", this.deleteOutside), 0)
  }

  deleteLabels() {
    const chat = this.element.closest("[data-controller~='chat']")
    return {
      self: chat?.dataset.chatDeleteSelfValue || "For me",
      all:  chat?.dataset.chatDeleteAllValue  || "For everyone"
    }
  }

  closeDeleteMenu() {
    if (this.deleteMenuEl) {
      this.deleteMenuEl.remove()
      this.deleteMenuEl = null
    }
    if (this.deleteOutside) {
      document.removeEventListener("click", this.deleteOutside)
      this.deleteOutside = null
    }
  }

  async submitDelete(scope) {
    const mid = this.element.dataset.messageId
    if (!mid) return
    const conversationId = this.element.closest("[data-controller~='chat']")?.dataset.chatConversationIdValue
    if (!conversationId) return
    const csrf = document.querySelector("meta[name='csrf-token']")?.content
    try {
      await fetch(`/conversations/${conversationId}/messages/${mid}?scope=${scope}`, {
        method: "DELETE",
        credentials: "same-origin",
        headers: {
          "X-CSRF-Token": csrf || "",
          "Accept": "application/json"
        }
      })
      // scope=self peer'у не приходит — обновим UI у себя сразу.
      if (scope === "self") this.element.remove()
    } catch (e) {
      console.warn("[message] delete failed", e)
    }
  }

  // Клик по quote-блоку под сообщением: скроллит к оригиналу и кратко
  // подсвечивает его. Если оригинал уже не в DOM (например, скролл далеко
  // не дотягивается до старого) — просто игнорируем, без всплывашек.
  scrollToOriginal(event) {
    if (event && typeof event.preventDefault === "function") event.preventDefault()
    const targetMid = event?.currentTarget?.dataset?.replyToMid
    if (!targetMid) return

    const target = document.querySelector(
      `.chat-message[data-message-id="${this.cssEscape(targetMid)}"]`
    )
    if (!target) return
    target.scrollIntoView({ behavior: "smooth", block: "center" })
    target.classList.add("chat-message--highlighted")
    setTimeout(() => target.classList.remove("chat-message--highlighted"), 1400)
  }

  cssEscape(value) {
    return window.CSS && CSS.escape ? CSS.escape(value) : String(value).replace(/["\\]/g, "\\$&")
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
