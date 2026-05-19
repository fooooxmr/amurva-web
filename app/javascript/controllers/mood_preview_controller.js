import { Controller } from "@hotwired/stimulus"

// Live preview настроения. На onboarding/profile-edit при клике на
// карточку настроения сразу же показываем новый фон, не дожидаясь
// сабмита формы.
//
// Анимация «фон вытекает из кнопки»: создаём временный overlay
// `.mood-bloom-overlay` с background-image нового арта и
// расширяющимся clip-path (circle из точки клика). По окончании
// transition'а подменяем `body.dataset.mood` и удаляем overlay —
// `body::before` уже берёт тот же арт из CSS vars, и переход
// получается seamless.
//
// ПОЧЕМУ НЕ View Transitions API: даже с `view-transition-name: none`
// на :root Chromium создаёт дополнительный snapshot-слой, который
// делал cross-fade всего viewport'а. Из-за этого header c
// backdrop-filter блюрился, и интерфейс «моргал». Свой overlay
// затрагивает только нижний фон-слой (z:0) и оставляет .app-shell
// (z:1) нетронутым.
//
// Если пользователь уходит со страницы без сабмита (turbo:before-cache
// или disconnect), восстанавливаем исходный mood — иначе фон в
// остальном приложении перестал бы соответствовать сохранённому.
export default class extends Controller {
  static values = {
    restoreOnLeave: { type: Boolean, default: true },
    // Карта {mood => url} mood-арт-фонов. Передаётся из ERB через
    // `asset_path` (с дайджестом). JS заранее декодит арты, чтобы
    // при клике на тайл первая отрисовка нового арта не блокировала
    // кадр синхронным image-decode'ом.
    arts: { type: Object, default: {} }
  }

  connect() {
    this.originalMood = document.body.dataset.mood || null
    this.formSubmitted = false

    this.onChange = this.onChange.bind(this)
    this.onClick = this.onClick.bind(this)
    this.onSubmit = this.onSubmit.bind(this)
    this.onTurboCache = this.onTurboCache.bind(this)
    this.clickedLabel = null

    this.element.addEventListener("change", this.onChange)
    this.element.addEventListener("click", this.onClick)

    // Submit может быть как у формы-родителя, так и Turbo-driven.
    const form = this.element.closest("form")
    if (form) {
      form.addEventListener("submit", this.onSubmit)
    }
    document.addEventListener("turbo:before-cache", this.onTurboCache)

    // Прогреваем декод арт-фонов в фоне. `<link rel=preload>` в
    // head заставляет браузер скачать байты, но НЕ декодит их —
    // декод происходит только когда CSS реально применит
    // background-image. `Image.decode()` декодит сразу и кеширует
    // битмапу в GPU, поэтому смена `data-mood` уже не блокирует
    // фрейм. requestIdleCallback — чтобы не конкурировать с
    // первичной отрисовкой страницы.
    this.preloadArts()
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

  preloadArts() {
    const entries = this.hasArtsValue ? Object.values(this.artsValue) : []
    if (!entries.length) return

    const decode = () => {
      for (const entry of entries) {
        const url = typeof entry === "string" ? entry : entry?.url
        if (!url) continue
        const img = new Image()
        img.src = url
        // .decode() возвращает Promise, ошибки игнорируем — если
        // конкретный арт не загрузится, fallback в CSS просто покажет
        // solid bg (mood-card продолжает работать).
        if (typeof img.decode === "function") {
          img.decode().catch(() => {})
        }
      }
    }

    if (typeof window.requestIdleCallback === "function") {
      window.requestIdleCallback(decode, { timeout: 800 })
    } else {
      setTimeout(decode, 0)
    }
  }

  maybeRestore() {
    // Frozen-vars снимаем всегда, даже если откатывать mood не
    // нужно (например пользователь успел сабмитнуть форму). Иначе
    // вылезет «прилипшая» подложка из старого арта на следующей
    // странице — body это глобальный элемент и его inline style
    // переживает swap'ы Turbo.
    document.body.style.removeProperty("--mood-art-frozen")
    document.body.style.removeProperty("--mood-art-opacity-frozen")

    if (!this.restoreOnLeaveValue) return
    if (this.formSubmitted) return
    if (this.originalMood === null) return
    if (document.body.dataset.mood === this.originalMood) return
    document.body.dataset.mood = this.originalMood
  }

  // Сохраняем кликнутый <label>, чтобы потом считать с него
  // координаты центра — точку origin'а radial-bloom'а.
  onClick(event) {
    const label = event.target.closest("label.mood-card")
    if (!label) return
    this.clickedLabel = label
  }

  artEntryFor(mood) {
    const urls = this.hasArtsValue ? this.artsValue : {}
    const entry = urls[mood]
    if (!entry) return null
    // Совместимость с обоими форматами: чистый URL (старый) и
    // {url, opacity} (новый). Opacity по умолчанию — 0.6 (медианное
    // значение per-mood, выглядит сносно если payload неполный).
    if (typeof entry === "string") return { url: entry, opacity: 0.6 }
    return { url: entry.url, opacity: entry.opacity ?? 0.6 }
  }

  onChange(event) {
    const target = event.target
    if (!target || target.name !== "mood") return
    const nextMood = target.value
    if (!nextMood) return
    if (document.body.dataset.mood === nextMood) return

    const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    const entry = this.artEntryFor(nextMood)
    const label = this.clickedLabel

    // Нет origin'а (например change через keyboard arrow), нет URL'а
    // арта, или пользователь предпочитает reduced motion — просто
    // мгновенно подменяем mood. CSS-transition на `--accent` / `--bg`
    // и т.п. дадут мягкий цветовой crossfade без визуального шума.
    if (!label || !entry || reduceMotion) {
      document.body.dataset.mood = nextMood
      return
    }

    this.playBloom(label, entry, nextMood)
  }

  playBloom(label, entry, nextMood) {
    const rect = label.getBoundingClientRect()
    const cx = rect.left + rect.width / 2
    const cy = rect.top + rect.height / 2

    // Радиус, который гарантированно накрывает viewport из любой точки.
    const w = window.innerWidth
    const h = window.innerHeight
    const dx = Math.max(cx, w - cx)
    const dy = Math.max(cy, h - cy)
    const radius = Math.hypot(dx, dy)

    // 1) ЗАМОРАЖИВАЕМ старый арт. Снимаем текущие resolved-значения
    //    из CSS на body (через computed style) и фиксируем их в
    //    `--mood-art-frozen` / `--mood-art-opacity-frozen` —
    //    `body::before` использует их в первую очередь, поэтому
    //    даже когда ниже мы поменяем `data-mood`, картинка ::before
    //    останется прежней до cleanup'а.
    const cs = getComputedStyle(document.body)
    const frozenArt = cs.getPropertyValue("--mood-art").trim()
    const frozenOpacity = cs.getPropertyValue("--mood-art-opacity").trim()
    if (frozenArt) {
      document.body.style.setProperty("--mood-art-frozen", frozenArt)
    }
    if (frozenOpacity) {
      document.body.style.setProperty("--mood-art-opacity-frozen", frozenOpacity)
    }

    // 2) Меняем mood СРАЗУ — это запускает CSS-transitions на
    //    `background-color` body, на `--accent`-зависимых кнопках,
    //    границах mood-card и т.п. (transitions длятся 420ms,
    //    столько же, сколько идёт bloom). Палитра приложения
    //    плавно подстраивается параллельно с расходящимся фоном.
    document.body.dataset.mood = nextMood

    // 3) Готовим bloom-overlay с НОВЫМ артом и нужной opacity.
    const overlay = document.createElement("div")
    overlay.className = "mood-bloom-overlay"
    overlay.style.backgroundImage = `url("${entry.url}")`
    // КРИТИЧНО: overlay имеет ту же opacity, которую получит
    // `body::before` для нового mood'а. Иначе в финале, когда
    // overlay снимется, ::before окажется заметно тусклее, и
    // пользователь видит «дёрг»/мерцание.
    overlay.style.opacity = String(entry.opacity)
    overlay.style.clipPath = `circle(0 at ${cx}px ${cy}px)`
    document.body.appendChild(overlay)
    // Сохраняем target opacity — используем в cleanup для seamless
    // снятия заморозки (см. cleanup ниже).
    overlay.dataset.targetOpacity = String(entry.opacity)

    // Двойной requestAnimationFrame — чтобы браузер сначала
    // зафиксировал старт-состояние (clip-path: circle 0), и только
    // потом мы добавили `.mood-bloom-overlay--play` с transition'ом
    // и финальным радиусом. Без этого transition не сработает —
    // элемент сразу с конечным clip-path'ом отрисуется без анимации.
    //
    // Одновременно с расширением overlay'я ::before плавно угасает
    // (opacity transition 420ms на ::before, заведённый в CSS): мы
    // меняем `--mood-art-opacity-frozen` с X_old на 0. К моменту,
    // когда overlay полностью раскрыт, ::before уже невидим —
    // не остаётся «второго слоя», который бы потом резко исчез.
    requestAnimationFrame(() => {
      requestAnimationFrame(() => {
        overlay.classList.add("mood-bloom-overlay--play")
        overlay.style.clipPath = `circle(${radius}px at ${cx}px ${cy}px)`
        document.body.style.setProperty("--mood-art-opacity-frozen", "0")
      })
    })

    let cleaned = false
    const cleanup = () => {
      if (cleaned) return
      cleaned = true
      // Атомарная подмена: в этот кадр overlay полностью покрывает
      // viewport (new art с new opacity), а ::before уже почти не
      // видим (opacity ≈ 0 после fade'а). Делаем три вещи в одном
      // synchronous блоке:
      //   1) `.mood-bloom-snapping` отключает `transition: opacity`
      //      на ::before, чтобы следующий шаг не запустил повторный
      //      fade-in.
      //   2) Убираем frozen-vars → ::before подхватывает
      //      var(--mood-art)/var(--mood-art-opacity) нового mood'а
      //      МГНОВЕННО, без анимации.
      //   3) Удаляем overlay.
      // Браузер commit'нет всё к одному кадру: overlay исчез,
      // ::before рисует новый арт с правильной opacity. Никакого
      // моргания, никакого «потускнения».
      document.body.classList.add("mood-bloom-snapping")
      document.body.style.removeProperty("--mood-art-frozen")
      document.body.style.removeProperty("--mood-art-opacity-frozen")
      overlay.remove()
      // Форсим reflow, чтобы изменения applied НЕ через transition.
      void document.body.offsetWidth
      // На следующем кадре возвращаем transition (без класса),
      // чтобы будущие переключения mood снова угасали плавно.
      requestAnimationFrame(() => {
        document.body.classList.remove("mood-bloom-snapping")
      })
    }

    // transitionend выстреливает один раз для clip-path. Fallback
    // через setTimeout — на случай если animation пропустится
    // (например прерывание от back-навигации).
    overlay.addEventListener("transitionend", cleanup, { once: true })
    setTimeout(cleanup, 700)
  }
}
