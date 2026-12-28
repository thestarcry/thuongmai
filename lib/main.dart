import 'dart:async';
import 'dart:io';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'bridge.dart';
import 'access.dart';
import 'links.dart';
import 'push.dart';

const navy = Color(0xff102d53), red = Color(0xffc81932);
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Trips());
}

class Trips extends StatelessWidget {
  const Trips({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ABC Trips',
    debugShowCheckedModeBanner: false,
    locale: const Locale('vi'),
    supportedLocales: const [Locale('vi')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: navy,
        primary: navy,
        secondary: red,
      ),
      scaffoldBackgroundColor: Colors.white,
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
      ),
    ),
    home: const TaxiPage(),
  );
}

class TaxiPage extends StatefulWidget {
  const TaxiPage({super.key});
  @override
  State<TaxiPage> createState() => _TaxiPageState();
}

class _TaxiPageState extends State<TaxiPage> with WidgetsBindingObserver {
  InAppWebViewController? web;
  final _links = AppLinks();
  late final TripPush push;
  late final StreamSubscription<Uri> linkSub;
  Timer? ticketRefresh;
  StreamSubscription<ServiceStatus>? gpsUpdates;
  int seq = 0, progress = 0;
  bool first = true, failed = false, finding = false, locationBusy = false;
  Uri target = Uri.parse(home);
  String? pendingPickup;
  final _webKey = GlobalKey();
  AccessState access = const AccessState();
  bool started = false,
      checking = true,
      skipped = false,
      restricted = true,
      asking = false;
  int revision = 0;
  Future<void> prepare() async {
    await push.start();
    if (mounted && requireBoth) {
      gpsUpdates = Geolocator.getServiceStatusStream().listen(
        (_) => unawaited(recheck()),
        onError: (_) {},
      );
    }
    if (!mounted) return;
    await recheck();
  }

  Future<void> recheck() async {
    if (!mounted) return;
    final token = ++revision;
    final next = await AccessState.read(push.permission);
    if (!mounted || token != revision) return;
    final allow = next.allow(strict: requireBoth, skip: skipped);
    if (!allow && requireBoth && started && !asking) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    setState(() {
      access = next;
      checking = false;
      restricted = !allow;
      if (allow) started = true;
    });
  }

  Future<void> requestOne(bool location) async {
    if (asking || checking) return;
    setState(() => asking = true);
    try {
      if (location) {
        await locationPermission();
      } else {
        await push.prompt();
        if (mounted && !await push.permission()) {
          notice('Hãy bật quyền thông báo và kênh Chuyến xe trong Cài đặt.');
        }
      }
    } catch (_) {
      notice('Hãy kiểm tra quyền trong Cài đặt.');
    } finally {
      if (mounted) {
        setState(() => asking = false);
        await recheck();
      }
    }
  }

  void proceed() {
    if (requireBoth) return;
    setState(() {
      skipped = true;
      restricted = false;
      started = true;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    push = TripPush(openFromPhone, updateTicket);
    linkSub = _links.uriLinkStream.listen(
      openFromPhone,
      onError: (_) => notice('Không mở được liên kết.'),
    );
    unawaited(prepare());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticketRefresh?.cancel();
    linkSub.cancel();
    gpsUpdates?.cancel();
    push.dispose();
    web = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(push.resume());
      unawaited(recheck());
      if (push.synced) updateTicket();
    }
    if (state == AppLifecycleState.paused) {
      ticketRefresh?.cancel();
      if (mounted && requireBoth) {
        revision++;
        setState(() => restricted = true);
      }
    }
  }

  void openFromPhone(Uri u) {
    if (!mounted || !incoming(u)) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    pendingPickup = null;
    unawaited(recheck());
    go(u);
  }

  Future<void> go(Uri uri) async {
    if (!mounted || !trusted(uri)) return;
    target = uri;
    setState(() {
      failed = false;
      progress = 0;
    });
    if (web != null) {
      await web!.loadUrl(urlRequest: URLRequest(url: WebUri.uri(uri)));
    }
  }

  void notice(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(m), behavior: SnackBarBehavior.floating),
      );
  }

  Future<bool> confirm(String title, String body, String yes) async {
    if (!mounted) return false;
    return await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(title),
            content: Text(body),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(yes),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> launch(Uri u) async {
    if (!external(u)) return;
    try {
      final resolved = u.scheme == 'tel'
          ? Uri(scheme: 'tel', path: u.path.replaceAll(RegExp(r'[^+0-9]'), ''))
          : u;
      if (!await launchUrl(resolved, mode: LaunchMode.externalApplication)) {
        notice('Không tìm thấy ứng dụng phù hợp.');
      }
    } catch (_) {
      notice('Thiết bị chưa mở được đường dẫn này.');
    }
  }

  Future<NavigationActionPolicy> route(
    InAppWebViewController c,
    NavigationAction action,
  ) async {
    final u = action.request.url;
    if (u == null) return NavigationActionPolicy.CANCEL;
    if (trusted(u) &&
        action.isForMainFrame &&
        u.path == '/dang-nhap-dich-vu-taxi.html') {
      await recheck();
      if (!mounted || (requireBoth && restricted)) {
        return NavigationActionPolicy.CANCEL;
      }
    }
    if (u.toString() == 'about:blank' || trusted(u)) {
      return NavigationActionPolicy.ALLOW;
    }
    if (!action.isForMainFrame) {
      return ['https', 'about', 'blob', 'data'].contains(u.scheme)
          ? NavigationActionPolicy.ALLOW
          : NavigationActionPolicy.CANCEL;
    }
    if (external(u)) await launch(u);
    return NavigationActionPolicy.CANCEL;
  }

  Future<void> updateTicket() async {
    if (!tripApi) return;
    final c = web;
    final version = ++seq;
    ticketRefresh?.cancel();
    if (c == null || !mounted) return;
    try {
      final page = await c.getUrl();
      if (!trusted(page)) return;
      final hasForm = await c.evaluateJavascript(
        source: "!!document.querySelector('form input[name=diemdon_taxi]')",
      );
      if (hasForm != true) return;
      final ticket = await push.bookingTicket();
      if (!mounted || version != seq || !trusted(await c.getUrl())) return;
      await c.evaluateJavascript(source: setTicket(ticket));
      if (push.synced && mounted && version == seq) {
        ticketRefresh = Timer(
          Duration(minutes: ticket == null ? 2 : 40),
          updateTicket,
        );
      }
    } catch (_) {
      /* A navigation can dispose the document before evaluation. */
    }
  }

  Future<bool> locationPermission() async {
    if (locationBusy) return false;
    locationBusy = true;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (await confirm(
          'Định vị đang tắt',
          'Hãy bật dịch vụ vị trí của điện thoại rồi bấm lại Điểm đón.',
          'Mở cài đặt',
        )) {
          if (Platform.isIOS) {
            await Geolocator.openAppSettings();
          } else {
            await Geolocator.openLocationSettings();
          }
        }
        return false;
      }
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      if (p == LocationPermission.deniedForever) {
        if (await confirm(
          'Chưa có quyền định vị',
          'Cho phép ABC Trips truy cập vị trí trong khi dùng ứng dụng. Bạn cũng có thể tự nhập điểm đón.',
          'Mở cài đặt',
        )) {
          await Geolocator.openAppSettings();
        }
        return false;
      }
      if (p != LocationPermission.whileInUse &&
          p != LocationPermission.always) {
        notice('Bạn có thể nhập địa chỉ điểm đón bằng tay.');
        return false;
      }
      return true;
    } catch (_) {
      notice('Không kiểm tra được dịch vụ định vị.');
      return false;
    } finally {
      locationBusy = false;
    }
  }

  Future<bool> fill(String value) async {
    final c = web;
    if (c == null || !trusted(await c.getUrl())) return false;
    return await c.evaluateJavascript(source: fillPickup(value)) == true;
  }

  Future<void> locate() async {
    if (finding) return;
    setState(() => finding = true);
    try {
      if (!await locationPermission()) return;
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 18),
        ),
      );
      final value =
          '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}';
      if (!await confirm(
        'Dùng vị trí làm điểm đón?',
        'Tọa độ $value\nSai số ước tính ${p.accuracy.round()} m.\n\nỨng dụng sẽ điền tọa độ vào trang abc.vn. Kiểm tra và chỉnh lại điểm đón trước khi gửi.',
        'Điền vị trí',
      )) {
        return;
      }
      if (await fill(value)) {
        notice('Đã điền điểm đón. Bạn hãy kiểm tra trước khi đặt xe.');
      } else if (await confirm(
        'Mở biểu mẫu đặt xe?',
        'Trang này chưa có ô điểm đón. Quay về trang đặt xe có thể làm mất nội dung đang nhập.',
        'Về đặt xe',
      )) {
        pendingPickup = value;
        await go(Uri.parse(home));
      }
    } on TimeoutException {
      notice(
        'Chưa xác định được vị trí. Hãy thử ngoài trời hoặc nhập địa chỉ.',
      );
    } catch (_) {
      notice('Không lấy được vị trí. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => finding = false);
    }
  }

  Future<void> loaded(InAppWebViewController c, WebUri? uri) async {
    if (!mounted) return;
    setState(() {
      first = false;
      progress = 100;
    });
    if (!trusted(uri) || failed) return;
    if (pendingPickup != null && uri!.path == '/taxi.html') {
      final v = pendingPickup!;
      pendingPickup = null;
      try {
        if (!await fill(v)) {
          notice('Chưa tìm thấy ô điểm đón. Hãy nhập địa chỉ.');
        }
      } catch (_) {
        notice('Hãy nhập lại điểm đón.');
      }
    }
    unawaited(updateTicket());
  }

  void offline() {
    if (mounted) {
      setState(() {
        failed = true;
        first = false;
        progress = 100;
      });
    }
  }

  Future<void> back() async {
    if (web != null && await web!.canGoBack()) {
      await web!.goBack();
      return;
    }
    if (Platform.isAndroid &&
        await confirm(
          'Thoát ABC Trips?',
          'Các thông tin chưa gửi có thể bị mất.',
          'Thoát',
        )) {
      await SystemNavigator.pop();
    }
  }

  Future<void> alerts() => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => ListenableBuilder(
      listenable: push,
      builder: (context, _) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Thông báo ABC Trips',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: navy,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                tripApi
                    ? 'Nhận tin dịch vụ và cập nhật từng chuyến. Mã nhận tin được đồng bộ với máy chủ ABC Trips.'
                    : 'Nhận thông báo dịch vụ chung qua Firebase. Bạn có thể hủy đăng ký ở đây.',
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xffedf3fb),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(push.status, style: const TextStyle(color: navy)),
              ),
              if (push.busy) const LinearProgressIndicator(),
              if (enablePush) ...[
                const SizedBox(height: 14),
                FilledButton.icon(
                  icon: const Icon(Icons.notifications_active_outlined),
                  onPressed: push.busy ? null : () => push.register(),
                  label: Text(push.optIn ? 'Đồng bộ lại' : 'Bật thông báo'),
                ),
                if (push.optIn && push.topicReady)
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: push.receivesTests,
                    onChanged: push.busy ? null : push.changeTests,
                    title: const Text('Nhận tin thử từ quản trị viên'),
                    subtitle: const Text('Chỉ bật trên máy kiểm tra.'),
                  ),
                if (push.optIn)
                  TextButton(
                    onPressed: push.busy ? null : push.stop,
                    child: const Text('Tắt và hủy đăng ký'),
                  ),
              ],
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: push.localReady && !push.busy
                    ? push.localTest
                    : null,
                child: const Text('Thử thông báo trên máy'),
              ),
              TextButton(
                onPressed: Geolocator.openAppSettings,
                child: const Text('Cài đặt ứng dụng'),
              ),
              if (push.id != null && push.optIn)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mã thiết bị để thử API'),
                  subtitle: SelectableText(push.id!),
                  trailing: IconButton(
                    tooltip: 'Sao chép mã',
                    icon: const Icon(Icons.copy),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: push.id!));
                      notice('Đã sao chép mã thiết bị.');
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
  Widget tool(
    IconData icon,
    String label,
    VoidCallback action, {
    bool busy = false,
    bool dot = false,
  }) => Expanded(
    child: InkWell(
      onTap: action,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            busy
                ? const SizedBox.square(
                    dimension: 23,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Badge(
                    isLabelVisible: dot,
                    backgroundColor: red,
                    child: Icon(icon, size: 23, color: navy),
                  ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: navy,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (started) Offstage(offstage: restricted, child: mainView()),
      if (restricted && checking)
        const Material(
          color: Colors.white,
          child: Center(child: CircularProgressIndicator()),
        ),
      if (restricted && !checking)
        AccessScreen(
          access: access,
          strict: requireBoth,
          busy: asking,
          onLocation: () => requestOne(true),
          onAlerts: () => requestOne(false),
          onCheck: recheck,
          onSkip: proceed,
        ),
    ],
  );
  Widget mainView() => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) unawaited(back());
    },
    child: Scaffold(
      bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : Material(
              elevation: 10,
              color: Colors.white,
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    tool(
                      Icons.local_taxi_rounded,
                      'Đặt xe',
                      () => go(Uri.parse(home)),
                    ),
                    tool(
                      Icons.my_location_rounded,
                      'Điểm đón',
                      locate,
                      busy: finding,
                    ),
                    ListenableBuilder(
                      listenable: push,
                      builder: (_, child) => tool(
                        Icons.notifications_none_rounded,
                        'Thông báo',
                        alerts,
                        dot: push.synced,
                      ),
                    ),
                    tool(
                      Icons.call_outlined,
                      'Gọi xe',
                      () => launch(Uri.parse('tel:0357339779')),
                    ),
                  ],
                ),
              ),
            ),
      body: SafeArea(
        bottom: false,
        child: Stack(
          fit: StackFit.expand,
          children: [
            InAppWebView(
              key: _webKey,
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                domStorageEnabled: true,
                databaseEnabled: true,
                geolocationEnabled: true,
                useShouldOverrideUrlLoading: true,
                allowsBackForwardNavigationGestures: true,
                allowsInlineMediaPlayback: true,
                mediaPlaybackRequiresUserGesture: true,
                sharedCookiesEnabled: true,
                thirdPartyCookiesEnabled: true,
                javaScriptCanOpenWindowsAutomatically: true,
                supportMultipleWindows: true,
                allowFileAccess: false,
                allowContentAccess: false,
                allowFileAccessFromFileURLs: false,
                allowUniversalAccessFromFileURLs: false,
                transparentBackground: false,
                incognito: false,
                useOnDownloadStart: true,
              ),
              onWebViewCreated: (c) {
                web = c;
                unawaited(go(target));
              },
              shouldOverrideUrlLoading: route,
              onCreateWindow: (c, a) async {
                final u = a.request.url;
                if (u == null || u.toString() == 'about:blank') return false;
                if (trusted(u)) {
                  await go(u);
                } else {
                  await launch(u);
                }
                return false;
              },
              onDownloadStartRequest: (c, d) async {
                if (d.url.scheme == 'https') await launch(d.url);
              },
              onGeolocationPermissionsShowPrompt: (c, origin) async {
                final allow =
                    trusted(Uri.tryParse(origin)) &&
                    trusted(await c.getUrl()) &&
                    await locationPermission();
                return GeolocationPermissionShowPromptResponse(
                  origin: origin,
                  allow: allow,
                  retain: false,
                );
              },
              onLoadStart: (c, u) {
                if (trusted(u) && u?.path == '/dang-nhap-dich-vu-taxi.html') {
                  unawaited(recheck());
                }
                seq++;
                ticketRefresh?.cancel();
                if (mounted) {
                  setState(() {
                    failed = false;
                    progress = 1;
                  });
                }
              },
              onLoadStop: loaded,
              onProgressChanged: (c, p) {
                if (mounted) setState(() => progress = p);
              },
              onReceivedError: (c, r, e) {
                if (r.isForMainFrame == true &&
                    e.type != WebResourceErrorType.CANCELLED) {
                  offline();
                }
              },
              onReceivedHttpError: (c, r, res) {
                if (r.isForMainFrame == true && (res.statusCode ?? 0) >= 500) {
                  offline();
                }
              },
            ),
            if (first || failed)
              ColoredBox(
                color: Colors.white,
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/abc-trips.png',
                          width: 218,
                          height: 218,
                        ),
                        if (first)
                          const SizedBox(
                            width: 144,
                            child: LinearProgressIndicator(color: red),
                          )
                        else ...[
                          const Text(
                            'Chưa tải được trang đặt xe',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: navy,
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => go(target),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Thử lại'),
                          ),
                          TextButton(
                            onPressed: () =>
                                launch(Uri.parse('tel:0357339779')),
                            child: const Text('Gọi 0357 339 779'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            if (!first && !failed && progress < 100)
              Align(
                alignment: Alignment.topCenter,
                child: LinearProgressIndicator(
                  minHeight: 3,
                  value: progress / 100,
                  color: red,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
