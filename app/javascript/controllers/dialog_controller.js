import { Controller } from "@hotwired/stimulus"

// Shows a <dialog> as a modal as soon as it arrives (e.g. loaded into a Turbo
// frame) and removes it once closed, so the link that loaded it works again.
// Closing itself is native: Escape, a formmethod="dialog" button, or a
// backdrop click where closedby="any" is supported.
export default class extends Controller {
  connect() {
    this.element.addEventListener("close", this.remove)
    this.element.showModal()
  }

  disconnect() {
    this.element.removeEventListener("close", this.remove)
  }

  remove = () => {
    this.element.closest("turbo-frame")?.removeAttribute("src")
    this.element.remove()
  }
}
