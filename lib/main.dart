import 'dart:async';
import 'dart:convert';
import 'dart:io' show InternetAddress, SocketException;
import 'dart:math' as math;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'session_storage.dart';
import 'web_push.dart';

const String kApiEndpoint =
    'https://script.google.com/macros/s/AKfycbyYsPQ_7D4Ma1lGUW_K0417IDw3IgqxCD0dZyrNbZnwxi_Qgo5tZTZznlIOHaVyvvI/exec';
const String kGoogleClientId =
    '434067788519-3o4bpp8ltd8r43741m75fik4ft48iaek.apps.googleusercontent.com';
const List<String> kDefaultPageUrl = [
  'https://yucheng-sevices.github.io/tssc13threp/',
  'https://yucheng-sevices.github.io/tsscadmin/',
];
const String kFeedbackChannelId = 'tssc_feedback_channel';
const Duration kInactiveLogoutDuration = Duration(days: 30);
const Duration kForegroundAutoSyncInterval = Duration(seconds: 60);

String _buildFeedbackNotificationBody({
  required bool isAuthenticated,
  required int newCount,
  String? previewSummary,
}) {
  if (!isAuthenticated) {
    return '你有新信件';
  }
  final clean = (previewSummary ?? '').trim();
  if (clean.isEmpty) {
    return '有 $newCount 筆新的學生意見待處理';
  }
  final shortPreview = clean.length > 48 ? '${clean.substring(0, 48)}…' : clean;
  return '有 $newCount 筆新信件：$shortPreview';
}

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kIsWeb) return;
  try {
    await Firebase.initializeApp();
    await MobileNotificationService.initBackgroundOnly();

    if (message.notification == null) {
      final session = await SessionStorage.readSession();
      final token = (session?['token'] ?? '').toString().trim();
      final isAuthenticated = token.isNotEmpty;

      final title = (message.data['title'] ?? 'TSSC後台系統').toString().trim();
      final rawBody = (message.data['body'] ?? '').toString().trim();
      final body = _buildFeedbackNotificationBody(
        isAuthenticated: isAuthenticated,
        newCount: 1,
        previewSummary: isAuthenticated ? rawBody : null,
      );
      await MobileNotificationService.showNewFeedbackNotification(
        title: title.isEmpty ? 'TSSC後台系統' : title,
        body: body,
      );
    }
  } catch (_) {}
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(
        _firebaseMessagingBackgroundHandler,
      );
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
            alert: true,
            badge: true,
            sound: true,
          );
    } catch (_) {}
  }
  runApp(const TsscAdminApp());
}

class TsscAdminApp extends StatelessWidget {
  const TsscAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    const fontFallbacks = <String>[
      'Noto Sans TC',
      'PingFang TC',
      'Microsoft JhengHei',
      'Noto Sans CJK TC',
      'sans-serif',
    ];

    final baseTheme = ThemeData(
      scaffoldBackgroundColor: const Color(0xFFF4F6F9),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
      useMaterial3: true,
    );

    return MaterialApp(
      title: 'TSSC後台系統',
      debugShowCheckedModeBanner: false,
      theme: baseTheme.copyWith(
        textTheme: baseTheme.textTheme.apply(fontFamilyFallback: fontFallbacks),
        primaryTextTheme: baseTheme.primaryTextTheme.apply(
          fontFamilyFallback: fontFallbacks,
        ),
      ),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: mediaQuery.textScaler),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const AdminPortalPage(),
    );
  }
}

class _ColdStartFadeUpSplash extends StatefulWidget {
  final bool visible;
  final VoidCallback? onCompleted;

  const _ColdStartFadeUpSplash({
    super.key,
    required this.visible,
    this.onCompleted,
  });

  @override
  State<_ColdStartFadeUpSplash> createState() => _ColdStartFadeUpSplashState();
}

class _ColdStartFadeUpSplashState extends State<_ColdStartFadeUpSplash>
    with TickerProviderStateMixin {
  late final AnimationController _drawController;
  late final AnimationController _barController;
  late final AnimationController _fadeOutController;
  bool _hasPlayedOnce = false;

  @override
  void initState() {
    super.initState();
    _drawController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );
    _barController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
    _fadeOutController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      value: widget.visible ? 0.0 : 1.0,
    );

    if (widget.visible) {
      unawaited(_runSequence());
    }
  }

  Future<void> _runSequence() async {
    if (_hasPlayedOnce) return;
    _hasPlayedOnce = true;
    _fadeOutController.value = 0.0;
    try {
      await _drawController.forward(from: 0.0);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      await _fadeOutController.forward();
    } catch (_) {}
    if (mounted) {
      widget.onCompleted?.call();
    }
  }

  @override
  void didUpdateWidget(covariant _ColdStartFadeUpSplash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.visible && _fadeOutController.value < 1.0) {
      unawaited(_fadeOutController.forward());
    }
  }

  @override
  void dispose() {
    _drawController.dispose();
    _barController.dispose();
    _fadeOutController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _drawController,
        _barController,
        _fadeOutController,
      ]),
      builder: (context, _) {
        final overlayOpacity = (1.0 - _fadeOutController.value).clamp(0.0, 1.0);
        if (!widget.visible && overlayOpacity <= 0.01) {
          return const SizedBox.shrink();
        }

        final t = Curves.easeInOut.transform(_drawController.value);
        final drawDone = _drawController.isCompleted;
        final logoProgress = (t / 0.52).clamp(0.0, 1.0);
        final titleProgress = ((t - 0.42) / 0.58).clamp(0.0, 1.0);

        return Positioned.fill(
          child: IgnorePointer(
            ignoring: !widget.visible || overlayOpacity < 0.2,
            child: Opacity(
              opacity: overlayOpacity,
              child: Material(
                color: const Color(0xFFF4F6F9),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: CustomPaint(
                          size: const Size(148, 50),
                          painter: _HandDrawnTsscMarkPainter(
                            progress: logoProgress,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: CustomPaint(
                          size: const Size(226, 30),
                          painter: _HandDrawnTitleStrokePainter(
                            progress: titleProgress,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      AnimatedOpacity(
                        opacity: drawDone ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 220),
                        child: SizedBox(
                          width: 148,
                          height: 3.5,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: Stack(
                              children: [
                                Container(color: const Color(0xFFE2E8F0)),
                                Align(
                                  alignment: Alignment(
                                    -1.0 + 2.0 * _barController.value,
                                    0,
                                  ),
                                  child: FractionallySizedBox(
                                    widthFactor: 0.42,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF666666),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HandDrawnTsscMarkPainter extends CustomPainter {
  final double progress;

  const _HandDrawnTsscMarkPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final sx = size.width / 148.0;
    final sy = size.height / 50.0;

    final paint = Paint()
      ..color = const Color(0xFF1E293B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    Path p(List<Offset> pts) {
      final path = Path()..moveTo(pts.first.dx * sx, pts.first.dy * sy);
      for (var i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx * sx, pts[i].dy * sy);
      }
      return path;
    }

    Path sCurve(double xLeft, double xRight, double yTop, double yBot) {
      final midY = (yTop + yBot) * 0.5;
      return Path()
        ..moveTo(xRight * sx, (yTop + 4) * sy)
        ..cubicTo(
          xLeft * sx,
          (yTop - 2) * sy,
          xLeft * sx,
          (midY - 1) * sy,
          ((xLeft + xRight) * 0.5) * sx,
          midY * sy,
        )
        ..cubicTo(
          xRight * sx,
          (midY + 1) * sy,
          xRight * sx,
          (yBot + 2) * sy,
          xLeft * sx,
          (yBot - 4) * sy,
        );
    }

    final strokes = <Path>[
      p([const Offset(10, 10), const Offset(38, 10)]),
      p([const Offset(24, 10), const Offset(24, 41)]),
      sCurve(46, 72, 10, 41),
      sCurve(80, 106, 10, 41),
      Path()
        ..moveTo(138 * sx, 14 * sy)
        ..cubicTo(122 * sx, 6 * sy, 114 * sx, 14 * sy, 114 * sx, 25.5 * sy)
        ..cubicTo(114 * sx, 37 * sy, 122 * sx, 45 * sy, 138 * sx, 37 * sy),
    ];

    final total = strokes.length.toDouble();
    final scaled = progress * total;

    for (var i = 0; i < strokes.length; i++) {
      final local = (scaled - i).clamp(0.0, 1.0);
      if (local <= 0) break;
      for (final metric in strokes[i].computeMetrics()) {
        canvas.drawPath(metric.extractPath(0, metric.length * local), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HandDrawnTsscMarkPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _HandDrawnTitleStrokePainter extends CustomPainter {
  final double progress;

  const _HandDrawnTitleStrokePainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final sx = size.width / 226.0;
    final sy = size.height / 30.0;

    final paint = Paint()
      ..color = const Color(0xFF666666)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    Path p(List<Offset> pts) {
      final path = Path()..moveTo(pts.first.dx * sx, pts.first.dy * sy);
      for (var i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx * sx, pts[i].dy * sy);
      }
      return path;
    }

    Path sGlyph(double x0, double x1) {
      final midX = (x0 + x1) * 0.5;
      return Path()
        ..moveTo(x1 * sx, 11 * sy)
        ..cubicTo(x0 * sx, 8 * sy, x0 * sx, 14 * sy, midX * sx, 15 * sy)
        ..cubicTo(x1 * sx, 16 * sy, x1 * sx, 22 * sy, x0 * sx, 19 * sy);
    }

    final strokes = <Path>[
      p([const Offset(8, 9), const Offset(18, 9)]),
      p([const Offset(13, 9), const Offset(13, 21)]),
      sGlyph(21, 29),
      sGlyph(32, 40),
      Path()
        ..moveTo(51 * sx, 11 * sy)
        ..cubicTo(43 * sx, 8 * sy, 43 * sx, 22 * sy, 51 * sx, 19 * sy),
      p([const Offset(63, 21), const Offset(68, 9), const Offset(73, 21)]),
      p([const Offset(65, 17), const Offset(71, 17)]),
      p([const Offset(77, 9), const Offset(77, 21)]),
      Path()
        ..moveTo(77 * sx, 9 * sy)
        ..cubicTo(88 * sx, 9 * sy, 88 * sx, 21 * sy, 77 * sx, 21 * sy),
      p([
        const Offset(91, 21),
        const Offset(91, 9),
        const Offset(96.5, 16.5),
        const Offset(102, 9),
        const Offset(102, 21),
      ]),
      p([const Offset(107, 9), const Offset(115, 9)]),
      p([const Offset(111, 9), const Offset(111, 21)]),
      p([const Offset(107, 21), const Offset(115, 21)]),
      p([
        const Offset(119, 21),
        const Offset(119, 9),
        const Offset(129, 21),
        const Offset(129, 9),
      ]),
      sGlyph(143, 151),
      p([const Offset(155, 9), const Offset(160, 15.5), const Offset(165, 9)]),
      p([const Offset(160, 15.5), const Offset(160, 21)]),
      sGlyph(168, 176),
      p([const Offset(179, 9), const Offset(189, 9)]),
      p([const Offset(184, 9), const Offset(184, 21)]),
      p([
        const Offset(201, 9),
        const Offset(193, 9),
        const Offset(193, 21),
        const Offset(201, 21),
      ]),
      p([const Offset(193, 15), const Offset(199, 15)]),
      p([
        const Offset(205, 21),
        const Offset(205, 9),
        const Offset(211.5, 16.5),
        const Offset(218, 9),
        const Offset(218, 21),
      ]),
    ];

    final total = strokes.length.toDouble();
    final scaled = progress * total;

    for (var i = 0; i < strokes.length; i++) {
      final local = (scaled - i).clamp(0.0, 1.0);
      if (local <= 0) break;
      for (final metric in strokes[i].computeMetrics()) {
        canvas.drawPath(metric.extractPath(0, metric.length * local), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HandDrawnTitleStrokePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _OfflineFullScreenOverlay extends StatefulWidget {
  final bool visible;
  final VoidCallback onRetry;

  const _OfflineFullScreenOverlay({
    required this.visible,
    required this.onRetry,
  });

  @override
  State<_OfflineFullScreenOverlay> createState() =>
      _OfflineFullScreenOverlayState();
}

class _OfflineFullScreenOverlayState extends State<_OfflineFullScreenOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    if (widget.visible) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _OfflineFullScreenOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!widget.visible && _pulseController.isAnimating) {
      _pulseController.stop();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();

    return Positioned.fill(
      child: Material(
        color: const Color(0xFFF4F6F9),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, _) {
                      final t = _pulseController.value;
                      final ringScale = 0.88 + t * 0.24;
                      final ringAlpha = (0.35 - t * 0.25).clamp(0.08, 0.35);

                      return SizedBox(
                        width: 148,
                        height: 148,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Transform.scale(
                              scale: ringScale,
                              child: Container(
                                width: 132,
                                height: 132,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFF2563EB)
                                      .withValues(alpha: ringAlpha),
                                ),
                              ),
                            ),
                            Container(
                              width: 92,
                              height: 92,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x140F172A),
                                    blurRadius: 18,
                                    offset: Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.wifi_off_rounded,
                                size: 42,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    '目前沒有網際網路連線',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF0F172A),
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '請檢查 Wi-Fi 或行動數據，已為你保存斷網前的操作，恢復連線後將自動同步',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.5,
                      color: Color(0xFF64748B),
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: widget.onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('立即重試'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF1E293B),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SyncStatusBanner extends StatefulWidget {
  final String message;

  const _SyncStatusBanner({required this.message});

  @override
  State<_SyncStatusBanner> createState() => _SyncStatusBannerState();
}

class _SyncStatusBannerState extends State<_SyncStatusBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _strokeController;

  @override
  void initState() {
    super.initState();
    _strokeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _strokeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060F172A),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.message,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'powered by admin system',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedBuilder(
            animation: _strokeController,
            builder: (context, _) {
              return CustomPaint(
                size: const Size(double.infinity, 14),
                painter: _HandDrawnSyncStrokePainter(
                  phase: _strokeController.value,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _HandDrawnSyncStrokePainter extends CustomPainter {
  final double phase;

  const _HandDrawnSyncStrokePainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final trackPath = Path();
    const segments = 36;
    for (var i = 0; i <= segments; i++) {
      final t = i / segments;
      final x = t * size.width;
      final wave = math.sin(t * math.pi * 4) * 1.6;
      final y = size.height * 0.5 + wave;
      if (i == 0) {
        trackPath.moveTo(x, y);
      } else {
        trackPath.lineTo(x, y);
      }
    }

    final trackPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(trackPath, trackPaint);

    final metrics = trackPath.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final totalLen = metric.length;
    final segmentLen = totalLen * 0.34;
    final start = (phase * (totalLen + segmentLen)) - segmentLen;
    final end = start + segmentLen;

    final clampedStart = start.clamp(0.0, totalLen);
    final clampedEnd = end.clamp(0.0, totalLen);
    if (clampedEnd <= clampedStart) return;

    final activePath = metric.extractPath(clampedStart, clampedEnd);
    final activePaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(activePath, activePaint);
  }

  @override
  bool shouldRepaint(covariant _HandDrawnSyncStrokePainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class MobileNotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static int _notifCounter = 1000;

  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
        kFeedbackChannelId,
        'TSSC 意見箱即時通知',
        description: '有新的學生意見待處理時發送即時通知',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );

  static bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<void> initBackgroundOnly() async {
    if (!_isMobilePlatform) return;
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: androidSettings, iOS: iosSettings),
    );
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidImpl?.createNotificationChannel(_androidChannel);
    }
  }

  static Future<void> initIfNeeded() async {
    if (!_isMobilePlatform || _initialized) return;

    await initBackgroundOnly();

    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidImpl?.requestNotificationsPermission();
    }

    _initialized = true;
  }

  static Future<void> showNewFeedbackNotification({
    required String title,
    required String body,
  }) async {
    if (!_isMobilePlatform) return;
    await initBackgroundOnly();

    const androidDetails = AndroidNotificationDetails(
      kFeedbackChannelId,
      'TSSC 意見箱即時通知',
      channelDescription: '有新的學生意見待處理時發送即時通知',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    _notifCounter = (_notifCounter + 1) % 100000;
    await _plugin.show(_notifCounter, title, body, details);
  }
}

class FcmPushService {
  static bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<String?> obtainDeviceToken() async {
    if (!_isMobilePlatform) return null;
    try {
      await MobileNotificationService.initIfNeeded();
      final messaging = FirebaseMessaging.instance;
      await messaging.setAutoInitEnabled(true);
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      final token = await messaging.getToken();
      final trimmed = (token ?? '').trim();
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearDeviceToken() async {
    if (!_isMobilePlatform) return;
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }
}

class FeedbackItem {
  final String id;
  final String status;
  final String type;
  final String typeLabel;
  final String authorLabel;
  final String category;
  final String assignee;
  final String email;
  final String createdAtText;
  final String content;
  final String replyContent;
  final String submitButtonLabel;

  const FeedbackItem({
    required this.id,
    required this.status,
    required this.type,
    required this.typeLabel,
    required this.authorLabel,
    required this.category,
    required this.assignee,
    required this.email,
    required this.createdAtText,
    required this.content,
    required this.replyContent,
    required this.submitButtonLabel,
  });

  bool get isReplied => status == 'replied';

  FeedbackItem copyWith({String? status, String? replyContent}) {
    return FeedbackItem(
      id: id,
      status: status ?? this.status,
      type: type,
      typeLabel: typeLabel,
      authorLabel: authorLabel,
      category: category,
      assignee: assignee,
      email: email,
      createdAtText: createdAtText,
      content: content,
      replyContent: replyContent ?? this.replyContent,
      submitButtonLabel: submitButtonLabel,
    );
  }

  bool matchesKeyword(String keyword) {
    final q = keyword.trim().toLowerCase();
    if (q.isEmpty) return true;
    final haystack = [
      id,
      status,
      type,
      typeLabel,
      authorLabel,
      category,
      assignee,
      email,
      createdAtText,
      content,
      replyContent,
    ].join(' ').toLowerCase();
    return haystack.contains(q);
  }

  Map<String, dynamic> toCacheJson() {
    return {
      'id': id,
      'status': status,
      'type': type,
      'typeLabel': typeLabel,
      'authorLabel': authorLabel,
      'category': category,
      'assignee': assignee,
      'email': email,
      'createdAtText': createdAtText,
      'content': content,
      'replyContent': replyContent,
      'submitButtonLabel': submitButtonLabel,
    };
  }

  factory FeedbackItem.fromJson(Map<String, dynamic> json) {
    final isReplied = (json['status'] ?? '').toString().trim() == 'replied';
    final isRealname = (json['type'] ?? '').toString().trim() == 'realname';
    final email = isRealname ? (json['email'] ?? '').toString().trim() : '';
    final name = (json['name'] ?? '').toString().trim();
    final className = (json['class_name'] ?? '').toString().trim();
    final rawId = (json['id'] ?? '').toString().trim();

    final rawTypeLabel = (json['typeLabel'] ?? '').toString().trim();
    final typeLabel = rawTypeLabel.isNotEmpty
        ? rawTypeLabel
        : (isRealname ? '實名' : '匿名');

    final rawAuthorLabel = (json['authorLabel'] ?? '').toString().trim();
    final authorLabel = rawAuthorLabel.isNotEmpty
        ? rawAuthorLabel
        : (isRealname
              ? (name.isNotEmpty
                    ? '$name (${className.isNotEmpty ? className : '未填'})'
                    : '實名同學')
              : '匿名投遞');

    final rawCategory = (json['category'] ?? '').toString().trim();
    final category = rawCategory.isEmpty ? '一般' : rawCategory;

    final rawAssignee = (json['assignee'] ?? json['target_assignee'] ?? '學生會')
        .toString()
        .trim();
    final assignee = rawAssignee.isEmpty ? '學生會' : rawAssignee;

    return FeedbackItem(
      id: rawId.isEmpty
          ? 'fb_${json.hashCode}_${DateTime.now().microsecondsSinceEpoch}'
          : rawId,
      status: isReplied ? 'replied' : 'pending',
      type: isRealname ? 'realname' : 'anonymous',
      typeLabel: typeLabel,
      authorLabel: authorLabel,
      category: category,
      assignee: assignee,
      email: email,
      createdAtText: formatVnDateTime(
        (json['createdAtText'] ?? json['created_at'] ?? '').toString(),
      ),
      content: (json['content'] ?? '').toString(),
      replyContent: (json['replyContent'] ?? json['reply_content'] ?? '')
          .toString(),
      submitButtonLabel:
          (json['submitButtonLabel'] ??
                  ((isRealname && email.isNotEmpty)
                      ? '確認回覆並發送 Gmail 給投遞者'
                      : '確認公開回覆'))
              .toString(),
    );
  }
}

String formatVnDateTime(String rawValue) {
  final str = rawValue.trim();
  if (str.isEmpty) return '';

  if (RegExp(
    r'(?:Z|\+00:00|GMT\+00:00)$',
    caseSensitive: false,
  ).hasMatch(str)) {
    final dt = DateTime.tryParse(str);
    if (dt != null) {
      final vn = dt.toUtc().add(const Duration(hours: 7));
      String two(int n) => n.toString().padLeft(2, '0');
      return '${vn.year}/${two(vn.month)}/${two(vn.day)} ${two(vn.hour)}:${two(vn.minute)}:${two(vn.second)}';
    }
  }

  final match = RegExp(
    r'^(\d{4})[\/\-](\d{1,2})[\/\-](\d{1,2})[\sT]+(\d{1,2}):(\d{1,2})(?::(\d{1,2}))?',
  ).firstMatch(str);
  if (match != null) {
    String two(String? v, String fallback) => (v ?? fallback).padLeft(2, '0');
    return '${match.group(1)}/${two(match.group(2), '01')}/${two(match.group(3), '01')} '
        '${two(match.group(4), '00')}:${two(match.group(5), '00')}:${two(match.group(6), '00')}';
  }

  return str;
}

class GasAdminApi {
  String get _platformTag {
    if (kIsWeb) return 'WEB';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'ANDROID';
      case TargetPlatform.iOS:
        return 'IOS';
      case TargetPlatform.windows:
        return 'WINDOWS';
      case TargetPlatform.macOS:
        return 'MACOS';
      case TargetPlatform.linux:
        return 'LINUX';
      default:
        return 'UNKNOWN';
    }
  }

  String _resolvePageUrl() {
    if (kIsWeb) {
      final base = Uri.base;
      final path = base.path.endsWith('/') ? base.path : '${base.path}/';
      return '${base.origin}$path';
    }
    return kDefaultPageUrl.isNotEmpty ? kDefaultPageUrl.last : '';
  }

  Map<String, dynamic> _parseJsonResponse(String body, int statusCode) {
    if (statusCode < 200 || statusCode >= 300) {
      throw Exception('HTTP_$statusCode');
    }
    final trimmed = body.trim();
    if (trimmed.startsWith('<!DOCTYPE') ||
        trimmed.startsWith('<html') ||
        trimmed.startsWith('<HTML')) {
      final compact = trimmed.replaceAll(RegExp(r'\s+'), ' ');
      final preview = compact.length > 140
          ? compact.substring(0, 140)
          : compact;
      throw Exception('GAS_HTML_RESPONSE: $preview');
    }
    final decoded = jsonDecode(trimmed);
    if (decoded is Map<String, dynamic>) return decoded;
    return {'success': false, 'error': 'INVALID_JSON_MAP'};
  }

  Future<Map<String, dynamic>> postJson(Map<String, dynamic> body) async {
    final payload = <String, dynamic>{
      'pageUrl': _resolvePageUrl(),
      'pageUrls': kDefaultPageUrl,
      'platform': _platformTag,
      ...body,
    };

    if (kIsWeb) {
      final resp = await http
          .post(
            Uri.parse(kApiEndpoint),
            headers: {'Content-Type': 'text/plain;charset=utf-8'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));
      return _parseJsonResponse(resp.body, resp.statusCode);
    }

    final client = http.Client();
    try {
      var currentUri = Uri.parse(kApiEndpoint);
      var req = http.Request('POST', currentUri)
        ..headers['Content-Type'] = 'text/plain;charset=utf-8'
        ..followRedirects = false
        ..body = jsonEncode(payload);

      var streamed = await client
          .send(req)
          .timeout(const Duration(seconds: 12));

      for (var i = 0; i < 4; i++) {
        if (streamed.statusCode < 300 || streamed.statusCode >= 400) break;
        final location = streamed.headers['location'];
        if (location == null || location.isEmpty) break;
        currentUri = currentUri.resolve(location);
        if (currentUri.host.contains('accounts.google.com')) {
          throw Exception('AUTH_REDIRECT');
        }
        final getReq = http.Request('GET', currentUri)..followRedirects = false;
        streamed = await client
            .send(getReq)
            .timeout(const Duration(seconds: 12));
      }

      final resp = await http.Response.fromStream(streamed);
      return _parseJsonResponse(resp.body, resp.statusCode);
    } finally {
      client.close();
    }
  }

  Future<Map<String, dynamic>> getAdminFeedbacks(String token) {
    return postJson({'action': 'getAdminFeedbacks', 'token': token});
  }

  Future<Map<String, dynamic>> registerAdminFcmToken({
    required String token,
    required String fcmToken,
  }) {
    return postJson({
      'action': 'registerAdminFcmToken',
      'token': token,
      'fcmToken': fcmToken,
    });
  }

  Future<Map<String, dynamic>> unregisterAdminFcmToken({
    required String token,
    required String fcmToken,
  }) {
    return postJson({
      'action': 'unregisterAdminFcmToken',
      'token': token,
      'fcmToken': fcmToken,
    });
  }

  Future<Map<String, dynamic>> replyFeedback({
    required String token,
    required String id,
    required String replyContent,
  }) {
    return postJson({
      'action': 'replyFeedback',
      'token': token,
      'id': id.trim(),
      'reply_content': replyContent.trim(),
    });
  }

  Future<Map<String, dynamic>> logoutAdmin(String token) {
    return postJson({'action': 'logoutAdmin', 'token': token});
  }
}

class AdminPortalPage extends StatefulWidget {
  const AdminPortalPage({super.key});

  @override
  State<AdminPortalPage> createState() => _AdminPortalPageState();
}

class _AdminPortalPageState extends State<AdminPortalPage>
    with WidgetsBindingObserver {
  final GasAdminApi _api = GasAdminApi();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  bool _isLockedF001 = false;
  String _lockReason = '';
  bool _showColdStartSplash = true;
  bool _isOffline = false;
  bool _isAuthenticated = false;
  bool _isLoadingLogin = false;
  bool _isRefreshingList = false;
  bool _isManualRefreshing = false;
  bool _isFlushingQueue = false;
  bool _googleSignInInitialized = false;
  bool _showWebNotifyPrompt = false;
  bool _dismissedWebNotifyPrompt = false;
  bool _webNotifyGranted = false;
  int _consecutiveNetworkFailures = 0;
  String _adminEmail = '';
  String _token = '';
  String? _lastRegisteredFcmToken;
  String _activeTab = 'pending';
  String _searchKeyword = '';
  List<FeedbackItem> _items = const [];
  Set<String> _knownPendingIds = <String>{};
  bool _hasInitializedPendingBaseline = false;
  Timer? _autoSyncTimer;
  Timer? _networkMonitorTimer;
  Timer? _draftSaveDebounce;
  StreamSubscription<RemoteMessage>? _foregroundMessageSub;
  StreamSubscription<RemoteMessage>? _openedAppMessageSub;
  StreamSubscription<String>? _tokenRefreshSub;
  final Map<String, TextEditingController> _replyControllers = {};
  final Map<String, String> _offlineDrafts = {};
  final List<Map<String, dynamic>> _pendingRepliesQueue = [];
  final Set<String> _submittingIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(MobileNotificationService.initIfNeeded());
    _initFcmListeners();
    _startNetworkMonitor();
    _searchController.addListener(() {
      final next = _searchController.text;
      if (next != _searchKeyword) {
        setState(() => _searchKeyword = next);
        _scheduleOfflineContextSave();
      }
    });

    if (kIsWeb) {
      final hasOAuthFragment = Uri.base.fragment.contains('id_token=');
      _showColdStartSplash = !hasOAuthFragment;
      unawaited(_initWebSession());
    } else {
      unawaited(_restoreSessionAndReprocess());
    }
  }

  Future<void> _initWebSession() async {
    await _refreshWebNotifyPermissionState();
    final consumedToken = _consumeWebFragmentToken();
    if (consumedToken != null && consumedToken.isNotEmpty) {
      _token = consumedToken;
      await _loadAdminFeedbacks(forceReprocess: true);
      return;
    }
    await _restoreSessionAndReprocess();
  }

  Future<void> _refreshWebNotifyPermissionState() async {
    if (!kIsWeb) return;
    try {
      final state = await WebPushService.queryPermissionState();
      final granted = state == WebNotifyPermissionState.granted;
      if (!mounted) return;
      setState(() {
        _webNotifyGranted = granted;
        if (granted) {
          _showWebNotifyPrompt = false;
          _dismissedWebNotifyPrompt = false;
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoSyncTimer?.cancel();
    _networkMonitorTimer?.cancel();
    _draftSaveDebounce?.cancel();
    _foregroundMessageSub?.cancel();
    _openedAppMessageSub?.cancel();
    _tokenRefreshSub?.cancel();
    _searchController.dispose();
    for (final c in _replyControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _scheduleOfflineContextSave() {
    _draftSaveDebounce?.cancel();
    _draftSaveDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_persistOfflineContextNow());
    });
  }

  Future<void> _persistOfflineContextNow() async {
    final draftsCopy = <String, String>{};
    for (final entry in _replyControllers.entries) {
      final text = entry.value.text;
      if (text.trim().isNotEmpty) {
        draftsCopy[entry.key] = text;
      }
    }
    _offlineDrafts
      ..clear()
      ..addAll(draftsCopy);

    await SessionStorage.saveOfflineContext(
      activeTab: _activeTab,
      searchKeyword: _searchKeyword,
      drafts: Map<String, String>.from(_offlineDrafts),
      pendingRepliesQueue: _pendingRepliesQueue
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }

  void _startNetworkMonitor() {
    _networkMonitorTimer?.cancel();
    if (kIsWeb) return;
    unawaited(_checkNetworkStatus(triggerSyncOnReconnect: false, fast: true));
    _networkMonitorTimer = Timer.periodic(const Duration(milliseconds: 1500), (
      _,
    ) {
      if (!mounted) return;
      unawaited(_checkNetworkStatus(triggerSyncOnReconnect: true, fast: true));
    });
  }

  Future<void> _checkNetworkStatus({
    required bool triggerSyncOnReconnect,
    bool fast = false,
  }) async {
    if (kIsWeb) return;

    final wasOffline = _isOffline;
    var online = true;
    final timeout = fast
        ? const Duration(milliseconds: 1200)
        : const Duration(seconds: 2);
    try {
      final result = await InternetAddress.lookup('dns.google')
          .timeout(timeout);
      online = result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } on SocketException {
      online = false;
    } on TimeoutException {
      online = false;
    } catch (_) {
      online = false;
    }

    if (!mounted) return;

    if (online) {
      _consecutiveNetworkFailures = 0;
    } else {
      _consecutiveNetworkFailures++;
    }

    final nextOffline =
        !online && (_consecutiveNetworkFailures >= 1 || wasOffline);
    if (nextOffline && !wasOffline) {
      unawaited(_persistOfflineContextNow());
    }
    if (nextOffline != _isOffline) {
      setState(() => _isOffline = nextOffline);
    }

    if (wasOffline && online && triggerSyncOnReconnect && _isAuthenticated) {
      unawaited(_flushPendingRepliesAndSync());
    }
  }

  Future<void> _flushPendingRepliesAndSync() async {
    if (_isFlushingQueue || !_isAuthenticated || _token.trim().isEmpty) {
      await _loadAdminFeedbacks(
        silentAuthFailure: true,
        backgroundSync: true,
        forceReprocess: true,
      );
      return;
    }

    _isFlushingQueue = true;
    try {
      if (_pendingRepliesQueue.isNotEmpty) {
        final remaining = <Map<String, dynamic>>[];
        var sentCount = 0;

        for (final job in List<Map<String, dynamic>>.from(
          _pendingRepliesQueue,
        )) {
          final id = (job['id'] ?? '').toString().trim();
          final replyContent = (job['reply_content'] ?? '').toString().trim();
          if (id.isEmpty || replyContent.isEmpty) continue;

          try {
            final res = await _api.replyFeedback(
              token: _token.trim(),
              id: id,
              replyContent: replyContent,
            );
            final issued = (res['sessionToken'] ?? '').toString().trim();
            if (issued.isNotEmpty) _token = issued;
            if (res['blocked'] == true) {
              _pendingRepliesQueue.clear();
              await _persistOfflineContextNow();
              await _loadAdminFeedbacks(silentAuthFailure: true);
              return;
            }
            if (res['success'] == true) {
              sentCount++;
              _offlineDrafts.remove(id);
              _replyControllers[id]?.clear();
            } else {
              remaining.add(job);
            }
          } catch (_) {
            remaining.add(job);
          }
        }

        _pendingRepliesQueue
          ..clear()
          ..addAll(remaining);
        await _persistOfflineContextNow();

        if (mounted && sentCount > 0) {
          _showToast('已自動補送 $sentCount 筆斷網前的回覆');
        }
      }

      await _loadAdminFeedbacks(
        silentAuthFailure: true,
        backgroundSync: true,
        forceReprocess: true,
      );
    } finally {
      _isFlushingQueue = false;
    }
  }

  void _startAutoSyncTimer() {
    _autoSyncTimer?.cancel();
    if (!_isAuthenticated || _isLockedF001) return;
    _autoSyncTimer = Timer.periodic(kForegroundAutoSyncInterval, (_) {
      if (!mounted || !_isAuthenticated || _isLockedF001) return;
      unawaited(
        _loadAdminFeedbacks(silentAuthFailure: true, backgroundSync: true),
      );
    });
  }

  void _stopAutoSyncTimer() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
  }

  void _initFcmListeners() {
    if (kIsWeb ||
        !(defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      return;
    }

    _foregroundMessageSub = FirebaseMessaging.onMessage.listen((
      RemoteMessage msg,
    ) async {
      if (_isLockedF001) return;
      if (msg.notification == null) {
        final title = (msg.data['title'] ?? 'TSSC後台系統').toString().trim();
        final rawBody = (msg.data['body'] ?? '').toString().trim();
        final body = _buildFeedbackNotificationBody(
          isAuthenticated: _isAuthenticated,
          newCount: 1,
          previewSummary: _isAuthenticated ? rawBody : null,
        );
        await MobileNotificationService.showNewFeedbackNotification(
          title: title.isEmpty ? 'TSSC後台系統' : title,
          body: body,
        );
      }
      if (mounted && _isAuthenticated) {
        await _loadAdminFeedbacks(
          silentAuthFailure: true,
          backgroundSync: true,
          forceReprocess: true,
        );
      }
    });

    _openedAppMessageSub = FirebaseMessaging.onMessageOpenedApp.listen((
      _,
    ) async {
      if (!mounted) return;
      setState(() => _activeTab = 'pending');
      if (_isAuthenticated && !_isLockedF001) {
        unawaited(_syncFcmTokenWithBackend());
        await _loadAdminFeedbacks(
          silentAuthFailure: true,
          forceReprocess: true,
        );
      }
    });

    _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((
      newToken,
    ) {
      final trimmed = newToken.trim();
      if (trimmed.isNotEmpty && _isAuthenticated && _token.trim().isNotEmpty) {
        unawaited(_syncFcmTokenWithBackend(forcedToken: trimmed));
      }
    });
  }

  Future<void> _syncFcmTokenWithBackend({String? forcedToken}) async {
    if (!_isAuthenticated || _token.trim().isEmpty || _isLockedF001) return;
    final fcmToken = forcedToken ?? await FcmPushService.obtainDeviceToken();
    if (fcmToken == null || fcmToken.isEmpty) return;

    try {
      final res = await _api
          .registerAdminFcmToken(token: _token.trim(), fcmToken: fcmToken)
          .timeout(const Duration(seconds: 8));
      final issued = (res['sessionToken'] ?? '').toString().trim();
      if (issued.isNotEmpty) _token = issued;
      if (res['success'] == true) {
        _lastRegisteredFcmToken = fcmToken;
      }
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _isAuthenticated &&
        _token.trim().isNotEmpty) {
      unawaited(_checkNetworkStatus(triggerSyncOnReconnect: true, fast: true));
      unawaited(_refreshWebNotifyPermissionState());
      unawaited(
        SessionStorage.touchLastOpened(token: _token, adminEmail: _adminEmail),
      );
      _startAutoSyncTimer();
      unawaited(_syncFcmTokenWithBackend());
      unawaited(_flushPendingRepliesAndSync());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _stopAutoSyncTimer();
      unawaited(_persistOfflineContextNow());
    }
  }

  Future<void> _restoreSessionAndReprocess() async {
    try {
      var openedFromTerminatedNotification = false;
      if (!kIsWeb) {
        try {
          final initialMsg = await FirebaseMessaging.instance
              .getInitialMessage()
              .timeout(const Duration(seconds: 3));
          openedFromTerminatedNotification = initialMsg != null;
        } catch (_) {}
      }

      final session = await SessionStorage.readSession();
      if (!mounted || session == null) return;

      final savedToken = (session['token'] ?? '').toString().trim();
      final savedEmail = (session['adminEmail'] ?? '').toString().trim();
      final rawLastOpened = session['lastOpenedMs'];
      final lastOpenedMs = rawLastOpened is int
          ? rawLastOpened
          : int.tryParse((rawLastOpened ?? '').toString()) ?? 0;

      if (savedToken.isEmpty || lastOpenedMs <= 0) {
        await SessionStorage.clearSession();
        return;
      }

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if ((nowMs - lastOpenedMs) > kInactiveLogoutDuration.inMilliseconds) {
        await SessionStorage.clearSession();
        if (!mounted) return;
        _showToast('已超過 30 天未使用，已自動登出，請重新登入');
        return;
      }

      final savedIds = ((session['seenPendingIds'] as List?) ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toSet();

      final cachedItems = ((session['cachedItems'] as List?) ?? const [])
          .whereType()
          .map((e) => FeedbackItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      final savedTab = (session['lastActiveTab'] ?? 'pending').toString();
      final savedQuery = (session['lastSearchKeyword'] ?? '').toString();
      final savedDrafts = ((session['offlineDrafts'] as Map?) ?? const {}).map(
        (k, v) => MapEntry(k.toString(), v.toString()),
      );
      final savedQueue = ((session['pendingRepliesQueue'] as List?) ?? const [])
          .whereType()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      _offlineDrafts
        ..clear()
        ..addAll(savedDrafts);
      for (final entry in savedDrafts.entries) {
        _controllerFor(entry.key).text = entry.value;
      }
      _pendingRepliesQueue
        ..clear()
        ..addAll(savedQueue);

      if (!mounted) return;
      setState(() {
        _token = savedToken;
        _adminEmail = savedEmail;
        _isAuthenticated = true;
        _activeTab = openedFromTerminatedNotification
            ? 'pending'
            : (savedTab == 'replied' ? 'replied' : 'pending');
        _searchKeyword = savedQuery;
        if (_searchController.text != savedQuery) {
          _searchController.text = savedQuery;
        }
        if (cachedItems.isNotEmpty) {
          _items = cachedItems;
        }
        if (savedIds.isNotEmpty) {
          _knownPendingIds = savedIds;
          _hasInitializedPendingBaseline = true;
        }
      });

      unawaited(_refreshWebNotifyPermissionState());
      unawaited(
        SessionStorage.touchLastOpened(token: _token, adminEmail: _adminEmail),
      );
      _startAutoSyncTimer();
      unawaited(_syncFcmTokenWithBackend());
      await _flushPendingRepliesAndSync();
    } catch (_) {}
  }

  Future<void> _processNotificationsForItems(
    List<FeedbackItem> items, {
    bool forceReprocess = false,
  }) async {
    final currentPendingIds = items
        .where((e) => !e.isReplied)
        .map((e) => e.id.trim())
        .where((id) => id.isNotEmpty)
        .toSet();

    final newPendingIds = currentPendingIds.difference(_knownPendingIds);

    if (!_hasInitializedPendingBaseline) {
      _knownPendingIds = currentPendingIds;
      _hasInitializedPendingBaseline = true;
    } else if (forceReprocess) {
      _knownPendingIds = currentPendingIds;
    } else {
      _knownPendingIds = {..._knownPendingIds, ...currentPendingIds};
    }

    if (kIsWeb &&
        _hasInitializedPendingBaseline &&
        !forceReprocess &&
        newPendingIds.isNotEmpty) {
      final firstNew = items.firstWhere(
        (e) => !e.isReplied && newPendingIds.contains(e.id.trim()),
        orElse: () => items.first,
      );
      final summary = '${firstNew.category}：${firstNew.content.trim()}';
      await WebPushService.showNewFeedbackNotification(
        title: 'TSSC後台系統',
        body: _buildFeedbackNotificationBody(
          isAuthenticated: _isAuthenticated,
          newCount: newPendingIds.length,
          previewSummary: summary,
        ),
      );
    }

    await SessionStorage.saveSession(
      token: _token,
      adminEmail: _adminEmail,
      lastOpenedMs: DateTime.now().millisecondsSinceEpoch,
      seenPendingIds: _knownPendingIds.toList(),
      cachedItems: items.map((e) => e.toCacheJson()).toList(),
      lastActiveTab: _activeTab,
      lastSearchKeyword: _searchKeyword,
      offlineDrafts: Map<String, String>.from(_offlineDrafts),
      pendingRepliesQueue: _pendingRepliesQueue
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }

  Future<void> _requestWebNotifyFromPrompt() async {
    final stateBefore = kIsWeb
        ? await WebPushService.queryPermissionState()
        : WebNotifyPermissionState.unsupported;

    if (stateBefore == WebNotifyPermissionState.denied) {
      if (!mounted) return;
      setState(() {
        _webNotifyGranted = false;
        _showWebNotifyPrompt = false;
      });
      _showToast('此網站先前已被封鎖通知，需在瀏覽器網站設定重設為允許');
      return;
    }

    final granted = await WebPushService.requestPermissionIfNeeded();
    await _refreshWebNotifyPermissionState();
    if (!mounted) return;

    final isGranted = granted || _webNotifyGranted;
    setState(() {
      _webNotifyGranted = isGranted;
      _showWebNotifyPrompt = !isGranted;
      if (isGranted) _dismissedWebNotifyPrompt = false;
    });

    if (isGranted) {
      unawaited(_syncFcmTokenWithBackend());
      _showToast('已開啟瀏覽器通知');
    } else {
      _showToast('尚未開啟通知');
    }
  }

  TextEditingController _controllerFor(String id) {
    final existed = _replyControllers[id];
    if (existed != null) return existed;
    final ctrl = TextEditingController(text: _offlineDrafts[id] ?? '');
    ctrl.addListener(() {
      _offlineDrafts[id] = ctrl.text;
      _scheduleOfflineContextSave();
    });
    _replyControllers[id] = ctrl;
    return ctrl;
  }

  String? _consumeWebFragmentToken() {
    final rawFrag = Uri.base.fragment;
    if (rawFrag.isEmpty) return null;
    final params = Uri.splitQueryString(rawFrag);
    final idToken = (params['id_token'] ?? '').trim();
    if (idToken.isEmpty) return null;
    return idToken;
  }

  String _cleanWebRedirectUri() {
    final path = Uri.base.path;
    final normalizedPath = path.endsWith('/') ? path : '$path/';
    return '${Uri.base.origin}$normalizedPath';
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isLockedF001 || _isLoadingLogin) return;

    if (kIsWeb) {
      setState(() => _isLoadingLogin = true);
      final nonce = '${DateTime.now().millisecondsSinceEpoch}_oauth';
      final redirectUri = _cleanWebRedirectUri();
      final uri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': kGoogleClientId,
        'redirect_uri': redirectUri,
        'response_type': 'id_token',
        'scope': 'openid email profile',
        'nonce': nonce,
        'prompt': 'select_account',
      });

      final launched = await launchUrl(
        uri,
        mode: LaunchMode.platformDefault,
        webOnlyWindowName: '_self',
      );
      if (!launched && mounted) {
        setState(() => _isLoadingLogin = false);
        _showToast('系統錯誤');
      }
      return;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      setState(() => _isLoadingLogin = true);
      try {
        final signIn = GoogleSignIn.instance;
        if (!_googleSignInInitialized) {
          await signIn.initialize(serverClientId: kGoogleClientId);
          _googleSignInInitialized = true;
        }

        final GoogleSignInAccount account = await signIn.authenticate();
        final String? idToken = account.authentication.idToken;
        if (idToken == null || idToken.trim().isEmpty) {
          if (!mounted) return;
          setState(() => _isLoadingLogin = false);
          _showToast('系統錯誤');
          return;
        }

        _token = idToken.trim();
        await _loadAdminFeedbacks(forceReprocess: true);
      } on GoogleSignInException catch (e) {
        if (!mounted) return;
        setState(() => _isLoadingLogin = false);
        if (e.code == GoogleSignInExceptionCode.canceled) {
          _showToast('已取消 Google 登入');
        } else {
          _showToast('系統錯誤');
        }
      } catch (_) {
        if (!mounted) return;
        setState(() => _isLoadingLogin = false);
        _showToast('系統錯誤');
      }
      return;
    }

    _showToast('系統錯誤');
  }

  Future<void> _loadAdminFeedbacks({
    bool silentAuthFailure = false,
    bool backgroundSync = false,
    bool forceReprocess = false,
  }) async {
    if (_isLockedF001) return;
    if (_token.trim().isEmpty) {
      setState(() {
        _isAuthenticated = false;
        _isLoadingLogin = false;
        _isRefreshingList = false;
        _isManualRefreshing = false;
      });
      if (!silentAuthFailure) {
        _showToast('系統錯誤');
      }
      return;
    }

    if (!backgroundSync && mounted) {
      setState(() {
        if (!_isAuthenticated) _isLoadingLogin = true;
        _isRefreshingList = true;
        if (_isAuthenticated) _isManualRefreshing = true;
      });
    }

    try {
      final data = await _api.getAdminFeedbacks(_token.trim());
      if (!mounted) return;

      if (data['blocked'] == true) {
        _stopAutoSyncTimer();
        unawaited(SessionStorage.clearSession());
        if (!mounted) return;
        setState(() {
          _showColdStartSplash = false;
          _isLockedF001 = true;
          _lockReason = 'F001_BACKEND_BLACKLISTED';
          _isAuthenticated = false;
          _isLoadingLogin = false;
          _isRefreshingList = false;
          _isManualRefreshing = false;
        });
        return;
      }

      final email = (data['adminEmail'] ?? '').toString().trim();
      final code = (data['code'] ?? '').toString().trim();
      final isExplicitAuthFailure =
          code == 'TOKEN_EXPIRED' ||
          code == 'ERR_AUTH' ||
          code == 'ERR_FORBIDDEN_ADMIN';

      if (data['success'] != true || email.isEmpty) {
        final session = await SessionStorage.readSession();
        final rawLastOpened = session?['lastOpenedMs'];
        final lastOpenedMs = rawLastOpened is int
            ? rawLastOpened
            : int.tryParse((rawLastOpened ?? '').toString()) ?? 0;
        final expiredBy30Days =
            lastOpenedMs > 0 &&
            (DateTime.now().millisecondsSinceEpoch - lastOpenedMs) >
                kInactiveLogoutDuration.inMilliseconds;

        if (expiredBy30Days || (isExplicitAuthFailure && !silentAuthFailure)) {
          _stopAutoSyncTimer();
          unawaited(SessionStorage.clearSession());
          if (!mounted) return;
          setState(() {
            _token = '';
            _adminEmail = '';
            _isAuthenticated = false;
            _isLoadingLogin = false;
            _isRefreshingList = false;
            _isManualRefreshing = false;
          });
          final backendErr = (data['error'] ?? '').toString().trim();
          _showToast(
            backendErr.isNotEmpty ? '登入驗證失敗：$backendErr' : '登入已過期，請重新登入',
          );
        } else {
          if (!mounted) return;
          setState(() {
            _isLoadingLogin = false;
            _isRefreshingList = false;
            _isManualRefreshing = false;
          });
          if (!silentAuthFailure) {
            _showToast('暫時無法連線至後台，已保留目前資料');
          }
        }
        return;
      }

      final issuedSessionToken = (data['sessionToken'] ?? '').toString().trim();
      if (issuedSessionToken.isNotEmpty) {
        _token = issuedSessionToken;
      }

      final rawList = (data['items'] as List?) ?? const [];
      final parsed = rawList
          .whereType()
          .map((m) => FeedbackItem.fromJson(Map<String, dynamic>.from(m)))
          .toList();

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      await SessionStorage.saveSession(
        token: _token.trim(),
        adminEmail: email,
        lastOpenedMs: nowMs,
        seenPendingIds: _knownPendingIds.toList(),
        cachedItems: parsed.map((e) => e.toCacheJson()).toList(),
        lastActiveTab: _activeTab,
        lastSearchKeyword: _searchKeyword,
        offlineDrafts: Map<String, String>.from(_offlineDrafts),
        pendingRepliesQueue: _pendingRepliesQueue
            .map((e) => Map<String, dynamic>.from(e))
            .toList(),
      );

      await _refreshWebNotifyPermissionState();
      if (!mounted) return;
      setState(() {
        _adminEmail = email;
        _isAuthenticated = true;
        _isLoadingLogin = false;
        _isRefreshingList = false;
        _isManualRefreshing = false;
        _items = parsed;
        _showWebNotifyPrompt =
            kIsWeb && !_webNotifyGranted && !_dismissedWebNotifyPrompt;
      });

      _startAutoSyncTimer();
      unawaited(_syncFcmTokenWithBackend());
      await _processNotificationsForItems(
        parsed,
        forceReprocess: forceReprocess,
      );
    } on TimeoutException {
      if (!mounted) return;
      unawaited(_persistOfflineContextNow());
      if (!kIsWeb) {
        setState(() => _isOffline = true);
        unawaited(
          _checkNetworkStatus(triggerSyncOnReconnect: false, fast: true),
        );
      }
      if (!_isAuthenticated) {
        _showToast('連線逾時，請稍後再試');
      } else if (!silentAuthFailure) {
        _showToast('同步逾時，已保留目前資料');
      }
    } catch (e) {
      if (!mounted) return;
      if (!kIsWeb && e is SocketException) {
        unawaited(_persistOfflineContextNow());
        setState(() => _isOffline = true);
        unawaited(
          _checkNetworkStatus(triggerSyncOnReconnect: false, fast: true),
        );
        if (!_isAuthenticated) _showToast('目前沒有網際網路連線');
        return;
      }
      if (!kIsWeb) {
        unawaited(
          _checkNetworkStatus(triggerSyncOnReconnect: false, fast: true),
        );
      }
      if (!_isAuthenticated) {
        _showToast('登入驗證失敗：$e');
      } else if (!silentAuthFailure) {
        _showToast('重新整理失敗，已保留目前資料');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingLogin = false;
          _isRefreshingList = false;
          _isManualRefreshing = false;
        });
      }
    }
  }

  Future<void> _submitReply(FeedbackItem item) async {
    if (_isLockedF001 || !_isAuthenticated) return;
    final ctrl = _controllerFor(item.id);
    final replyText = ctrl.text.trim();
    if (replyText.isEmpty) {
      _showToast('請輸入回覆內容');
      return;
    }

    if (_isOffline) {
      _offlineDrafts[item.id] = replyText;
      _pendingRepliesQueue.removeWhere((e) => e['id'] == item.id);
      _pendingRepliesQueue.add({
        'id': item.id,
        'reply_content': replyText,
        'savedAtMs': DateTime.now().millisecondsSinceEpoch,
      });
      await _persistOfflineContextNow();
      if (mounted) {
        _showToast('目前無網路，已記錄回覆，恢復連線後將自動補送');
      }
      return;
    }

    setState(() => _submittingIds.add(item.id));
    try {
      final data = await _api.replyFeedback(
        token: _token.trim(),
        id: item.id,
        replyContent: replyText,
      );
      if (!mounted) return;

      final issuedSessionToken = (data['sessionToken'] ?? '').toString().trim();
      if (issuedSessionToken.isNotEmpty) {
        _token = issuedSessionToken;
      }

      if (data['blocked'] == true) {
        _stopAutoSyncTimer();
        unawaited(SessionStorage.clearSession());
        if (!mounted) return;
        setState(() {
          _isLockedF001 = true;
          _lockReason = 'F001_BACKEND_BLACKLISTED';
          _isAuthenticated = false;
        });
        return;
      }

      if (data['success'] != true) {
        final code = (data['code'] ?? '').toString().trim();
        if (code == 'TOKEN_EXPIRED' || code == 'ERR_AUTH') {
          _stopAutoSyncTimer();
          unawaited(SessionStorage.clearSession());
          setState(() {
            _token = '';
            _adminEmail = '';
            _isAuthenticated = false;
          });
          _showToast('登入已過期，請重新登入');
          return;
        }
        _showToast('系統錯誤');
        return;
      }

      _offlineDrafts.remove(item.id);
      _pendingRepliesQueue.removeWhere((e) => e['id'] == item.id);
      ctrl.clear();

      final refreshMap = data['refresh'];
      if (refreshMap is Map) {
        final rawRefreshList = (refreshMap['items'] as List?) ?? const [];
        final refreshedItems = rawRefreshList
            .whereType()
            .map((m) => FeedbackItem.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        if (refreshedItems.isNotEmpty) {
          setState(() => _items = refreshedItems);
        } else {
          setState(() {
            _items = _items
                .map(
                  (e) => e.id == item.id
                      ? e.copyWith(status: 'replied', replyContent: replyText)
                      : e,
                )
                .toList();
          });
        }
      } else {
        setState(() {
          _items = _items
              .map(
                (e) => e.id == item.id
                    ? e.copyWith(status: 'replied', replyContent: replyText)
                    : e,
              )
              .toList();
        });
      }

      unawaited(
        SessionStorage.touchLastOpened(
          token: _token.trim(),
          adminEmail: _adminEmail,
        ),
      );
      unawaited(_persistOfflineContextNow());
      unawaited(
        _loadAdminFeedbacks(
          silentAuthFailure: true,
          backgroundSync: true,
          forceReprocess: true,
        ),
      );

      if (mounted) {
        _showToast('已送出回覆');
      }
    } on TimeoutException {
      _offlineDrafts[item.id] = replyText;
      _pendingRepliesQueue.removeWhere((e) => e['id'] == item.id);
      _pendingRepliesQueue.add({
        'id': item.id,
        'reply_content': replyText,
        'savedAtMs': DateTime.now().millisecondsSinceEpoch,
      });
      await _persistOfflineContextNow();
      if (mounted) {
        if (!kIsWeb) setState(() => _isOffline = true);
        _showToast('送出逾時，已記錄回覆，恢復連線後將自動補送');
      }
    } catch (e) {
      if (!kIsWeb && e is SocketException) {
        _offlineDrafts[item.id] = replyText;
        _pendingRepliesQueue.removeWhere((q) => q['id'] == item.id);
        _pendingRepliesQueue.add({
          'id': item.id,
          'reply_content': replyText,
          'savedAtMs': DateTime.now().millisecondsSinceEpoch,
        });
        await _persistOfflineContextNow();
        if (mounted) {
          setState(() => _isOffline = true);
          _showToast('連線中斷，已記錄回覆，恢復連線後將自動補送');
        }
        return;
      }
      if (mounted) _showToast('系統錯誤');
    } finally {
      if (mounted) {
        setState(() => _submittingIds.remove(item.id));
      }
    }
  }

  Future<void> _logout() async {
    _stopAutoSyncTimer();
    final currentToken = _token.trim();
    final currentFcmToken = _lastRegisteredFcmToken;

    if (!mounted) return;
    setState(() {
      _showColdStartSplash = false;
      _token = '';
      _adminEmail = '';
      _lastRegisteredFcmToken = null;
      _isAuthenticated = false;
      _isLoadingLogin = false;
      _isRefreshingList = false;
      _isManualRefreshing = false;
      _showWebNotifyPrompt = false;
      _items = const [];
      _knownPendingIds = <String>{};
      _hasInitializedPendingBaseline = false;
      _activeTab = 'pending';
      _searchKeyword = '';
      _searchController.clear();
      _offlineDrafts.clear();
      _pendingRepliesQueue.clear();
    });

    unawaited(
      _cleanupLogoutInBackground(
        token: currentToken,
        fcmToken: currentFcmToken,
      ),
    );
  }

  Future<void> _cleanupLogoutInBackground({
    required String token,
    String? fcmToken,
  }) async {
    try {
      await SessionStorage.clearSession();
    } catch (_) {}

    if (token.isNotEmpty) {
      try {
        await _api.logoutAdmin(token).timeout(const Duration(seconds: 5));
      } catch (_) {}
      if (fcmToken != null && fcmToken.isNotEmpty) {
        try {
          await _api
              .unregisterAdminFcmToken(token: token, fcmToken: fcmToken)
              .timeout(const Duration(seconds: 6));
        } catch (_) {}
      }
    }

    try {
      await FcmPushService.clearDeviceToken().timeout(
        const Duration(seconds: 5),
      );
    } catch (_) {}

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await GoogleSignIn.instance.signOut().timeout(
          const Duration(seconds: 5),
        );
      } catch (_) {}
    }
  }

  void _showToast(String msg) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLockedF001) {
      return F001LockScreen(reason: _lockReason);
    }

    final isMobile = MediaQuery.of(context).size.width <= 768;
    final pendingItems = _items.where((e) => !e.isReplied).toList();
    final repliedItems = _items.where((e) => e.isReplied).toList();

    return Stack(
      children: [
        Scaffold(
          key: _scaffoldKey,
          backgroundColor: const Color(0xFFF4F6F9),
          resizeToAvoidBottomInset: false,
          drawer: isMobile ? _buildMobileDrawer() : null,
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(76),
            child: Material(
              color: Colors.white,
              child: SafeArea(
                bottom: false,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1100),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 12 : 24,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (isMobile)
                                  IconButton(
                                    onPressed: () =>
                                        _scaffoldKey.currentState?.openDrawer(),
                                    icon: const Icon(
                                      Icons.menu,
                                      color: Color(0xFF1E293B),
                                    ),
                                    tooltip: '開啟選單',
                                  ),
                                Image.asset(
                                  'assets/tsscblack.png',
                                  width: isMobile ? 38 : 44,
                                  height: isMobile ? 38 : 44,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) =>
                                      const Icon(Icons.shield_outlined),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'TSSC後台系統',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: const Color(0xFF111827),
                                      fontWeight: FontWeight.w500,
                                      fontSize: isMobile ? 16.5 : 18.4,
                                    ),
                                  ),
                                ),
                                if (!isMobile)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: const Text(
                                      '意見箱後台',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w400,
                                        color: Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: Color(0xFFE5E7EB),
                    ),
                  ],
                ),
              ),
            ),
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final hPad = isMobile ? 16.0 : 24.0;
                      final vPad = isMobile ? 16.0 : 28.0;
                      final innerMinHeight = (constraints.maxHeight - vPad * 2)
                          .clamp(0.0, double.infinity);

                      final Widget content = _isAuthenticated
                          ? _buildDashboard(
                              pendingItems,
                              repliedItems,
                              isMobile,
                            )
                          : _buildLoginCard();

                      return SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          vPad,
                          hPad,
                          vPad + 36,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: innerMinHeight,
                          ),
                          child: Align(
                            alignment: _isAuthenticated
                                ? Alignment.topCenter
                                : Alignment.center,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: _isAuthenticated ? 850 : 420,
                              ),
                              child: content,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const _SiteFooter(),
              ],
            ),
          ),
        ),
        _OfflineFullScreenOverlay(
          visible: _isOffline,
          onRetry: () => unawaited(
            _checkNetworkStatus(triggerSyncOnReconnect: true, fast: true),
          ),
        ),
        _ColdStartFadeUpSplash(
          key: const ValueKey('cold_start_splash'),
          visible: _showColdStartSplash,
          onCompleted: () {
            if (!mounted) return;
            setState(() => _showColdStartSplash = false);
            unawaited(
              _checkNetworkStatus(triggerSyncOnReconnect: false, fast: true),
            );
          },
        ),
      ],
    );
  }

  Widget _buildMobileDrawer() {
    return Drawer(
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Image.asset(
                        'assets/tsscblack.png',
                        width: 34,
                        height: 34,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.shield_outlined,
                          size: 22,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'TSSC後台系統',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Color(0xFF64748B)),
                    tooltip: '關閉選單',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(color: Color(0xFFE2E8F0)),
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                tileColor: const Color(0xFFF8FAFC),
                leading: const Icon(
                  Icons.mail_outline,
                  color: Color(0xFF2563EB),
                ),
                title: const Text(
                  '意見箱後台',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF1E293B),
                  ),
                ),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoginCard() {
    return Container(
      key: const ValueKey('login_card'),
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 15,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'TSSC後台系統',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w500,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '後台僅限授權管理員帳號登入',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.4, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: OutlinedButton(
                onPressed: _isLoadingLogin
                    ? null
                    : () => unawaited(_handleGoogleSignIn()),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF374151),
                  side: const BorderSide(color: Color(0xFFD1D5DB)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/google.png',
                      width: 20,
                      height: 20,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.login,
                        size: 18,
                        color: Color(0xFF374151),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _isLoadingLogin ? '登入中...' : '使用 Google 帳號登入',
                      style: const TextStyle(
                        fontSize: 15.2,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard(
    List<FeedbackItem> pendingItems,
    List<FeedbackItem> repliedItems,
    bool isMobile,
  ) {
    final trimmedQuery = _searchKeyword.trim();
    final isSearching = trimmedQuery.isNotEmpty;
    final searchMatches = isSearching
        ? _items.where((e) => e.matchesKeyword(trimmedQuery)).toList()
        : const <FeedbackItem>[];
    final visibleList = isSearching
        ? searchMatches
        : (_activeTab == 'pending' ? pendingItems : repliedItems);

    return Column(
      key: const ValueKey('dashboard_view'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (kIsWeb && _showWebNotifyPrompt && !_webNotifyGranted) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFBFDBFE)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A0F172A),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              runAlignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.notifications_active_outlined,
                      color: Color(0xFF2563EB),
                    ),
                    SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        '開啟瀏覽器通知，有新的學生意見時會主動提醒你。',
                        style: TextStyle(
                          fontSize: 14.5,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () => setState(() {
                        _showWebNotifyPrompt = false;
                        _dismissedWebNotifyPrompt = true;
                      }),
                      child: const Text('稍後再說'),
                    ),
                    const SizedBox(width: 6),
                    ElevatedButton(
                      onPressed: () => unawaited(_requestWebNotifyFromPrompt()),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E293B),
                        foregroundColor: Colors.white,
                        elevation: 0,
                      ),
                      child: const Text('允許通知'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '歡迎回來，管理員',
                    style: TextStyle(
                      fontSize: 17.6,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _adminEmail,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton(
                    onPressed: _isRefreshingList
                        ? null
                        : () => unawaited(
                            _loadAdminFeedbacks(forceReprocess: true),
                          ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: const Color(0xFFF8FAFC),
                      foregroundColor: const Color(0xFF475569),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isRefreshingList
                        ? const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              SizedBox(width: 7),
                              Text(
                                '同步中',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          )
                        : const Text(
                            '重新整理',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => unawaited(_logout()),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: const Color(0xFFFEF2F2),
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFECACA)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      '登出',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _searchController,
          style: TextStyle(
            fontSize: isMobile ? 15.5 : 14.5,
            fontWeight: FontWeight.w400,
            color: const Color(0xFF0F172A),
          ),
          decoration: InputDecoration(
            hintText: '輸入關鍵字搜尋意見（類別、姓名、內容、回覆、信箱...）',
            hintStyle: const TextStyle(
              color: Color(0xFF94A3B8),
              fontWeight: FontWeight.w400,
            ),
            prefixIcon: const Icon(Icons.search, color: Color(0xFF64748B)),
            suffixIcon: isSearching
                ? IconButton(
                    onPressed: () => _searchController.clear(),
                    icon: const Icon(Icons.clear, color: Color(0xFF64748B)),
                    tooltip: '清除搜尋',
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFF2563EB),
                width: 1.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (isSearching)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '關鍵字「$trimmedQuery」共找到 ${searchMatches.length} 筆相關結果',
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w400,
                color: Color(0xFF334155),
              ),
            ),
          )
        else ...[
          Container(
            padding: const EdgeInsets.only(bottom: 10),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFFE2E8F0), width: 2),
              ),
            ),
            child: Row(
              children: [
                _buildTabButton(
                  tabKey: 'pending',
                  label: '待處理意見',
                  count: pendingItems.length,
                ),
                const SizedBox(width: 10),
                _buildTabButton(
                  tabKey: 'replied',
                  label: '已處理回覆',
                  count: repliedItems.length,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (_isManualRefreshing) ...[
          const _SyncStatusBanner(message: '正在同步最新意見資料...'),
          const SizedBox(height: 14),
        ],
        _buildFeedbackListSection(
          visibleList: visibleList,
          isSearching: isSearching,
          trimmedQuery: trimmedQuery,
          isMobile: isMobile,
        ),
      ],
    );
  }

  Widget _buildFeedbackListSection({
    required List<FeedbackItem> visibleList,
    required bool isSearching,
    required String trimmedQuery,
    required bool isMobile,
  }) {
    if (visibleList.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(30),
        child: Center(
          child: Text(
            isSearching
                ? '找不到與「$trimmedQuery」相關的意見'
                : (_activeTab == 'pending' ? '目前無待處理的意見' : '目前尚無已處理紀錄'),
            style: const TextStyle(color: Color(0xFF64748B)),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in visibleList)
          _FeedbackCardTile(
            key: ValueKey(item.id),
            item: item,
            isMobile: isMobile,
            isSubmitting: _submittingIds.contains(item.id),
            replyController: _controllerFor(item.id),
            onSubmitReply: () => unawaited(_submitReply(item)),
          ),
      ],
    );
  }

  Widget _buildTabButton({
    required String tabKey,
    required String label,
    required int count,
  }) {
    final active = _activeTab == tabKey;
    return GestureDetector(
      onTap: () {
        setState(() => _activeTab = tabKey);
        _scheduleOfflineContextSave();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: active ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: active ? Colors.white : const Color(0xFF475569),
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: active
                    ? Colors.white.withValues(alpha: 0.18)
                    : const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: active ? Colors.white : const Color(0xFF334155),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedbackCardTile extends StatelessWidget {
  final FeedbackItem item;
  final bool isMobile;
  final bool isSubmitting;
  final TextEditingController replyController;
  final VoidCallback onSubmitReply;

  const _FeedbackCardTile({
    super.key,
    required this.item,
    required this.isMobile,
    required this.isSubmitting,
    required this.replyController,
    required this.onSubmitReply,
  });

  String _buildCardHeader() {
    final displayCategory = item.category.trim().isEmpty ? '一般' : item.category;
    final cleanAuthor = item.authorLabel.trim();

    if (item.type == 'anonymous') {
      final authorText = (cleanAuthor.isEmpty || cleanAuthor.startsWith('匿名'))
          ? '匿名投遞'
          : cleanAuthor;
      return '類別：$displayCategory · $authorText';
    }

    final authorText = cleanAuthor.isEmpty ? '實名同學' : cleanAuthor;
    return '類別：$displayCategory · ${item.typeLabel}：$authorText';
  }

  @override
  Widget build(BuildContext context) {
    final displayContent = item.content.trim().isEmpty ? '（無內文）' : item.content;
    final statusBg = item.isReplied
        ? const Color(0xFFECFDF5)
        : const Color(0xFFFFFBEB);
    final statusFg = item.isReplied
        ? const Color(0xFF047857)
        : const Color(0xFFB45309);
    final statusBorder = item.isReplied
        ? const Color(0xFFA7F3D0)
        : const Color(0xFFFDE68A);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060F172A),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  _buildCardHeader(),
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: statusBorder),
                ),
                child: Text(
                  item.isReplied ? '已處理' : '待處理',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: statusFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '希望回覆對象：${item.assignee}',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: Color(0xFF475569),
            ),
          ),
          if (item.createdAtText.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '投遞時間：${item.createdAtText}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w400,
                color: Color(0xFF64748B),
              ),
            ),
          ],
          if (item.email.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '信箱：${item.email}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w400,
                color: Color(0xFF2563EB),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              displayContent,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w400,
                height: 1.6,
                color: Color(0xFF1E293B),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 16),
          if (item.isReplied) ...[
            const Text(
              '已回覆內容',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w400,
                color: Color(0xFF475569),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Text(
                item.replyContent,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w400,
                  height: 1.55,
                  color: Color(0xFF1E293B),
                ),
              ),
            ),
          ] else ...[
            const Text(
              '回覆內容',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w400,
                color: Color(0xFF475569),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: replyController,
              maxLines: 3,
              style: TextStyle(
                fontSize: isMobile ? 15.5 : 14.5,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF0F172A),
              ),
              decoration: InputDecoration(
                hintText: '在此輸入要回覆同學的內容...',
                hintStyle: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontWeight: FontWeight.w400,
                ),
                filled: true,
                fillColor: const Color(0xFFFCFDFF),
                contentPadding: const EdgeInsets.all(12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: Color(0xFF2563EB),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: ElevatedButton(
                onPressed: isSubmitting ? null : onSubmitReply,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E293B),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  isSubmitting ? '處理並發送中...' : item.submitButtonLabel,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SiteFooter extends StatelessWidget {
  const _SiteFooter();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFFF4F6F9),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: const Text(
        '胡志明市台灣學校學生會 TSSC13TH © 2026 yucheng',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13.5, color: Color(0xFF94A3B8)),
      ),
    );
  }
}

class F001LockScreen extends StatelessWidget {
  final String reason;
  const F001LockScreen({super.key, this.reason = ''});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.start,
                runAlignment: WrapAlignment.center,
                spacing: 48,
                runSpacing: 32,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 260,
                      maxWidth: 440,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text.rich(
                          TextSpan(
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -1,
                              height: 1.1,
                            ),
                            children: [
                              TextSpan(
                                text: 'G',
                                style: TextStyle(color: Color(0xFF4285F4)),
                              ),
                              TextSpan(
                                text: 'o',
                                style: TextStyle(color: Color(0xFFEA4335)),
                              ),
                              TextSpan(
                                text: 'o',
                                style: TextStyle(color: Color(0xFFFBBC05)),
                              ),
                              TextSpan(
                                text: 'g',
                                style: TextStyle(color: Color(0xFF4285F4)),
                              ),
                              TextSpan(
                                text: 'l',
                                style: TextStyle(color: Color(0xFF34A853)),
                              ),
                              TextSpan(
                                text: 'e',
                                style: TextStyle(color: Color(0xFFEA4335)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text.rich(
                          TextSpan(
                            style: TextStyle(
                              fontSize: 16,
                              color: Color(0xFF222222),
                            ),
                            children: [
                              TextSpan(
                                text: 'F001. ',
                                style: TextStyle(fontWeight: FontWeight.w500),
                              ),
                              TextSpan(
                                text: 'That’s an error.',
                                style: TextStyle(color: Color(0xFF555555)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Access blocked by system security or missing valid boot key. This connection has been terminated to protect the portal.',
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.55,
                            color: Color(0xFF222222),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'That’s all we know.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF777777),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 250,
                    height: 210,
                    child: Center(
                      child: Image.network(
                        'https://www.google.com/images/errors/robot.png',
                        width: 240,
                        height: 200,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.smart_toy_outlined,
                          size: 120,
                          color: Color(0xFF3B82F6),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
