import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

@JS('tsscNotify')
external JSAny? _tsscNotify(JSString title, JSString body);

@JS('tsscRequestNotifyPermission')
external JSAny? _tsscRequestNotifyPermission();

class WebPushService {
  static Future<bool>? _permissionInFlight;

  static bool get _isNotificationSupported {
    try {
      return web.window.has('Notification');
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestPermissionIfNeeded() async {
    if (!_isNotificationSupported) return false;

    try {
      final perm = web.Notification.permission;
      if (perm == 'granted') return true;
      if (perm == 'denied') return false;
    } catch (_) {
      return false;
    }

    if (_permissionInFlight != null) {
      return _permissionInFlight!;
    }

    _permissionInFlight = _requestPermissionInternal();
    try {
      return await _permissionInFlight!;
    } finally {
      _permissionInFlight = null;
    }
  }

  static Future<bool> _requestPermissionInternal() async {
    try {
      if (web.window.has('tsscRequestNotifyPermission')) {
        final raw = _tsscRequestNotifyPermission();
        if (raw != null && raw.isA<JSPromise<JSBoolean>>()) {
          final granted = await (raw as JSPromise<JSBoolean>).toDart;
          return granted.toDart;
        }
        if (raw != null && raw.isA<JSBoolean>()) {
          return (raw as JSBoolean).toDart;
        }
      }

      final result = await web.Notification.requestPermission().toDart;
      return result.toDart == 'granted';
    } catch (_) {
      return false;
    }
  }

  static Future<void> showNewFeedbackNotification({
    required String title,
    required String body,
  }) async {
    if (!_isNotificationSupported) return;

    try {
      if (web.Notification.permission != 'granted') return;

      if (web.window.has('tsscNotify')) {
        final raw = _tsscNotify(title.toJS, body.toJS);
        if (raw != null && raw.isA<JSPromise<JSAny?>>()) {
          await (raw as JSPromise<JSAny?>).toDart;
          return;
        }
        if (raw != null) {
          return;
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
