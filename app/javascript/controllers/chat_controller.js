import { Controller } from "@hotwired/stimulus"

const REPLY_TIMEOUT_MS = 75000 // give up waiting after 75 seconds

export default class extends Controller {
  static targets = ["body", "messages", "input", "send", "typing"]

  // ---------- Lifecycle ----------

  connect() {
    this.locked = false
    this.scrollToBottom(false) // jump instantly on page load, no animation

    // If the page loads while the AI is still answering, stay locked
    if (this.typingTarget.classList.contains("is-visible")) {
      this.lock()
      this.startTimeout()
    } else {
      this.inputTarget.focus()
    }

    // React to new messages arriving via Turbo Streams
    this.observer = new MutationObserver((mutations) => {
      mutations.forEach((mutation) => {
        mutation.addedNodes.forEach((node) => {
          if (node.dataset?.role === "assistant") {
            this.replyArrived()
          }
        })
      })
      this.scrollToBottom()
    })
    this.observer.observe(this.messagesTarget, { childList: true })
  }

  disconnect() {
    this.observer?.disconnect()
    clearTimeout(this.timeout)
  }

  // ---------- Input ----------

  // Enter sends, Shift+Enter makes a new line
  keydown(event) {
    if (event.key === "Enter" && !event.shiftKey) {
      event.preventDefault()
      if (!this.locked && this.inputTarget.value.trim() !== "") {
        this.inputTarget.form.requestSubmit()
      }
    }
  }

  // Textarea grows with the text (up to a limit)
  resize() {
    this.inputTarget.style.height = "auto"
    this.inputTarget.style.height = `${Math.min(this.inputTarget.scrollHeight, 160)}px`
  }

  // Clicking a suggestion chip sends it
  suggest({ params: { text } }) {
    if (this.locked) return
    this.inputTarget.value = text
    this.inputTarget.form.requestSubmit()
  }

  // ---------- Form submission ----------

  // turbo:submit-start
  submitting() {
    this.lock()
    this.typingTarget.classList.add("is-visible")
    this.scrollToBottom()
    this.startTimeout()
  }

  // turbo:submit-end
  submitted(event) {
    if (event.detail.success) {
      this.inputTarget.value = ""
      this.resize()
      // stay locked until the AI reply arrives (see replyArrived)
    } else {
      this.typingTarget.classList.remove("is-visible")
      clearTimeout(this.timeout)
      this.unlock()
    }
  }

  // ---------- AI reply ----------

  replyArrived() {
    clearTimeout(this.timeout)
    this.typingTarget.classList.remove("is-visible")
    this.unlock()
  }

  // No reply in time → reload; the page then shows the "Try again" button
  startTimeout() {
    clearTimeout(this.timeout)
    this.timeout = setTimeout(() => {
      window.Turbo.visit(window.location.href, { action: "replace" })
    }, REPLY_TIMEOUT_MS)
  }

  // ---------- Lock / unlock ----------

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
    this.inputTarget.placeholder = "Ask SideKick anything about this quest…"
    this.inputTarget.focus()
  }

  // ---------- Helpers ----------

  copy(event) {
    const button = event.currentTarget
    const bubble = button.closest(".chat-message").querySelector(".chat-message__bubble")
    const idle = button.querySelector('[data-copy-icon="idle"]')
    const done = button.querySelector('[data-copy-icon="done"]')

    navigator.clipboard.writeText(bubble.innerText.trim()).then(() => {
      idle.hidden = true
      done.hidden = false
      setTimeout(() => { idle.hidden = false; done.hidden = true }, 1500)
    })
  }

  // Swaps the copy icon for a check while the message counts as just copied.
  showCopied(button, copied) {
    button.querySelector("[data-copy-icon=idle]").hidden = copied
    button.querySelector("[data-copy-icon=done]").hidden = !copied
    button.setAttribute("aria-label", copied ? "Message copied" : "Copy message")
  }

  scrollToBottom(smooth = true) {
    this.bodyTarget.scrollTo({
      top: this.bodyTarget.scrollHeight,
      behavior: smooth ? "smooth" : "auto"
    })
  }
}
