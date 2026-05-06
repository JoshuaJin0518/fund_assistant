part of '../services.dart';

class EastMoneyFundRepository implements FundRepository {
  EastMoneyFundRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  static const Map<String, String> _headers = <String, String>{
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36',
    'Accept': '*/*',
    'Referer': 'https://quote.eastmoney.com/',
  };

  @override
  Future<List<FundSearchItem>> searchFunds(String query) async {
    final keyword = query.trim();
    if (keyword.isEmpty) {
      return const <FundSearchItem>[];
    }
    final callbackName = _eastMoneyCallbackName('fundSearch');
    final uri = Uri.parse(
      'https://fundsuggest.eastmoney.com/FundSearch/api/FundSearchAPI.ashx',
    ).replace(queryParameters: <String, String>{'m': '1', 'key': keyword});
    final payload = kIsWeb
        ? await eastMoneyLoadJsonp(
            uri.replace(
              queryParameters: <String, String>{
                'm': '1',
                'key': keyword,
                'callback': callbackName,
              },
            ),
            callbackName: callbackName,
          )
        : await _getJsonpPayload(
            uri.replace(
              queryParameters: <String, String>{
                'm': '1',
                'key': keyword,
                'callback': callbackName,
              },
            ),
          );
    final entries = payload['Datas'] as List<dynamic>? ?? <dynamic>[];
    final funds = entries
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .map((entry) {
          final base = entry['FundBaseInfo'] is Map
              ? Map<String, dynamic>.from(entry['FundBaseInfo'] as Map)
              : <String, dynamic>{};
          return FundSearchItem(
            code: entry['CODE']?.toString() ?? '',
            name:
                base['SHORTNAME']?.toString() ??
                entry['NAME']?.toString() ??
                '',
            type: base['FTYPE']?.toString() ?? '',
            company: base['JJGS']?.toString() ?? '',
            manager: base['JJJL']?.toString() ?? '',
            latestNav: tryParseNum(base['DWJZ']),
            latestNavDate: base['FSRQ']?.toString(),
          );
        })
        .where((item) => item.code.isNotEmpty && item.name.isNotEmpty)
        .toList();

    funds.sort((left, right) {
      final leftExact = left.code == keyword || left.name == keyword;
      final rightExact = right.code == keyword || right.name == keyword;
      if (leftExact != rightExact) {
        return leftExact ? -1 : 1;
      }
      return left.code.compareTo(right.code);
    });
    return funds;
  }

  @override
  Future<FundSnapshot> fetchSnapshot(
    String code, {
    String? fallbackName,
  }) async {
    FundSearchItem? matched;
    try {
      matched = await _findBestMatch(code, fallbackName: fallbackName);
    } catch (_) {}
    Map<String, dynamic> estimate = <String, dynamic>{};
    Map<String, dynamic> profile = <String, dynamic>{};
    var holdingResponse = const _FundHoldingResponse();
    List<FundNavPoint> navHistory = const <FundNavPoint>[];

    try {
      estimate = await _fetchEstimate(code);
    } catch (_) {}
    try {
      profile = await _fetchProfile(code);
    } catch (_) {}
    try {
      holdingResponse = await _fetchHoldings(code);
    } catch (_) {}
    final profileHistory = profile['navHistory'] is List<FundNavPoint>
        ? List<FundNavPoint>.from(profile['navHistory'] as List<FundNavPoint>)
        : const <FundNavPoint>[];
    try {
      navHistory = await _fetchNavHistory(code);
    } catch (_) {}
    navHistory = _mergeNavHistories(navHistory, profileHistory);

    return FundSnapshot(
      code: code,
      name: nonEmptyOrFallback(
        estimate['name']?.toString() ??
            matched?.name ??
            profile['name']?.toString() ??
            fallbackName,
        code,
      ),
      type: matched?.type ?? profile['type']?.toString() ?? '',
      company: matched?.company ?? profile['company']?.toString() ?? '',
      manager: matched?.manager ?? profile['manager']?.toString() ?? '',
      latestNav: tryParseNum(
        estimate['dwjz'] ?? matched?.latestNav ?? profile['latestNav'],
      ),
      latestNavDate:
          estimate['jzrq']?.toString() ??
          matched?.latestNavDate ??
          profile['latestNavDate']?.toString(),
      estimatedNav: tryParseNum(estimate['gsz']),
      estimatedChangePct: tryParseNum(estimate['gszzl']),
      estimateTime: estimate['gztime']?.toString(),
      oneMonthReturn: tryParseNum(profile['oneMonthReturn']),
      reportDate: holdingResponse.reportDate,
      holdings: holdingResponse.holdings,
      navHistory: navHistory,
    );
  }

  @override
  Future<FundSnapshot> fetchRealtimeEstimate(
    String code, {
    String? fallbackName,
  }) async {
    final estimate = await _fetchEstimate(code);
    return FundSnapshot(
      code: code,
      name: nonEmptyOrFallback(
        estimate['name']?.toString() ?? fallbackName,
        code,
      ),
      type: '',
      company: '',
      latestNav: tryParseNum(estimate['dwjz']),
      latestNavDate: estimate['jzrq']?.toString(),
      estimatedNav: tryParseNum(estimate['gsz']),
      estimatedChangePct: tryParseNum(estimate['gszzl']),
      estimateTime: estimate['gztime']?.toString(),
    );
  }

  Future<FundSearchItem?> _findBestMatch(
    String code, {
    String? fallbackName,
  }) async {
    final results = await searchFunds(code);
    for (final item in results) {
      if (item.code == code) {
        return item;
      }
    }
    if (results.isNotEmpty) {
      return results.first;
    }
    if (fallbackName != null && fallbackName.trim().isNotEmpty) {
      final byName = await searchFunds(fallbackName);
      for (final item in byName) {
        if (item.code == code || item.name == fallbackName) {
          return item;
        }
      }
      if (byName.isNotEmpty) {
        return byName.first;
      }
    }
    return null;
  }

  Future<Map<String, dynamic>> _fetchEstimate(String code) async {
    final uri = Uri.parse('https://fundgz.1234567.com.cn/js/$code.js').replace(
      queryParameters: <String, String>{
        'rt': DateTime.now().millisecondsSinceEpoch.toString(),
      },
    );
    if (kIsWeb) {
      return await eastMoneyLoadJsonp(uri, callbackName: 'jsonpgz');
    }
    final text = await _getText(uri);
    final match = RegExp(
      r'jsonpgz\((\{.*\})\);',
      dotAll: true,
    ).firstMatch(text);
    if (match == null) {
      return <String, dynamic>{};
    }
    return Map<String, dynamic>.from(
      jsonDecode(match.group(1)!) as Map<String, dynamic>,
    );
  }

  Future<Map<String, dynamic>> _fetchProfile(String code) async {
    final uri = Uri.parse('https://fund.eastmoney.com/pingzhongdata/$code.js')
        .replace(
          queryParameters: <String, String>{
            'v': DateTime.now().millisecondsSinceEpoch.toString(),
          },
        );
    if (kIsWeb) {
      final payload = await eastMoneyLoadGlobals(uri, const <String>[
        'fS_name',
        'fS_code',
        'syl_1y',
        'Data_netWorthTrend',
      ]);
      return <String, dynamic>{
        'name': payload['fS_name']?.toString(),
        'code': payload['fS_code']?.toString(),
        'oneMonthReturn': payload['syl_1y'],
        'navHistory': _parseNetWorthTrend(payload['Data_netWorthTrend']),
      };
    }
    final script = await _getText(uri);
    return <String, dynamic>{
      'name': _extractJsString(script, 'fS_name'),
      'code': _extractJsString(script, 'fS_code'),
      'oneMonthReturn': _extractJsString(script, 'syl_1y'),
      'navHistory': _extractNetWorthTrend(script),
    };
  }

  Future<_FundHoldingResponse> _fetchHoldings(String code) async {
    final uri =
        Uri.parse(
          'https://fundf10.eastmoney.com/FundArchivesDatas.aspx',
        ).replace(
          queryParameters: <String, String>{
            'type': 'jjcc',
            'code': code,
            'topline': '10',
            'year': '',
            'month': '',
            '_': DateTime.now().millisecondsSinceEpoch.toString(),
          },
        );
    final body = kIsWeb ? await _loadApidataContent(uri) : await _getText(uri);
    if (body == null || body.isEmpty) {
      return const _FundHoldingResponse();
    }
    final html = kIsWeb
        ? body
        : (() {
            final marker = body.indexOf('content:');
            var end = body.indexOf(',arryear:', marker < 0 ? 0 : marker);
            if (end < 0) {
              end = body.indexOf(',arryear', marker < 0 ? 0 : marker);
            }
            if (marker < 0 || end <= marker) {
              return null;
            }
            var content = body.substring(marker + 'content:'.length, end);
            content = content.trim();
            if (content.length >= 2 &&
                ((content.startsWith('"') && content.endsWith('"')) ||
                    (content.startsWith("'") && content.endsWith("'")))) {
              content = content.substring(1, content.length - 1);
            }
            return _decodeJavascriptString(content);
          })();
    if (html == null || html.isEmpty) {
      return const _FundHoldingResponse();
    }
    final reportDateMatch = RegExp(
      r'截止至：<font class=.px12.>([^<]+)</font>',
    ).firstMatch(html);
    return _FundHoldingResponse(
      reportDate: reportDateMatch?.group(1)?.trim() ?? '',
      holdings: _parseHoldingRows(html),
    );
  }

  List<FundHolding> _parseHoldingRows(String html) {
    final rows = RegExp(
      r'<tr[^>]*>(.*?)</tr>',
      dotAll: true,
    ).allMatches(html).map((match) => match.group(1) ?? '').toList();
    final holdings = <FundHolding>[];
    for (final row in rows) {
      final cells = RegExp(r'<td[^>]*>(.*?)</td>', dotAll: true)
          .allMatches(row)
          .map((match) => _stripHtml(match.group(1) ?? ''))
          .map(_decodeHtmlEntities)
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .toList();
      if (cells.length < 4 || int.tryParse(cells.first) == null) {
        continue;
      }
      final codeIndex = cells.indexWhere(
        (value) => RegExp(r'^(\d{6}|[A-Z.]{1,8})$').hasMatch(value),
        1,
      );
      if (codeIndex < 0 || codeIndex + 1 >= cells.length) {
        continue;
      }
      final weightIndex = cells.indexWhere(
        (value) =>
            value.contains('%') &&
            tryParseNum(value.replaceAll('%', '')) != null,
        codeIndex + 2,
      );
      if (weightIndex < 0) {
        continue;
      }
      final holdingWeightIndex = cells.indexWhere(
        (value) =>
            value.contains('%') &&
            tryParseNum(value.replaceAll('%', '')) != null,
        weightIndex + 1,
      );
      final effectiveWeightIndex = holdingWeightIndex < 0
          ? weightIndex
          : holdingWeightIndex;
      final quoteSecIdMatch = RegExp(
        r'quote\.eastmoney\.com/unify/r/([0-9]+\.[A-Za-z0-9]+)',
      ).firstMatch(row);
      final sharesIndex = effectiveWeightIndex + 1;
      final marketValueIndex = effectiveWeightIndex + 2;
      holdings.add(
        FundHolding(
          stockCode: cells[codeIndex],
          stockName: cells[codeIndex + 1],
          quoteSecId: quoteSecIdMatch?.group(1) ?? '',
          weightPct: tryParseNum(
            cells[effectiveWeightIndex].replaceAll('%', ''),
          ),
          sharesWan: sharesIndex < cells.length
              ? tryParseNum(cells[sharesIndex])
              : null,
          marketValueWan: marketValueIndex < cells.length
              ? tryParseNum(cells[marketValueIndex])
              : null,
        ),
      );
    }
    return holdings;
  }

  Future<List<FundNavPoint>> _fetchNavHistory(String code) async {
    var jsonPoints = const <FundNavPoint>[];
    try {
      jsonPoints = await _fetchNavHistoryFromJsonApi(code);
      if (jsonPoints.length >= 250) {
        return jsonPoints;
      }
    } catch (_) {
      // Keep the older HTML-backed endpoint as a fallback because EastMoney
      // occasionally changes availability or CORS behavior per host.
    }
    try {
      final htmlPoints = await _fetchNavHistoryFromHtmlApi(code);
      return _mergeNavHistories(jsonPoints, htmlPoints);
    } catch (_) {
      return jsonPoints;
    }
  }

  List<FundNavPoint> _mergeNavHistories(
    List<FundNavPoint> primary,
    List<FundNavPoint> secondary,
  ) {
    if (primary.isEmpty) {
      return List<FundNavPoint>.from(secondary)
        ..sort((left, right) => left.date.compareTo(right.date));
    }
    if (secondary.isEmpty) {
      return List<FundNavPoint>.from(primary)
        ..sort((left, right) => left.date.compareTo(right.date));
    }
    final byDate = <String, FundNavPoint>{};
    for (final point in secondary) {
      if (point.date.trim().isNotEmpty && point.unitNav > 0) {
        byDate[point.date] = point;
      }
    }
    for (final point in primary) {
      if (point.date.trim().isNotEmpty && point.unitNav > 0) {
        byDate[point.date] = point;
      }
    }
    return byDate.values.toList()
      ..sort((left, right) => left.date.compareTo(right.date));
  }

  Future<List<FundNavPoint>> _fetchNavHistoryFromJsonApi(String code) async {
    final points = <FundNavPoint>[];
    final seenDates = <String>{};
    const pageSize = 200;
    const maxPages = 20;
    var totalCount = 0;
    for (var page = 1; page <= maxPages; page++) {
      final uri = Uri.https('api.fund.eastmoney.com', '/f10/lsjz', {
        'fundCode': code,
        'pageIndex': '$page',
        'pageSize': '$pageSize',
        'startDate': '',
        'endDate': '',
        '_': DateTime.now().millisecondsSinceEpoch.toString(),
      });
      final payload = kIsWeb
          ? await eastMoneyFetchJson(uri)
          : await _getJsonPayload(
              uri,
              headers: <String, String>{
                ..._headers,
                'Referer': 'https://fundf10.eastmoney.com/jjjz_$code.html',
              },
            );
      final data = payload['Data'] is Map
          ? Map<String, dynamic>.from(payload['Data'] as Map)
          : <String, dynamic>{};
      final rows = data['LSJZList'] as List<dynamic>? ?? const <dynamic>[];
      totalCount = intFromJson(payload['TotalCount'], totalCount);
      if (rows.isEmpty) {
        break;
      }
      for (final row in rows.whereType<Map>()) {
        final item = Map<String, dynamic>.from(row);
        final date = item['FSRQ']?.toString() ?? '';
        final unitNav = tryParseNum(item['DWJZ']);
        if (date.isEmpty || unitNav == null || unitNav <= 0) {
          continue;
        }
        if (seenDates.add(date)) {
          points.add(
            FundNavPoint(
              date: date,
              unitNav: unitNav,
              changePct: tryParseNum(item['JZZZL']),
            ),
          );
        }
      }
      if (rows.length < pageSize ||
          (totalCount > 0 && points.length >= totalCount)) {
        break;
      }
    }
    points.sort((left, right) => left.date.compareTo(right.date));
    return points;
  }

  Future<List<FundNavPoint>> _fetchNavHistoryFromHtmlApi(String code) async {
    final points = <FundNavPoint>[];
    final seenDates = <String>{};
    for (var page = 1; page <= 13; page++) {
      final uri = Uri.parse('https://fundf10.eastmoney.com/F10DataApi.aspx')
          .replace(
            queryParameters: <String, String>{
              'type': 'lsjz',
              'code': code,
              'page': '$page',
              'per': '20',
              'sdate': '',
              'edate': '',
            },
          );
      final body = kIsWeb
          ? await _loadApidataContent(uri)
          : await _getText(uri);
      if (body == null || body.isEmpty) {
        break;
      }
      final html = kIsWeb
          ? body
          : (() {
              final contentMatch = RegExp(
                r'content:"(.*?)",records:',
                dotAll: true,
              ).firstMatch(body);
              if (contentMatch == null) {
                return null;
              }
              return _decodeJavascriptString(contentMatch.group(1)!);
            })();
      if (html == null || html.isEmpty) {
        break;
      }
      final pagePoints = _parseNavHistoryRows(html);
      if (pagePoints.isEmpty) {
        break;
      }
      for (final point in pagePoints) {
        if (seenDates.add(point.date)) {
          points.add(point);
        }
      }
      if (pagePoints.length < 20) {
        break;
      }
    }
    return points;
  }

  List<FundNavPoint> _parseNavHistoryRows(String html) {
    final rowRegex = RegExp(
      r"<tr><td>([^<]+)</td><td class='tor bold'>([^<]+)</td><td class='tor bold'>[^<]*</td><td class='tor bold(?: [^']+)?'>([^<]*)</td>",
      dotAll: true,
    );
    return rowRegex
        .allMatches(html)
        .map((match) {
          return FundNavPoint(
            date: match.group(1)?.trim() ?? '',
            unitNav: tryParseNum(match.group(2)) ?? 0,
            changePct: tryParseNum(match.group(3)?.replaceAll('%', '')),
          );
        })
        .where((item) => item.date.isNotEmpty)
        .toList();
  }

  List<FundNavPoint> _extractNetWorthTrend(String script) {
    final match = RegExp(
      r'var\s+Data_netWorthTrend\s*=\s*(\[.*?\]);/\*',
      dotAll: true,
    ).firstMatch(script);
    if (match == null) {
      return const <FundNavPoint>[];
    }
    try {
      return _parseNetWorthTrend(jsonDecode(match.group(1)!));
    } catch (_) {
      return const <FundNavPoint>[];
    }
  }

  List<FundNavPoint> _parseNetWorthTrend(dynamic value) {
    if (value is! List) {
      return const <FundNavPoint>[];
    }
    final points = <FundNavPoint>[];
    for (final entry in value.whereType<Map>()) {
      final x = tryParseNum(entry['x']);
      final unitNav = tryParseNum(entry['y']);
      if (x == null || unitNav == null || unitNav <= 0) {
        continue;
      }
      final date = DateTime.fromMillisecondsSinceEpoch(
        x.toInt(),
        isUtc: true,
      ).add(const Duration(hours: 8)).toIso8601String().split('T').first;
      points.add(
        FundNavPoint(
          date: date,
          unitNav: unitNav,
          changePct: tryParseNum(entry['equityReturn']),
        ),
      );
    }
    points.sort((left, right) => left.date.compareTo(right.date));
    return points;
  }

  Future<Map<String, dynamic>> _getJsonpPayload(Uri uri) async {
    if (kIsWeb) {
      final callbackName =
          uri.queryParameters['callback'] ?? uri.queryParameters['cb'];
      if (callbackName == null || callbackName.isEmpty) {
        throw StateError('JSONP 请求缺少回调参数。');
      }
      return eastMoneyLoadJsonp(uri, callbackName: callbackName);
    }
    final response = await _client
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('基金接口异常：${response.statusCode}');
    }
    return _parseJsonp(utf8.decode(response.bodyBytes));
  }

  Future<Map<String, dynamic>> _getJsonPayload(
    Uri uri, {
    Map<String, String>? headers,
  }) async {
    final response = await _client
        .get(uri, headers: headers ?? _headers)
        .timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('基金接口异常：${response.statusCode}');
    }
    final decoded = jsonDecode(_decodeHttpText(response));
    if (decoded is! Map) {
      throw const FormatException('基金接口返回格式错误');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Future<String> _getText(Uri uri, {Map<String, String>? headers}) async {
    final response = await _client
        .get(uri, headers: headers ?? _headers)
        .timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('基金接口异常：${response.statusCode}');
    }
    return _decodeHttpText(response);
  }

  String _decodeHttpText(http.Response response) {
    final charset =
        response.headers['charset'] ??
        RegExp(
          r'charset=([^;\s]+)',
          caseSensitive: false,
        ).firstMatch(response.headers['content-type'] ?? '')?.group(1);
    if (charset != null && charset.toLowerCase().contains('latin')) {
      return latin1.decode(response.bodyBytes);
    }
    try {
      return utf8.decode(response.bodyBytes);
    } on FormatException {
      return response.body;
    }
  }

  Future<String?> _loadApidataContent(Uri uri) async {
    final payload = await eastMoneyLoadGlobals(uri, const <String>['apidata']);
    final apidata = payload['apidata'];
    if (apidata is! Map) {
      return null;
    }
    final content = apidata['content']?.toString() ?? '';
    return _decodeJavascriptString(content);
  }

  String? _extractJsString(String script, String variableName) {
    final match = RegExp(
      'var\\s+$variableName\\s*=\\s*"([^"]*)"',
    ).firstMatch(script);
    return match?.group(1);
  }

  String _stripHtml(String value) {
    return value
        .replaceAll(RegExp(r'<script.*?</script>', dotAll: true), '')
        .replaceAll(RegExp(r'<style.*?</style>', dotAll: true), '')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _decodeHtmlEntities(String value) {
    return value
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
  }

  String _decodeJavascriptString(String value) {
    return value
        .replaceAll(r'\"', '"')
        .replaceAll(r'\/', '/')
        .replaceAll(r'\r', '')
        .replaceAll(r'\n', '');
  }

  Map<String, dynamic> _parseJsonp(String text) {
    final start = text.indexOf('(');
    final end = text.lastIndexOf(')');
    if (start < 0 || end <= start) {
      return <String, dynamic>{};
    }
    return Map<String, dynamic>.from(
      jsonDecode(text.substring(start + 1, end)) as Map,
    );
  }
}

class _FundHoldingResponse {
  const _FundHoldingResponse({
    this.reportDate = '',
    this.holdings = const <FundHolding>[],
  });

  final String reportDate;
  final List<FundHolding> holdings;
}
