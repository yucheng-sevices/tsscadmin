importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js');

const AUTH_FLAG_CACHE = 'tssc-auth-state-v1';
const AUTH_FLAG_URL = '__tssc_auth_state__';

firebase.initializeApp({
  apiKey: 'AIzaSyCBnKqV_8LVw20Bn53J92fi-3VhGrG94KA',
  authDomain: 'services-f57cf.firebaseapp.com',
  projectId: 'services-f57cf',
  storageBucket: 'services-f57cf.firebasestorage.app',
  messagingSenderId: '115850418421',
  appId: '1:115850418421:web:a40695d069a87289fccdbc',
});

const messaging = firebase.messaging();

async function isAdminAuthenticatedInCache_() {
  try {
    const cache = await caches.open(AUTH_FLAG_CACHE);
    const resp = await cache.match(AUTH_FLAG_URL);
    if (!resp) return false;
    const data = await resp.json();
    return Boolean(data && data.authenticated);
  } catch (_) {
    return false;
  }
}

messaging.onBackgroundMessage(async (payload) => {
  const authed = await isAdminAuthenticatedInCache_();
  const data = payload.data || {};
  const notif = payload.notification || {};
  const title = (data.title || notif.title || 'TSSC後台系統').toString();
  const rawBody = (data.body || notif.body || '').toString().trim();
  const body = authed ? (rawBody || '有新的學生意見待處理') : '你有新信件';

  await self.registration.showNotification(title, {
    body,
    icon: 'icons/Icon-192.png',
    badge: 'icons/Icon-192.png',
    tag: 'tssc-feedback-alert',
    renotify: true,
    data: { url: '/tsscadmin/' },
  });
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const targetUrl = (event.notification.data && event.notification.data.url) || '/tsscadmin/';
  event.waitUntil(
    clients.matchAll({ type: 'window', includeUncontrolled: true }).then((list) => {
      for (const client of list) {
        if ('focus' in client) return client.focus();
      }
      if (clients.openWindow) return clients.openWindow(targetUrl);
    })
  );
});