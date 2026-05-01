Future<Map<String, dynamic>> eastMoneyLoadJsonp(
  Uri uri, {
  required String callbackName,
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
