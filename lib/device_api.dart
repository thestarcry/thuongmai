import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'links.dart';

class DeviceApi {
  final _store = const FlutterSecureStorage();
  final _rand = Random.secure();
  String? id;
  String? _secret;
  String _hex(int n) => List.generate(
    n,
    (_) => _rand.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  Future<void> load() async {
    final old = await _store.read(key: 'abc.device');
    final pair = (old ?? '').split(':');
    if (pair.length != 2 || pair.first.length != 32 || pair.last.length != 64) {
      final key = _hex(32), device = _hex(16);
      await _store.write(key: 'abc.device', value: '$device:$key');
      id = device;
      _secret = key;
    } else {
      id = pair.first;
      _secret = pair.last;
    }
  }

  Future<bool> testsEnabled() async =>
      await _store.read(key: 'abc.test') == 'yes';
  Future<void> testConsent(bool value) =>
      _store.write(key: 'abc.test', value: value ? 'yes' : 'no');
  Future<bool> enabled() async => await _store.read(key: 'abc.push') == 'yes';
  Future<void> consent(bool value) =>
      _store.write(key: 'abc.push', value: value ? 'yes' : 'no');
  Future<Map<String, dynamic>> _request(
    String method, [
    Map<String, String>? body,
    String path = '',
  ]) async {
    final root = Uri.parse(apiRoot);
    if (root.scheme != 'https' ||
        root.host.isEmpty ||
        root.userInfo.isNotEmpty ||
        root.hasQuery ||
        root.hasFragment ||
        id == null ||
        _secret == null) {
      throw const FormatException('API_ROOT');
    }
    final client = http.Client();
    try {
      final req = http.Request(method, Uri.parse('$apiRoot/devices/$id$path'))
        ..followRedirects = false;
      req.headers.addAll({
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_secret',
      });
      if (body != null) req.body = jsonEncode(body);
      final res = await client
          .send(req)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 12));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw HttpException('HTTP ${res.statusCode}');
      }
      return jsonDecode(res.body) as Map<String, dynamic>;
    } finally {
      client.close();
    }
  }

  Future<void> sync(String fcm) async {
    final r = await _request('PUT', {
      'token': fcm,
      'platform': Platform.isIOS ? 'ios' : 'android',
    });
    if (r['deviceId'] != id) throw const FormatException('device');
  }

  Future<String> ticket() async {
    final t = (await _request('POST', {}, '/ticket'))['ticket'];
    if (t is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(t)) {
      throw const FormatException('ticket');
    }
    return t;
  }

  Future<void> remove() async {
    await _request('DELETE');
  }
}
