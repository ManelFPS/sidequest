import { Controller } from "@hotwired/stimulus"

// A card that folds (ApplicationHelper#fold_arrow draws its arrow).
//   <section id="invite-links-12" data-controller="fold" data-fold-open="false"
//            data-action="click->fold#click">
//     <div data-fold-target="header">Invite links <%= fold_arrow … %></div>
//     <div data-fold-target="body" hidden>…</div>
//   </section>
//
// data-fold-open ("true"/"false") is the state; the server renders the default and CSS can
// use it (the ideas card shows compact rows while folded). A body target, if any, is hidden.
//
// Clicking: a folded card opens wherever you click on it; an open one closes from its header
// only, so a click near a field or button lower down never snaps it shut. Links, buttons,
// fields, menus, selected text and clicks inside a nested fold are ignored (ignoredClick).
// The arrow is a real button (keyboard, screen readers) with its own fold#toggle.
//
// What the user opens or closes is kept in sessionStorage and applied again after Turbo's
// morph refresh (dashboard forms redirect back and morph the page, resetting the folds).
// The first view stores its default, so a card doesn't flip by itself when, say, a fifth
// idea arrives. A link to the card (href="#its-id", the dashboard's step strip) opens it.
// data-fold-key-value names the stored state when the id is shared by every quest
// ("participants", the strip's anchor): then it's per quest, not for all of them.
// data-fold-forced-value="true" opens it whatever was stored (a form with errors).
// data-fold-scroll-value="true": when the user opens it, scroll so its bottom is in view
// (Make it final: the "Finalize event" button).
// Each change dispatches "fold:change" (fold_group_controller.js listens).
export default class extends Controller {
  static targets = ["body", "toggle", "header"]
  static values = { key: String, forced: Boolean, scroll: Boolean }

  connect() {
    this.restore = () => this.apply(this.storedOpen() ?? this.isOpen())
    this.openFromLink = (event) => {
      if (event.target.closest(`a[href="#${this.element.id}"]`)) this.open()
    }

    this.restore()
    if (this.storedOpen() === null) this.store(this.isOpen())
    if (this.forcedValue || window.location.hash === `#${this.element.id}`) this.set(true)

    document.addEventListener("turbo:morph", this.restore)
    document.addEventListener("click", this.openFromLink)
  }

  disconnect() {
    document.removeEventListener("turbo:morph", this.restore)
    document.removeEventListener("click", this.openFromLink)
  }

  // The arrow button.
  toggle() {
    this.isOpen() ? this.set(false) : this.open()
  }

  // Anywhere on the card.
  click(event) {
    if (ignoredClick(event, this.element)) return

    if (!this.isOpen()) {
      this.open()
    } else if (this.headerTargets.some((header) => header.contains(event.target))) {
      this.set(false)
    }
  }

  // Opened by the user (not restored): may scroll the card's bottom into view. After a frame,
  // so it wins over the jump of a clicked #anchor link.
  open() {
    this.set(true)
    if (!this.scrollValue) return

    const smooth = !window.matchMedia("(prefers-reduced-motion: reduce)").matches
    requestAnimationFrame(() => {
      this.element.scrollIntoView({ block: "end", behavior: smooth ? "smooth" : "auto" })
    })
  }

  set(open) {
    this.store(open)
    this.apply(open)
  }

  apply(open) {
    this.element.dataset.foldOpen = open
    this.bodyTargets.forEach((body) => (body.hidden = !open))
    this.toggleTargets.forEach((toggle) => toggle.setAttribute("aria-expanded", open))
    this.dispatch("change", { detail: { open } })
  }

  isOpen() {
    return this.element.dataset.foldOpen === "true"
  }

  store(open) {
    sessionStorage.setItem(this.storageKey, open ? "open" : "closed")
  }

  storedOpen() {
    const stored = sessionStorage.getItem(this.storageKey)
    return stored === null ? null : stored === "open"
  }

  get storageKey() {
    return `fold:${this.keyValue || this.element.id}`
  }
}

// Clicks that must not fold anything: on something clickable of its own, while selecting
// text, or inside a nested fold (that one handles it).
export function ignoredClick(event, element) {
  if (event.target.closest("a, button, input, select, textarea, label, form, .dropdown-menu")) return true
  if (window.getSelection()?.toString()) return true

  return event.target.closest('[data-controller~="fold"], [data-controller~="fold-group"]') !== element
}
