import 'dart:async';
import 'dart:convert';
import 'dart:io';

const _defaultPort = 8788;
const _originHeader = 'origin';
const _dnsCacheTtl = Duration(minutes: 5);
const _allowedHosts = <String>{
  'push2.eastmoney.com',
  '76.push2.eastmoney.com',
  'push2his.eastmoney.com',
  '91.push2his.eastmoney.com',
  'emdatah5.eastmoney.com',
  'emappdata.eastmoney.com',
  'api.fund.eastmoney.com',
  'fundsuggest.eastmoney.com',
  'fundmobapi.eastmoney.com',
  'fundf10.eastmoney.com',
  'query.sse.com.cn',
  'www.szse.cn',
};

final Map<String, _ResolvedHost> _resolvedHosts = <String, _ResolvedHost>{};

class _ResolvedHost {
  const _ResolvedHost(this.ip, this.resolvedAt);

  final String ip;
  final DateTime resolvedAt;
}

Future<void> main() async {
  final port =
      int.tryParse(Platform.environment['EASTMONEY_PROXY_PORT'] ?? '') ??
      _defaultPort;
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln('EastMoney proxy listening on http://127.0.0.1:$port');

  await for (final request in server) {
    unawaited(_handleRequest(request));
  }
}

Future<void> _handleRequest(HttpRequest request) async {
  _setCorsHeaders(request.response, request.headers.value(_originHeader));

  if (request.method == 'OPTIONS') {
    request.response.statusCode = HttpStatus.noContent;
    await request.response.close();
    return;
  }

  if (request.uri.path != '/eastmoney' ||
      (request.method != 'GET' && request.method != 'POST')) {
    request.response.statusCode = HttpStatus.notFound;
    request.response.write('Use /eastmoney?url=<encoded-eastmoney-url>.');
    await request.response.close();
    return;
  }

  final targetText = request.uri.queryParameters['url'] ?? '';
  final target = Uri.tryParse(targetText);
  if (!isSupportedEastMoneyProxyTarget(target)) {
    request.response.statusCode = HttpStatus.badRequest;
    request.response.write('Unsupported EastMoney URL.');
    await request.response.close();
    return;
  }
  final targetUri = target!;
  final requestBody = request.method == 'POST'
      ? await utf8.decoder.bind(request).join()
      : null;

  Object? lastError;
  try {
    for (var attempt = 0; attempt < _proxyAttemptCount(targetUri); attempt++) {
      final client = _eastMoneyHttpClient();
      try {
        final upstreamRequest = request.method == 'POST'
            ? await client.postUrl(targetUri)
            : await client.getUrl(targetUri);
        upstreamRequest.headers
          ..set(HttpHeaders.userAgentHeader, _eastMoneyUserAgent)
          ..set(HttpHeaders.acceptHeader, _acceptHeaderFor(targetUri))
          ..set(HttpHeaders.refererHeader, _refererHeaderFor(targetUri));
        final origin = _originHeaderFor(targetUri);
        if (origin.isNotEmpty) {
          upstreamRequest.headers.set('Origin', origin);
        }
        if (request.method == 'POST') {
          upstreamRequest.headers.contentType = ContentType.json;
          upstreamRequest.write(requestBody ?? '');
        }

        final upstreamResponse = await upstreamRequest.close();
        request.response.statusCode = upstreamResponse.statusCode;
        request.response.headers.contentType = _contentTypeFor(targetUri);
        await request.response.addStream(upstreamResponse);
        return;
      } catch (error) {
        lastError = error;
        if (!_shouldRetryProxyError(error) ||
            attempt >= _proxyAttemptCount(targetUri) - 1) {
          rethrow;
        }
        await Future<void>.delayed(Duration(milliseconds: 180 * (attempt + 1)));
      } finally {
        client.close(force: true);
      }
    }
  } catch (error) {
    if (_shouldReturnEmptyJsonFallback(targetUri, error)) {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.json;
      request.response.write(_emptyJsonFallbackBody(targetUri, error));
      return;
    }
    request.response.statusCode = HttpStatus.badGateway;
    request.response.headers.contentType = ContentType.json;
    request.response.write(
      jsonEncode(<String, Object>{
        'error': 'eastmoney_proxy_failed',
        'message': (lastError ?? error).toString(),
      }),
    );
  } finally {
    await request.response.close();
  }
}

bool isSupportedEastMoneyProxyTarget(Uri? target) {
  return target != null &&
      target.scheme == 'https' &&
      _allowedHosts.contains(target.host);
}

int _proxyAttemptCount(Uri target) {
  return target.host == 'www.szse.cn' ? 2 : 1;
}

bool _shouldRetryProxyError(Object error) {
  final message = error.toString();
  return message.contains('Connection closed before full header') ||
      message.contains('Connection reset') ||
      message.contains('response ended prematurely') ||
      message.contains('ended prematurely') ||
      message.contains('ResponseEnded') ||
      message.contains('Empty reply') ||
      message.contains('HandshakeException');
}

bool _shouldReturnEmptyJsonFallback(Uri target, Object error) {
  return target.host == 'www.szse.cn' &&
      target.path == '/api/report/ShowReport/data' &&
      _shouldRetryProxyError(error);
}

String _emptyJsonFallbackBody(Uri target, Object error) {
  if (target.host == 'www.szse.cn' &&
      target.path == '/api/report/ShowReport/data') {
    return jsonEncode(<Map<String, Object>>[
      <String, Object>{
        'data': <Object>[],
        'error': 'szse_upstream_unavailable',
        'message': error.toString(),
      },
    ]);
  }
  return jsonEncode(<String, Object>{
    'error': 'upstream_unavailable',
    'message': error.toString(),
  });
}

HttpClient _eastMoneyHttpClient() {
  final client = HttpClient();
  client.findProxy = (_) => 'DIRECT';
  client.connectionTimeout = const Duration(seconds: 10);
  client.connectionFactory =
      (Uri uri, String? proxyHost, int? proxyPort) async {
        if (proxyHost != null || proxyPort != null || uri.scheme != 'https') {
          final host = proxyHost ?? uri.host;
          final port = proxyPort ?? uri.port;
          return ConnectionTask.fromSocket(
            Socket.connect(host, port, timeout: const Duration(seconds: 10)),
            () {},
          );
        }
        if (!_requiresPublicDns(uri.host)) {
          return ConnectionTask.fromSocket(
            SecureSocket.connect(
              uri.host,
              uri.port,
              timeout: const Duration(seconds: 10),
              supportedProtocols: const <String>['http/1.1'],
            ),
            () {},
          );
        }
        final ip = await _resolvePublicIp(uri.host);
        Future<Socket> connect() async {
          final raw = await Socket.connect(
            ip,
            uri.port,
            timeout: const Duration(seconds: 10),
          );
          return SecureSocket.secure(
            raw,
            host: uri.host,
            supportedProtocols: const <String>['http/1.1'],
          );
        }

        return ConnectionTask.fromSocket(connect(), () {});
      };
  return client;
}

bool _requiresPublicDns(String host) {
  return host.endsWith('eastmoney.com');
}

Future<String> _resolvePublicIp(String host) async {
  final cached = _resolvedHosts[host];
  final now = DateTime.now();
  if (cached != null && now.difference(cached.resolvedAt) < _dnsCacheTtl) {
    return cached.ip;
  }

  for (final endpoint in <Uri>[
    Uri.https('dns.google', '/resolve', <String, String>{
      'name': host,
      'type': 'A',
    }),
    Uri.https('cloudflare-dns.com', '/dns-query', <String, String>{
      'name': host,
      'type': 'A',
    }),
  ]) {
    try {
      final client = HttpClient();
      try {
        final request = await client.getUrl(endpoint);
        request.headers
          ..set(HttpHeaders.acceptHeader, 'application/dns-json')
          ..set(HttpHeaders.userAgentHeader, _eastMoneyUserAgent);
        final response = await request.close().timeout(
          const Duration(seconds: 8),
        );
        if (response.statusCode < 200 || response.statusCode >= 300) {
          continue;
        }
        final body = await utf8.decodeStream(response);
        final ip = _publicIpFromDnsJson(body);
        if (ip != null) {
          _resolvedHosts[host] = _ResolvedHost(ip, now);
          return ip;
        }
      } finally {
        client.close(force: true);
      }
    } catch (_) {
      continue;
    }
  }

  final systemAddresses = await InternetAddress.lookup(
    host,
    type: InternetAddressType.IPv4,
  );
  final address = systemAddresses
      .map((entry) => entry.address)
      .firstWhere(_isPublicIpv4, orElse: () => systemAddresses.first.address);
  _resolvedHosts[host] = _ResolvedHost(address, now);
  return address;
}

String? _publicIpFromDnsJson(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! Map) {
    return null;
  }
  final answers = decoded['Answer'];
  if (answers is! List) {
    return null;
  }
  for (final answer in answers) {
    if (answer is! Map) {
      continue;
    }
    if (answer['type'] != 1) {
      continue;
    }
    final ip = answer['data']?.toString();
    if (ip != null && _isPublicIpv4(ip)) {
      return ip;
    }
  }
  return null;
}

bool _isPublicIpv4(String ip) {
  final parts = ip.split('.').map(int.tryParse).toList();
  if (parts.length != 4 || parts.any((part) => part == null)) {
    return false;
  }
  final first = parts[0]!;
  final second = parts[1]!;
  if (first == 10 || first == 127 || first == 0) {
    return false;
  }
  if (first == 172 && second >= 16 && second <= 31) {
    return false;
  }
  if (first == 192 && second == 168) {
    return false;
  }
  if (first == 28) {
    return false;
  }
  return first > 0 && first < 224;
}

void _setCorsHeaders(HttpResponse response, String? origin) {
  response.headers
    ..set(HttpHeaders.accessControlAllowOriginHeader, origin ?? '*')
    ..set(HttpHeaders.accessControlAllowMethodsHeader, 'GET, POST, OPTIONS')
    ..set(HttpHeaders.accessControlAllowHeadersHeader, 'accept, content-type')
    ..set(HttpHeaders.accessControlMaxAgeHeader, '86400');
}

String _acceptHeaderFor(Uri target) {
  if (target.host == 'emdatah5.eastmoney.com' ||
      target.host == 'emappdata.eastmoney.com' ||
      target.host == 'api.fund.eastmoney.com' ||
      target.host == 'fundsuggest.eastmoney.com' ||
      target.host == 'fundmobapi.eastmoney.com' ||
      target.host == 'query.sse.com.cn' ||
      target.host == 'www.szse.cn') {
    return 'application/json,text/plain,*/*';
  }
  return '*/*';
}

String _refererHeaderFor(Uri target) {
  if (target.host == 'emdatah5.eastmoney.com') {
    return 'https://emdatah5.eastmoney.com/dc/zjlx/block';
  }
  if (target.host == 'emappdata.eastmoney.com') {
    return 'https://guba.eastmoney.com/rank/';
  }
  if (target.host == 'api.fund.eastmoney.com') {
    return 'https://fundf10.eastmoney.com/';
  }
  if (target.host == 'fundsuggest.eastmoney.com' ||
      target.host == 'fundmobapi.eastmoney.com') {
    return 'https://fund.eastmoney.com/';
  }
  if (target.host == 'query.sse.com.cn') {
    return 'https://www.sse.com.cn/market/funddata/volumn/etfvolumn/';
  }
  if (target.host == 'www.szse.cn') {
    return 'https://www.szse.cn/market/fund/volume/etf/index.html';
  }
  return 'https://quote.eastmoney.com/';
}

String _originHeaderFor(Uri target) {
  if (target.host == 'emappdata.eastmoney.com') {
    return 'https://guba.eastmoney.com';
  }
  if (target.host == 'emdatah5.eastmoney.com') {
    return 'https://emdatah5.eastmoney.com';
  }
  return '';
}

ContentType _contentTypeFor(Uri target) {
  if (target.host == 'emdatah5.eastmoney.com' ||
      target.host == 'emappdata.eastmoney.com' ||
      target.host == 'api.fund.eastmoney.com' ||
      target.host == 'fundsuggest.eastmoney.com' ||
      target.host == 'fundmobapi.eastmoney.com' ||
      target.host == 'query.sse.com.cn' ||
      target.host == 'www.szse.cn') {
    return ContentType.json;
  }
  return ContentType('application', 'javascript', charset: 'utf-8');
}

const _eastMoneyUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
    'AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/124.0 Safari/537.36';
