enum WebNotifyPermissionState { granted, denied, prompt, unsupported }

class WebPushService {
  static Future<WebNotifyPermissionState> queryPermissionState() async {
    return WebNotifyPermissionState.unsupported;
  }

  static Future<bool> requestPermissionIfNeeded() async => false;

  static Future<void> showNewFeedbackNotification({
    required String title,
    required String body,
  }) async {}
}
