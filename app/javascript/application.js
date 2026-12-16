// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import { Turbo } from "@hotwired/turbo-rails"
import "controllers"
import "@popperjs/core"
import "bootstrap"

// Replaces the browser's confirm() for every data-turbo-confirm in the app
function confirmDialog(message, element) {
  const dialog = document.getElementById("turbo-confirm")
  if (!dialog) return Promise.resolve(window.confirm(message))

  dialog.querySelector("[data-confirm-message]").textContent = message
  dialog.querySelector("[data-confirm-button]").textContent =
    element?.dataset.confirmButton || "Remove"

  dialog.returnValue = ""
  dialog.showModal()

  // Clicking the dark area outside the box cancels
  dialog.onclick = (event) => { if (event.target === dialog) dialog.close("cancel") }

  return new Promise((resolve) => {
    dialog.addEventListener("close", () => resolve(dialog.returnValue === "confirm"), { once: true })
  })
}

if (Turbo.config?.forms) {
  Turbo.config.forms.confirm = confirmDialog   // Turbo 8.x
} else {
  Turbo.setConfirmMethod(confirmDialog)        // older Turbo versions
}
