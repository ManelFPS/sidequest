import { Controller } from "@hotwired/stimulus"

// Deleting an idea in the SideKick side panel (ai_chats/_activities_card): the idea's text
// breaks into lavender pixels that fly into its bin, the bin snaps shut, the row closes up.
// Styles: components/_idea_bin.scss.
//
// It sits on the panel, not on the card, because deleting replaces the whole card: by the
// form's response, and by Activity's broadcast, whichever comes first. hold() makes those
// wait until the animation is over. If the delete fails, the idea comes back.
// With "reduce motion" on, nothing here runs and the idea just disappears.

const PIXEL = 2        // size of a pixel of text
const LID = 140        // ms for the lid to open before the first pixel leaves
const SPREAD = 220     // ms between the nearest pixel leaving and the farthest
const JITTER = 60      // ms, so that they don't leave in straight columns
const FLIGHT = 380     // ms in the air
const SHUT = LID + SPREAD + JITTER + FLIGHT
const PUFF = 260       // ms for the last few pixels that pop out as the lid shuts
const MARGIN = 28      // room around the row for the pixels to fly in

export default class extends Controller {
  connect() {
    this.tosses = new Map() // form => { toss, ended }: ended once the server has answered
  }

  disconnect() {
    this.tosses.forEach((entry) => entry.toss.cancel())
    this.tosses.clear()
  }

  // turbo:submit-start, so after the "Are you sure?" dialog
  start({ target: form }) {
    const button = form.querySelector(".sidekick__delete")
    if (!button || window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

    let answered
    const ended = new Promise((resolve) => (answered = resolve))
    this.tosses.set(form, { toss: new Toss(form.closest("li"), button), ended, answered })
  }

  // turbo:submit-end
  end({ target: form, detail: { success } }) {
    const entry = this.tosses.get(form)
    if (!entry) return

    if (!success) entry.toss.cancel()
    entry.answered()
  }

  // turbo:before-stream-render
  hold(event) {
    if (event.target.target !== "sidekick_activities" || this.tosses.size === 0) return

    const render = event.detail.render
    event.detail.render = async (stream) => {
      await this.allDone()
      await render(stream)
    }
  }

  // A second idea can be deleted while the first is still flying: wait for both.
  async allDone() {
    while (this.tosses.size > 0) {
      const [form, { toss, ended }] = this.tosses.entries().next().value
      await Promise.all([toss.finished, ended])
      this.tosses.delete(form)
    }
  }
}

// One idea on its way into its bin.
class Toss {
  constructor(row, button) {
    this.row = row
    this.finished = new Promise((resolve) => (this.finish = resolve))

    const styles = getComputedStyle(row)
    this.colors = ["--bin-pixel-1", "--bin-pixel-2", "--bin-pixel-3"].map((name) => styles.getPropertyValue(name))

    const area = row.getBoundingClientRect()
    this.box = {
      left: area.left - MARGIN, top: area.top - MARGIN,
      width: Math.ceil(area.width + MARGIN * 2), height: Math.ceil(area.height + MARGIN * 2)
    }
    const bin = button.getBoundingClientRect()
    this.mouth = { x: bin.left + bin.width / 2 - this.box.left, y: bin.top + 10 - this.box.top }

    this.pixels = this.textPixels()
    this.puff = Array.from({ length: 9 }, (_, i) => ({
      angle: -Math.PI * (0.12 + 0.76 * (i / 8)), reach: 10 + Math.random() * 10, color: this.anyColor()
    }))
    this.canvas = this.addCanvas()

    row.classList.add("is-tossing") // opens the lid and hides the text: the pixels stand in for it
    this.frame = requestAnimationFrame((now) => this.draw(now, now))
  }

  draw(now, start) {
    const time = now - start
    const context = this.canvas.getContext("2d")
    context.clearRect(0, 0, this.box.width, this.box.height)

    if (time < SHUT) {
      this.pixels.forEach((pixel) => this.drawPixel(context, pixel, time))
    } else {
      if (!this.closing) this.close()
      this.drawPuff(context, (time - SHUT) / PUFF)
    }

    if (time < SHUT + PUFF) {
      this.frame = requestAnimationFrame((next) => this.draw(next, start))
    } else {
      this.canvas.remove()
    }
  }

  // Up in a small arc, then faster and faster down into the bin.
  drawPixel(context, pixel, time) {
    const progress = Math.max(0, (time - LID - pixel.delay) / FLIGHT)
    if (progress >= 1) return

    const t = progress * progress
    const along = (from, via, to) => (1 - t) ** 2 * from + 2 * (1 - t) * t * via + t ** 2 * to
    const size = progress === 0 ? PIXEL : PIXEL + Math.sin(progress * Math.PI) * 1.5
    const x = along(pixel.x, (pixel.x + this.mouth.x) / 2, this.mouth.x)
    const y = along(pixel.y, Math.min(pixel.y, this.mouth.y) - pixel.lift, this.mouth.y)

    context.fillStyle = pixel.color
    context.fillRect(Math.round(x), Math.round(y), size, size)
  }

  drawPuff(context, progress) {
    const out = 1 - (1 - Math.min(progress, 1)) ** 3
    context.globalAlpha = Math.max(0, 1 - progress)
    this.puff.forEach(({ angle, reach, color }) => {
      context.fillStyle = color
      context.fillRect(Math.round(this.mouth.x + Math.cos(angle) * (6 + reach * out)),
                       Math.round(this.mouth.y - 6 + Math.sin(angle) * (4 + reach * out)), 3, 3)
    })
    context.globalAlpha = 1
  }

  // The lid shuts and the bin gulps (CSS); then the row closes up and the ideas below move up.
  close() {
    this.row.classList.add("is-binned")
    this.closing = this.row.animate(
      [
        { height: `${this.row.offsetHeight}px`, opacity: 1, overflow: "visible" },
        { height: 0, paddingTop: 0, paddingBottom: 0, opacity: 0, overflow: "hidden" }
      ],
      { delay: 300, duration: 240, easing: "cubic-bezier(.4, 0, .2, 1)", fill: "forwards" }
    )
    this.closing.finished.then(this.finish, () => {}) // rejects when cancelled
  }

  cancel() {
    cancelAnimationFrame(this.frame)
    this.canvas.remove()
    this.closing?.cancel()
    this.row.classList.remove("is-tossing", "is-binned")
    this.finish()
  }

  // Draws the title and the price on a hidden canvas, each letter exactly where the page has
  // it, and returns the squares of PIXEL x PIXEL that have ink in them.
  textPixels() {
    const { width, height, left, top } = this.box
    const canvas = Object.assign(document.createElement("canvas"), { width, height })
    const context = canvas.getContext("2d", { willReadFrequently: true })

    this.row.querySelectorAll(":scope > span").forEach((element) => {
      const { fontWeight, fontSize, fontFamily } = getComputedStyle(element)
      context.font = `${fontWeight} ${fontSize} ${fontFamily}`
      const ascent = context.measureText("x").fontBoundingBoxAscent
      const text = element.firstChild
      if (!text) return

      let index = 0
      for (const letter of text.data) {
        const range = document.createRange()
        range.setStart(text, index)
        range.setEnd(text, (index += letter.length))
        const place = range.getBoundingClientRect()
        if (letter.trim()) context.fillText(letter, place.left - left, place.top - top + ascent)
      }
    })

    const alpha = context.getImageData(0, 0, width, height).data
    const inked = []
    for (let y = 0; y < height - 1; y += PIXEL) {
      for (let x = 0; x < width - 1; x += PIXEL) {
        const at = (dx, dy) => alpha[((y + dy) * width + x + dx) * 4 + 3]
        if (at(0, 0) + at(1, 0) + at(0, 1) + at(1, 1) > 190) inked.push(this.pixel(x, y))
      }
    }

    return inked
  }

  pixel(x, y) {
    const distance = Math.min(1, Math.hypot(x - this.mouth.x, y - this.mouth.y) / this.box.width)

    return { x, y, delay: distance * SPREAD + Math.random() * JITTER, lift: 6 + Math.random() * 18, color: this.anyColor() }
  }

  anyColor() {
    return this.colors[Math.floor(Math.random() * this.colors.length)]
  }

  // Above the page, so the panel's scroll box doesn't clip the pixels.
  addCanvas() {
    const { left, top, width, height } = this.box
    const scale = window.devicePixelRatio || 1
    const canvas = document.createElement("canvas")
    canvas.className = "idea-bin-pixels"
    canvas.setAttribute("aria-hidden", "true")
    canvas.width = width * scale
    canvas.height = height * scale
    Object.assign(canvas.style, { left: `${left}px`, top: `${top}px`, width: `${width}px`, height: `${height}px` })
    canvas.getContext("2d").scale(scale, scale)
    document.body.append(canvas)

    return canvas
  }
}
