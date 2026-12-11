import { Controller } from "@hotwired/stimulus"

// Shows a UTC timestamp in the visitor's own timezone.
// Today:        "14:27"
// Other days:   "10 Dec, 14:27"
export default class extends Controller {
  connect() {
    const date = new Date(this.element.getAttribute("datetime"))
    if (isNaN(date)) return

    const time = date.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })
    const isToday = date.toDateString() === new Date().toDateString()

    this.element.textContent = isToday
      ? time
      : `${date.toLocaleDateString([], { day: "numeric", month: "short" })}, ${time}`

    // Full date and time on hover
    this.element.title = date.toLocaleString([], { dateStyle: "full", timeStyle: "short" })
  }
}
