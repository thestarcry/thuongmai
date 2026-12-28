const tripApi = bool.fromEnvironment('ABC_TRIP_API');
const broadcastTopic = 'abc_trips_public_v1';
const testTopic = 'abc_trips_test_v1';
const home = 'https://abc.vn/taxi.html';
const apiRoot = String.fromEnvironment(
  'API_ROOT',
  defaultValue: 'https://abc.vn/abc-trips-api/v1',
);
const enablePush = bool.fromEnvironment('ABC_PUSH');
const supportedPages = {
  '/taxi.html',
  '/dat-xe-taxi.html',
  '/dang-nhap-dich-vu-taxi.html',
  '/dang-ky-dich-vu-taxi.html',
  '/lien-he-taxi.html',
  '/bang-gia-taxi.html',
  '/dich-vu-taxi.html',
  '/tin-tuc-taxi.html',
  '/gioi-thieu-taxi.html',
  '/dich-vu-taxi-di-tinh.html',
  '/danh-sach-xe-taxi.html',
  '/danh-sach-tai-xe-taxi.html',
  '/doi-ngu-taxi.html',
  '/doi-tac-taxi.html',
  '/cau-hoi-thuong-gap-taxi.html',
  '/danh-gia-khach-hang-taxi.html',
};
bool trusted(Uri? url) =>
    url != null &&
    url.scheme == 'https' &&
    url.host == 'abc.vn' &&
    url.userInfo.isEmpty &&
    url.port == 443;
bool incoming(Uri? url) {
  if (!trusted(url) || url == null || url.toString().length > 2048) {
    return false;
  }
  if (supportedPages.contains(url.path)) return true;
  return RegExp(
    r'^/(tin-tuc-taxi|dich-vu-taxi)/[a-zA-Z0-9_-]+\.html$',
  ).hasMatch(url.path);
}

Uri? safePush(String? value) {
  final uri = Uri.tryParse(value ?? '');
  return incoming(uri) ? uri : null;
}

bool external(Uri url) => [
  'tel',
  'sms',
  'mailto',
  'geo',
  'https',
  'maps',
  'zalo',
].contains(url.scheme);
