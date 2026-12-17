import { Controller } from "@hotwired/stimulus"
import flatpickr from "flatpickr"

// Date field you can type into (dd/mm/yyyy) or pick from a dropdown calendar.
// The real value sent to the server stays yyyy-mm-dd.
//   <input type="text" data-controller="datepicker"
//          data-datepicker-min-value="2026-12-08" data-datepicker-max-value="2027-02-08">
//
// With data-datepicker-time-value="true" it also picks a time (24 h): shown as
// "dd/mm/yyyy HH:MM", sent as "yyyy-mm-ddTHH:MM"; min/max may then include a time too.
//
// With data-datepicker-multiple-value="true" it becomes an always-visible calendar
// where you tap several days; the value is "yyyy-mm-dd, yyyy-mm-dd".
// Add data-datepicker-dropdown-value="true" to show that calendar as a dropdown instead
// (opens on click, stays open while you tap days, closes when you click elsewhere); the
// field then shows the days as "Sat 19 Dec, Sun 20 Dec" (New poll's Dates card).
//
// The dropdown shows two months on wide screens and one on phones. flatpickr fixes the
// number of months when it's built, so it's rebuilt (while closed) whenever the window
// crosses that width: resizing, rotating a tablet, Chrome's device toolbar.
const TWO_MONTHS_FROM = 768

export default class extends Controller {
  static values = { min: String, max: String, multiple: Boolean, time: Boolean, dropdown: Boolean }

  connect() {
    this.build()

    if (!this.inline) {
      this.onResize = () => this.rebuildIfNeeded()
      window.addEventListener("resize", this.onResize)
    }
  }

  disconnect() {
    if (this.onResize) window.removeEventListener("resize", this.onResize)
    this.picker?.destroy()
  }

  build() {
    const shared = {
      dateFormat: this.timeValue ? "Y-m-d\\TH:i" : "Y-m-d",
      minDate: this.minValue || null,
      maxDate: this.maxValue || null,
      locale: { firstDayOfWeek: 1 }
    }

    const options = this.inline
      ? { mode: "multiple", inline: true, conjunction: ", " }
      : this.multipleValue
      ? {
          mode: "multiple",
          conjunction: ", ",
          altInput: true,
          altFormat: "D j M",
          showMonths: this.monthsToShow(),
          onReady: (_dates, _str, instance) => { instance.altInput.placeholder = "Pick days…" }
        }
      : {
          altInput: true,
          altFormat: this.timeValue ? "d/m/Y H:i" : "d/m/Y",
          allowInput: true,
          enableTime: this.timeValue,
          time_24hr: true,
          showMonths: this.monthsToShow(),
          onReady: (_dates, _str, instance) => {
            instance.altInput.placeholder = this.timeValue ? "dd/mm/yyyy hh:mm" : "dd/mm/yyyy"
          }
        }

    this.picker = flatpickr(this.element, { ...shared, ...options })
  }

  // Only while closed, so an open calendar never disappears under the user's finger.
  // The picked value lives on the input, so it survives the rebuild.
  rebuildIfNeeded() {
    if (!this.picker || this.picker.isOpen) return
    if (this.picker.config.showMonths === this.monthsToShow()) return

    this.picker.destroy()
    this.build()
  }

  // Several days on an always-open calendar (the default for multiple), not a dropdown.
  get inline() {
    return this.multipleValue && !this.dropdownValue
  }

  monthsToShow() {
    return window.innerWidth >= TWO_MONTHS_FROM ? 2 : 1
  }
}
