import { Controller } from "@hotwired/stimulus"

// Copies a value (the `text` value, or else the source target's text) to the clipboard and
// says so on the button for a moment. Used for keys on Settings and code on Integration.
export default class extends Controller {
  static targets = ["source"]
  static values = { text: String }

  async copy(event) {
    const button = event.currentTarget
    const text = this.hasTextValue ? this.textValue : this.sourceTarget.textContent
    await navigator.clipboard.writeText(text.trim())

    button.dataset.label ||= button.textContent
    button.textContent = "Copied"
    clearTimeout(this.timeout)
    this.timeout = setTimeout(() => { button.textContent = button.dataset.label }, 1500)
  }
}
