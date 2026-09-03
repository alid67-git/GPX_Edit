/**
 * Client update module for GPX Editör web.
 * Registers sw.js, shows a bottom banner when a waiting worker is ready,
 * activates via SKIP_WAITING on user tap, and reloads once on controllerchange.
 */
(function () {
  'use strict';

  if (!('serviceWorker' in navigator)) return;

  var VERSION = window.GPX_EDIT_APP_VERSION || '0';
  var STORAGE_KEY = 'gpx_edit_app_version';
  var RELOAD_GUARD = 'gpx_edit_version_reload';
  var refreshing = false;

  var STRINGS = {
    tr: {
      message: 'Yeni sürüm hazır',
      update: 'Güncelle',
      dismiss: 'Kapat',
    },
    en: {
      message: 'A new version is ready',
      update: 'Update',
      dismiss: 'Dismiss',
    },
    de: {
      message: 'Neue Version bereit',
      update: 'Aktualisieren',
      dismiss: 'Schließen',
    },
  };

  function resolveLocale() {
    try {
      var stored = localStorage.getItem('flutter.app_locale_v1');
      if (stored === 'tr' || stored === 'en' || stored === 'de') return stored;
    } catch (_) {}
    var lang = (navigator.language || 'tr').toLowerCase();
    if (lang.indexOf('de') === 0) return 'de';
    if (lang.indexOf('en') === 0) return 'en';
    return 'tr';
  }

  function t() {
    return STRINGS[resolveLocale()] || STRINGS.tr;
  }

  function applyStrings() {
    var s = t();
    var msg = document.getElementById('gpx-update-msg');
    var upd = document.getElementById('gpx-update-btn');
    var dis = document.getElementById('gpx-update-dismiss');
    if (msg) msg.textContent = s.message;
    if (upd) upd.textContent = s.update;
    if (dis) {
      dis.textContent = s.dismiss;
      dis.setAttribute('aria-label', s.dismiss);
    }
  }

  function showBanner() {
    var banner = document.getElementById('gpx-update-banner');
    if (!banner) return;
    applyStrings();
    banner.classList.add('gpx-update-show');
  }

  function hideBanner() {
    var banner = document.getElementById('gpx-update-banner');
    if (banner) banner.classList.remove('gpx-update-show');
  }

  function reconcileStoredVersion() {
    try {
      var prev = localStorage.getItem(STORAGE_KEY);
      if (prev && prev !== VERSION && sessionStorage.getItem(RELOAD_GUARD) !== VERSION) {
        sessionStorage.setItem(RELOAD_GUARD, VERSION);
        // New shell HTML is already loaded — drop stale shell caches quietly.
        // Do NOT reload here; activation still requires the user tapping Update.
        if (window.caches && caches.keys) {
          caches.keys().then(function (keys) {
            return Promise.all(
              keys
                .filter(function (k) {
                  return k.indexOf('gpx-edit-shell-') === 0 && k.indexOf(VERSION) === -1;
                })
                .map(function (k) {
                  return caches.delete(k);
                }),
            );
          }).catch(function () {});
        }
      }
      localStorage.setItem(STORAGE_KEY, VERSION);
    } catch (_) {}
  }

  function watchWorker(worker, registration) {
    if (!worker) return;
    worker.addEventListener('statechange', function () {
      if (worker.state === 'installed' && navigator.serviceWorker.controller) {
        showBanner();
      }
    });
    if (worker.state === 'installed' && navigator.serviceWorker.controller) {
      showBanner();
    }
  }

  function trackRegistration(registration) {
    if (registration.waiting && navigator.serviceWorker.controller) {
      showBanner();
    }
    registration.addEventListener('updatefound', function () {
      watchWorker(registration.installing, registration);
    });
    if (registration.installing) {
      watchWorker(registration.installing, registration);
    }
  }

  function applyUpdate(registration) {
    var waiting = registration && registration.waiting;
    if (!waiting) {
      navigator.serviceWorker.getRegistration().then(function (reg) {
        if (reg && reg.waiting) {
          reg.waiting.postMessage({ type: 'SKIP_WAITING' });
        } else {
          location.reload();
        }
      });
      return;
    }
    waiting.postMessage({ type: 'SKIP_WAITING' });
  }

  function bindUi(registration) {
    var updateBtn = document.getElementById('gpx-update-btn');
    var dismissBtn = document.getElementById('gpx-update-dismiss');
    if (updateBtn) {
      updateBtn.addEventListener('click', function () {
        applyUpdate(registration);
      });
    }
    if (dismissBtn) {
      dismissBtn.addEventListener('click', hideBanner);
    }
  }

  function startPeriodicChecks(registration) {
    var CHECK_MS = 60 * 1000;
    setInterval(function () {
      registration.update().catch(function () {});
    }, CHECK_MS);
    document.addEventListener('visibilitychange', function () {
      if (document.visibilityState === 'visible') {
        registration.update().catch(function () {});
      }
    });
    window.addEventListener('focus', function () {
      registration.update().catch(function () {});
    });
  }

  reconcileStoredVersion();

  navigator.serviceWorker.addEventListener('controllerchange', function () {
    if (refreshing) return;
    refreshing = true;
    location.reload();
  });

  var swUrl = 'sw.js?v=' + encodeURIComponent(VERSION);
  navigator.serviceWorker
    .register(swUrl, { scope: './' })
    .then(function (registration) {
      trackRegistration(registration);
      bindUi(registration);
      startPeriodicChecks(registration);
      registration.update().catch(function () {});
    })
    .catch(function () {
      // Registration can fail on insecure origins other than localhost — ignore.
    });
})();
