import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

// Глобальный controller, который держит подписку на UserNotificationsChannel
// и, пока вкладка браузера не активна (`document.visibilityState !==
// "visible"`), флешит document.title — как непрочитанное сообщение в
// мессенджере. При возвращении фокуса counter сбрасывается, title
// восстанавливается. Дополнительно ловит `paired` события из
// MatchingChannel: если match произошёл, пока юзер на другой вкладке,
// в title появляется звёздочка-индикатор.
//
// Это client-only state: считаем только то, что произошло пока
// вкладка открыта. Server-side persistent unread counters — задача
// отдельного PR (Redis SET user:<anon_id>:unread_conversations).
export default class extends Controller {
  static values = {
    activeChatId: String,
    onMatching:   Boolean,
    unreadLabel:  { type: String, default: "(★) " }
  }

  connect() {
    this.consumer = createConsumer()
    this.originalTitle = document.title
    this.unread = 0

    this.notificationsSub = this.consumer.subscriptions.create(
      "UserNotificationsChannel",
      { received: (data) => this.onNotification(data) }
    )

    // MatchingChannel — слушаем только если мы не на /matching (там
    // уже сидит matching_listener_controller) и не в активном чате
    // (там paired не приходит). Иначе будет двойной toast.
    if (!this.onMatchingValue) {
      this.matchingSub = this.consumer.subscriptions.create(
        "MatchingChannel",
        { received: (data) => this.onMatching(data) }
      )
    }

    this.visibilityHandler = () => {
      if (document.visibilityState === "visible") this.reset()
    }
    document.addEventListener("visibilitychange", this.visibilityHandler)
  }

  disconnect() {
    this.notificationsSub?.unsubscribe()
    this.matchingSub?.unsubscribe()
    this.consumer?.disconnect()
    document.removeEventListener("visibilitychange", this.visibilityHandler)
    document.title = this.originalTitle
  }

  onNotification(data) {
    if (data.event !== "persistent_unread") return

    // Если юзер сейчас открыт именно этот чат — ничего не делать.
    // Иначе бэйдж в tab появится «на ровном месте», хотя сообщение
    // только что отображено в текущем view.
    if (this.activeChatIdValue && this.activeChatIdValue === data.conversation_id) return

    this.bump()
  }

  onMatching(data) {
    if (data.event !== "paired") return
    this.bump()
  }

  bump() {
    if (document.visibilityState === "visible") return
    this.unread += 1
    this.applyTitle()
  }

  reset() {
    if (this.unread === 0) return
    this.unread = 0
    document.title = this.originalTitle
  }

  applyTitle() {
    const prefix = this.unreadLabelValue.trim() === "(★)"
      ? `(${this.unread}★) `
      : `(${this.unread}) `
    document.title = prefix + this.originalTitle
  }
}
