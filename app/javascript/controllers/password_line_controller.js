import { Controller } from "@hotwired/stimulus"

// The sign-in password field (pages/auth/_password_line.html.erb). Its dots weigh on its bottom
// edge, which sags as you type. The server's answer decides the ending: a wrong password
// breaks the edge loose and the dots slide off; the right one pulls it tight and the dots
// melt into a check mark. Turbo shows the next page once the ending has played.
// With reduced motion none of this runs, and it is a plain password field.

const DOT = 2.8
const DEEPEST = 9 // how far the edge sags
const DROP = 26 // how far its loose end falls
const GRAVITY = 1800
const LONGEST = 1700 // ms the next page waits at most (a hidden tab draws no frames)

const clamp = (number) => Math.min(Math.max(number, 0), 1)
const ease = (t) => (t < 0.5 ? 4 * t ** 3 : 1 - (2 - 2 * t) ** 3 / 2)
const overshoot = (t) => 1 + 2.7 * (t - 1) ** 3 + 1.7 * (t - 1) ** 2
const spring = (stiffness, damping) => ({ at: 0, to: 0, speed: 0, stiffness, damping })

function move(spring, seconds) {
  spring.speed += (spring.stiffness * (spring.to - spring.at) - spring.damping * spring.speed) * seconds
  spring.at += spring.speed * seconds
}

export default class extends Controller {
  static targets = ["input", "inside", "ring", "sag", "shell", "line", "dots", "ripple", "ball", "check"]

  connect() {
    this.element.classList.remove("is-live", "is-busy", "is-loose") // a page from Turbo's cache
    this.inputTarget.readOnly = false // answer() locks it while signing in; Back would show it locked
    this.dotsTarget.replaceChildren()
    this.checkTarget.style.opacity = 0
    ;[this.ballTarget, this.rippleTarget].forEach((circle) => circle.setAttribute("r", 0))
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    this.dots = []
    this.depth = spring(420, 15)
    this.end = spring(260, 13)
    this.ending = null

    this.listening = new AbortController()
    const { signal } = this.listening
    const form = this.element.closest("form")
    form.addEventListener("submit", (event) => this.submit(event), { signal, capture: true })
    form.addEventListener("turbo:before-fetch-response", (event) => this.answer(event), { signal })
    document.addEventListener("turbo:before-render", (event) => this.holdPage(event), { signal })
    window.addEventListener("resize", () => this.draw(), { signal })
    this.type()
  }

  disconnect() {
    this.listening?.abort()
    cancelAnimationFrame(this.frame)
    this.frame = null
  }

  type() {
    if (!this.dots || this.ending) return

    const length = this.inputTarget.value.length
    if (length === this.dots.length) return this.draw()

    this.depth.speed += length > this.dots.length ? 70 : -40
    this.depth.to = length ? Math.min(2.5 + length * 0.65, DEEPEST) : 0
    while (this.dots.length > length) this.dots.pop().circle.remove()
    for (let wait = 0; this.dots.length < length; wait += 0.012) this.addDot(wait)

    this.element.classList.add("is-live")
    this.play()
  }

  addDot(wait) {
    const circle = document.createElementNS("http://www.w3.org/2000/svg", "circle")
    this.dotsTarget.append(circle)
    const hop = spring(600, 26)
    hop.at = -10
    this.dots.push({ circle, wait, hop, size: 0, opacity: 1 })
  }

  submit(event) {
    if (this.ending) event.preventDefault() // already answered, the next page is coming
  }

  answer(event) {
    if (!this.dots?.length || this.ending) return

    this.measure()
    this.dots.forEach((dot, index) => Object.assign(dot, { x: this.restX(index), y: this.height / 2, fall: 0, size: 1 }))
    this.ending = event.detail.fetchResponse.succeeded ? "accepted" : "rejected"
    this.elapsed = 0
    this.slide = 0
    this.inputTarget.readOnly = true
    this.element.classList.add("is-busy")
    this.element.classList.toggle("is-loose", this.ending === "rejected")
    this.depth.to = this.ending === "rejected" ? 2 : 0
    this.end.to = this.ending === "rejected" ? DROP : 0

    this.ended = new Promise((resolve) => {
      this.finish = resolve
      setTimeout(resolve, LONGEST)
    })
    this.play()
  }

  holdPage(event) {
    if (!this.ended) return

    event.preventDefault()
    this.ended.then(() => event.detail.resume())
  }

  play() {
    if (this.frame) return

    this.last = performance.now()
    this.frame = requestAnimationFrame((now) => this.tick(now))
  }

  tick(now) {
    // Small equal steps: the same speed on every screen, also when frames are dropped.
    const seconds = Math.min(Math.max(now - this.last, 0) / 1000, 0.25)
    const steps = Math.ceil(seconds * 240)
    this.last = now
    for (let step = 0; step < steps; step++) this.advance(seconds / steps)
    this.draw()

    this.frame = this.moving() ? requestAnimationFrame((next) => this.tick(next)) : null
    if (!this.frame) this.rest()
  }

  advance(seconds) {
    move(this.depth, seconds)
    move(this.end, seconds)
    if (this.ending) this.elapsed += seconds
    if (this.ending === "rejected") return this.slideOff(seconds)

    this.dots.forEach((dot) => {
      dot.wait -= seconds
      if (dot.wait > 0) return
      dot.size = Math.min(dot.size + seconds * 9, 1)
      move(dot.hop, seconds)
    })
  }

  // The dots drop onto the loose edge, the right one first, then slide down it in a row.
  slideOff(seconds) {
    if (this.elapsed > 0.34) this.slide += GRAVITY * seconds

    this.dots.forEach((dot, index) => {
      if (this.elapsed < 0.08 + Math.min((this.dots.length - 1 - index) * 0.016, 0.16)) return

      dot.x += this.slide * seconds
      dot.fall += GRAVITY * seconds
      dot.y += dot.fall * seconds
      if (dot.x > this.width) {
        dot.opacity = Math.max(dot.opacity - seconds * 5, 0)
      } else if (dot.y > this.edgeY(dot.x) - DOT) {
        dot.y = this.edgeY(dot.x) - DOT
        dot.fall = 0
      }
    })
  }

  moving() {
    if (this.ending === "rejected") return this.dots.some((dot) => dot.opacity > 0)
    if (this.ending === "accepted") return this.elapsed < 1.15

    return [this.depth, ...this.dots.map((dot) => dot.hop)].some((s) => Math.abs(s.to - s.at) > 0.05 || Math.abs(s.speed) > 1)
  }

  rest() {
    if (this.ending) return this.finish()
    if (!this.dots.length) this.element.classList.remove("is-live")
  }

  measure() {
    const input = this.inputTarget
    const style = getComputedStyle(input)
    this.width = input.offsetWidth
    this.height = input.offsetHeight
    this.radius = parseFloat(style.borderBottomLeftRadius)
    this.start = parseFloat(style.borderLeftWidth) + parseFloat(style.paddingLeft)
    this.stop = this.width - parseFloat(style.borderRightWidth) - parseFloat(style.paddingRight)

    // As wide as the browser's own dots, so the caret and the selection stay in step.
    this.pen ||= document.createElement("canvas").getContext("2d")
    this.pen.font = `${style.fontWeight} ${style.fontSize} ${style.fontFamily}`
    const character = /Firefox/.test(navigator.userAgent) ? "●" : "•"
    this.gap = this.pen.measureText(character).width + (parseFloat(style.letterSpacing) || 0)
  }

  restX(index) {
    return this.start + this.gap * (index + 0.5) - this.inputTarget.scrollLeft
  }

  // The bottom edge: from the left corner to the right one, or to the loose end.
  get edge() {
    const left = this.radius
    const right = this.width - (this.ending === "rejected" ? 1 : this.radius)
    const bottom = this.height - 0.5
    return { left, right, bottom, end: bottom + this.end.at }
  }

  edgeY(x) {
    const { left, right, bottom, end } = this.edge
    const along = clamp((x - left) / (right - left))
    return bottom + (end - bottom) * along + 4 * along * (1 - along) * this.depth.at
  }

  draw() {
    if (!this.dots || !this.element.classList.contains("is-live")) return

    this.measure()
    const { left, right, bottom, end } = this.edge
    const radius = this.radius
    const side = this.width - 0.5
    const curve = `Q${(left + right) / 2} ${(bottom + end) / 2 + 2 * this.depth.at} ${right} ${end}`
    const shell = `M${left} ${bottom}A${radius} ${radius} 0 0 1 .5 ${bottom - radius}V${radius}A${radius} ${radius} 0 0 1 ${radius} .5H${side - radius}A${radius} ${radius} 0 0 1 ${side} ${radius}V${bottom - radius}`
    const corner = `A${radius} ${radius} 0 0 1 ${this.width - radius} ${bottom}`
    const around = `${shell}${corner}L${left} ${bottom}${curve}`

    this.shellTarget.setAttribute("d", this.ending === "rejected" ? shell : shell + corner)
    this.lineTarget.setAttribute("d", `M${left} ${bottom}${curve}`)
    this.sagTarget.setAttribute("d", this.ending === "rejected" ? "" : `M${left} ${this.height}${curve}V${this.height}Z`)
    this.ringTarget.setAttribute("d", around)
    this.insideTarget.setAttribute("d", around)

    if (this.ending === "accepted") this.drawMelting()
    else this.dots.forEach((dot, index) => this.drawDot(dot, index))
  }

  drawDot(dot, index) {
    const x = this.ending ? dot.x : this.restX(index)
    const y = this.ending ? dot.y : this.height / 2 + dot.hop.at
    const hidden = !this.ending && (x < this.start || x > this.stop) // scrolled out of a long password
    this.place(dot.circle, x, y, hidden ? 0 : DOT * dot.size, dot.opacity)
  }

  // A wave through the dots, then they run together into a ball that gets a check mark.
  drawMelting() {
    const time = this.elapsed
    const middle = this.width / 2
    const height = this.height / 2

    this.dots.forEach((dot, index) => {
      const along = index / this.dots.length
      const hop = Math.sin(Math.PI * clamp((time - along * 0.16) / 0.22))
      const run = ease(clamp((time - 0.26 - along * 0.06) / 0.3))
      this.place(dot.circle, dot.x + (middle - dot.x) * run, height - 5 * hop, DOT * (1 + hop * 0.25), time < 0.64 ? 1 : 0)
    })

    const grown = clamp((time - 0.5) / 0.22)
    const spread = clamp((time - 0.66) / 0.4)
    this.place(this.ballTarget, middle, height, grown ? 9 * overshoot(grown) : 0, 1)
    this.place(this.rippleTarget, middle, height, spread ? 9 + 13 * spread : 0, 1 - spread)
    this.checkTarget.setAttribute("transform", `translate(${middle} ${height})`)
    this.checkTarget.style.strokeDashoffset = 1 - clamp((time - 0.68) / 0.18)
    this.checkTarget.style.opacity = time > 0.68 ? 1 : 0
  }

  place(circle, x, y, radius, opacity) {
    circle.setAttribute("cx", x)
    circle.setAttribute("cy", y)
    circle.setAttribute("r", Math.max(radius, 0))
    circle.style.opacity = opacity
  }
}
