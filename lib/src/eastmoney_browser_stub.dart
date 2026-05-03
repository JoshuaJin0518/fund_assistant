Future<Map<String, dynamic>> eastMoneyLoadJsonp(
  Uri uri, {
  required String callbackName,
  Duration timeout = const Duration(seconds: 15),
}) {
  throw UnsupportedError('Eastmoney browser bridge is only available on web.');
}

Future<Map<String, dynamic>> eastMoneyFetchJsonp(
  Uri uri, {
  required String callbackName,
  Duration timeout = const Duration(seconds: 15),
}) {
  throw UnsupportedError('Eastmoney browser bridge is only available on web.');
}

Future<Map<String, dynamic>> eastMoneyFetchJson(
  Uri uri, {
  Duration timeout = const Duration(seconds: 15),
}) {
  throw UnsupportedError('Eastmoney browser bridge is only available on web.');
}

Future<dynamic> eastMoneyFetchJsonValue(
  Uri uri, {
  Duration timeout = const Duration(seconds: 15),
}) {
  throw UnsupportedError('Eastmoney browser bridge is only available on web.');
}

Future<Map<String, dynamic>> eastMoneyPostJson(
  Uri uri, {
  required Map<String, dynamic> body,
  Duration timeout = const Duration(seconds: 15),
}) {
  throw UnsupportedError('Eastmoney browser bridge is only available on web.');
}

Future<Map<String, dynamic>> eastMoneyLoadGlobals(
  Uri uri,
  List<String> globalNames, {
  Duration timeout = const Duration(seconds: 15),
}) {
  throw UnsupportedError('Eastmoney browser bridge is only available on web.');
}
