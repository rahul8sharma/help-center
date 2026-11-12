import { Controller } from "@hotwired/stimulus"

// The Insert buttons under the email message: put a {{variable}} where the cursor was, in the
// subject, the preview text or the message, whichever was focused last (the message by default).
export default class extends Controller {
  remember(event) {
    const field = event.target.closest("trix-editor") || event.target
    if (field.matches("trix-editor, input[name$='[subject]'], input[name$='[preheader]']")) this.field = field
  }

  insert({ params: { tag } }) {
    const field = this.field || this.element.querySelector("trix-editor")
    if (field.tagName === "TRIX-EDITOR") {
      field.editor.insertString(tag)
    } else {
      field.setRangeText(tag, field.selectionStart, field.selectionEnd, "end")
      field.dispatchEvent(new Event("input", { bubbles: true }))
    }
    field.focus()
  }
}
