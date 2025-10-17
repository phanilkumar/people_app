import { Controller } from "@hotwired/stimulus"

// Moves the global flash alert (from layout) into the Devise login card
// without changing the Devise view template.
// Version: 3.0 - Fixed double rendering issue
export default class extends Controller {
  connect() {
    try {
      if (!this.isLoginPage()) return

      const globalAlert = document.querySelector("body .alert.alert-danger")
      if (!globalAlert) return

      const loginForm = document.querySelector('form[action$="/users/sign_in"]')
      if (!loginForm) return

      const cardBody = loginForm.closest('.card-body')
      if (!cardBody) return

      // Prevent duplicate insertion if Turbo re-connects
      if (cardBody.querySelector('[data-inserted-flash="true"]')) return

      const messageText = this.extractText(globalAlert)
      
      // Debug logging
      console.log('Flash message text:', messageText)

      // Only show "Account Locked" for actual lockout messages
      const isAccountLocked = messageText.toLowerCase().includes('locked') || 
                             messageText.toLowerCase().includes('unlock')
      
      console.log('Is account locked?', isAccountLocked)
      
      const alertTitle = isAccountLocked ? "⚠️ Account Locked" : "⚠️ Authentication Issue"
      
      console.log('Alert title:', alertTitle)
      
      const wrapper = document.createElement('div')
      wrapper.setAttribute('data-inserted-flash', 'true')
      wrapper.innerHTML = `
        <div class="alert alert-danger" role="alert">
          <strong>${alertTitle}</strong>
          <p class="mb-0 mt-2">${this.escapeHtml(messageText)}</p>
        </div>
      `

      cardBody.insertBefore(wrapper, cardBody.firstChild)

      // Remove the original global alert to avoid duplication on the page
      globalAlert.remove()
    } catch (_e) {
      // No-op: avoid breaking the page if anything goes wrong
    }
  }

  isLoginPage() {
    // Heuristic: presence of the Devise sessions form (not OTP verification)
    const isSessionsPage = !!document.querySelector('form[action$="/users/sign_in"]')
    const isOtpPage = !!document.querySelector('form[action$="/verify_phone_otp"]')
    return isSessionsPage && !isOtpPage
  }

  extractText(element) {
    // Get the text content of the alert, excluding the dismiss button
    const clone = element.cloneNode(true)
    const closeBtn = clone.querySelector('.btn-close')
    if (closeBtn) closeBtn.remove()
    return (clone.textContent || '').trim()
  }

  escapeHtml(text) {
    const div = document.createElement('div')
    div.innerText = text
    return div.innerHTML
  }
}
