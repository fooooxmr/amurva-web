import { Controller } from "@hotwired/stimulus"

// Ротирует осмысленные настроенческие строки на странице поиска и
// главной. Полный пул живёт в `config/locales/quotes.ru.yml` (1000 на
// каждое настроение, 5000 всего) и отдаётся через `/quotes/:mood.json`.
//
// Архитектурный нюанс: ~1000 строк inline в data-attribute это
// +250КБ HTML на каждый рендер и блочит FCP. Поэтому здесь
//   1. SSR кладёт ОДНУ стартовую строку (видна сразу, до JS);
//   2. controller лениво подтягивает остальной пул через fetch,
//      кэширует его в `sessionStorage` под ключом `mood_quotes:<mood>`
//      и далее использует только локальный массив.
//
// Anti-repeat: внутри одной сессии не повторяем строки, пока пул не
// будет выбран полностью. Visibility-aware: при сворачивании вкладки
// таймер останавливается (экономия CPU).
export default class extends Controller {
  static values = {
    mood:     String,
    pool:     { type: Array,  default: [] },
    src:      String,
    interval: { type: Number, default: 10000 }
  }

  static targets = ["text"]

  connect() {
    this.shown = new Set([ this.textTarget.textContent.trim() ])
    this.pool = Array.isArray(this.poolValue) ? this.poolValue.slice() : []

    if (this.pool.length < 2 && this.hasSrcValue && this.srcValue) {
      this.loadPool()
    } else {
      this.startTimer()
    }

    document.addEventListener("visibilitychange", this.boundOnVisibility = () => {
      if (document.visibilityState === "visible") this.startTimer()
      else this.stopTimer()
    })
  }

  disconnect() {
    this.stopTimer()
    document.removeEventListener("visibilitychange", this.boundOnVisibility)
  }

  async loadPool() {
    const key = `mood_quotes:${this.moodValue}`
    try {
      const cached = sessionStorage.getItem(key)
      if (cached) {
        const parsed = JSON.parse(cached)
        if (Array.isArray(parsed) && parsed.length > 0) {
          this.pool = parsed
          this.startTimer()
          return
        }
      }
    } catch (_) { /* sessionStorage может быть disabled — игнор */ }

    try {
      const res = await fetch(this.srcValue, {
        headers: { "Accept": "application/json" },
        credentials: "same-origin"
      })
      if (!res.ok) return
      const body = await res.json()
      const pool = Array.isArray(body?.pool) ? body.pool : []
      if (pool.length === 0) return
      this.pool = pool
      try { sessionStorage.setItem(`mood_quotes:${this.moodValue}`, JSON.stringify(pool)) } catch (_) {}
      this.startTimer()
    } catch (_) {
      /* network down — продолжаем со стартовой строкой, без ротации */
    }
  }

  startTimer() {
    if (this.timer) return
    if (this.pool.length < 2) return
    this.timer = setInterval(() => this.next(), this.intervalValue)
  }

  stopTimer() {
    if (!this.timer) return
    clearInterval(this.timer)
    this.timer = null
  }

  next() {
    if (this.pool.length === 0) return

    let candidates = this.pool.filter(q => !this.shown.has(q))
    if (candidates.length === 0) {
      this.shown.clear()
      candidates = this.pool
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
