import { Controller } from "@hotwired/stimulus"

// Date poll form: one time field per day picked on the calendar (datepicker, multiple mode).
// flatpickr fires "change" on its input each time a day is tapped. sync() then keeps the
// rows of days still picked (with the times already typed), removes the others and adds
// a row for each new day, sorted by date. A new day starts with the last time typed,
// so "same time every day" only needs typing once.
//   <div data-controller="poll-times" data-poll-times-scope-value="poll">
//     <input data-action="change->poll-times#sync" ...>
//     <div data-poll-times-target="list">rows</div>
//     <template data-poll-times-target="template">empty row</template>
//   </div>
export default class extends Controller {
  static targets = ["list", "template"]
  static values = { scope: String }

  sync(event) {
    const days = event.target.value.split(",").map((day) => day.trim()).filter(Boolean).sort()
    const rows = new Map([...this.listTarget.children].map((row) => [row.dataset.day, row]))
    const lastTime = [...rows.values()].map((row) => row.querySelector("input").value)
                                       .filter(Boolean).pop() || ""

    days.forEach((day) => {
      // append() moves an existing row, so appending in date order keeps the list sorted.
      this.listTarget.append(rows.get(day) || this.buildRow(day, lastTime))
      rows.delete(day)
    })
    rows.forEach((row) => row.remove())
  }

  buildRow(day, time) {
    const row = this.templateTarget.content.firstElementChild.cloneNode(true)
    const label = this.label(day)
    const input = row.querySelector("input")

    row.dataset.day = day
    row.querySelector("[data-label]").textContent = label
    input.name = `${this.scopeValue}[times][${day}]`
    input.value = time
    input.setAttribute("aria-label", `Time on ${label}`)
    return row
  }

  // "2027-01-12" -> "Tue 12 Jan", the same as the server's strftime("%a %d %b").
  label(day) {
    return new Date(`${day}T00:00:00Z`)
      .toLocaleDateString("en-GB", { weekday: "short", day: "2-digit", month: "short", timeZone: "UTC" })
      .replace(",", "")
  }
}
