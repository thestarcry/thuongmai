import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trips/access.dart';
import 'package:trips/links.dart';

void main() {
  test(
    'Bản cửa hàng luôn cho phép lựa chọn, kể cả khi ghép nhầm cờ bắt buộc',
    () {
      expect(mandatory(store: true, requested: true), isFalse);
      expect(mandatory(store: false, requested: true), isTrue);
    },
  );
  test('Cả 8 trạng thái dịch vụ, định vị, thông báo đều kiểm tra riêng', () {
    for (var i = 0; i < 8; i++) {
      final a = AccessState(
        service: i & 1 != 0,
        location: i & 2 != 0,
        notifications: i & 4 != 0,
      );
      expect(a.allow(strict: true, skip: true), i == 7);
      expect(a.allow(strict: false, skip: true), isTrue);
      expect(a.allow(strict: false, skip: false), i == 7);
    }
  });
  test('URL chạm thông báo hợp lệ và tách biệt nhóm thử', () {
    expect(
      safePush('https://abc.vn/dat-xe-taxi.html')?.path,
      '/dat-xe-taxi.html',
    );
    expect(broadcastTopic, isNot(testTopic));
  });
  for (final strict in [true, false]) {
    testWidgets('Trang quyền trên màn hình nhỏ • bắt buộc = $strict', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      int requests = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: AccessScreen(
            access: const AccessState(service: true),
            strict: strict,
            busy: false,
            onLocation: () => requests++,
            onAlerts: () => requests++,
            onSkip: () {},
            onCheck: () {},
          ),
        ),
      );
      expect(
        find.text('Tiếp tục đặt xe'),
        strict ? findsNothing : findsOneWidget,
      );
      await tester.tap(find.text('Bật định vị'));
      await tester.tap(find.text('Bật thông báo'));
      expect(requests, 2);
      expect(tester.takeException(), isNull);
    });
  }
}
