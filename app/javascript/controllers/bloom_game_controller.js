import { Controller } from "@hotwired/stimulus"

// E12 «Лови блумы»: маленькая мини-игра, чтобы скрасить ожидание
// собеседника. Каждые `spawnDelay` мс на сцене появляется кружок
// (bloom) одного из mood-цветов. У него есть `lifetime` — за это
// время игрок должен кликнуть. Промах не наказывает (но кружок
// исчезает); попадание — +1 очко и плавный «лопок».
//
// Каждые 10 очков скорость спавна растёт, lifetime уменьшается.
// Рекорд хранится в localStorage. Игра ставится на pause, если
// matching-listener сообщает, что собеседник найден (мы слушаем
// `matching:found` custom event, см. matching_listener_controller).
//
// Никаких внешних libs, всё на чистом DOM. ≤ ~150 строк.
const COLORS    = ["#e8a574", "#ffb6b6", "#c79ce7", "#94c5cf", "#a9d3a8"]
const STORAGE   = "amurva.bloom-game.best"
const BASE_SPAWN_DELAY  = 1100
const MIN_SPAWN_DELAY   = 380
const BASE_LIFETIME     = 1900
const MIN_LIFETIME      = 700

export default class extends Controller {
  static targets = ["stage", "score", "best", "restart"]

  connect() {
    this.score = 0
    this.running = true
    this.bloomsAlive = new Set()
    this.bestScore = parseInt(window.localStorage.getItem(STORAGE) || "0", 10)
    this.bestTarget.textContent = this.bestScore

    document.addEventListener("matching:found", this.onFound)
    document.addEventListener("visibilitychange", this.onVisibility)
    this.scheduleSpawn()
  }

  disconnect() {
    document.removeEventListener("matching:found", this.onFound)
    document.removeEventListener("visibilitychange", this.onVisibility)
    this.pause()
  }

  // --- public actions -------------------------------------------------

  restart() {
    this.clearStage()
    this.score = 0
    this.scoreTarget.textContent = "0"
    this.restartTarget.hidden = true
    this.running = true
    this.scheduleSpawn()
  }

  // --- internals -----------------------------------------------------

  onFound = () => this.pause("found")

  onVisibility = () => {
    if (document.hidden) this.pause("hidden")
    else if (this.running === false && !this.didTerminate) this.resume()
  }

  pause(reason) {
    this.running = false
    if (this.spawnTimer) {
      clearTimeout(this.spawnTimer)
      this.spawnTimer = null
    }
    if (reason === "found") {
      this.didTerminate = true
      this.restartTarget.hidden = false
    }
  }

  resume() {
    if (this.didTerminate) return
    this.running = true
    this.scheduleSpawn()
  }

  scheduleSpawn() {
    if (!this.running) return
    const delay = Math.max(MIN_SPAWN_DELAY, BASE_SPAWN_DELAY - Math.floor(this.score / 10) * 60)
    this.spawnTimer = setTimeout(() => {
      this.spawn()
      this.scheduleSpawn()
    }, delay)
  }

  spawn() {
    const stage = this.stageTarget
    const rect = stage.getBoundingClientRect()
    if (rect.width === 0 || rect.height === 0) return

    const size = 36 + Math.random() * 28
    const x = Math.random() * (rect.width  - size)
    const y = Math.random() * (rect.height - size)
    const color = COLORS[Math.floor(Math.random() * COLORS.length)]
    const lifetime = Math.max(MIN_LIFETIME, BASE_LIFETIME - Math.floor(this.score / 10) * 80)

    const bloom = document.createElement("button")
    bloom.type = "button"
    bloom.className = "bloom-game__bloom"
    bloom.style.cssText = `
      width: ${size}px; height: ${size}px;
      transform: translate3d(${x}px, ${y}px, 0);
      background: radial-gradient(circle at 30% 30%, ${color}cc, ${color}88 60%, ${color}00 100%);
    `
    bloom.style.animationDuration = `${lifetime}ms`

    bloom.addEventListener("click", (event) => {
      event.preventDefault()
      event.stopPropagation()
      if (!bloom.parentNode) return
      bloom.classList.add("bloom-game__bloom--popped")
      setTimeout(() => bloom.remove(), 180)
      this.bloomsAlive.delete(bloom)
      this.score++
      this.scoreTarget.textContent = this.score
      if (this.score > this.bestScore) {
        this.bestScore = this.score
        this.bestTarget.textContent = this.score
        try { window.localStorage.setItem(STORAGE, String(this.score)) } catch (_e) { /* private mode */ }
      }
    })

    stage.appendChild(bloom)
    this.bloomsAlive.add(bloom)

    setTimeout(() => {
      if (!bloom.parentNode) return
      bloom.classList.add("bloom-game__bloom--fading")
      this.bloomsAlive.delete(bloom)
      setTimeout(() => bloom.remove(), 220)
    }, lifetime)
  }

  clearStage() {
    this.bloomsAlive.forEach((b) => b.remove())
    this.bloomsAlive.clear()
  }
}
