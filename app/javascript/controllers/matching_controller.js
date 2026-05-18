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
