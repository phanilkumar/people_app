import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["form", "submitButton", "errorContainer"]
  static values = {
    retryAfter: Number,
    isRateLimited: Boolean
  }

  connect() {
    if (this.isRateLimitedValue) {
      this.showRateLimitMessage()
      this.disableForm()
      this.scheduleReEnable()
    }
  }

  showRateLimitMessage() {
    const retryAfter = this.retryAfterValue || 300
    const minutes = Math.ceil(retryAfter / 60)
    const timeText = minutes === 1 ? "1 minute" : `${minutes} minutes`
    
    const errorMessage = `Too many password reset attempts. Please try again in ${timeText}.`
    
    this.errorContainerTarget.innerHTML = `
      <div class="alert alert-danger rate-limit-error">
        <strong>Rate Limit Exceeded</strong><br>
        ${errorMessage}
      </div>
    `
    this.errorContainerTarget.scrollIntoView({ behavior: "smooth", block: "center" })
  }

  disableForm() {
    if (this.hasSubmitButtonTarget) {
      this.submitButtonTarget.disabled = true
      this.submitButtonTarget.textContent = "Please wait..."
    }
    
    this.formTarget.querySelectorAll("input").forEach(input => {
      input.disabled = true
    })
  }

  enableForm() {
    if (this.hasSubmitButtonTarget) {
      this.submitButtonTarget.disabled = false
      this.submitButtonTarget.textContent = "Send me reset password instructions"
    }
    
    this.formTarget.querySelectorAll("input").forEach(input => {
      input.disabled = false
    })
  }

  scheduleReEnable() {
    if (this.retryAfterValue > 0) {
      setTimeout(() => {
        this.enableForm()
        this.errorContainerTarget.innerHTML = `
          <div class="alert alert-info">
            You can now try submitting the form again.
          </div>
        `
      }, this.retryAfterValue * 1000)
    }
  }
}