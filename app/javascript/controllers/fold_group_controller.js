import { Controller } from "@hotwired/stimulus"
import { ignoredClick } from "controllers/fold_controller"

// A card whose items fold one by one (each its own fold_controller), with one arrow that
// opens or closes them all: the dashboard's Polls card.
//   <section data-controller="fold-group"
//            data-action="click->fold-group#click fold:change->fold-group#update">
//     <div data-fold-group-target="header">Polls <%= fold_arrow …, controller: "fold-group" %></div>
//     <div data-controller="fold" …>one poll</div> …
//   </section>
//
// The arrow points up when every item is open. Clicking the header does the same as the
// arrow; clicks inside an item go to that item's own fold.
export default class extends Controller {
  static targets = ["toggle", "header"]

  connect() {
    this.update()
  }

  toggle() {
    const open = !this.allOpen()
    this.folds().forEach((fold) => fold.set(open))
  }

  click(event) {
    if (ignoredClick(event, this.element)) return
    if (this.headerTargets.some((header) => header.contains(event.target))) this.toggle()
  }

  // After any item opens or closes (its "fold:change" event bubbles up here).
  update() {
    const open = this.allOpen()
    this.element.dataset.foldOpen = open
    this.toggleTargets.forEach((toggle) => toggle.setAttribute("aria-expanded", open))
  }

  allOpen() {
    const folds = this.folds()
    return folds.length > 0 && folds.every((fold) => fold.isOpen())
  }

  folds() {
    return [...this.element.querySelectorAll('[data-controller~="fold"]')]
      .map((element) => this.application.getControllerForElementAndIdentifier(element, "fold"))
      .filter(Boolean)
  }
}
