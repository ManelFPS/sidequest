import { Controller } from "@hotwired/stimulus"

// Copy button next to a read-only field (participants/_invite_link).
export default class extends Controller {
  static targets = ["source", "idle", "done", "status"]

  disconnect() {
    clearTimeout(this.timeout)
  }

  async copy() {
    if (await this.write(this.sourceTarget.value)) {
      this.showCopied(true)
      clearTimeout(this.timeout)
      this.timeout = setTimeout(() => this.showCopied(false), 1500)
    } else {
      // Copying was blocked: select the link so Ctrl+C still works.
      this.sourceTarget.select()
      this.statusTarget.textContent = "Could not copy. The link is selected, copy it by hand."
    }
  }

  async write(text) {
    try {
      await navigator.clipboard.writeText(text)
      return true
    } catch {
      // navigator.clipboard only exists on https and localhost.
      this.sourceTarget.select()
      return document.execCommand("copy")
    }
  }

  showCopied(copied) {
    this.idleTarget.hidden = copied
    this.doneTarget.hidden = !copied
    this.statusTarget.textContent = copied ? "Link copied" : ""
  }
}
