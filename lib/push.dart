import 'dart:async';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'device_api.dart';
import 'links.dart';

@pragma('vm:entry-point')
Future<void> onBackgroundPush(RemoteMessage message) async {
  await Firebase.initializeApp();
  // Android/iOS display notification + data messages. Do not post a duplicate.
}

class TripPush extends ChangeNotifier {
  TripPush(this.navigate, this.ticketChanged);
  final void Function(Uri uri) navigate;
  final void Function() ticketChanged;
  final _local = FlutterLocalNotificationsPlugin();
  final _api = DeviceApi();
  static const _channel = AndroidNotificationChannel(
    'trips_high',
    'Chuyến xe',
    description: 'Lịch đón và cập nhật từ ABC Trips',
    importance: Importance.high,
  );
  FirebaseMessaging? _fcm;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  bool busy = false, optIn = false, synced = false, localReady = false;
  bool _disposed = false;
  String status = 'Đang chuẩn bị thông báo…';
  String? get id => tripApi ? _api.id : null;
  bool topicReady = false, receivesTests = false;
  bool _waitingForPermission = false;
  Future<bool> permission() async {
    if (Platform.isIOS) {
      final result = await _local
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.checkPermissions();
      return result?.isEnabled == true;
    }
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (await android?.areNotificationsEnabled() != true) return false;
    final channels = await android?.getNotificationChannels();
    return !(channels?.any(
          (c) => c.id == _channel.id && c.importance == Importance.none,
        ) ??
        false);
  }

  Future<void> prompt() async {
    if (enablePush && _fcm != null) {
      await register();
      return;
    }
    if (Platform.isIOS) {
      await _local
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, sound: true, badge: true);
    } else {
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    }
  }

  Future<void> changeTests(bool enabled) async {
    if (busy || _fcm == null || !topicReady) return;
    busy = true;
    _report('Đang cập nhật nhóm thử…');
    try {
      if (enabled) {
        await _fcm!.subscribeToTopic(testTopic);
      } else {
        await _fcm!.unsubscribeFromTopic(testTopic);
      }
      await _api.testConsent(enabled);
      receivesTests = enabled;
      _report(
        enabled
            ? 'Đã tham gia nhóm nhận tin thử.'
            : 'Đã rời nhóm nhận tin thử.',
      );
    } catch (_) {
      _report('Chưa cập nhật được nhóm thử. Hãy kiểm tra mạng.');
    } finally {
      busy = false;
      _report(status);
    }
  }

  DateTime? _lastSync;
  void _report(String text) {
    status = text;
    if (!_disposed) notifyListeners();
  }

  void _open(String? value) {
    if (!_disposed) navigate(safePush(value) ?? Uri.parse(home));
  }

  void _tap(RemoteMessage m) => _open(m.data['url']?.toString());
  Future<void> start() async {
    busy = true;
    try {
      const ios = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
      );
      await _local.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_taxi'),
          iOS: ios,
        ),
        onDidReceiveNotificationResponse: (response) => _open(response.payload),
      );
      localReady = true;
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_channel);
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        _open(launch?.notificationResponse?.payload);
      }
      if (!enablePush) {
        _report('Bản thử cục bộ. Máy này chưa kết nối Firebase.');
        return;
      }
      await _api.load();
      optIn = await _api.enabled();
      receivesTests = await _api.testsEnabled();
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(onBackgroundPush);
      _fcm = FirebaseMessaging.instance;
      _subscriptions.add(FirebaseMessaging.onMessageOpenedApp.listen(_tap));
      _subscriptions.add(
        FirebaseMessaging.onMessage.listen((m) {
          if (!optIn) return;
          if (Platform.isIOS && m.notification != null) return;
          final title = m.notification?.title ?? m.data['title']?.toString();
          if (title != null) {
            unawaited(
              _display(
                title,
                m.notification?.body ?? m.data['body']?.toString() ?? '',
                m.data['url']?.toString() ?? home,
              ),
            );
          }
        }),
      );
      _subscriptions.add(
        _fcm!.onTokenRefresh.listen(
          (_) {
            if (optIn && !busy) unawaited(register(ask: false));
          },
          onError: (_) {
            _report('Chưa làm mới được đăng ký. Hãy thử lại.');
          },
        ),
      );
      if (Platform.isIOS) {
        await _fcm!.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }
      final first = await _fcm!.getInitialMessage();
      if (first != null) _tap(first);
      _report('Bật thông báo để nhận cập nhật từ ABC Trips.');
    } catch (_) {
      _report(
        'Không khởi tạo được thông báo. Kiểm tra tệp Firebase và cấu hình ứng dụng.',
      );
    } finally {
      busy = false;
      _report(status);
    }
    if (optIn && _fcm != null) unawaited(register(ask: false));
  }

  Future<void> resume() async {
    if (busy || _fcm == null) return;
    if (!optIn) {
      if (_waitingForPermission && await permission()) {
        await register();
      }
      return;
    }
    if (synced &&
        _lastSync != null &&
        DateTime.now().difference(_lastSync!) < const Duration(minutes: 15)) {
      try {
        final settings = await _fcm!.getNotificationSettings();
        if (settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional) {
          return;
        }
      } catch (_) {
        return;
      }
    }
    await register(ask: false);
  }

  Future<void> register({bool ask = true}) async {
    if (busy || _fcm == null) return;
    busy = true;
    _report('Đang kết nối dịch vụ…');
    try {
      final m = _fcm!;
      if (ask) {
        _waitingForPermission = true;
      }
      final settings = ask
          ? await m.requestPermission(alert: true, badge: true, sound: true)
          : await m.getNotificationSettings();
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        synced = false;
        ticketChanged();
        _report(
          'Chưa có quyền. Mở Cài đặt của ứng dụng và cho phép thông báo.',
        );
        return;
      }
      if (!ask && !optIn) return;
      optIn = true;
      _waitingForPermission = false;
      await _api.consent(true);
      await m.setAutoInitEnabled(true);
      if (Platform.isIOS) {
        for (var i = 0; i < 8 && await m.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 650));
        }
        if (await m.getAPNSToken() == null) {
          _report(
            'Chưa nhận được mã APNs. Kiểm tra Push Notifications rồi thử lại.',
          );
          return;
        }
      }
      final fcm = await m.getToken().timeout(const Duration(seconds: 15));
      if (fcm == null) throw const FormatException('token');
      await m
          .subscribeToTopic(broadcastTopic)
          .timeout(const Duration(seconds: 20));
      topicReady = true;
      if (receivesTests) {
        await m
            .subscribeToTopic(testTopic)
            .timeout(const Duration(seconds: 20));
      }
      if (tripApi) await _api.sync(fcm);
      synced = true;
      _lastSync = DateTime.now();
      ticketChanged();
      _report(
        tripApi
            ? 'Đã đăng ký tin chung và tin từng chuyến.'
            : 'Đã đăng ký nhận thông báo chung từ ABC Trips.',
      );
    } on HttpException catch (e) {
      _report(
        'Máy chủ chưa đăng ký được thiết bị (${e.message}). Hãy thử lại.',
      );
    } catch (_) {
      _report(
        'Chưa đồng bộ được thông báo. Kiểm tra kết nối và cấu hình rồi thử lại.',
      );
    } finally {
      busy = false;
      _report(status);
    }
  }

  Future<void> stop() async {
    if (busy || _fcm == null) return;
    busy = true;
    _report('Đang hủy đăng ký…');
    try {
      if (tripApi) await _api.remove();
      await _fcm!.unsubscribeFromTopic(broadcastTopic);
      if (receivesTests) await _fcm!.unsubscribeFromTopic(testTopic);
      await _api.testConsent(false);
      receivesTests = false;
      topicReady = false;
      await _api.consent(false);
      optIn = false;
      _waitingForPermission = false;
      synced = false;
      ticketChanged();
      await _fcm!.setAutoInitEnabled(false);
      await _fcm!.deleteToken();
      await _local.cancelAll();
      _report('Đã tắt nhận tin từ hệ thống.');
    } catch (_) {
      _report(
        optIn
            ? 'Chưa hủy được đăng ký. Thử lại khi có mạng hoặc tắt quyền trong Cài đặt.'
            : 'Đã gỡ thiết bị khỏi máy chủ. Có thể tắt quyền trong Cài đặt.',
      );
    } finally {
      busy = false;
      _report(status);
    }
  }

  Future<String?> bookingTicket() async {
    if (!tripApi || !synced || !optIn) return null;
    try {
      return await _api.ticket();
    } catch (_) {
      _report('Không lấy được mã nhận tin cho chuyến. Hãy bấm đồng bộ lại.');
      return null;
    }
  }

  Future<void> _display(String title, String body, String link) async {
    try {
      await _local.show(
        DateTime.now().millisecondsSinceEpoch.remainder(2147483647),
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_stat_taxi',
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
            presentBanner: true,
            presentList: true,
          ),
        ),
        payload: (safePush(link) ?? Uri.parse(home)).toString(),
      );
    } catch (_) {
      _report(
        'Thiết bị không hiển thị được thông báo. Kiểm tra quyền trong Cài đặt.',
      );
    }
  }

  Future<void> localTest() async {
    try {
      final allowed = Platform.isIOS
          ? await _local
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, sound: true, badge: true)
          : await _local
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission();
      if (allowed == false) {
        _report('Thông báo đang bị chặn trong Cài đặt.');
        return;
      }
      await _display(
        'ABC Trips • Thử trên máy',
        'Bạn đã bật thông báo cục bộ. Chạm để mở trang đặt xe.',
        home,
      );
    } catch (_) {
      _report('Không bật được thông báo cục bộ.');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final s in _subscriptions) {
      s.cancel();
    }
    super.dispose();
  }
}
