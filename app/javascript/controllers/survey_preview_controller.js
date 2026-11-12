import { Controller } from "@hotwired/stimulus"

// Copies the NPS survey form into the live preview card (widget/nps_surveys/_card with live: true)
// as staff type. The follow-up step previews the group whose field was edited last.
export default class extends Controller {
  static targets = ["question", "lowLabel", "highLabel", "followUp", "score", "thanks"]
  static SAMPLE_SCORES = { detractor: 4, passive: 7, promoter: 9 }

  update(event) {
    this.questionTarget.textContent = this.value("question") || "Your question"
    this.lowLabelTarget.textContent = this.value("low_label")
    this.highLabelTarget.textContent = this.value("high_label")
    this.thanksTarget.textContent = this.value("thank_you_message") || "Thank you for your feedback!"

    const group = event?.target?.dataset?.group
    if (group) this.group = group
    this.showStep(event?.target?.name)
    const shown = this.group || "promoter"
    this.scoreTarget.textContent = this.constructor.SAMPLE_SCORES[shown]
    this.followUpTarget.textContent = this.value(`${shown}_follow_up`) || "(No follow-up: they're thanked straight away)"
  }

  // Editing a field previews the step it belongs to.
  showStep(field) {
    const step = /follow_up/.test(field) ? "follow_up" : /thank_you/.test(field) ? "thanks" : /question|label/.test(field) ? "score" : null
    const radio = step && this.element.querySelector(`input[name="preview_step"][value="${step}"]`)
    if (radio) radio.checked = true
  }

  value(name) {
    return (this.element.querySelector(`[name="nps_survey[${name}]"]`)?.value ?? "").trim()
  }
}
