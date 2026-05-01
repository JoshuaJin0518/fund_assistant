import 'dart:async';
import 'dart:convert';
import 'dart:io';

const _defaultPort = 8787;
const _defaultUpstream = 'https://vip.auto-code.net';
const _originHeader = 'origin';

Future<void> main() async {
  final upstream = Uri.parse(
    Platform.environment['LLM_UPSTREAM']?.trim().isNotEmpty == true
        ? Platform.environment['LLM_UPSTREAM']!.trim()
        : _defaultUpstream,
  ).replace(path: '');
  final port =
      int.tryParse(Platform.environment['LLM_PROXY_PORT'] ?? '') ??
      _defaultPort;

  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln('LLM proxy listening on http://127.0.0.1:$port');
  stdout.writeln('Forwarding to ${upstream.origin}');
  stdout.writeln('Set app Base URL to http://127.0.0.1:$port/v1');

  await for (final request in server) {
    unawaited(_handleRequest(request, upstream));
  }
}

Future<void> _handleRequest(HttpRequest request, Uri upstream) async {
  _setCorsHeaders(request.response, request.headers.value(_originHeader));

  if (request.method == 'OPTIONS') {
    request.response.statusCode = HttpStatus.noContent;
    await request.response.close();
    return;
  }

  if (request.method != 'POST') {
    request.response.statusCode = HttpStatus.methodNotAllowed;
    request.response.write('Only POST is supported.');
    await request.response.close();
    return;
  }

  final target = upstream.replace(
    path: _joinPaths(upstream.path, request.uri.path),
    query: request.uri.query,
  );

  final body = await utf8.decoder.bind(request).join();
  final client = HttpClient();
  try {
    final upstreamRequest = await client.postUrl(target);
    _copyHeader(request, upstreamRequest, HttpHeaders.authorizationHeader);
    _copyHeader(request, upstreamRequest, HttpHeaders.acceptHeader);
    upstreamRequest.headers.contentType = ContentType.json;
    upstreamRequest.write(body);

    final upstreamResponse = await upstreamRequest.close();
    request.response.statusCode = upstreamResponse.statusCode;
    _copyResponseHeader(
      upstreamResponse,
      request.response,
      HttpHeaders.contentTypeHeader,
    );
    await request.response.addStream(upstreamResponse);
  } catch (error) {
    request.response.statusCode = HttpStatus.badGateway;
    request.response.headers.contentType = ContentType.json;
    request.response.write(
      jsonEncode(<String, Object>{
        'error': 'proxy_failed',
        'message': error.toString(),
      }),
    );
  } finally {
    client.close(force: true);
    await request.response.close();
  }
}

void _setCorsHeaders(HttpResponse response, String? origin) {
  response.headers
    ..set(HttpHeaders.accessControlAllowOriginHeader, origin ?? '*')
    ..set(HttpHeaders.accessControlAllowMethodsHeader, 'POST, OPTIONS')
    ..set(
      HttpHeaders.accessControlAllowHeadersHeader,
      'authorization, content-type, accept',
    )
    ..set(HttpHeaders.accessControlMaxAgeHeader, '86400');
}

void _copyHeader(HttpRequest source, HttpClientRequest target, String name) {
  final value = source.headers.value(name);
  if (value == null || value.trim().isEmpty) {
    return;
  }
  target.headers.set(name, value);
}

void _copyResponseHeader(
  HttpClientResponse source,
  HttpResponse target,
  String name,
) {
  final values = source.headers[name];
  if (values == null || values.isEmpty) {
    return;
  }
  target.headers.set(name, values);
}

String _joinPaths(String left, String right) {
  final a = left.replaceAll(RegExp(r'/+$'), '');
  final b = right.replaceAll(RegExp(r'^/+'), '');
  if (a.isEmpty) {
    return '/$b';
  }
  if (b.isEmpty) {
    return a;
  }
  return '$a/$b';
}
