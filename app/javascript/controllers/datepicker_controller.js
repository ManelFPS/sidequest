import { Controller } from "@hotwired/stimulus"
import flatpickr from "flatpickr"

// Date field you can type into (dd/mm/yyyy) or pick from a dropdown calendar.
// The real value sent to the server stays yyyy-mm-dd.
//   <input type="text" data-controller="datepicker"
//          data-datepicker-min-value="2026-12-08" data-datepicker-max-value="2027-02-08">
export default class extends Controller {
  static values = { min: String, max: String }

  connect() {
    this.picker = flatpickr(this.element, {
      dateFormat: "Y-m-d",
      altInput: true,
      altFormat: "d/m/Y",
      allowInput: true,
      minDate: this.minValue || null,
      maxDate: this.maxValue || null,
      locale: { firstDayOfWeek: 1 },
      showMonths: window.innerWidth >= 768 ? 2 : 1,
      onReady: (_dates, _str, instance) => {
        instance.altInput.placeholder = "dd/mm/yyyy"
      }
    })
  }

  disconnect() {
    this.picker?.destroy()
  }
}
