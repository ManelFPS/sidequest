import { Controller } from "@hotwired/stimulus"

// Frosted-glass month calendar for picking the days a participant is free.
// Tap a day to pick it, tap again to remove it. Back-to-back days join into one pill.
// Keeps hidden nested-attribute inputs in sync, so the server receives the usual
// availabilities_attributes (new dates, and _destroy for removed saved ones).
export default class extends Controller {
  static targets = ["month", "grid", "prev", "next", "count", "chips", "empty", "fields"]
  static values = {
    min: String,    // "2026-12-09"
    max: String,    // "2027-03-09"
    saved: Array,   // already in the database: [{ id: 12, date: "2027-01-15" }]
    picked: Array,  // currently picked: ["2027-01-15", ...]
    param: { type: String, default: "participant[availabilities_attributes]" }
  }

  connect() {
    this.picked = new Set(this.pickedValue)
    this.start = this.parse(this.minValue)
    this.end = this.parse(this.maxValue)
    this.lastView = (this.end.getFullYear() - this.start.getFullYear()) * 12 + this.end.getMonth() - this.start.getMonth()
    this.view = 0
    this.render()
  }

  prev() {
    this.view = Math.max(0, this.view - 1)
    this.render()
  }

  next() {
    this.view = Math.min(this.lastView, this.view + 1)
    this.render()
  }

  toggle(event) {
    const date = event.currentTarget.dataset.date
    this.picked.has(date) ? this.picked.delete(date) : this.picked.add(date)
    this.render(date)
  }

  remove(event) {
    this.picked.delete(event.currentTarget.dataset.date)
    this.render()
  }

  clear() {
    this.picked.clear()
    this.render()
  }

  // --- private ---

  render(focusDate = null) {
    this.renderMonth()
    this.renderChips()
    this.writeFields()
    if (focusDate) this.gridTarget.querySelector(`[data-date="${focusDate}"]`)?.focus()
  }

  renderMonth() {
    const first = new Date(this.start.getFullYear(), this.start.getMonth() + this.view, 1)
    const lead = (first.getDay() + 6) % 7 // weeks start on Monday
    const daysInMonth = new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
    const today = this.iso(new Date())

    this.monthTarget.textContent = first.toLocaleDateString("en-GB", { month: "long", year: "numeric" })
    this.prevTarget.disabled = this.view <= 0
    this.nextTarget.disabled = this.view >= this.lastView

    const cells = []
    for (let i = 0; i < 42; i++) {
      const n = i - lead + 1
      const col = i % 7

      if (n < 1 || n > daysInMonth) {
        const blank = document.createElement("span")
        blank.className = "glass-cal__blank"
        cells.push(blank)
        continue
      }

      const date = new Date(first.getFullYear(), first.getMonth(), n)
      const key = this.iso(date)
      const outside = date < this.start || date > this.end
      const on = this.picked.has(key)

      const btn = document.createElement("button")
      btn.type = "button"
      btn.className = "glass-cal__day"
      btn.textContent = n
      btn.dataset.date = key
      btn.disabled = outside
      btn.setAttribute("aria-pressed", on)
      btn.setAttribute("aria-label", this.longLabel(date) + (key === today ? ", today" : ""))
      if (!outside) btn.dataset.action = "glass-calendar#toggle"
      if (key === today) btn.classList.add("is-today")

      if (on) {
        btn.classList.add("is-picked")
        const prevOn = col > 0 && n > 1 && this.picked.has(this.iso(new Date(date.getFullYear(), date.getMonth(), n - 1)))
        const nextOn = col < 6 && n < daysInMonth && this.picked.has(this.iso(new Date(date.getFullYear(), date.getMonth(), n + 1)))
        if (prevOn) btn.classList.add("joins-prev")
        if (nextOn) btn.classList.add("joins-next")
      }
      cells.push(btn)
    }
    this.gridTarget.replaceChildren(...cells)
  }

  renderChips() {
    const dates = [...this.picked].sort()
    this.countTarget.textContent = dates.length === 1 ? "1 day picked" : `${dates.length} days picked`
    this.emptyTarget.hidden = dates.length > 0

    this.chipsTarget.replaceChildren(...dates.map((key) => {
      const label = this.parse(key).toLocaleDateString("en-GB", { weekday: "short", day: "numeric", month: "short" })
      const chip = document.createElement("button")
      chip.type = "button"
      chip.className = "glass-cal__chip"
      chip.dataset.date = key
      chip.dataset.action = "glass-calendar#remove"
      chip.setAttribute("aria-label", `Remove ${label}`)
      chip.textContent = label
      const x = document.createElement("span")
      x.className = "glass-cal__x"
      x.setAttribute("aria-hidden", "true")
      x.textContent = "×"
      chip.append(x)
      return chip
    }))
  }

  writeFields() {
    const picked = new Set(this.picked)
    const inputs = []
    let i = 0

    this.savedValue.forEach(({ id, date }) => {
      // Saved dates outside today's window (e.g. now in the past) can't be shown,
      // so leave them as they are instead of deleting them.
      const outside = date < this.minValue || date > this.maxValue
      inputs.push(this.hidden(i, "id", id))
      inputs.push(this.hidden(i, "available_on", date))
      inputs.push(this.hidden(i, "_destroy", picked.has(date) || outside ? "0" : "1"))
      picked.delete(date)
      i++
    })

    picked.forEach((date) => {
      inputs.push(this.hidden(i, "available_on", date))
      i++
    })

    this.fieldsTarget.replaceChildren(...inputs)
  }

  hidden(index, field, value) {
    const input = document.createElement("input")
    input.type = "hidden"
    input.name = `${this.paramValue}[${index}][${field}]`
    input.value = value
    return input
  }

  longLabel(date) {
    return date.toLocaleDateString("en-GB", { weekday: "long", day: "numeric", month: "long", year: "numeric" })
  }

  iso(date) {
    const m = String(date.getMonth() + 1).padStart(2, "0")
    const d = String(date.getDate()).padStart(2, "0")
    return `${date.getFullYear()}-${m}-${d}`
  }

  parse(iso) {
    const [y, m, d] = iso.split("-").map(Number)
    return new Date(y, m - 1, d)
  }
}
