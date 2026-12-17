import { Controller } from "@hotwired/stimulus"

export default class extends Controller {

  static values = {
    dark: String,
    light: String
  }

  connect () {
    this.updateBanner()

    this.observer = new MutationObserver(() => {
      this.updateBanner()
    })

    this.observer.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ["data-bs-theme"]
    })
  }

  disconnect() {
    this.observer?.disconnect()
  }

  updateBanner() {
    const theme = document.documentElement.getAttribute("data-bs-theme")
    const image = theme === "light"
      ? this.lightValue
      : this.darkValue

      this.element.style.setProperty(
        "--home-banner-image",
        `url("${image}")`
      )
  }
}
