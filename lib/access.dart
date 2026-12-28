import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

const storeBuild = bool.fromEnvironment('ABC_STORE');
bool mandatory({required bool store, required bool requested}) =>
    requested && !store;
bool get requireBoth => mandatory(
  store: storeBuild,
  requested: const bool.hasEnvironment('ABC_REQUIRE_BOTH')
      ? const bool.fromEnvironment('ABC_REQUIRE_BOTH')
      : Platform.isAndroid,
);

class AccessState {
  const AccessState({
    this.service = false,
    this.location = false,
    this.notifications = false,
  });
  final bool service, location, notifications;
  bool get gps => service && location;
  bool get ready => gps && notifications;
  bool allow({required bool strict, required bool skip}) =>
      ready || (!strict && skip);
  static Future<AccessState> read(Future<bool> Function() check) async {
    bool service = false, location = false, alerts = false;
    try {
      service = await Geolocator.isLocationServiceEnabled();
      final p = await Geolocator.checkPermission();
      location =
          p == LocationPermission.always || p == LocationPermission.whileInUse;
    } catch (_) {}
    try {
      alerts = await check();
    } catch (_) {}
    return AccessState(
      service: service,
      location: location,
      notifications: alerts,
    );
  }
}

class AccessScreen extends StatelessWidget {
  const AccessScreen({
    super.key,
    required this.access,
    required this.strict,
    required this.busy,
    required this.onLocation,
    required this.onAlerts,
    required this.onCheck,
    required this.onSkip,
  });
  final AccessState access;
  final bool strict, busy;
  final VoidCallback onLocation, onAlerts, onCheck, onSkip;
  @override
  Widget build(BuildContext context) {
    const ink = Color(0xff102d53);
    Widget row(
      IconData icon,
      String title,
      String text,
      bool ok,
      VoidCallback action,
    ) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xffdae4ef)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: ink),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                    color: ink,
                  ),
                ),
              ),
              if (ok)
                const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xff007959),
                  semanticLabel: 'Đã bật',
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              height: 1.42,
              color: Color(0xff41536b),
            ),
          ),
          if (!ok)
            Padding(
              padding: const EdgeInsets.only(top: 11),
              child: FilledButton(
                onPressed: busy ? null : action,
                child: Text('Bật ${title.toLowerCase()}'),
              ),
            ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: const Color(0xfff3f7fb),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(19),
                      child: Image.asset(
                        'assets/abc-trips.png',
                        fit: BoxFit.cover,
                        width: 142,
                        height: 67,
                        semanticLabel: 'ABC Trips',
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Chuẩn bị cho chuyến đi',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 23,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    strict
                        ? 'Bản nội bộ cần cả định vị và thông báo. Ứng dụng sẽ mở khi hai mục đều đã bật.'
                        : 'Bạn có thể nhập điểm đón bằng tay và thay đổi quyền bất cứ lúc nào.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xff41536b),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  row(
                    Icons.my_location_rounded,
                    'Định vị',
                    !access.service
                        ? 'Dịch vụ vị trí đang tắt. Bật vị trí của điện thoại rồi cho phép khi dùng ứng dụng.'
                        : 'Lấy tọa độ khi bạn chọn Điểm đón. Bạn xác nhận trước khi điền vào biểu mẫu.',
                    access.gps,
                    onLocation,
                  ),
                  row(
                    Icons.notifications_none_rounded,
                    'Thông báo',
                    'Nhận tin dịch vụ từ ABC Trips. Khi đăng ký, Firebase tạo mã nhận tin cho máy này.',
                    access.notifications,
                    onAlerts,
                  ),
                  if (busy) const LinearProgressIndicator(),
                  Wrap(
                    alignment: WrapAlignment.spaceEvenly,
                    children: [
                      TextButton(
                        onPressed: busy ? null : onCheck,
                        child: const Text('Kiểm tra lại'),
                      ),
                      TextButton(
                        onPressed: busy ? null : Geolocator.openAppSettings,
                        child: const Text('Mở cài đặt'),
                      ),
                    ],
                  ),
                  if (!strict)
                    OutlinedButton(
                      onPressed: onSkip,
                      child: const Text('Tiếp tục đặt xe'),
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
