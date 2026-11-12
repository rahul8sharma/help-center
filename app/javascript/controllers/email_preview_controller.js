import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Posts the email form to EmailPreviewsController as staff type and swaps in the preview it
// sends back (a Turbo Stream). The server renders it with the real mailer, so the preview is
// the email as sent, variables filled in for the chosen contact.
export default class extends Controller {
  static targets = ["form", "contact"]
  static values = { url: String }

  refresh() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.load(), 400)
  }

  disconnect() {
    clearTimeout(this.timer)
    this.request?.abort()
  }

  async load() {
    const body = new FormData(this.formTarget)
    body.delete("_method") // the edit form says PATCH; a preview is always a POST
    if (this.hasContactTarget) body.set("contact_id", this.contactTarget.value)

    this.request?.abort()
    this.request = new AbortController()
    try {
      const response = await fetch(this.urlValue, {
        method: "POST", body, signal: this.request.signal,
        headers: { Accept: "text/vnd.turbo-stream.html", "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content }
      })
      if (response.ok) Turbo.renderStreamMessage(await response.text())
    } catch (error) {
      if (error.name !== "AbortError") throw error
    }
  }
}
