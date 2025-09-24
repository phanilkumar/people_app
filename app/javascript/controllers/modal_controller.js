import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.boundAnchorHandler = this.handleAnchorClick.bind(this)
    this.element.addEventListener("click", this.boundAnchorHandler)
  }

  disconnect() {
    this.element.removeEventListener("click", this.boundAnchorHandler)
  }

  close() {
    this.element.innerHTML = ""
  }

  handleAnchorClick(event) {
    const anchor = event.target.closest("a[href^='#']")
    if (!anchor) return

    const id = anchor.getAttribute("href").slice(1)
    if (!id) return

    const target = this.element.querySelector(`#${CSS.escape(id)}`)
    if (!target) return

    event.preventDefault()
    target.scrollIntoView({ behavior: "smooth", block: "start" })
  }
}


