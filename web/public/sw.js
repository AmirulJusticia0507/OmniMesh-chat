/* OmniMesh Chat PWA service worker.
 * Caches only the app shell and static assets (same-origin).
 * Never intercepts backend API calls or cross-origin requests.
 */
const CACHE_VERSION = 'omnimesh-shell-v2';
const PRECACHE_URLS = [
  '/',
  '/offline',
  '/manifest.webmanifest',
  '/icons/icon-192.png',
  '/icons/icon-512.png',
  '/icons/icon-maskable-512.png',
  '/icons/apple-touch-icon.png',
];

async function cacheUrl(cache, url) {
  const response = await fetch(url, { cache: 'reload' });
  if (!response.ok) throw new Error(`precache failed: ${url}`);
  await cache.put(url, response.clone());
  return response;
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE_VERSION);
      // Cache the shell and every hashed Next.js asset referenced by the
      // index HTML so a first-visit offline reload can still hydrate.
      const rootResponse = await cacheUrl(cache, '/');
      const html = await rootResponse.text();
      const assetUrls = new Set();
      const matches = html.match(/\/_next\/static\/[^"'\\\s<>]+/g) || [];
      for (const match of matches) {
        assetUrls.add(match.replace(/&amp;/g, '&'));
      }
      const results = await Promise.allSettled([
        ...PRECACHE_URLS.filter((url) => url !== '/').map((url) => cacheUrl(cache, url)),
        ...[...assetUrls].map((url) => cacheUrl(cache, url)),
      ]);
      if (results.every((result) => result.status === 'rejected')) {
        throw new Error('OmniMesh service worker could not precache the app shell');
      }
    })(),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(
        keys
          .filter((key) => key.startsWith('omnimesh-') && key !== CACHE_VERSION)
          .map((key) => caches.delete(key)),
      );
      await self.clients.claim();
    })(),
  );
});

self.addEventListener('message', (event) => {
  if (event.data && event.data.type === 'SKIP_WAITING') {
    self.skipWaiting();
  }
});

function isCacheable(response) {
  return response && response.ok && response.type === 'basic' && response.status !== 206;
}

function isStaticAsset(url) {
  return (
    url.pathname.startsWith('/_next/static/') ||
    url.pathname.startsWith('/icons/') ||
    url.pathname === '/manifest.webmanifest'
  );
}

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;

  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;
  if (url.pathname === '/sw.js') return;
  if (url.pathname.startsWith('/api/')) return;
  if (request.headers.has('range')) return;

  // Next.js App Router client navigation data requests: always prefer the network
  // and fall back to cache only if a response was stored before.
  if (url.searchParams.has('_rsc')) {
    event.respondWith(
      (async () => {
        const cache = await caches.open(CACHE_VERSION);
        try {
          const response = await fetch(request);
          if (isCacheable(response)) await cache.put(request, response.clone());
          return response;
        } catch {
          const cached = await cache.match(request);
          if (cached) return cached;
          return new Response('Offline', { status: 503, statusText: 'Offline' });
        }
      })(),
    );
    return;
  }

  if (isStaticAsset(url)) {
    event.respondWith(
      (async () => {
        const cached = await caches.match(request);
        if (cached) return cached;
        try {
          const response = await fetch(request);
          if (isCacheable(response)) {
            const cache = await caches.open(CACHE_VERSION);
            await cache.put(request, response.clone());
          }
          return response;
        } catch {
          return new Response('Aset tidak tersedia saat offline', {
            status: 504,
            statusText: 'Offline',
          });
        }
      })(),
    );
    return;
  }

  // Navigations and other same-origin GETs: network-first with cache fallback.
  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE_VERSION);
      try {
        const response = await fetch(request);
        if (isCacheable(response)) {
          // Cache the canonical path for navigations so query-string variants
          // (e.g. PWA start_url tracking params) still hit the offline shell.
          const key = request.mode === 'navigate' ? url.pathname : request;
          await cache.put(key, response.clone());
        }
        return response;
      } catch {
        const cached = await cache.match(request);
        if (cached) return cached;
        if (request.mode === 'navigate') {
          const offline = await cache.match('/offline');
          if (offline) return offline;
          const shell = await cache.match('/');
          if (shell) return shell;
        }
        return new Response('Offline', { status: 503, statusText: 'Offline' });
      }
    })(),
  );
});
