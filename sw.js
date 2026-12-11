/* ══════════════════════════════════════════
   Trip Split — Service Worker
   Provides offline caching for the app shell.
   Supabase API calls are never intercepted.
══════════════════════════════════════════ */
const CACHE = 'trip-split-v4';
const SHELL = [
  '/Thailand/',
  '/Thailand/index.html',
  '/Thailand/icon-192.png',
  '/Thailand/manifest.json'
];

/* Install: cache the app shell */
self.addEventListener('install', e => {
  e.waitUntil(
    caches.open(CACHE)
      .then(c => c.addAll(SHELL))
      .then(() => self.skipWaiting())
  );
});

/* Activate: drop old caches */
self.addEventListener('activate', e => {
  e.waitUntil(
    caches.keys()
      .then(keys => Promise.all(keys.filter(k => k !== CACHE).map(k => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

/* Fetch: network first, fall back to cache for shell requests */
self.addEventListener('fetch', e => {
  const url = e.request.url;

  /* Never intercept Supabase API or external CDN calls */
  if(url.includes('supabase.co') || url.includes('jsdelivr.net') ||
     url.includes('qrserver.com') || url.includes('exchangerate-api.com')) {
    return;
  }

  /* Shell requests: network first, cache fallback */
  if(e.request.method === 'GET'){
    e.respondWith(
      fetch(e.request)
        .then(res => {
          if(res.ok){
            const clone = res.clone();
            caches.open(CACHE).then(c => c.put(e.request, clone));
          }
          return res;
        })
        .catch(() => caches.match(e.request))
    );
  }
});
