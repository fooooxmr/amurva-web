import { Controller } from "@hotwired/stimulus"

// Ротирует случайные цитаты под текущее настроение (см.
// `config/locales/quotes.*.yml`). Бэкенд рендерит одну стартовую
// строку (для SSR/no-JS пользователей видна сразу), а controller
// каждые `interval` мс плавно меняет её на следующую. Анимация —
// дешёвый CSS-fade через класс `.mood-quote--fade-out` (без
// transition на rAF, чтобы не тратить CPU).
export default class extends Controller {
  static values = {
    pool:     { type: Array,  default: [] },
    interval: { type: Number, default: 9000 }
  }

  static targets = ["text"]

  connect() {
    if (this.poolValue.length < 2) return
    this.shown = new Set([ this.textTarget.textContent.trim() ])
    this.timer = setInterval(() => this.next(), this.intervalValue)

    document.addEventListener("visibilitychange", this.boundOnVisibility = () => {
      if (document.visibilityState === "visible") {
        if (!this.timer) this.timer = setInterval(() => this.next(), this.intervalValue)
      } else {
        clearInterval(this.timer)
        this.timer = null
      }
    })
  }

  disconnect() {
    clearInterval(this.timer)
    document.removeEventListener("visibilitychange", this.boundOnVisibility)
  }

  next() {
    const pool = this.poolValue
    if (pool.length === 0) return

    // не повторяем строки, пока не пройдёт весь пул
    let candidates = pool.filter(q => !this.shown.has(q))
    if (candidates.length === 0) {
      this.shown.clear()
      candidates = pool
    }
    const next = candidates[Math.floor(Math.random() * candidates.length)]
    this.shown.add(next)

    this.element.classList.add("mood-quote--fade-out")
    window.setTimeout(() => {
      this.textTarget.textContent = next
      this.element.classList.remove("mood-quote--fade-out")
    }, 260)
  }
}
