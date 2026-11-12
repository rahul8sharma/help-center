import { Controller } from "@hotwired/stimulus"

// Copies the popup form into the live preview card (widget/popups/_card with live: true)
// as staff type, so they see the popup as their sites will show it.
export default class extends Controller {
  static targets = ["title", "body", "footer", "footerText", "link", "linkText"]

  update() {
    const title = this.value("title").trim()
    this.titleTarget.textContent = title || "Your popup title"
    this.titleTarget.classList.toggle("text-gray-400", !title)

    // A copy of what Trix itself rendered (already sanitized by Trix), never the raw field value.
    const editor = this.element.querySelector("trix-editor")
    const body = editor?.editor?.getDocument().toString().trim()
    this.bodyTarget.replaceChildren(...(body ? editor.cloneNode(true).childNodes : []))
    this.bodyTarget.hidden = !body

    const footerText = this.value("footer_text").trim()
    const link = this.value("link_url").trim()
    this.footerTextTarget.textContent = footerText
    this.linkTarget.hidden = !link
    this.linkTextTarget.textContent = this.value("link_label").trim() || "Learn more"
    this.footerTarget.hidden = !footerText && !link
  }

  value(name) {
    return this.element.querySelector(`[name="popup[${name}]"]`)?.value ?? ""
  }
}
