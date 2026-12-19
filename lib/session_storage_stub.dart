import 'dart:convert';
import 'dart:io';

const Duration kInactiveLogoutDuration = Duration(days: 30);

class PersistedSessionData {
  const PersistedSessionData({
    required this.token,
    required this.adminEmail,
    required this.lastOpenedMs,
    this.seenPendingIds = const [],
    this.cachedItems = const [],
    this.lastActiveTab = 'pending',
    this.lastSearchKeyword = '',
    this.offlineDrafts = const {},
    this.pendingRepliesQueue = const [],
  });

  final String token;
  final String adminEmail;
  final int lastOpenedMs;
  final List<String> seenPendingIds;
  final List<Map<String, dynamic>> cachedItems;
  final String lastActiveTab;
  final String lastSearchKeyword;
  final Map<String, String> offlineDrafts;
  final List<Map<String, dynamic>> pendingRepliesQueue;

  bool isExpired({int? nowMs, Duration maxIdle = kInactiveLogoutDuration}) {
    if (lastOpenedMs <= 0) return true;
    final current = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    return (current - lastOpenedMs) > maxIdle.inMilliseconds;
  }

  PersistedSessionData copyWith({
    String? token,
    String? adminEmail,
    int? lastOpenedMs,
    List<String>? seenPendingIds,
    List<Map<String, dynamic>>? cachedItems,
    String? lastActiveTab,
    String? lastSearchKeyword,
    Map<String, String>? offlineDrafts,
    List<Map<String, dynamic>>? pendingRepliesQueue,
  }) {
    return PersistedSessionData(
      token: token ?? this.token,
      adminEmail: adminEmail ?? this.adminEmail,
      lastOpenedMs: lastOpenedMs ?? this.lastOpenedMs,
      seenPendingIds: seenPendingIds ?? this.seenPendingIds,
      cachedItems: cachedItems ?? this.cachedItems,
      lastActiveTab: lastActiveTab ?? this.lastActiveTab,
      lastSearchKeyword: lastSearchKeyword ?? this.lastSearchKeyword,
      offlineDrafts: offlineDrafts ?? this.offlineDrafts,
      pendingRepliesQueue: pendingRepliesQueue ?? this.pendingRepliesQueue,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'token': token,
      'adminEmail': adminEmail,
      'lastOpenedMs': lastOpenedMs,
      'seenPendingIds': seenPendingIds,
      'cachedItems': cachedItems,
      'lastActiveTab': lastActiveTab,
      'lastSearchKeyword': lastSearchKeyword,
      'offlineDrafts': offlineDrafts,
      'pendingRepliesQueue': pendingRepliesQueue,
    };
  }

  factory PersistedSessionData.fromJson(Map<String, dynamic> json) {
    final rawIds = json['seenPendingIds'];
    final seenPendingIds = rawIds is List
        ? rawIds
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
        : <String>[];

    final rawItems = json['cachedItems'];
    final cachedItems = rawItems is List
        ? rawItems.whereType().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];

    final rawDrafts = json['offlineDrafts'];
    final offlineDrafts = rawDrafts is Map
        ? rawDrafts.map(
            (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
          )
        : <String, String>{};

    final rawQueue = json['pendingRepliesQueue'];
    final pendingRepliesQueue = rawQueue is List
        ? rawQueue.whereType().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];

    final rawTab = json['lastActiveTab'];
    final lastActiveTab = rawTab is int
        ? (rawTab == 1 ? 'replied' : 'pending')
        : (rawTab?.toString() == 'replied' ? 'replied' : 'pending');

    return PersistedSessionData(
      token: json['token']?.toString() ?? '',
      adminEmail: json['adminEmail']?.toString() ?? '',
      lastOpenedMs: (json['lastOpenedMs'] as num?)?.toInt() ?? 0,
      seenPendingIds: seenPendingIds,
      cachedItems: cachedItems,
      lastActiveTab: lastActiveTab,
      lastSearchKeyword: json['lastSearchKeyword']?.toString() ?? '',
      offlineDrafts: offlineDrafts,
      pendingRepliesQueue: pendingRepliesQueue,
    );
  }
}

class SessionStorage {
  static File? _sessionFile() {
    try {
      return File('${Directory.systemTemp.path}/tssc_repadmin_session.json');
    } catch (_) {
      return null;
    }
  }

  static Future<PersistedSessionData?> read() async {
    final file = _sessionFile();
    if (file == null) return null;
    try {
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return PersistedSessionData.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(PersistedSessionData data) async {
    final file = _sessionFile();
    if (file == null) return;
    try {
      await file.writeAsString(jsonEncode(data.toJson()), flush: true);
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> readSession() async {
    final data = await read();
    return data?.toJson();
  }

  static Future<void> saveSession({
    String? token,
    String? adminEmail,
    int? lastOpenedMs,
    List<String>? seenPendingIds,
    List<Map<String, dynamic>>? cachedItems,
    String? lastActiveTab,
    String? lastSearchKeyword,
    Map<String, String>? offlineDrafts,
    List<Map<String, dynamic>>? pendingRepliesQueue,
  }) async {
    final current =
        await read() ??
        const PersistedSessionData(token: '', adminEmail: '', lastOpenedMs: 0);

    await write(
      current.copyWith(
        token: token ?? current.token,
        adminEmail: adminEmail ?? current.adminEmail,
        lastOpenedMs: lastOpenedMs ?? current.lastOpenedMs,
        seenPendingIds: seenPendingIds ?? current.seenPendingIds,
        cachedItems: cachedItems ?? current.cachedItems,
        lastActiveTab: lastActiveTab ?? current.lastActiveTab,
        lastSearchKeyword: lastSearchKeyword ?? current.lastSearchKeyword,
        offlineDrafts: offlineDrafts ?? current.offlineDrafts,
        pendingRepliesQueue: pendingRepliesQueue ?? current.pendingRepliesQueue,
      ),
    );
  }

  static Future<void> saveOfflineContext({
    required String activeTab,
    required String searchKeyword,
    required Map<String, String> drafts,
    List<Map<String, dynamic>>? pendingRepliesQueue,
  }) async {
    await saveSession(
      lastActiveTab: activeTab,
      lastSearchKeyword: searchKeyword,
      offlineDrafts: drafts,
      pendingRepliesQueue: pendingRepliesQueue,
    );
  }

  static Future<void> touchLastOpened({
    String? token,
    String? adminEmail,
    int? nowMs,
  }) async {
    final current = await read();
    if (current == null) return;
    await write(
      current.copyWith(
        token: (token != null && token.trim().isNotEmpty)
            ? token.trim()
            : current.token,
        adminEmail: (adminEmail != null && adminEmail.trim().isNotEmpty)
            ? adminEmail.trim()
            : current.adminEmail,
        lastOpenedMs: nowMs ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  static Future<void> clear() async {
    final file = _sessionFile();
    if (file == null) return;
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  static Future<void> clearSession() => clear();
}
