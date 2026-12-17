import { Controller } from "@hotwired/stimulus"

// The light/dark switch, a lamp with a pull chain (shared/_theme_toggle.html.erb). Sets
// <html data-bs-theme> and remembers the pick for a year in a cookie, which the
// layout reads so the next page renders in the right theme straight away.
//
// A click (or Enter/Space) pulls the chain. It can also be dragged down: it follows the
// pointer, and letting go after PULLED px switches.

const PULLED = 8
const REACH = 30

export default class extends Controller {
  static targets = ["chain", "light"]

  connect() {
    this.sync()
  }

  click() {
    if (this.dragged) return // release() has already switched

    this.toggle()
    this.snapBack([0, 13])
  }

  grab(event) {
    if (event.button !== 0) return

    this.from = event.clientY
    this.distance = 0
    this.element.setPointerCapture(event.pointerId)
  }

  pull(event) {
    if (this.from === undefined) return

    this.distance = Math.min(Math.max(event.clientY - this.from, 0), REACH)
    this.chainTarget.style.transition = "none" // stays under the pointer
    this.chainTarget.style.transform = `translateY(${this.distance * 0.6}px)`
  }

  release() {
    const distance = this.distance
    this.letGo()
    if (!(distance > PULLED)) return // a plain click: click() comes next

    this.toggle()
    this.snapBack([distance * 0.6])
    this.dragged = true
    setTimeout(() => (this.dragged = false), 50) // the click that follows a drag
  }

  letGo() {
    this.from = undefined
    this.distance = 0
    this.chainTarget.style.transform = ""
    this.chainTarget.style.transition = ""
  }

  toggle() {
    const theme = this.current === "dark" ? "light" : "dark"
    document.documentElement.setAttribute("data-bs-theme", theme)
    document.cookie = `theme=${theme}; path=/; max-age=31536000; SameSite=Lax`
    this.sync()
    if (theme === "light") this.flicker()
  }

  get current() {
    return document.documentElement.getAttribute("data-bs-theme")
  }

  sync() {
    this.element.setAttribute("aria-checked", String(this.current === "dark"))
  }

  // The chain jumps up, swings a little and hangs still.
  snapBack(pulls) {
    if (this.calm) return

    this.chainTarget.animate(
      [...pulls.map((y) => `translateY(${y}px)`), "translateY(-4px) rotate(5deg)", "rotate(-3.5deg)", "rotate(1.5deg)", "none"]
        .map((transform) => ({ transform })),
      { duration: 900, easing: "ease-out" }
    )
  }

  // The bulb catches on the second try.
  flicker() {
    if (this.calm) return

    this.lightTargets.forEach((light) => {
      light.animate({ opacity: [0, 0.9, 0.25, 1], offset: [0, 0.25, 0.45, 1] }, { duration: 450 })
    })
  }

  get calm() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }
}
