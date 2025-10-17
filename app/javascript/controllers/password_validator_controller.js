import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "password", 
    "lengthCheck", 
    "uppercaseCheck", 
    "lowercaseCheck", 
    "numberCheck", 
    "specialCharCheck", 
    "toggleButton", 
    "passwordConfirmation", 
    "confirmationContainer", 
    "matchIcon", 
    "matchStatus", 
    "submitButton",
    "nameField",
    "emailField",
    "phoneField"
  ]

  // Cached regex patterns for better performance
  static regexPatterns = {
    uppercase: /[A-Z]/,
    lowercase: /[a-z]/,
    number: /\d/,
    specialChar: /[!@#$%^&*()_+\-=\[\]{};':"\\|,.<>\/?]/,
    email: /^[^\s@]+@[^\s@]+\.[^\s@]+$/,
    phone: /^(?:\+91|0)?[6-9]\d{9}$/
  }

  // Password length constraints
  static passwordLengthMin = 8
  static passwordLengthMax = 20

  connect() {
    try {
      this.isSubmitting = false
      this.updateValidation()
      this.updatePasswordConfirmation()
      this.setupPasswordToggle()
      this.setupFormSubmission()
      this.updateSubmitButton()
    } catch (error) {
      this.handleError('connect', error)
    }
  }

  disconnect() {
    if (this.hasToggleButtonTarget) {
      this.toggleButtonTarget.removeEventListener('click', this.togglePasswordVisibility.bind(this))
    }
    
    const form = this.element.querySelector('form')
    if (form) {
      form.removeEventListener('submit', this.handleFormSubmit.bind(this))
    }
    
    this.isSubmitting = false
  }

  setupPasswordToggle() {
    try {
      if (this.hasToggleButtonTarget) {
        this.toggleButtonTarget.addEventListener('click', this.togglePasswordVisibility.bind(this))
      }
    } catch (error) {
      this.handleError('setupPasswordToggle', error)
    }
  }

  setupFormSubmission() {
    try {
      const form = this.element.querySelector('form')
      if (form) {
        form.addEventListener('submit', this.handleFormSubmit.bind(this))
      }
    } catch (error) {
      this.handleError('setupFormSubmission', error)
    }
  }

  handleFormSubmit(event) {
    try {
      if (this.isSubmitting) {
        event.preventDefault()
        return
      }

      if (!this.isFormValid()) {
        event.preventDefault()
        this.showValidationErrors()
        return
      }

      this.isSubmitting = true
      this.setLoadingState(true, false)
    } catch (error) {
      this.handleError('handleFormSubmit', error)
      event.preventDefault()
    }
  }

  setLoadingState(isLoading, disableFormInputs = true) {
    try {
      if (!this.hasSubmitButtonTarget) return

      const submitButton = this.submitButtonTarget
      
      if (isLoading) {
        this.originalButtonText = submitButton.value
        
        submitButton.value = 'Signing up...'
        submitButton.disabled = true
        submitButton.classList.add('btn-loading')
        submitButton.setAttribute('aria-busy', 'true')
        submitButton.setAttribute('aria-label', 'Signing up, please wait...')
        
        if (!submitButton.querySelector('.spinner-border')) {
          const spinner = document.createElement('span')
          spinner.className = 'spinner-border spinner-border-sm me-2'
          spinner.setAttribute('role', 'status')
          spinner.setAttribute('aria-hidden', 'true')
          submitButton.insertAdjacentHTML('afterbegin', spinner.outerHTML)
        }
        
        if (disableFormInputs) {
          this.disableFormInputs(true)
        }
      } else {
        submitButton.value = this.originalButtonText || 'Sign up'
        submitButton.disabled = false
        submitButton.classList.remove('btn-loading')
        submitButton.setAttribute('aria-busy', 'false')
        submitButton.removeAttribute('aria-label')
        
        const spinner = submitButton.querySelector('.spinner-border')
        if (spinner) spinner.remove()
        
        this.disableFormInputs(false)
        this.isSubmitting = false
      }
    } catch (error) {
      this.handleError('setLoadingState', error)
    }
  }

  disableFormInputs(disable) {
    try {
      const form = this.element.querySelector('form')
      if (!form) return

      const inputs = form.querySelectorAll('input, button, textarea, select')
      inputs.forEach(input => {
        if (disable) {
          input.disabled = true
        } else {
          if (input !== this.submitButtonTarget || this.isFormValid()) {
            input.disabled = false
          }
        }
      })
    } catch (error) {
      this.handleError('disableFormInputs', error)
    }
  }

  showValidationErrors() {
    try {
      const form = this.element.querySelector('form')
      if (form) {
        form.classList.add('was-validated')
      }
    } catch (error) {
      this.handleError('showValidationErrors', error)
    }
  }

  togglePasswordVisibility() {
    try {
      const passwordField = this.passwordTarget
      const toggleIcon = document.getElementById('toggleIcon')
      
      if (!passwordField || !toggleIcon) return

      if (passwordField.type === 'password') {
        passwordField.type = 'text'
        toggleIcon.textContent = '🙈'
        toggleIcon.setAttribute('title', 'Hide password')
      } else {
        passwordField.type = 'password'
        toggleIcon.textContent = '👁️'
        toggleIcon.setAttribute('title', 'Show password')
      }
    } catch (error) {
      this.handleError('togglePasswordVisibility', error)
    }
  }

  validate() {
    try {
      this.updateValidation()
      if (this.hasConfirmationContainerTarget) {
        this.updatePasswordConfirmation()
      }
      this.updateSubmitButton()
    } catch (error) {
      this.handleError('validate', error)
    }
  }

  validateConfirmation() {
    try {
      this.updatePasswordConfirmation()
      this.updateSubmitButton()
    } catch (error) {
      this.handleError('validateConfirmation', error)
    }
  }

  validateAllFields() {
    try {
      this.updateSubmitButton()
    } catch (error) {
      this.handleError('validateAllFields', error)
    }
  }

  updatePasswordConfirmation() {
    try {
      if (!this.hasConfirmationContainerTarget) {
        return
      }
      
      const password = this.passwordTarget.value
      const passwordConfirmation = this.passwordConfirmationTarget.value
      
      let matchIcon, matchStatus
      
      if (this.hasMatchIconTarget && this.hasMatchStatusTarget) {
        matchIcon = this.matchIconTarget
        matchStatus = this.matchStatusTarget
      } else {
        matchIcon = this.confirmationContainerTarget.querySelector('[data-password-validator-target="matchIcon"]')
        matchStatus = this.confirmationContainerTarget.querySelector('[data-password-validator-target="matchStatus"]')
      }
      
      if (!matchIcon || !matchStatus) {
        return
      }
      
      if (passwordConfirmation.length === 0) {
        this.updateMatchDisplay(matchIcon, matchStatus, 'empty')
      } else if (password === passwordConfirmation) {
        this.updateMatchDisplay(matchIcon, matchStatus, 'match')
      } else {
        this.updateMatchDisplay(matchIcon, matchStatus, 'mismatch')
      }
    } catch (error) {
      this.handleError('updatePasswordConfirmation', error)
    }
  }

  updateMatchDisplay(matchIcon, matchStatus, state) {
    const states = {
      empty: {
        icon: '○',
        color: '#6c757d',
        weight: 'normal',
        size: '1em',
        scale: 'scale(1)',
        text: 'Enter password confirmation',
        className: 'text-muted'
      },
      match: {
        icon: '✓',
        color: '#28a745',
        weight: 'bold',
        size: '1.2em',
        scale: 'scale(1.1)',
        text: 'Passwords match',
        className: 'text-success'
      },
      mismatch: {
        icon: '✗',
        color: '#dc3545',
        weight: 'bold',
        size: '1.2em',
        scale: 'scale(1.1)',
        text: 'Passwords do not match',
        className: 'text-danger'
      }
    }

    const config = states[state]
    if (!config) return

    matchIcon.textContent = config.icon
    matchIcon.style.color = config.color
    matchIcon.style.fontWeight = config.weight
    matchIcon.style.fontSize = config.size
    matchIcon.style.transform = config.scale
    matchStatus.textContent = config.text
    matchStatus.className = config.className
  }

  updateValidation() {
    try {
      const password = this.passwordTarget.value
      
      const hasValidLength = password.length >= this.constructor.passwordLengthMin && 
                            password.length <= this.constructor.passwordLengthMax
      this.updateCheck(this.lengthCheckTarget, hasValidLength)
      
      const hasUppercase = this.constructor.regexPatterns.uppercase.test(password)
      this.updateCheck(this.uppercaseCheckTarget, hasUppercase)
      
      const hasLowercase = this.constructor.regexPatterns.lowercase.test(password)
      this.updateCheck(this.lowercaseCheckTarget, hasLowercase)
      
      const hasNumber = this.constructor.regexPatterns.number.test(password)
      this.updateCheck(this.numberCheckTarget, hasNumber)
      
      const hasSpecialChar = this.constructor.regexPatterns.specialChar.test(password)
      this.updateCheck(this.specialCharCheckTarget, hasSpecialChar)
    } catch (error) {
      this.handleError('updateValidation', error)
    }
  }
  
  updateCheck(element, isValid) {
    try {
      if (!element) return

      if (isValid) {
        element.innerHTML = '✓'
        element.style.color = '#28a745'
        element.style.fontWeight = 'bold'
        element.style.fontSize = '1.2em'
        element.style.transform = 'scale(1.1)'
      } else {
        element.innerHTML = '✓'
        element.style.color = '#6c757d'
        element.style.fontWeight = 'normal'
        element.style.fontSize = '1em'
        element.style.transform = 'scale(1)'
      }
    } catch (error) {
      this.handleError('updateCheck', error)
    }
  }

  updateSubmitButton() {
    try {
      if (!this.hasSubmitButtonTarget || this.isSubmitting) {
        return
      }

      const isValid = this.isFormValid()
      
      if (isValid) {
        this.submitButtonTarget.disabled = false
        this.submitButtonTarget.classList.remove('btn-secondary')
        this.submitButtonTarget.classList.add('btn-primary')
      } else {
        this.submitButtonTarget.disabled = true
        this.submitButtonTarget.classList.remove('btn-primary')
        this.submitButtonTarget.classList.add('btn-secondary')
      }
    } catch (error) {
      this.handleError('updateSubmitButton', error)
      if (this.hasSubmitButtonTarget) {
        this.submitButtonTarget.disabled = false
      }
    }
  }

  isFormValid() {
    try {
      const isOAuthFlow = !this.hasNameFieldTarget && 
                         !this.hasEmailFieldTarget && 
                         !this.hasConfirmationContainerTarget
      
      if (isOAuthFlow) {
        return this.isPhoneValid()
      }
      
      const nameValid = this.isNameValid()
      const emailValid = this.isEmailValid()
      const passwordValid = this.isPasswordValid()
      const passwordsMatch = this.doPasswordsMatch()
      const phoneValid = this.isPhoneValid()
      
      return nameValid && emailValid && passwordValid && passwordsMatch && phoneValid
    } catch (error) {
      this.handleError('isFormValid', error)
      return false
    }
  }

  isNameValid() {
    try {
      if (!this.hasNameFieldTarget) return true
      const name = this.nameFieldTarget.value.trim()
      return name.length > 0
    } catch (error) {
      this.handleError('isNameValid', error)
      return false
    }
  }

  isEmailValid() {
    try {
      if (!this.hasEmailFieldTarget) return true
      const email = this.emailFieldTarget.value.trim()
      return this.constructor.regexPatterns.email.test(email)
    } catch (error) {
      this.handleError('isEmailValid', error)
      return false
    }
  }

  isPasswordValid() {
    try {
      const password = this.passwordTarget.value
      
      const hasValidLength = password.length >= this.constructor.passwordLengthMin && 
                            password.length <= this.constructor.passwordLengthMax
      const hasUppercase = this.constructor.regexPatterns.uppercase.test(password)
      const hasLowercase = this.constructor.regexPatterns.lowercase.test(password)
      const hasNumber = this.constructor.regexPatterns.number.test(password)
      const hasSpecialChar = this.constructor.regexPatterns.specialChar.test(password)
      
      return hasValidLength && hasUppercase && hasLowercase && hasNumber && hasSpecialChar
    } catch (error) {
      this.handleError('isPasswordValid', error)
      return false
    }
  }

  doPasswordsMatch() {
    try {
      if (!this.hasConfirmationContainerTarget || !this.hasPasswordConfirmationTarget) {
        return true
      }
      
      const password = this.passwordTarget.value
      const passwordConfirmation = this.passwordConfirmationTarget.value
      
      return password === passwordConfirmation && passwordConfirmation.length > 0
    } catch (error) {
      this.handleError('doPasswordsMatch', error)
      return false
    }
  }

  isPhoneValid() {
    try {
      if (!this.hasPhoneFieldTarget) return true
      
      const phone = this.phoneFieldTarget.value.trim()
      
      if (phone.length === 0) {
        return false
      }
      
      return this.constructor.regexPatterns.phone.test(phone)
    } catch (error) {
      this.handleError('isPhoneValid', error)
      return false
    }
  }

  handleError(methodName, error) {
    const form = this.element.querySelector('form')
    if (form && !form.hasAttribute('novalidate')) {
      // Form will fall back to native HTML5 validation
    }
  }
}