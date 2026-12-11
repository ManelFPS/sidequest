import { Controller } from "@hotwired/stimulus"

// Closes a Bootstrap alert by itself after a few seconds (the × still closes it sooner).
//   <div class="alert alert-dismissible fade show" data-controller="auto-dismiss">
// Bootstrap is loaded as a classic script bundle, so its Alert lives on window.bootstrap.
export default class extends Controller {
  static values = { delay: { type: Number, default: 4000 } }

  connect() {
    this.timeout = setTimeout(() => this.close(), this.delayValue)
  }

  disconnect() {
    clearTimeout(this.timeout)
  }

  close() {
    if (window.bootstrap?.Alert) {
      window.bootstrap.Alert.getOrCreateInstance(this.element).close() // fades out, then removes
    } else {
      this.element.remove()
    }
  }
}
