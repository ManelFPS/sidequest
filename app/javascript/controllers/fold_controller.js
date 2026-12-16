import { Controller } from "@hotwired/stimulus"

// A section whose body folds away behind a header button (ApplicationHelper#fold_toggle).
//   <section id="invite-links-12" data-controller="fold">
//     <%= fold_toggle "Invite links", count: 5, body_id: "invite-links-12-body", open: false %>
//     <div id="invite-links-12-body" data-fold-target="body" hidden>…</div>
//   </section>
//
// The server renders the default (hidden or not). What the user opens or closes is kept in
// sessionStorage under the section's id and applied again after Turbo's morph refresh
// (forms on the dashboard redirect back and morph the page, which would reset the folds).
// A link to the section (href="#its-id", e.g. the dashboard's step strip) opens it.
// data-fold-key-value names the stored state when the id is shared by every quest
// (e.g. "make-it-final", the strip's anchor): then it's per quest, not for all of them.
// data-fold-forced-value="true" opens it whatever was stored (e.g. a form with errors).
//
// Inside the toggle, .fold-when-open / .fold-when-closed show text for one state only
// ("Show all 9 ideas" / "Show fewer").
export default class extends Controller {
  static targets = ["body", "toggle"]
  static values = { key: String, forced: Boolean }

  connect() {
    this.restore = () => this.apply(this.storedOpen() ?? this.isOpen())
    this.openFromLink = (event) => {
      if (event.target.closest(`a[href="#${this.element.id}"]`)) this.set(true)
    }

    this.restore()
    if (this.forcedValue || window.location.hash === `#${this.element.id}`) this.set(true)

    document.addEventListener("turbo:morph", this.restore)
    document.addEventListener("click", this.openFromLink)
  }

  disconnect() {
    document.removeEventListener("turbo:morph", this.restore)
    document.removeEventListener("click", this.openFromLink)
  }

  toggle() {
    this.set(!this.isOpen())
  }

  set(open) {
    sessionStorage.setItem(this.storageKey, open ? "open" : "closed")
    this.apply(open)
  }

  apply(open) {
    this.bodyTarget.hidden = !open
    this.toggleTargets.forEach((toggle) => toggle.setAttribute("aria-expanded", open))
  }

  isOpen() {
    return !this.bodyTarget.hidden
  }

  storedOpen() {
    const stored = sessionStorage.getItem(this.storageKey)
    return stored === null ? null : stored === "open"
  }

  get storageKey() {
    return `fold:${this.keyValue || this.element.id}`
  }
}
