// Ads temporarily disabled: unregister any previously installed ad service worker cleanly.
self.addEventListener("install", function () {
  self.skipWaiting();
});

self.addEventListener("activate", function (event) {
  event.waitUntil(
    self.registration.unregister().catch(function () {})
  );
});
