import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:trips/links.dart';
import 'package:trips/bridge.dart';

void main() {
  test('Giữ nguyên mã và fragment trên URL của ABC', () {
    const link = 'https://abc.vn/taxi.html?trip=abc-12#don';
    expect(safePush(link).toString(), link);
    expect(
      incoming(Uri.parse('https://abc.vn/dich-vu-taxi/di-tinh.html')),
      isTrue,
    );
  });
  test('Không chuyển hướng thông báo sang trang ngoài', () {
    for (final s in [
      'http://abc.vn/taxi.html',
      'https://abc.vn.example.org/taxi.html',
      'https://abc.vn@outside.com/taxi.html',
      'javascript:alert(1)',
      'https://abc.vn:8443/taxi.html',
      'https://abc.vn/admin',
      'https://abc.vn/taxi.html.evil',
      'https://abc.vn/tin-tuc-taxi/a%2fb.html',
    ]) {
      expect(safePush(s), isNull, reason: s);
    }
  });
  test('Android, iOS và Flutter dùng cùng trang', () {
    final paths =
        jsonDecode(
              File(
                'website/.well-known/apple-app-site-association',
              ).readAsStringSync(),
            )['applinks']['details'][0]['components']
            as List;
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    for (final p in supportedPages) {
      expect(paths.any((e) => e['/'] == p), isTrue);
      expect(manifest, contains('android:path="$p"'));
    }
  });
  test('JS chỉ điền điểm đón, không tự gửi biểu mẫu', () {
    expect(fillPickup('10.123, 106.456'), contains('diemdon_taxi'));
    expect(fillPickup('x'), isNot(contains('.submit(')));
    expect(setTicket('a'), contains('lienhe_taxi.php'));
    expect(setTicket('a'), isNot(contains('Authorization')));
  });
}
