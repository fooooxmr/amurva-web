/*
 * Amurva service worker (E13).
 *
 * Стратегия:
 *   - Навигационные запросы (HTML) — network-first с fallback'ом на
 *     `/offline.html`, чтобы PWA не показывала «No internet» Chrome'а.
 *   - Статика (CSS / JS / иконки / шрифты) — cache-first, обновляется
 *     в фоне (stale-while-revalidate).
 *   - WebSocket (`/cable`), POST'ы и /admin/* — обходят SW целиком.
 *
 * Без push'ей, без background-sync. Push добавим отдельным PR'ом,
 * когда созреет история с notifications.
 */

const CACHE_VERSION = "amurva-v1"
const STATIC_CACHE  = `${CACHE_VERSION}-static`
const RUNTIME_CACHE = `${CACHE_VERSION}-runtime`
const APP_SHELL     = [
  "/",
  "/offline.html",
  "/icon.svg",
  "/icon.png"
]

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(STATIC_CACHE).then((cache) => cache.addAll(APP_SHELL))
      .then(() => self.skipWaiting())
  )
})

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => !k.startsWith(CACHE_VERSION)).map((k) => caches.delete(k)))
    ).then(() => self.clients.claim())
  )
})

self.addEventListener("fetch", (event) => {
  const req = event.request

  // POST/PATCH/DELETE — никогда не кешируем, бросаем сетевой запрос
  // как есть. Это включает /conversations/:id/messages/:mid,
  // /reactions, /report, /block.
  if (req.method !== "GET") return

  const url = new URL(req.url)

  // Cross-origin запросы (CDN, аналитика) — не трогаем.
  if (url.origin !== self.location.origin) return

  // ActionCable + админка + Sidekiq UI — bypass.
  if (url.pathname.startsWith("/cable")) return
  if (url.pathname.startsWith("/admin")) return
  if (url.pathname.startsWith("/sidekiq")) return

  // Навигация (HTML страницы) — network-first.
  if (req.mode === "navigate") {
    event.respondWith(
      fetch(req)
        .then((res) => {
          const copy = res.clone()
          caches.open(RUNTIME_CACHE).then((cache) => cache.put(req, copy))
          return res
        })
        .catch(() => caches.match(req).then((cached) => cached || caches.match("/offline.html")))
    )
    return
  }

  // Статика — stale-while-revalidate.
  event.respondWith(
    caches.match(req).then((cached) => {
      const network = fetch(req)
        .then((res) => {
          if (res && res.status === 200 && res.type !== "opaque") {
            const copy = res.clone()
            caches.open(RUNTIME_CACHE).then((cache) => cache.put(req, copy))
          }
          return res
        })
        .catch(() => cached)
      return cached || network
    })
  )
})
