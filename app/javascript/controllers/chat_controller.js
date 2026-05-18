import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

export default class extends Controller {
  static values = { conversationId: String, selfId: String, ended: Boolean }
  static targets = ["list", "input", "form"]

  connect() {
    if (this.endedValue) return
    this.consumer = createConsumer()
    this.subscription = this.consumer.subscriptions.create(
      {
        channel: "ConversationChannel",
        conversation_id: this.conversationIdValue
      },
      {
        received: (data) => this.appendMessage(data),
        connected: () => this.element.classList.add("chat--live")
      }
    )
  }

  disconnect() {
    this.subscription?.unsubscribe()
    this.consumer?.disconnect()
  }

  submit(event) {
    event.preventDefault()
    const body = this.inputTarget.value.trim()
    if (!body) return

    this.subscription.perform("speak", { message: body })
    this.inputTarget.value = ""
  }

  appendMessage(data) {
    if (data.event === "ended") {
      window.location.reload()
      return
    }
    if (data.event !== "message") return

    this.clearEmptyState()

    const li = document.createElement("li")
    const mine = data.sender === this.selfIdValue
    li.className = mine ? "chat-message chat-message--mine" : "chat-message"
    li.innerHTML = `<span class="chat-message__body">${this.escape(data.body)}</span>`
    this.listTarget.appendChild(li)
    this.listTarget.scrollTop = this.listTarget.scrollHeight
  }

  clearEmptyState() {
    this.element.querySelector(".chat-empty")?.remove()
  }

  escape(text) {
    const div = document.createElement("div")
    div.textContent = text
    return div.innerHTML
  }
}
