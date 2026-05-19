import { Controller } from "@hotwired/stimulus"

// Combined cookie + 18+ banner. Hidden until we confirm there's no
// localStorage record of acceptance. Honours Global Privacy Control:
// when GPC is signalled we still show the banner (it's strictly-necessary
// only, not advertising), but we record the GPC value alongside the
// acceptance for future audit.
export default class extends Controller {
  static values = { storageKey: { type: String, default: "mc.consent.v1" } }

  connect() {
    try {
      const stored = window.localStorage.getItem(this.storageKeyValue)
      if (stored) {
        this.element.hidden = true
        this.element.setAttribute("data-consent-banner-acknowledged", "true")
        return
      }
    } catch (_) {
      // localStorage unavailable (private mode in old Safari): show the banner
    }
    this.element.hidden = false
  }

  accept(event) {
    event.preventDefault()
    const payload = JSON.stringify({
      version: "v1",
      accepted_at: new Date().toISOString(),
      locale: document.documentElement.lang || "ru",
      gpc: !!(window.navigator && window.navigator.globalPrivacyControl)
    })
    try {
      window.localStorage.setItem(this.storageKeyValue, payload)
    } catch (_) {
      // If localStorage write fails, fall through — the banner will reappear next visit.
    }
    this.element.hidden = true
    this.element.setAttribute("data-consent-banner-acknowledged", "true")
  }
}
