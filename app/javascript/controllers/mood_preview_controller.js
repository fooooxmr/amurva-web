import { Controller } from "@hotwired/stimulus"

// Live preview настроения. На onboarding/profile-edit при клике на
// карточку настроения сразу же подменяем `body[data-mood]`, не
// дожидаясь сабмита формы — это даёт мгновенный визуальный отклик
// (фоновый арт, акцентные цвета, glow).
//
// Анимация:
// - если браузер поддерживает View Transitions API, оборачиваем
//   подмену в `document.startViewTransition` и через CSS делаем так,
//   чтобы новый mood-art раскрывался radial-mask'ом из точки клика
//   («фон вытекает из кнопки»). Стары арт мягко выцветает.
// - если не поддерживает (Firefox/Safari pre-18) — просто меняем
//   `data-mood`, transition на CSS opacity-color сделает плавную
//   crossfade (мы прописали `transition: ... 320-420ms` на body, ::before
//   и любые `--accent`-зависимые элементы), без radial-эффекта.
//
// Если пользователь уходит со страницы (turbo:before-cache, beforeunload,
// disconnect), не сабмитнув форму — возвращаем mood, который был до
// захода на форму, чтобы вид остального приложения не поломался.
export default class extends Controller {
  static values = { restoreOnLeave: { type: Boolean, default: true } }

  connect() {
    this.originalMood = document.body.dataset.mood || null
    this.formSubmitted = false

    this.onChange = this.onChange.bind(this)
    this.onClick = this.onClick.bind(this)
    this.onSubmit = this.onSubmit.bind(this)
    this.onTurboCache = this.onTurboCache.bind(this)

    this.element.addEventListener("change", this.onChange)
    this.element.addEventListener("click", this.onClick)

    // Submit может быть как у формы-родителя, так и Turbo-driven.
    const form = this.element.closest("form")
    if (form) {
      form.addEventListener("submit", this.onSubmit)
    }
    document.addEventListener("turbo:before-cache", this.onTurboCache)
  }

  disconnect() {
    this.element.removeEventListener("change", this.onChange)
    this.element.removeEventListener("click", this.onClick)
    const form = this.element.closest("form")
    if (form) form.removeEventListener("submit", this.onSubmit)
    document.removeEventListener("turbo:before-cache", this.onTurboCache)

    this.maybeRestore()
  }

  onSubmit() {
    this.formSubmitted = true
  }

  onTurboCache() {
    // Перед каширoванием snapshot'а Turbo нужно вернуть исходное
    // значение, иначе при back-навигации поедет несохранённый mood.
    this.maybeRestore()
  }

  maybeRestore() {
    if (!this.restoreOnLeaveValue) return
    if (this.formSubmitted) return
    if (this.originalMood === null) return
    if (document.body.dataset.mood === this.originalMood) return
    document.body.dataset.mood = this.originalMood
  }

  // Снимаем координаты центра кликнутой карточки и кладём их в
  // CSS custom properties на :root. CSS использует их как точку
  // origin для radial-mask анимации view-transition (::view-transition-new).
  onClick(event) {
    const label = event.target.closest("label.mood-card")
    if (!label) return
    const rect = label.getBoundingClientRect()
    const cx = rect.left + rect.width / 2
    const cy = rect.top + rect.height / 2
    const root = document.documentElement
    root.style.setProperty("--vt-origin-x", `${cx}px`)
    root.style.setProperty("--vt-origin-y", `${cy}px`)
    // Длина диагонали — чтобы radial-mask покрыл весь экран
    const w = window.innerWidth
    const h = window.innerHeight
    const dx = Math.max(cx, w - cx)
    const dy = Math.max(cy, h - cy)
    const radius = Math.hypot(dx, dy)
    root.style.setProperty("--vt-radius", `${radius}px`)
  }

  onChange(event) {
    const target = event.target
    if (!target || target.name !== "mood") return
    const nextMood = target.value
    if (!nextMood) return
    if (document.body.dataset.mood === nextMood) return

    const apply = () => {
      document.body.dataset.mood = nextMood
    }

    // Без View Transitions API просто меняем — CSS-transition'ы на
    // `body`, `::before`, accent-кнопках сделают мягкий crossfade.
    if (typeof document.startViewTransition !== "function") {
      apply()
      return
    }

    // prefers-reduced-motion — отказываемся от radial-bloom, чтобы
    // не вызывать дискомфорт. CSS @media-rule уже отключает
    // animation на ::view-transition-*, но мы дополнительно не
    // запускаем VT, чтобы избежать паузы в 1 кадр.
    const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    if (reduceMotion) {
      apply()
      return
    }

    document.startViewTransition(apply)
  }
}
