import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

// Глобальный controller, отвечающий за «я ещё жив» сигнал на сервер.
// Каждые ~25 секунд шлёт `ping` в UserNotificationsChannel; сервер
// продлевает TTL ключа `presence:user:<anon_id>` (45 сек) и пишет
// `users.last_seen_at` (throttled). На transition offline→online
// сервер сам fanit'ит peer'ам `{event: "presence"}`.
//
// Также слушает входящие `presence` события и обновляет атрибуты
// `[data-presence-anon-id]` элементов: бейдж, текст «онлайн / был
// N назад» в chat-intro. Поэтому хедж-индикатор обновляется в
// реальном времени без перезагрузки страницы.
export default class extends Controller {
  static values = {
    intervalMs: { type: Number, default: 25000 }
  }

  connect() {
    this.consumer = createConsumer()
    this.subscription = this.consumer.subscriptions.create(
      "UserNotificationsChannel",
      {
        connected:    () => this.ping(),
        received:     (data) => this.onMessage(data)
      }
    )

    this.tickHandle = window.setInterval(() => this.ping(), this.intervalMsValue)

    this.visibilityHandler = () => {
      if (document.visibilityState === "visible") this.ping()
    }
    document.addEventListener("visibilitychange", this.visibilityHandler)
  }

  disconnect() {
    if (this.tickHandle) window.clearInterval(this.tickHandle)
    document.removeEventListener("visibilitychange", this.visibilityHandler)
    this.subscription?.unsubscribe()
    this.consumer?.disconnect()
  }

  ping() {
    try {
      this.subscription?.perform("ping")
    } catch (_e) {
      // ActionCable не подключён — следующий tick попробует снова.
    }
  }

  onMessage(data) {
    if (!data || data.event !== "presence") return
    if (!data.anon_id) return

    const els = document.querySelectorAll(`[data-presence-anon-id="${data.anon_id}"]`)
    els.forEach((el) => {
      el.dataset.presenceStatus = data.status
      // Текстовое представление обновится при следующем перерендере;
      // здесь только меняем data-атрибут, чтобы CSS-индикатор
      // (зелёная точка) реагировал мгновенно.
    })
  }
}
