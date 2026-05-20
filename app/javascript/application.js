// Entry point for the build script in your package.json
import "./controllers"

// E13 PWA: регистрируем service worker. В dev'е (когда HTTPS не
// доступен) пропускаем — браузеры не пускают SW на http://, кроме
// localhost. В production'е получаем offline-fallback и
// stale-while-revalidate для статики.
if ("serviceWorker" in navigator) {
  window.addEventListener("load", () => {
    navigator.serviceWorker.register("/service-worker.js", { scope: "/" })
      .catch((err) => console.warn("[pwa] SW registration failed", err))
  })
}
