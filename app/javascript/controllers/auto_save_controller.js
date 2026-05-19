import { Controller } from "@hotwired/stimulus"

// Auto-save форма: любые изменения полей сохраняются без клика по
// «Сохранить». Submit идёт через Turbo (`form.requestSubmit()`), и
// сервер отвечает turbo-stream'ом, обновляющим маленький индикатор
// статуса (saving / saved / error) — без перезагрузки страницы.
//
// Поведение по типам полей:
//   - radio / checkbox / select → submit сразу на `change`;
//   - textarea / text input → debounced submit (400ms после input),
//     чтобы не отправлять request на каждую нажатую клавишу.
//
// Состояние UI:
//   - `data-state` на индикаторе ("saving" | "saved" | "error")
//     рулит CSS (text + dot).
//   - "saved" автоматически гаснет через `STATUS_RESET_MS`.
export default class extends Controller {
  static targets = ["status"]
  static values = {
    debounce: { type: Number, default: 400 },
    resetAfter: { type: Number, default: 1500 }
  }

  connect() {
    this.debounceTimer = null
    this.resetTimer = null
    this.pending = 0

    this.onChange = this.onChange.bind(this)
    this.onInput = this.onInput.bind(this)
    this.onSubmitEnd = this.onSubmitEnd.bind(this)

    this.element.addEventListener("change", this.onChange)
    this.element.addEventListener("input", this.onInput)
    this.element.addEventListener("turbo:submit-end", this.onSubmitEnd)
  }

  disconnect() {
    this.element.removeEventListener("change", this.onChange)
    this.element.removeEventListener("input", this.onInput)
    this.element.removeEventListener("turbo:submit-end", this.onSubmitEnd)
    clearTimeout(this.debounceTimer)
    clearTimeout(this.resetTimer)
  }

  onChange(event) {
    const t = event.target
    if (!t) return
    if (t.matches('input[type="radio"], input[type="checkbox"], select')) {
      this.submitNow()
    }
  }

  onInput(event) {
    const t = event.target
    if (!t) return
    if (t.matches('textarea, input[type="text"]')) {
      clearTimeout(this.debounceTimer)
      this.debounceTimer = setTimeout(() => this.submitNow(), this.debounceValue)
    }
  }

  submitNow() {
    this.pending += 1
    // requestSubmit() запускает Turbo-flow: form action, CSRF,
    // правильный Accept-header для turbo_stream. Сервер должен
    // отдавать turbo_stream-respond, без редиректа.
    this.element.requestSubmit()
  }

  onSubmitEnd(event) {
    this.pending = Math.max(0, this.pending - 1)
    if (this.pending > 0) return
    const ok = event.detail && event.detail.success
    // Никакого «Сохраняем»/«Сохранено» — визуальная смена самого
    // контрола (radio/checkbox/textarea) уже = понятный feedback.
    // Показываем только реальную ошибку (422 / network fail), чтобы
    // пользователь понимал, что изменение не ушло на сервер.
    this.setStatus(ok ? "idle" : "error")
  }

  setStatus(state) {
    if (!this.hasStatusTarget) return
    this.statusTarget.dataset.state = state
  }
}
