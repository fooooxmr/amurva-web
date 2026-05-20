import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

export default class extends Controller {
  static values = { waiting: Boolean }

  connect() {
    if (!this.waitingValue) return

    this.consumer = createConsumer()
    this.subscription = this.consumer.subscriptions.create("MatchingChannel", {
      received: (data) => {
        if (data.event === "paired" && data.conversation_id) {
          // E12: оповещаем игру `bloom-game`, чтобы она замерла до
          // момента редиректа — иначе пользователь успевает кликнуть
          // кружок ровно в момент перехода и видит «прыжок» страницы.
          document.dispatchEvent(new CustomEvent("matching:found", {
            detail: { conversation_id: data.conversation_id }
          }))
          window.location.href = `/conversations/${data.conversation_id}`
        }
      }
    })
  }

  disconnect() {
    this.subscription?.unsubscribe()
    this.consumer?.disconnect()
  }
}
