import { Controller } from "@hotwired/stimulus"

// Tap-to-rank for poll ballots. Tapping an option gives it the next rank (1, 2, 3...);
// tapping a ranked option removes it and closes the gap. It only fills in the hidden
// rank fields: the server validates the ballot.
export default class extends Controller {
  static targets = ["option", "none"]

  connect() {
    this.render()
  }

  toggle(event) {
    const input = this.rankInput(event.currentTarget)
    const rank = parseInt(input.value)

    if (rank) {
      input.value = ""
      this.optionTargets.forEach((option) => {
        const other = this.rankInput(option)
        if (parseInt(other.value) > rank) other.value = parseInt(other.value) - 1
      })
    } else {
      input.value = this.rankedCount() + 1
      if (this.hasNoneTarget) this.noneTarget.checked = false
    }

    this.render()
  }

  // Ticking "None of the above" clears the ranking.
  clearRanks() {
    if (!this.noneTarget.checked) return

    this.optionTargets.forEach((option) => { this.rankInput(option).value = "" })
    this.render()
  }

  rankedCount() {
    return this.optionTargets.filter((option) => this.rankInput(option).value !== "").length
  }

  rankInput(option) {
    return option.querySelector("input[data-rank]")
  }

  render() {
    this.optionTargets.forEach((option) => {
      const rank = this.rankInput(option).value
      const badge = option.querySelector(".badge")

      badge.textContent = rank
      badge.classList.toggle("d-none", rank === "")
      option.classList.toggle("active", rank !== "")
      option.setAttribute("aria-pressed", rank !== "" ? "true" : "false")
    })
  }
}
