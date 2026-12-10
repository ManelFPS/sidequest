import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["body", "messages", "input", "send", "typing"]

  connect() {
    this.scrollToBottom(false)

    // If the page loads while the AI is still answering, stay locked
    if (this.typingTarget.classList.contains("is-visible")) {
      this.lock()
    } else {
      this.inputTarget.focus()
    }

    this.observer = new MutationObserver((mutations) => {
      mutations.forEach((mutation) => {
        mutation.addedNodes.forEach((node) => {
          if (node.dataset?.role === "assistant") {
            this.typingTarget.classList.remove("is-visible")
            this.unlock()
          }
        })
      })
      this.scrollToBottom()
    })
    this.observer.observe(this.messagesTarget, { childList: true })
  }

  disconnect() {
    this.observer?.disconnect()
  }

  keydown(event) {
    if (event.key === "Enter" && !event.shiftKey) {
      event.preventDefault()
      if (!this.locked && this.inputTarget.value.trim() !== "") {
        this.inputTarget.form.requestSubmit()
      }
    }
  }

  resize() {
    this.inputTarget.style.height = "auto"
    this.inputTarget.style.height = `${Math.min(this.inputTarget.scrollHeight, 160)}px`
  }

  suggest({ params: { text } }) {
    if (this.locked) return
    this.inputTarget.value = text
    this.inputTarget.form.requestSubmit()
  }

  submitting() {
    this.lock()
    this.typingTarget.classList.add("is-visible")
    this.scrollToBottom()
  }

  // Runs when the server has received the message
  submitted(event) {
    if (event.detail.success) {
      this.inputTarget.value = ""
      this.resize()
      // stay locked until the AI reply arrives (see MutationObserver)
    } else {
      this.typingTarget.classList.remove("is-visible")
      this.unlock()
    }
  }

  lock() {
    this.locked = true
    this.sendTarget.disabled = true
    this.inputTarget.readOnly = true
    this.inputTarget.placeholder = "Sidekick is thinking…"
  }

  unlock() {
    this.locked = false
    this.sendTarget.disabled = false
    this.inputTarget.readOnly = false
    this.inputTarget.placeholder = "Ask Sidekick anything about this event…"
    this.inputTarget.focus()
  }

  copy(event) {
    const button = event.currentTarget
    const bubble = button.closest(".chat-message").querySelector(".chat-message__bubble")
    navigator.clipboard.writeText(bubble.innerText.trim()).then(() => {
      button.textContent = "Copied ✓"
      setTimeout(() => { button.textContent = "Copy" }, 1500)
    })
  }

  scrollToBottom(smooth = true) {
    this.bodyTarget.scrollTo({
      top: this.bodyTarget.scrollHeight,
      behavior: smooth ? "smooth" : "auto"
    })
  }
}
