import { Controller } from "@hotwired/stimulus"

const DAY = 24 * 60 * 60 * 1000
// The icon-tile palette (config/_colors.scss): mint, violet, pink, amber, blue.
const COLOURS = ["#5ff2c0", "#9a8cfe", "#f47ab8", "#fec572", "#8fa3f5"]

// The final plan's ticket (events/_finalized_plan): a live countdown, and a flip with
// confetti the first time this browser opens it. Without JavaScript it's a plain ticket.
export default class extends Controller {
  static targets = ["number", "unit", "clock"]
  static values = { startsAt: String, key: String }

  connect() {
    this.startsAt = new Date(this.startsAtValue) // no time zone: the visitor's clock
    this.tick()
    this.timer = setInterval(() => this.tick(), 1000)

    // Turbo first shows a saved copy of a page: wait for the real one.
    if (!document.documentElement.hasAttribute("data-turbo-preview") && this.firstTime()) this.reveal()
  }

  disconnect() {
    clearInterval(this.timer)
    this.confetti?.remove()
  }

  // Same words as TicketsHelper#ticket_countdown.
  tick() {
    const now = new Date()
    const left = this.startsAt - now
    const days = Math.floor(left / DAY)
    const today = this.startsAt.toDateString() === now.toDateString()

    if (days > 0) this.show(days, days === 1 ? "day to go" : "days to go")
    else if (left > 0) this.show(today ? "Today" : "Tomorrow", "get ready")
    else if (today) this.show("Now", "have fun")
    else this.show("Done", "hope it was fun")

    this.clockTarget.textContent = left > 0 ? this.clock(left % DAY) : ""
  }

  show(number, unit) {
    this.numberTarget.textContent = number
    this.unitTarget.textContent = unit
  }

  clock(milliseconds) {
    const seconds = Math.floor(milliseconds / 1000)
    return [seconds / 3600, (seconds / 60) % 60, seconds % 60]
      .map((part) => String(Math.floor(part)).padStart(2, "0")).join(":")
  }

  // The key changes when the plan's time does, so a new plan gets a new reveal.
  firstTime() {
    try {
      if (localStorage.getItem(this.keyValue)) return false
      localStorage.setItem(this.keyValue, "seen")
      return true
    } catch {
      return false // storage is blocked: rather no reveal than one on every visit
    }
  }

  reveal() {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    this.element.animate(
      [
        { transform: "perspective(1200px) rotateX(-85deg) scale(.9)", opacity: 0 },
        { transform: "perspective(1200px) rotateX(12deg)", opacity: 1, offset: .7 },
        { transform: "none", opacity: 1 }
      ],
      { duration: 900, easing: "ease-out" }
    )
    this.throwConfetti()
  }

  throwConfetti() {
    const box = document.createElement("div")
    box.className = "quest-confetti"
    box.setAttribute("aria-hidden", "true")

    for (let i = 0; i < 90; i++) {
      const piece = document.createElement("i")
      piece.style.left = `${Math.random() * 100}%`
      piece.style.background = COLOURS[i % COLOURS.length]
      box.append(piece)
      piece.animate(
        [
          { transform: "translateY(-5vh)", opacity: 1 },
          { opacity: 1, offset: .8 },
          {
            transform: `translate(${Math.random() * 160 - 80}px, 105vh) rotate(${Math.random() * 1440 - 720}deg)`,
            opacity: 0
          }
        ],
        { duration: 1800 + Math.random() * 1400, delay: 300 + Math.random() * 500, easing: "ease-in", fill: "both" }
      )
    }

    document.body.append(box)
    this.confetti = box
    setTimeout(() => box.remove(), 4200)
  }
}
