import { Controller } from "@hotwired/stimulus"

// The light/dark switch (shared/_theme_toggle.html.erb). Sets
// <html data-bs-theme> and remembers the pick for a year in a cookie, which the
// layout reads so the next page renders in the right theme straight away.
export default class extends Controller {
  connect() {
    this.sync()
  }

  toggle() {
    const theme = this.current === "dark" ? "light" : "dark"
    document.documentElement.setAttribute("data-bs-theme", theme)
    document.cookie = `theme=${theme}; path=/; max-age=31536000; SameSite=Lax`
    this.sync()
  }

  get current() {
    return document.documentElement.getAttribute("data-bs-theme")
  }

  sync() {
    this.element.setAttribute("aria-checked", String(this.current === "dark"))
  }
}
