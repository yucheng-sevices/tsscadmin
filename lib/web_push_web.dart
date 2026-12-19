import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'web_push.dart' show WebNotifyPermissionState;

@JS('tsscNotify')
external JSAny? _tsscNotify(JSString title, JSString body);

@JS('tsscRequestNotifyPermission')
external JSAny? _tsscRequestNotifyPermission();

@JS('tsscObtainWebFcmToken')
external JSAny? _tsscObtainWebFcmToken();

@JS('tsscClearWebFcmToken')
external JSAny? _tsscClearWebFcmToken();

@JS('tsscSetAuthFlag')
external JSAny? _tsscSetAuthFlag(JSBoolean isAuthenticated);

class WebPushService {
  static Future<bool>? _permissionInFlight;

  static Future<WebNotifyPermissionState> queryPermissionState() async {
    try {
      final perm = web.Notification.permission.trim();
      switch (perm) {
        case 'granted':
          return WebNotifyPermissionState.granted;
        case 'denied':
          return WebNotifyPermissionState.denied;
        case 'default':
          return WebNotifyPermissionState.prompt;
        default:
          return WebNotifyPermissionState.unsupported;
      }
    } catch (_) {
      return WebNotifyPermissionState.unsupported;
    }
  }

  static Future<bool> isPermissionGranted() async {
    final state = await queryPermissionState();
    return state == WebNotifyPermissionState.granted;
  }

  static Future<bool> requestPermissionIfNeeded() async {
    final state = await queryPermissionState();
    if (state == WebNotifyPermissionState.granted) return true;
    if (state == WebNotifyPermissionState.denied ||
        state == WebNotifyPermissionState.unsupported) {
      return false;
    }

    if (_permissionInFlight != null) {
      return _permissionInFlight!;
    }

    _permissionInFlight = _requestPermissionInternal();
    try {
      final granted = await _permissionInFlight!;
      if (granted && web.window.has('tsscObtainWebFcmToken')) {
        try {
          final rawToken = _tsscObtainWebFcmToken();
          if (rawToken != null && rawToken.isA<JSPromise<JSAny?>>()) {
            await (rawToken as JSPromise<JSAny?>).toDart;
          }
        } catch (_) {}
      }
      return granted;
    } finally {
      _permissionInFlight = null;
    }
  }

  static Future<bool> _requestPermissionInternal() async {
    try {
      if (web.window.has('tsscRequestNotifyPermission')) {
        final raw = _tsscRequestNotifyPermission();
        if (raw != null) {
          if (raw.isA<JSBoolean>()) {
            if ((raw as JSBoolean).toDart) return true;
          } else if (raw.isA<JSPromise<JSAny?>>()) {
            final resolved = await (raw as JSPromise<JSAny?>).toDart;
            if (resolved != null && resolved.isA<JSBoolean>()) {
              if ((resolved as JSBoolean).toDart) return true;
            } else if (resolved != null && resolved.isA<JSString>()) {
              if ((resolved as JSString).toDart.trim() == 'granted') {
                return true;
              }
            }
          } else if (raw.isA<JSString>()) {
            if ((raw as JSString).toDart.trim() == 'granted') return true;
          }
        }
      }

      final afterJs = await queryPermissionState();
      if (afterJs == WebNotifyPermissionState.granted) return true;
      if (afterJs == WebNotifyPermissionState.denied) return false;

      final result = await web.Notification.requestPermission().toDart;
      return result.toDart.trim() == 'granted';
    } catch (_) {
      return await isPermissionGranted();
    }
  }

  static Future<String?> obtainFcmToken() async {
    try {
      final state = await queryPermissionState();
      if (state != WebNotifyPermissionState.granted) return null;
      if (!web.window.has('tsscObtainWebFcmToken')) return null;

      final raw = _tsscObtainWebFcmToken();
      if (raw == null) return null;

      JSAny? resolved = raw;
      if (raw.isA<JSPromise<JSAny?>>()) {
        resolved = await (raw as JSPromise<JSAny?>).toDart;
      }
      if (resolved == null || !resolved.isA<JSString>()) return null;

      final token = (resolved as JSString).toDart.trim();
      return token.isEmpty ? null : token;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearDeviceToken() async {
    try {
      if (!web.window.has('tsscClearWebFcmToken')) return;
      final raw = _tsscClearWebFcmToken();
      if (raw != null && raw.isA<JSPromise<JSAny?>>()) {
        await (raw as JSPromise<JSAny?>).toDart;
      }
    } catch (_) {}
  }

  static Future<void> setAuthFlag(bool isAuthenticated) async {
    try {
      if (!web.window.has('tsscSetAuthFlag')) return;
      final raw = _tsscSetAuthFlag(isAuthenticated.toJS);
      if (raw != null && raw.isA<JSPromise<JSAny?>>()) {
        await (raw as JSPromise<JSAny?>).toDart;
      }
    } catch (_) {}
  }

  static Future<void> showNewFeedbackNotification({
    required String title,
    required String body,
  }) async {
    final state = await queryPermissionState();
    if (state != WebNotifyPermissionState.granted) return;

    try {
      if (web.window.has('tsscNotify')) {
        final raw = _tsscNotify(title.toJS, body.toJS);
        if (raw != null) {
          if (raw.isA<JSBoolean>()) {
            if ((raw as JSBoolean).toDart) return;
          } else if (raw.isA<JSPromise<JSAny?>>()) {
            final resolved = await (raw as JSPromise<JSAny?>).toDart;
            if (resolved == null) return;
            if (resolved.isA<JSBoolean>() && (resolved as JSBoolean).toDart) {
              return;
            }
          } else {
            return;
          }
        }
      }

      web.Notification(title, web.NotificationOptions(body: body));
    } catch (_) {
      try {
        if (web.Notification.permission == 'granted') {
          web.Notification(title, web.NotificationOptions(body: body));
        }
      } catch (_) {}
    }
  }
}
