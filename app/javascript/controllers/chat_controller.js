import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["body", "messages", "input", "send", "typing"]

  connect() {
    this.scrollToBottom(false)   // jump instantly on page load, no animation
    this.inputTarget.focus()

    this.observer = new MutationObserver((mutations) => {
      mutations.forEach((mutation) => {
        mutation.addedNodes.forEach((node) => {
          if (node.dataset?.role === "assistant") {
            this.typingTarget.classList.remove("is-visible")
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
      if (this.inputTarget.value.trim() !== "") {
        this.inputTarget.form.requestSubmit()
      }
    }
  }

  resize() {
    this.inputTarget.style.height = "auto"
    this.inputTarget.style.height = `${Math.min(this.inputTarget.scrollHeight, 160)}px`
  }

  suggest({ params: { text } }) {
    this.inputTarget.value = text
    this.inputTarget.form.requestSubmit()
  }

  submitting() {
    this.sendTarget.disabled = true
    this.typingTarget.classList.add("is-visible")
    this.scrollToBottom()
  }

  // Runs when the server has answered the form
  submitted(event) {
    this.sendTarget.disabled = false

    if (event.detail.success) {
      this.inputTarget.value = ""
      this.resize()
    } else {
      this.typingTarget.classList.remove("is-visible")
    }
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
