// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import { Turbo } from "@hotwired/turbo-rails"
import "controllers"
import "@popperjs/core"
import "bootstrap"

// Replaces the browser's confirm() for every data-turbo-confirm in the app. Next to it, on the
// form or its button: data-confirm-button is the button's text, and data-confirm-positive is
// for good news: a mint button and no bin. data-confirm-crew shows little people instead of the
// message (screen readers still get it); they act out the answer before the pop-up closes.
function confirmDialog(message, form, submitter) {
  const dialog = document.getElementById("turbo-confirm")
  if (!dialog) return Promise.resolve(window.confirm(message))

  dialog.querySelector("[data-confirm-message]").textContent = message
  const options = { ...form?.dataset, ...submitter?.dataset }
  dialog.querySelector("[data-confirm-button]").textContent = options.confirmButton || "Remove"
  dialog.classList.toggle("confirm-dialog--positive", "confirmPositive" in options)

  const crew = "confirmCrew" in options
  dialog.classList.toggle("confirm-dialog--crew", crew)
  dialog.querySelector("[data-confirm-message]").classList.toggle("visually-hidden", crew)
  dialog.querySelector("form").onsubmit = crew ? (event) => playAnswer(event, dialog) : null

  delete dialog.dataset.scene
  dialog.returnValue = ""
  dialog.showModal()

  // Clicking the dark area outside the box cancels
  dialog.onclick = (event) => { if (event.target === dialog) dialog.close("cancel") }

  return new Promise((resolve) => {
    dialog.addEventListener("close", () => resolve(dialog.returnValue === "confirm"), { once: true })
  })
}

// Lets the little people play "cancel" or "confirm" (components/_confirm_crew.scss), then closes
// the pop-up with that answer. A second click skips the rest; after Done, Cancel still cancels.
async function playAnswer(event, dialog) {
  const answer = event.submitter?.value || "cancel"
  if (dialog.dataset.scene) {
    event.preventDefault()
    return dialog.close(dialog.dataset.scene === "confirm" ? answer : "cancel")
  }
  if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return

  event.preventDefault()
  dialog.dataset.scene = answer
  const scene = dialog.getAnimations({ subtree: true }).filter((animation) => animation.effect.getComputedTiming().endTime !== Infinity)
  const played = Promise.allSettled(scene.map((animation) => animation.finished))
  const closed = new Promise((resolve) => dialog.addEventListener("close", () => resolve("closed"), { once: true }))
  const tooLong = new Promise((resolve) => setTimeout(resolve, 5000)) // a hidden tab doesn't play
  if (await Promise.race([played, closed, tooLong]) !== "closed") dialog.close(answer)
}

if (Turbo.config?.forms) {
  Turbo.config.forms.confirm = confirmDialog   // Turbo 8.x
} else {
  Turbo.setConfirmMethod(confirmDialog)        // older Turbo versions
}
