part of '../services.dart';

class CpoMarketService {
  CpoMarketService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final Map<String, _QuoteCacheEntry> _quoteCache =
      <String, _QuoteCacheEntry>{};
  static const Duration _quoteCacheTtl = Duration(seconds: 15);

  static const Map<String, String> _headers = <String, String>{
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36',
    'Accept': '*/*',
    'Referer': 'https://quote.eastmoney.com/',
  };
  static const String _eastMoneyUt = 'b2884a393a59ad64002292a3e90d46a5';
  static const Map<String, String> _sectorNameFallbacks = <String, String>{
    'BK1128': 'CPO概念',
    'BK1036': '半导体',
    'BK0963': '商业航天',
  };

  Future<SectorSnapshot> fetchSectorSnapshot([
    String boardCode = 'BK1128',
  ]) async {
    final Map<String, dynamic> quoteData;
    try {
      quoteData = await _fetchSectorQuoteData(boardCode);
    } catch (error, stackTrace) {
      try {
        final componentSnapshot = await _fetchSectorSnapshotFromComponents(
          boardCode,
        );
        if (componentSnapshot != null) {
          return componentSnapshot;
        }
      } catch (_) {
        // Preserve the primary error below; it is more useful for diagnostics.
      }
      Error.throwWithStackTrace(error, stackTrace);
    }

    final mainNetInflowYuan =
        await _fetchSectorMainNetInflow(boardCode) ??
        await _fetchSectorMainNetInflowFromComponents(boardCode);

    return SectorSnapshot(
      code: quoteData['f57']?.toString() ?? boardCode,
      name: quoteData['f58']?.toString() ?? _sectorNameFallback(boardCode),
      changePct: tryParseNum(quoteData['f170']),
      changeAmount: tryParseNum(quoteData['f169']),
      turnoverAmountYuan: tryParseNum(quoteData['f48']),
      mainNetInflowYuan: mainNetInflowYuan,
      upCount: _parseNullableInt(quoteData['f113']),
      downCount: _parseNullableInt(quoteData['f114']),
      leadingStockName: _normalizeQuoteName(
        quoteData['f445']?.toString(),
        fallback: quoteData['f446']?.toString() ?? '',
      ),
      leadingStockCode: quoteData['f446']?.toString(),
      leadingStockMarket: _parseNullableInt(quoteData['f447']),
      leadingStockChangePct: tryParseNum(quoteData['f444']),
      amplitudePct: tryParseNum(quoteData['f171']),
      quoteTime: quoteData['f86']?.toString(),
    );
  }

  Future<SectorSnapshot> fetchSectorSnapshotForConfig(
    SectorConfig sectorConfig,
  ) async {
    if (sectorConfig.hasBoard) {
      return fetchSectorSnapshot(sectorConfig.boardCode);
    }
    return _fetchIndexLikeSectorSnapshot(sectorConfig);
  }

  Future<SectorSnapshot> _fetchIndexLikeSectorSnapshot(
    SectorConfig sectorConfig,
  ) async {
    final indexTarget = sectorConfig.indexTarget;
    if (indexTarget == null) {
      throw Exception('当前板块缺少板块或指数配置。');
    }
    final targets = <StockTarget>[indexTarget, ...sectorConfig.coreTargets];
    final quotes = await fetchQuotesByTargets(targets);
    final indexQuote = quotes.firstWhere(
      (quote) => quote.code == indexTarget.code,
      orElse: () => quotes.isEmpty
          ? StockQuote(code: indexTarget.code, name: indexTarget.name)
          : quotes.first,
    );
    final componentQuotes = quotes
        .where((quote) => quote.code != indexQuote.code)
        .toList();
    if (indexQuote.changePct == null && componentQuotes.isEmpty) {
      throw Exception('${sectorConfig.name}指数行情为空。');
    }
    final sortedComponents = List<StockQuote>.from(componentQuotes)
      ..sort(
        (left, right) =>
            (right.changePct ?? -999).compareTo(left.changePct ?? -999),
      );
    final leader = sortedComponents.isNotEmpty
        ? sortedComponents.first
        : indexQuote;
    final componentTurnover = componentQuotes.fold<double>(
      0,
      (sum, quote) => sum + (quote.tradeAmountYuan ?? 0),
    );
    final averageChange = componentQuotes.isEmpty
        ? indexQuote.changePct
        : componentQuotes
                  .map((quote) => quote.changePct ?? 0)
                  .reduce((left, right) => left + right) /
              componentQuotes.length;
    return SectorSnapshot(
      code: indexQuote.code,
      name: '${indexQuote.name}（指数+成分股）',
      changePct: indexQuote.changePct ?? averageChange,
      changeAmount: indexQuote.changeAmount,
      turnoverAmountYuan: componentTurnover > 0
          ? componentTurnover
          : indexQuote.tradeAmountYuan,
      mainNetInflowYuan: null,
      upCount: componentQuotes
          .where((quote) => (quote.changePct ?? 0) > 0)
          .length,
      downCount: componentQuotes
          .where((quote) => (quote.changePct ?? 0) < 0)
          .length,
      leadingStockName: leader.name,
      leadingStockCode: leader.code,
      leadingStockMarket: _marketForStockCode(leader.code),
      leadingStockChangePct: leader.changePct,
      amplitudePct: null,
      quoteTime: indexQuote.quoteTime,
    );
  }

  Future<Map<String, dynamic>> _fetchSectorQuoteData(String boardCode) async {
    final quotePayload = await _getFirstEastMoneyRealtimePayload(
      _sectorQuoteUris(boardCode),
      callbackPrefix: 'sectorQuote',
    );
    final quoteData = quotePayload['data'] is Map
        ? Map<String, dynamic>.from(quotePayload['data'] as Map)
        : <String, dynamic>{};
    if (quoteData.isEmpty) {
      throw Exception('板块行情为空');
    }
    return quoteData;
  }

  Future<double?> _fetchSectorMainNetInflow(String boardCode) async {
    final flowUri =
        Uri.parse(
          'https://push2.eastmoney.com/api/qt/stock/fflow/kline/get',
        ).replace(
          queryParameters: <String, String>{
            'lmt': '1',
            'klt': '1',
            'fields1': 'f1,f2,f3,f7',
            'fields2': 'f51,f52,f53,f54,f55,f56,f57,f58,f59,f60,f61,f62,f63',
            'secid': '90.$boardCode',
            'ut': _eastMoneyUt,
          },
        );
    for (final uri in <Uri>[
      flowUri,
      flowUri.replace(host: '76.push2.eastmoney.com'),
    ]) {
      Map<String, dynamic> flowPayload;
      try {
        flowPayload = await _getEastMoneyRealtimePayload(
          uri,
          callbackPrefix: 'sectorFlow',
        );
      } catch (_) {
        continue;
      }
      final flowData = flowPayload['data'] is Map
          ? Map<String, dynamic>.from(flowPayload['data'] as Map)
          : <String, dynamic>{};
      final klines = flowData['klines'] as List<dynamic>? ?? <dynamic>[];
      if (klines.isNotEmpty) {
        final values = klines.first.toString().split(',');
        if (values.length >= 2) {
          final parsed = tryParseNum(values[1]);
          if (parsed != null) {
            return parsed;
          }
        }
      }
    }
    return null;
  }

  Future<SectorSnapshot?> _fetchSectorSnapshotFromComponents(
    String boardCode,
  ) async {
    final components = await _fetchSectorComponents(boardCode);
    if (components.isEmpty) {
      return null;
    }

    final changeRows = components.where(_hasUsableComponentChange).toList();
    final statsRows = changeRows.isEmpty ? components : changeRows;
    final turnoverAmountYuan = _sumComponentField(components, 'f6');
    final mainNetInflowYuan = _sumComponentField(components, 'f62');
    final upCount = components
        .where((entry) => (tryParseNum(entry['f3']) ?? 0) > 0)
        .length;
    final downCount = components
        .where((entry) => (tryParseNum(entry['f3']) ?? 0) < 0)
        .length;
    final weightedChangePct = _weightedAverageChange(statsRows);
    final leader = _leadingComponent(statsRows);

    return SectorSnapshot(
      code: boardCode,
      name: '${_sectorNameFallback(boardCode)}（成分股近似）',
      changePct: weightedChangePct,
      turnoverAmountYuan: turnoverAmountYuan,
      mainNetInflowYuan: mainNetInflowYuan,
      upCount: upCount,
      downCount: downCount,
      leadingStockName: _componentName(leader),
      leadingStockCode: leader?['f12']?.toString(),
      leadingStockMarket: _marketForStockCode(leader?['f12']?.toString()),
      leadingStockChangePct: leader == null ? null : tryParseNum(leader['f3']),
      quoteTime: leader?['f124']?.toString(),
    );
  }

  Future<double?> _fetchSectorMainNetInflowFromComponents(
    String boardCode,
  ) async {
    try {
      final components = await _fetchSectorComponents(boardCode);
      return _sumComponentField(components, 'f62');
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _fetchSectorComponents(
    String boardCode,
  ) async {
    final payload = await _getFirstEastMoneyRealtimePayload(
      _sectorComponentUris(boardCode),
      callbackPrefix: 'sectorComponents',
    );
    final data = payload['data'] is Map
        ? Map<String, dynamic>.from(payload['data'] as Map)
        : <String, dynamic>{};
    final diff = data['diff'] as List<dynamic>? ?? <dynamic>[];
    return diff
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
  }

  Future<List<StockTarget>> fetchSectorComponentTargets(
    SectorConfig sectorConfig, {
    int limit = 80,
  }) async {
    if (!sectorConfig.hasBoard) {
      return const <StockTarget>[];
    }
    final components = await _fetchSectorComponents(sectorConfig.boardCode);
    final targets = <StockTarget>[];
    final seenCodes = <String>{};
    for (final component in components) {
      if (targets.length >= limit) {
        break;
      }
      final code = component['f12']?.toString().trim() ?? '';
      if (code.isEmpty || !seenCodes.add(code)) {
        continue;
      }
      final name = _normalizeQuoteName(
        component['f14']?.toString(),
        fallback: code,
      );
      targets.add(
        StockTarget(
          code: code,
          marketSymbol: stockMarketSymbolForCode(code),
          name: name,
          secId: _eastMoneySecIdForCode(code),
        ),
      );
    }
    return targets;
  }

  List<Uri> _sectorQuoteUris(String boardCode) {
    final query = <String, String>{
      'fltt': '2',
      'invt': '2',
      'secid': '90.$boardCode',
      'fields': 'f57,f58,f43,f48,f169,f170,f171,f113,f114,f444,f445,f446,f447,f86',
      'ut': _eastMoneyUt,
    };
    return <Uri>[
      Uri.https('push2.eastmoney.com', '/api/qt/stock/get', query),
      Uri.https('76.push2.eastmoney.com', '/api/qt/stock/get', query),
      Uri.https('push2his.eastmoney.com', '/api/qt/stock/get', query),
    ];
  }

  List<Uri> _sectorComponentUris(String boardCode) {
    final query = <String, String>{
      'pn': '1',
      'pz': '200',
      'po': '1',
      'np': '1',
      'fid': 'f62',
      'fs': 'b:$boardCode',
      'fields': 'f12,f14,f3,f6,f62,f124',
      'fltt': '2',
      'ut': _eastMoneyUt,
    };
    return <Uri>[
      Uri.https('push2.eastmoney.com', '/api/qt/clist/get', query),
      Uri.https('76.push2.eastmoney.com', '/api/qt/clist/get', query),
    ];
  }

  Future<Map<String, dynamic>> _getFirstEastMoneyRealtimePayload(
    List<Uri> uris, {
    required String callbackPrefix,
  }) async {
    Object? lastError;
    StackTrace? lastStackTrace;
    for (final uri in uris) {
      try {
        return await _getEastMoneyRealtimePayload(
          uri,
          callbackPrefix: callbackPrefix,
        );
      } catch (error, stackTrace) {
        lastError = error;
        lastStackTrace = stackTrace;
      }
    }
    if (lastError != null && lastStackTrace != null) {
      Error.throwWithStackTrace(lastError, lastStackTrace);
    }
    throw Exception('行情接口请求失败。');
  }

  String _sectorNameFallback(String boardCode) {
    return _sectorNameFallbacks[boardCode] ?? boardCode;
  }

  bool _hasUsableComponentChange(Map<String, dynamic> entry) {
    final changePct = tryParseNum(entry['f3']);
    return changePct != null && changePct.abs() <= 30;
  }

  double? _sumComponentField(
    List<Map<String, dynamic>> components,
    String field,
  ) {
    var total = 0.0;
    var hasValue = false;
    for (final entry in components) {
      final value = tryParseNum(entry[field]);
      if (value == null) {
        continue;
      }
      total += value;
      hasValue = true;
    }
    return hasValue ? total : null;
  }

  double? _weightedAverageChange(List<Map<String, dynamic>> components) {
    var weightedTotal = 0.0;
    var weightTotal = 0.0;
    var simpleTotal = 0.0;
    var simpleCount = 0;
    for (final entry in components) {
      final changePct = tryParseNum(entry['f3']);
      if (changePct == null) {
        continue;
      }
      simpleTotal += changePct;
      simpleCount += 1;
      final turnover = tryParseNum(entry['f6']);
      if (turnover == null || turnover <= 0) {
        continue;
      }
      weightedTotal += changePct * turnover;
      weightTotal += turnover;
    }
    if (weightTotal > 0) {
      return weightedTotal / weightTotal;
    }
    if (simpleCount > 0) {
      return simpleTotal / simpleCount;
    }
    return null;
  }

  Map<String, dynamic>? _leadingComponent(
    List<Map<String, dynamic>> components,
  ) {
    Map<String, dynamic>? leader;
    double? leaderChangePct;
    for (final entry in components) {
      final changePct = tryParseNum(entry['f3']);
      if (changePct == null) {
        continue;
      }
      if (leaderChangePct == null || changePct > leaderChangePct) {
        leader = entry;
        leaderChangePct = changePct;
      }
    }
    return leader;
  }

  String? _componentName(Map<String, dynamic>? entry) {
    if (entry == null) {
      return null;
    }
    return _normalizeQuoteName(
      entry['f14']?.toString(),
      fallback: entry['f12']?.toString() ?? '',
    );
  }

  int? _marketForStockCode(String? code) {
    if (code == null || code.isEmpty) {
      return null;
    }
    if (RegExp(r'^[A-Z.]+$').hasMatch(code) || code == 'NDX100') {
      return 200;
    }
    return code.startsWith('6') ? 1 : 0;
  }

  Future<List<StockQuote>> fetchCoreQuotes() async {
    return fetchQuotesByCodes(coreStockTargets.map((target) => target.code));
  }

  Future<List<StockQuote>> fetchQuotesByTargets(
    Iterable<StockTarget> targets,
  ) async {
    final orderedTargets = <StockTarget>[];
    final seenKeys = <String>{};
    for (final target in targets) {
      final key = _quoteCacheKeyForTarget(target);
      if (key.isEmpty || seenKeys.contains(key)) {
        continue;
      }
      seenKeys.add(key);
      orderedTargets.add(target);
    }
    if (orderedTargets.isEmpty) {
      return const <StockQuote>[];
    }

    final quotesByKey = <String, StockQuote>{};
    final missingTargets = <StockTarget>[];
    var now = DateTime.now();
    for (final target in orderedTargets) {
      final key = _quoteCacheKeyForTarget(target);
      final cached = _quoteCache[key];
      if (cached != null && cached.expiresAt.isAfter(now)) {
        quotesByKey[key] = cached.quote;
      } else {
        missingTargets.add(target);
      }
    }

    if (missingTargets.isNotEmpty) {
      final batchedQuotes = await _fetchQuotesByTargetsBatch(missingTargets);
      now = DateTime.now();
      for (final entry in batchedQuotes.entries) {
        final normalizedQuote = _normalizedQuote(entry.value);
        if (normalizedQuote == null) {
          continue;
        }
        quotesByKey[entry.key] = normalizedQuote;
        _quoteCache[entry.key] = _QuoteCacheEntry(
          quote: normalizedQuote,
          expiresAt: now.add(_quoteCacheTtl),
        );
      }
    }
    return orderedTargets
        .map((target) => quotesByKey[_quoteCacheKeyForTarget(target)])
        .whereType<StockQuote>()
        .toList();
  }

  Future<List<StockQuote>> fetchQuotesByCodes(Iterable<String> codes) async {
    final orderedTargets = codes
        .map((code) => code.trim())
        .where((code) => code.isNotEmpty)
        .toSet()
        .map(
          (code) => StockTarget(
            code: code,
            marketSymbol: _tencentSymbolForCode(code) ?? code,
            name: code,
          ),
        )
        .toList();
    return fetchQuotesByTargets(orderedTargets);
  }

  Future<Map<String, StockQuote>> _fetchQuotesByTargetsBatch(
    List<StockTarget> targets,
  ) async {
    final results = <String, StockQuote>{};

    Future<void> merge(
      Future<Map<String, StockQuote>> Function(List<StockTarget> targets)
      loader,
    ) async {
      final remaining = targets
          .where(
            (target) => !results.containsKey(_quoteCacheKeyForTarget(target)),
          )
          .toList();
      if (remaining.isEmpty) {
        return;
      }
      try {
        final loaded = await loader(remaining);
        for (final entry in loaded.entries) {
          final normalized = _normalizedQuote(entry.value);
          if (normalized != null && _hasUsableRealtimeQuote(normalized)) {
            results[entry.key] = normalized;
          }
        }
      } catch (_) {
        // Try the next source.
      }
    }

    await merge(_fetchTencentSqtQuotesByTargetsBatch);
    await merge(_fetchSinaQuotesByTargetsBatch);
    await merge(_fetchTencentQtQuotesByTargetsBatch);
    await merge(_fetchEastMoneyQuotesByTargetsBatch);
    return results;
  }

  Future<Map<String, StockQuote>> _fetchTencentSqtQuotesByTargetsBatch(
    List<StockTarget> targets,
  ) {
    return _fetchTencentQuotesByTargetsBatch(
      targets,
      host: 'sqt.gtimg.cn',
      pathPrefix: '/utf8/q=',
    );
  }

  Future<Map<String, StockQuote>> _fetchTencentQtQuotesByTargetsBatch(
    List<StockTarget> targets,
  ) {
    return _fetchTencentQuotesByTargetsBatch(
      targets,
      host: 'qt.gtimg.cn',
      pathPrefix: '/q=',
    );
  }

  Future<Map<String, StockQuote>> _fetchTencentQuotesByTargetsBatch(
    List<StockTarget> targets, {
    required String host,
    required String pathPrefix,
  }) async {
    final targetBySymbol = <String, StockTarget>{};
    for (final target in targets) {
      final symbol = _tencentSymbolForTarget(target);
      if (symbol == null || symbol.trim().isEmpty) {
        continue;
      }
      targetBySymbol[symbol] = target;
    }
    final symbols = targetBySymbol.keys.toList();
    if (symbols.isEmpty) {
      return const <String, StockQuote>{};
    }
    final uri = Uri.parse('https://$host$pathPrefix${symbols.join(',')}');
    final result = <String, StockQuote>{};
    if (kIsWeb) {
      final payload = await eastMoneyLoadGlobals(uri, <String>[
        for (final symbol in symbols) 'v_$symbol',
      ]);
      for (final symbol in symbols) {
        final target = targetBySymbol[symbol]!;
        final quote = _parseTencentQuoteRecord(
          payload['v_$symbol']?.toString() ?? '',
          fallbackCode: target.code,
          fallbackName: target.name,
        );
        if (quote != null) {
          result[_quoteCacheKeyForTarget(target)] = quote;
        }
      }
      return result;
    }

    final response = await _client
        .get(
          uri,
          headers: <String, String>{
            ..._headers,
            'Referer': 'https://gu.qq.com/',
          },
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return const <String, StockQuote>{};
    }
    final text = _decodeTencentQuoteResponse(response);
    for (final match in RegExp(
      r'v_([A-Za-z0-9]+)="([^"]*)";',
      multiLine: true,
    ).allMatches(text)) {
      final symbol = match.group(1) ?? '';
      final target = targetBySymbol[symbol];
      if (target == null) {
        continue;
      }
      final quote = _parseTencentQuoteRecord(
        match.group(2) ?? '',
        fallbackCode: target.code,
        fallbackName: target.name,
      );
      if (quote != null) {
        result[_quoteCacheKeyForTarget(target)] = quote;
      }
    }
    return result;
  }

  Future<Map<String, StockQuote>> _fetchSinaQuotesByTargetsBatch(
    List<StockTarget> targets,
  ) async {
    final targetBySymbol = <String, StockTarget>{};
    for (final target in targets) {
      final symbol = _sinaSymbolForTarget(target);
      if (symbol == null) {
        continue;
      }
      targetBySymbol[symbol] = target;
    }
    final symbols = targetBySymbol.keys.toList();
    if (symbols.isEmpty) {
      return const <String, StockQuote>{};
    }
    final uri = Uri.parse('https://hq.sinajs.cn/list=${symbols.join(',')}');
    final result = <String, StockQuote>{};
    if (kIsWeb) {
      final payload = await eastMoneyLoadGlobals(uri, <String>[
        for (final symbol in symbols) 'hq_str_$symbol',
      ]);
      for (final symbol in symbols) {
        final target = targetBySymbol[symbol]!;
        final quote = _parseSinaQuoteRecord(
          payload['hq_str_$symbol']?.toString() ?? '',
          fallbackCode: target.code,
          fallbackName: target.name,
        );
        if (quote != null) {
          result[_quoteCacheKeyForTarget(target)] = quote;
        }
      }
      return result;
    }

    final response = await _client
        .get(
          uri,
          headers: <String, String>{
            ..._headers,
            'Referer': 'https://finance.sina.com.cn/',
          },
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return const <String, StockQuote>{};
    }
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    for (final match in RegExp(
      r'var\s+hq_str_([a-z]{2}\d{6})="([^"]*)";',
      multiLine: true,
    ).allMatches(text)) {
      final symbol = match.group(1) ?? '';
      final target = targetBySymbol[symbol];
      if (target == null) {
        continue;
      }
      final quote = _parseSinaQuoteRecord(
        match.group(2) ?? '',
        fallbackCode: target.code,
        fallbackName: target.name,
      );
      if (quote != null) {
        result[_quoteCacheKeyForTarget(target)] = quote;
      }
    }
    return result;
  }

  Future<Map<String, StockQuote>> _fetchEastMoneyQuotesByTargetsBatch(
    List<StockTarget> targets,
  ) async {
    final targetBySecId = <String, StockTarget>{};
    for (final target in targets) {
      final secId = target.secId.trim().isNotEmpty
          ? target.secId.trim()
          : _eastMoneySecIdForCode(target.code.trim());
      if (secId.trim().isEmpty) {
        continue;
      }
      targetBySecId[secId] = target;
    }
    final secIds = targetBySecId.keys.toList();
    if (secIds.isEmpty) {
      return const <String, StockQuote>{};
    }
    final uri = Uri.parse('https://push2.eastmoney.com/api/qt/ulist.np/get')
        .replace(
          queryParameters: <String, String>{
            'fltt': '2',
            'invt': '2',
            'fields': 'f12,f14,f2,f3,f4,f6,f18,f86',
            'secids': secIds.join(','),
            'ut': _eastMoneyUt,
          },
        );
    final payload = await _getEastMoneyRealtimePayload(
      uri,
      callbackPrefix: 'quoteBatch',
    );
    final data = payload['data'] is Map
        ? Map<String, dynamic>.from(payload['data'] as Map)
        : <String, dynamic>{};
    final diff = data['diff'] as List<dynamic>? ?? <dynamic>[];
    final targetByCode = <String, StockTarget>{
      for (final target in targetBySecId.values) target.code.trim(): target,
    };
    final result = <String, StockQuote>{};
    for (final row in diff.whereType<Map>()) {
      final item = Map<String, dynamic>.from(row);
      final code = item['f12']?.toString() ?? '';
      final target = targetByCode[code];
      if (target == null) {
        continue;
      }
      result[_quoteCacheKeyForTarget(target)] = StockQuote(
        code: code,
        name: _normalizeQuoteName(
          item['f14']?.toString(),
          fallback: target.name,
        ),
        currentPrice: tryParseNum(item['f2']),
        previousClose: tryParseNum(item['f18']),
        quoteTime: item['f86']?.toString(),
        changeAmount: tryParseNum(item['f4']),
        changePct: tryParseNum(item['f3']),
        tradeAmountYuan: tryParseNum(item['f6']),
      );
    }
    return result;
  }

  Future<Map<String, dynamic>> _getJsonpPayload(Uri uri) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        if (kIsWeb) {
          final callbackName =
              uri.queryParameters['cb'] ?? uri.queryParameters['callback'];
          if (callbackName == null || callbackName.isEmpty) {
            throw StateError('JSONP 请求缺少回调参数。');
          }
          return await eastMoneyLoadJsonp(uri, callbackName: callbackName);
        }
        final response = await _client
            .get(uri, headers: _headers)
            .timeout(const Duration(seconds: 10));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw Exception('板块接口异常：${response.statusCode}');
        }
        return _parseJsonp(utf8.decode(response.bodyBytes));
      } on TimeoutException {
        if (attempt == 1) {
          rethrow;
        }
      } on http.ClientException {
        if (attempt == 1) {
          rethrow;
        }
      }
      await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
    }
    throw Exception('JSONP 接口请求失败。');
  }

  Future<Map<String, dynamic>> _getJsonPayload(Uri uri) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await _client
            .get(uri, headers: kIsWeb ? const <String, String>{} : _headers)
            .timeout(const Duration(seconds: 10));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw Exception('行情接口异常：${response.statusCode}');
        }
        final body = utf8
            .decode(response.bodyBytes, allowMalformed: true)
            .trim();
        if (body.isEmpty) {
          return <String, dynamic>{};
        }
        return Map<String, dynamic>.from(jsonDecode(body) as Map);
      } on TimeoutException {
        if (attempt == 1) {
          throw Exception('接口超时，请稍后重试。');
        }
      } on http.ClientException catch (error) {
        if (attempt == 1) {
          throw Exception(error.message);
        }
      }
      await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
    }
    throw Exception('接口请求失败。');
  }

  Future<Map<String, dynamic>> _getJsonVarPayload(
    Uri uri,
    String variableName,
  ) async {
    if (kIsWeb) {
      final payload = await eastMoneyLoadGlobals(uri, <String>[variableName]);
      final value = payload[variableName];
      return value is Map
          ? Map<String, dynamic>.from(value)
          : <String, dynamic>{};
    }
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await _client
            .get(
              uri,
              headers: <String, String>{
                ..._headers,
                'Referer': 'https://gu.qq.com/',
              },
            )
            .timeout(const Duration(seconds: 10));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw Exception('新闻接口异常：${response.statusCode}');
        }
        final text = utf8
            .decode(response.bodyBytes, allowMalformed: true)
            .trim();
        final prefix = '$variableName=';
        final jsonText = text.startsWith(prefix)
            ? text.substring(prefix.length).trim()
            : text;
        final normalized = jsonText.endsWith(';')
            ? jsonText.substring(0, jsonText.length - 1).trim()
            : jsonText;
        return Map<String, dynamic>.from(jsonDecode(normalized) as Map);
      } on TimeoutException {
        if (attempt == 1) {
          throw Exception('接口超时，请稍后重试。');
        }
      } on http.ClientException catch (error) {
        if (attempt == 1) {
          throw Exception(error.message);
        }
      }
      await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
    }
    throw Exception('接口请求失败。');
  }

  Future<Map<String, dynamic>> _getEastMoneyRealtimePayload(
    Uri uri, {
    required String callbackPrefix,
  }) async {
    if (!kIsWeb) {
      return _getJsonPayload(uri);
    }
    final callbackName = _eastMoneyCallbackName(callbackPrefix);
    return _getJsonpPayload(
      uri.replace(
        queryParameters: <String, String>{
          ...uri.queryParameters,
          'cb': callbackName,
        },
      ),
    );
  }

  Future<List<NewsSignal>> fetchSignals(List<StockTarget> targets) async {
    final tasks = <Future<List<NewsSignal>>>[];
    for (final target in targets) {
      if (_isUsTarget(target)) {
        tasks.add(_safeSignalFetch(() => _fetchTencentUsNews(target)));
        if (!kIsWeb) {
          tasks.add(_safeSignalFetch(() => _fetchNasdaqSymbolNews(target)));
        }
      } else {
        tasks.add(_safeSignalFetch(() => _fetchAnnouncements(target)));
        tasks.add(_safeSignalFetch(() => _fetchMediaNews(target)));
      }
    }
    final batches = await Future.wait(tasks);
    final deduped = <String, NewsSignal>{};
    for (final signal in batches.expand((items) => items)) {
      final key = '${signal.title}|${signal.source}|${signal.publishedAt}';
      deduped.putIfAbsent(key, () => signal);
    }
    final signals = deduped.values.toList()
      ..sort((left, right) => right.publishedAt.compareTo(left.publishedAt));
    return signals.take(20).toList();
  }

  Future<List<NewsSignal>> _safeSignalFetch(
    Future<List<NewsSignal>> Function() action,
  ) async {
    try {
      return await action();
    } catch (_) {
      return const <NewsSignal>[];
    }
  }

  Future<List<NewsSignal>> _fetchAnnouncements(StockTarget target) async {
    final uri =
        Uri.parse(
          'https://np-anotice-stock.eastmoney.com/api/security/ann',
        ).replace(
          queryParameters: <String, String>{
            'sr': '-1',
            'page_size': '2',
            'page_index': '1',
            'ann_type': 'A',
            'client_source': 'web',
            'stock_list': target.code,
          },
        );
    final payload = await _getEastMoneyRealtimePayload(
      uri,
      callbackPrefix: 'stockQuote',
    );
    final data = payload['data'] is Map
        ? Map<String, dynamic>.from(payload['data'] as Map)
        : <String, dynamic>{};
    final list = data['list'] as List<dynamic>? ?? <dynamic>[];
    return list
        .whereType<Map>()
        .map((entry) {
          final item = Map<String, dynamic>.from(entry);
          final artCode = item['art_code']?.toString() ?? '';
          final title = _stripEmTags(
            item['title_ch']?.toString() ?? item['title']?.toString() ?? '',
          );
          return NewsSignal(
            title: title,
            source: '东方财富公告',
            publishedAt: _eastMoneyNoticeTime(item),
            url: artCode.isEmpty
                ? ''
                : 'https://data.eastmoney.com/notices/detail/${target.code}/$artCode.html',
            credibility: '【已公告】',
            targetCode: target.code,
            targetName: target.name,
            summary: title,
          );
        })
        .where((signal) => signal.title.isNotEmpty)
        .toList();
  }

  String _eastMoneyNoticeTime(Map<String, dynamic> item) {
    final displayTime = item['display_time']?.toString() ?? '';
    final normalizedDisplay = displayTime.replaceFirstMapped(
      RegExp(r':(\d{3})$'),
      (match) => '.${match[1]}',
    );
    final parsedDisplay = DateTime.tryParse(
      normalizedDisplay.replaceFirst(' ', 'T'),
    );
    if (parsedDisplay != null) {
      return parsedDisplay.toIso8601String();
    }
    final noticeDate = item['notice_date']?.toString() ?? '';
    final parsedNoticeDate = DateTime.tryParse(
      noticeDate.split(' ').first.replaceFirst(' ', 'T'),
    );
    return (parsedNoticeDate ?? DateTime.now()).toIso8601String();
  }

  Future<List<NewsSignal>> _fetchMediaNews(StockTarget target) async {
    final callbackName = _eastMoneyCallbackName('mediaNews');
    final param = jsonEncode(<String, dynamic>{
      'uid': '',
      'keyword': target.name,
      'type': <String>['cmsArticleWeb'],
      'client': 'web',
      'clientType': 'web',
      'param': <String, dynamic>{
        'cmsArticleWeb': <String, dynamic>{
          'searchScope': 'default',
          'sort': 'default',
          'pageIndex': 1,
          'pageSize': 3,
          'preTag': '',
          'postTag': '',
        },
      },
    });
    final uri = Uri.parse('https://search-api-web.eastmoney.com/search/jsonp')
        .replace(
          queryParameters: <String, String>{'cb': callbackName, 'param': param},
        );
    final payload = await _getJsonpPayload(uri);
    if (payload.isEmpty) {
      return const <NewsSignal>[];
    }
    final result = payload['result'] is Map
        ? Map<String, dynamic>.from(payload['result'] as Map)
        : <String, dynamic>{};
    final list = result['cmsArticleWeb'] as List<dynamic>? ?? <dynamic>[];
    final threshold = DateTime.now().subtract(const Duration(days: 7));
    return list
        .whereType<Map>()
        .map((entry) {
          final item = Map<String, dynamic>.from(entry);
          final publishedAt =
              _parseMaybeDate(item['date']?.toString()) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final media = item['mediaName']?.toString() ?? '媒体';
          final title = _stripEmTags(item['title']?.toString() ?? '');
          final summary = _stripEmTags(item['content']?.toString() ?? '');
          final rawUrl = item['url']?.toString() ?? '';
          final normalizedUrl = rawUrl.startsWith('http://')
              ? rawUrl.replaceFirst('http://', 'https://')
              : rawUrl;
          return NewsSignal(
            title: title,
            source: media,
            publishedAt: publishedAt.toIso8601String(),
            url: normalizedUrl,
            credibility: '【媒体报道·$media】',
            targetCode: target.code,
            targetName: target.name,
            summary: summary,
          );
        })
        .where((signal) {
          final published = _parseMaybeDate(signal.publishedAt);
          return signal.title.isNotEmpty &&
              published != null &&
              !published.isBefore(threshold);
        })
        .toList();
  }

  Future<List<NewsSignal>> _fetchTencentUsNews(StockTarget target) async {
    final symbol = _tencentSymbolForTarget(target);
    if (symbol == null || !symbol.startsWith('us')) {
      return const <NewsSignal>[];
    }
    const variableName = 'finance_news';
    final uri =
        Uri.parse(
          'https://proxy.finance.qq.com/ifzqgtimg/appstock/news/info/search',
        ).replace(
          queryParameters: <String, String>{
            'page': '1',
            'symbol': symbol,
            'n': '5',
            '_var': variableName,
            '_appName': 'web',
            'type': '2',
            '_appver': '1.0',
          },
        );
    final payload = await _getJsonVarPayload(uri, variableName);
    if (tryParseNum(payload['code']) != 0) {
      return const <NewsSignal>[];
    }
    final data = payload['data'] is Map
        ? Map<String, dynamic>.from(payload['data'] as Map)
        : <String, dynamic>{};
    final list = data['data'] as List<dynamic>? ?? <dynamic>[];
    final threshold = DateTime.now().subtract(const Duration(days: 10));
    return list
        .whereType<Map>()
        .map((entry) {
          final item = Map<String, dynamic>.from(entry);
          final publishedAt =
              _parseMaybeDate(item['time']?.toString()) ??
              _dateFromUnixSeconds(item['predictTimestamp']) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final title = _stripEmTags(item['title']?.toString() ?? '');
          final rawSource = item['src']?.toString().trim() ?? '';
          final source = rawSource.isNotEmpty ? rawSource : '腾讯美股';
          final rawUrl = item['url']?.toString() ?? '';
          final normalizedUrl = rawUrl.startsWith('http://')
              ? rawUrl.replaceFirst('http://', 'https://')
              : rawUrl;
          return NewsSignal(
            title: title,
            source: source,
            publishedAt: publishedAt.toIso8601String(),
            url: normalizedUrl,
            credibility: '【美股媒体·$source】',
            targetCode: target.code,
            targetName: target.name,
            summary: _stripEmTags(item['summary']?.toString() ?? title),
          );
        })
        .where((signal) {
          final published = _parseMaybeDate(signal.publishedAt);
          return signal.title.isNotEmpty &&
              published != null &&
              !published.isBefore(threshold);
        })
        .toList();
  }

  Future<List<NewsSignal>> _fetchNasdaqSymbolNews(StockTarget target) async {
    final code = _usTickerForTarget(target);
    if (code.isEmpty || code == 'NDX100' || code == 'NDX') {
      return const <NewsSignal>[];
    }
    final uri =
        Uri.parse(
          'https://www.nasdaq.com/api/news/topic/articlebysymbol',
        ).replace(
          queryParameters: <String, String>{
            'q': '$code|STOCKS',
            'offset': '0',
            'limit': '5',
            'fallback': 'true',
          },
        );
    final payload = await _getJsonPayload(uri);
    final data = payload['data'] is Map
        ? Map<String, dynamic>.from(payload['data'] as Map)
        : <String, dynamic>{};
    final rows = data['rows'] as List<dynamic>? ?? <dynamic>[];
    final threshold = DateTime.now().subtract(const Duration(days: 10));
    return rows
        .whereType<Map>()
        .map((entry) {
          final item = Map<String, dynamic>.from(entry);
          final created =
              _parseNasdaqNewsDate(item['created']?.toString()) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final publisher = item['publisher']?.toString().trim();
          final source = publisher?.isNotEmpty == true ? publisher! : 'Nasdaq';
          final rawUrl = item['url']?.toString() ?? '';
          final url = rawUrl.startsWith('http')
              ? rawUrl
              : 'https://www.nasdaq.com$rawUrl';
          final title = _stripEmTags(item['title']?.toString() ?? '');
          return NewsSignal(
            title: title,
            source: source,
            publishedAt: created.toIso8601String(),
            url: url,
            credibility: '【NASDAQ媒体·$source】',
            targetCode: target.code,
            targetName: target.name,
            summary: _stripEmTags(item['description']?.toString() ?? title),
          );
        })
        .where((signal) {
          final published = _parseMaybeDate(signal.publishedAt);
          return signal.title.isNotEmpty &&
              published != null &&
              !published.isBefore(threshold);
        })
        .toList();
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

  DateTime? _parseMaybeDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(raw.replaceFirst(' ', 'T'));
  }

  DateTime? _dateFromUnixSeconds(dynamic raw) {
    final seconds = tryParseNum(raw);
    if (seconds == null || seconds <= 0) {
      return null;
    }
    return DateTime.fromMillisecondsSinceEpoch((seconds * 1000).round());
  }

  DateTime? _parseNasdaqNewsDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final normalized = raw.replaceAll(',', '').trim();
    final match = RegExp(
      r'^([A-Za-z]{3})\s+(\d{1,2})\s+(\d{4})$',
    ).firstMatch(normalized);
    if (match == null) {
      return _parseMaybeDate(normalized);
    }
    final month = const <String, int>{
      'Jan': 1,
      'Feb': 2,
      'Mar': 3,
      'Apr': 4,
      'May': 5,
      'Jun': 6,
      'Jul': 7,
      'Aug': 8,
      'Sep': 9,
      'Oct': 10,
      'Nov': 11,
      'Dec': 12,
    }[match.group(1)];
    final day = int.tryParse(match.group(2) ?? '');
    final year = int.tryParse(match.group(3) ?? '');
    if (month == null || day == null || year == null) {
      return null;
    }
    return DateTime(year, month, day);
  }

  String _stripEmTags(String value) {
    return value.replaceAll(RegExp(r'</?em>'), '').trim();
  }

  Future<StockQuote?> _fetchQuoteByCode(String code) async {
    final normalized = code.trim();
    if (normalized.isEmpty) {
      return null;
    }
    StockQuote? eastMoneyQuote;
    StockQuote? tencentQuote;

    if (kIsWeb) {
      try {
        tencentQuote = await _fetchTencentQuoteByCode(normalized);
      } catch (_) {
        tencentQuote = null;
      }
      if (_hasUsableRealtimeQuote(tencentQuote)) {
        return _normalizedQuote(tencentQuote);
      }
      try {
        eastMoneyQuote = await _fetchEastMoneyQuoteByCode(normalized);
      } catch (_) {
        eastMoneyQuote = null;
      }
      if (_hasUsableRealtimeQuote(eastMoneyQuote)) {
        return _normalizedQuote(eastMoneyQuote);
      }
      return _normalizedQuote(tencentQuote ?? eastMoneyQuote);
    }

    try {
      eastMoneyQuote = await _fetchEastMoneyQuoteByCode(normalized);
    } catch (_) {
      eastMoneyQuote = null;
    }
    if (_hasUsableRealtimeQuote(eastMoneyQuote)) {
      return _normalizedQuote(eastMoneyQuote);
    }
    try {
      tencentQuote = await _fetchTencentQuoteByCode(normalized);
    } catch (_) {
      tencentQuote = null;
    }
    if (tencentQuote != null && _hasUsableRealtimeQuote(tencentQuote)) {
      final preferredName = _normalizeQuoteName(
        eastMoneyQuote?.name,
        fallback: normalized,
      );
      final merged = tencentQuote.copyWith(
        name: _normalizeQuoteName(tencentQuote.name, fallback: preferredName),
      );
      return _normalizedQuote(merged);
    }
    return _normalizedQuote(eastMoneyQuote ?? tencentQuote);
  }

  // ignore: unused_element
  Future<StockQuote?> _fetchQuoteByTarget(StockTarget target) async {
    final tencentSymbol = _tencentSymbolForTarget(target);
    StockQuote? tencentQuote;
    if (tencentSymbol != null && tencentSymbol.startsWith('us')) {
      try {
        tencentQuote = await _fetchTencentQuoteBySymbol(
          tencentSymbol,
          fallbackCode: target.code,
          fallbackName: target.name,
        );
        if (_hasUsableRealtimeQuote(tencentQuote)) {
          return tencentQuote;
        }
      } catch (_) {
        // Fall back to EastMoney below.
        tencentQuote = null;
      }
    }
    final secId = target.secId.trim();
    if (secId.isEmpty) {
      return _fetchQuoteByCode(target.code);
    }
    StockQuote? eastMoneyQuote;
    try {
      eastMoneyQuote = await _fetchEastMoneyQuoteBySecId(
        secId,
        fallbackCode: target.code,
        fallbackName: target.name,
      );
      if (_hasUsableRealtimeQuote(eastMoneyQuote)) {
        return eastMoneyQuote;
      }
    } catch (_) {
      eastMoneyQuote = null;
    }
    if (tencentQuote == null) {
      try {
        final fallbackSymbol = _tencentSymbolForTarget(target);
        tencentQuote = fallbackSymbol == null
            ? null
            : await _fetchTencentQuoteBySymbol(
                fallbackSymbol,
                fallbackCode: target.code,
                fallbackName: target.name,
              );
      } catch (_) {
        tencentQuote = null;
      }
    }
    if (_hasUsableRealtimeQuote(tencentQuote)) {
      final preferredName = _normalizeQuoteName(
        eastMoneyQuote?.name,
        fallback: target.name.trim().isEmpty ? target.code : target.name,
      );
      return tencentQuote!.copyWith(
        name: _normalizeQuoteName(tencentQuote.name, fallback: preferredName),
      );
    }
    return eastMoneyQuote ?? tencentQuote;
  }

  String _quoteCacheKeyForTarget(StockTarget target) {
    final secId = target.secId.trim();
    if (secId.isNotEmpty) {
      return secId;
    }
    return target.code.trim();
  }

  String _eastMoneySecIdForCode(String code) {
    if (code.startsWith('6')) {
      return '1.$code';
    }
    return '0.$code';
  }

  Future<StockQuote?> _fetchEastMoneyQuoteByCode(String code) async {
    return _fetchEastMoneyQuoteBySecId(
      _eastMoneySecIdForCode(code),
      fallbackCode: code,
      fallbackName: code,
    );
  }

  Future<StockQuote?> _fetchEastMoneyQuoteBySecId(
    String secId, {
    required String fallbackCode,
    required String fallbackName,
  }) async {
    final uri = Uri.parse('https://push2.eastmoney.com/api/qt/stock/get')
        .replace(
          queryParameters: <String, String>{
            'fltt': '2',
            'invt': '2',
            'secid': secId,
            'fields': 'f57,f58,f43,f48,f169,f170,f60,f86',
            'ut': 'b2884a393a59ad64002292a3e90d46a5',
          },
        );
    final payload = await _getJsonPayload(uri);
    final data = payload['data'] is Map
        ? Map<String, dynamic>.from(payload['data'] as Map)
        : <String, dynamic>{};
    if (data.isEmpty) {
      return null;
    }
    return StockQuote(
      code: data['f57']?.toString() ?? fallbackCode,
      name: _normalizeQuoteName(
        data['f58']?.toString(),
        fallback: fallbackName,
      ),
      currentPrice: tryParseNum(data['f43']),
      previousClose: tryParseNum(data['f60']),
      quoteTime: data['f86']?.toString(),
      changeAmount: tryParseNum(data['f169']),
      changePct: tryParseNum(data['f170']),
      tradeAmountYuan: tryParseNum(data['f48']),
    );
  }

  Future<StockQuote?> _fetchTencentQuoteByCode(String code) async {
    final symbol = _tencentSymbolForCode(code);
    if (symbol == null) {
      return null;
    }
    return _fetchTencentQuoteBySymbol(
      symbol,
      fallbackCode: code,
      fallbackName: code,
    );
  }

  Future<StockQuote?> _fetchTencentQuoteBySymbol(
    String symbol, {
    required String fallbackCode,
    required String fallbackName,
  }) async {
    if (kIsWeb) {
      final payload = await eastMoneyLoadGlobals(
        Uri.parse('https://qt.gtimg.cn/q=$symbol'),
        <String>['v_$symbol'],
      );
      return _parseTencentQuoteRecord(
        payload['v_$symbol']?.toString() ?? '',
        fallbackCode: fallbackCode,
        fallbackName: fallbackName,
      );
    }
    final uri = Uri.parse('https://qt.gtimg.cn/q=$symbol');
    final response = await _client
        .get(
          uri,
          headers: <String, String>{
            if (!kIsWeb) ..._headers,
            'Referer': 'https://gu.qq.com/',
          },
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }
    final text = _decodeTencentQuoteResponse(response);
    final match = RegExp(
      r'v_[A-Za-z0-9]+="([^"]+)";',
      multiLine: true,
    ).firstMatch(text);
    return _parseTencentQuoteRecord(
      match?.group(1) ?? '',
      fallbackCode: fallbackCode,
      fallbackName: fallbackName,
    );
  }

  // ignore: unused_element
  Future<Map<String, StockQuote>> _fetchTencentQuotesByCodesBatch(
    List<String> codes,
  ) async {
    final symbolByCode = <String, String>{
      for (final code in codes)
        if (_tencentSymbolForCode(code) != null)
          code: _tencentSymbolForCode(code)!,
    };
    final codeBySymbol = <String, String>{
      for (final entry in symbolByCode.entries) entry.value: entry.key,
    };
    final symbols = symbolByCode.values.toList();
    if (symbols.isEmpty) {
      return const <String, StockQuote>{};
    }
    final uri = Uri.parse('https://qt.gtimg.cn/q=${symbols.join(',')}');
    final result = <String, StockQuote>{};
    if (kIsWeb) {
      final payload = await eastMoneyLoadGlobals(uri, <String>[
        for (final symbol in symbols) 'v_$symbol',
      ]);
      for (final symbol in symbols) {
        final quote = _parseTencentQuoteRecord(
          payload['v_$symbol']?.toString() ?? '',
          fallbackCode: codeBySymbol[symbol],
          fallbackName: codeBySymbol[symbol],
        );
        if (quote != null) {
          result[quote.code] = quote;
        }
      }
      return result;
    }

    final response = await _client
        .get(
          uri,
          headers: <String, String>{
            ..._headers,
            'Referer': 'https://gu.qq.com/',
          },
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return const <String, StockQuote>{};
    }
    final text = _decodeTencentQuoteResponse(response);
    for (final match in RegExp(
      r'v_[A-Za-z0-9]+="([^"]*)";',
      multiLine: true,
    ).allMatches(text)) {
      final raw = match.group(1) ?? '';
      final quote = _parseTencentQuoteRecord(raw);
      if (quote != null) {
        result[quote.code] = quote;
      }
    }
    return result;
  }

  bool _hasUsableRealtimeQuote(StockQuote? quote) {
    if (quote == null) {
      return false;
    }
    return quote.changePct != null || quote.currentPrice != null;
  }

  String? _tencentSymbolForCode(String code) {
    if (code.isEmpty) {
      return null;
    }
    final normalized = code.trim();
    if (normalized == 'NDX100' || normalized == 'NDX' || normalized == '.NDX') {
      return 'usNDX';
    }
    if (RegExp(r'^[A-Z]{1,6}(?:[.-][A-Z])?$').hasMatch(normalized)) {
      return 'us${normalized.split(RegExp(r'[.-]')).first}';
    }
    if (code.startsWith('6')) {
      return 'sh$code';
    }
    if (code.startsWith('9') || code.startsWith('8') || code.startsWith('4')) {
      return 'bj$code';
    }
    return 'sz$code';
  }

  String? _tencentSymbolForTarget(StockTarget target) {
    final marketSymbol = target.marketSymbol.trim();
    if (marketSymbol.startsWith('us')) {
      if (target.code == 'NDX100' || marketSymbol == 'usNDX100') {
        return 'usNDX';
      }
      return marketSymbol.replaceAll('.', '');
    }
    return _tencentSymbolForCode(target.code);
  }

  String? _sinaSymbolForTarget(StockTarget target) {
    final code = target.code.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      return null;
    }
    if (code.startsWith('6')) {
      return 'sh$code';
    }
    if (code.startsWith('0') || code.startsWith('2') || code.startsWith('3')) {
      return 'sz$code';
    }
    return null;
  }

  String _usTickerForTarget(StockTarget target) {
    final symbol = _tencentSymbolForTarget(target);
    if (symbol != null && symbol.startsWith('us')) {
      return symbol.substring(2).replaceAll(RegExp(r'[^A-Z0-9]'), '');
    }
    return target.code.replaceAll(RegExp(r'[^A-Z0-9]'), '');
  }

  bool _isUsTarget(StockTarget target) {
    return _tencentSymbolForTarget(target)?.startsWith('us') == true ||
        target.secId.startsWith('100.') ||
        target.secId.startsWith('105.');
  }

  StockQuote? _parseTencentQuoteRecord(
    String raw, {
    String? fallbackCode,
    String? fallbackName,
  }) {
    final fields = raw.split('~');
    if (fields.length < 33) {
      return null;
    }
    final tradeField = fields.cast<String>().firstWhere(
      (field) => field.split('/').length >= 3,
      orElse: () => '',
    );
    final code = _normalizeTencentQuoteCode(fields[2], fallbackCode);
    final fallback = fallbackName ?? fallbackCode ?? code;
    return StockQuote(
      code: code,
      name: _normalizeQuoteName(fields[1], fallback: fallback),
      currentPrice: tryParseNum(fields[3]),
      previousClose: tryParseNum(fields[4]),
      quoteTime: fields[30],
      changeAmount: tryParseNum(fields[31]),
      changePct: tryParseNum(fields[32]),
      tradeAmountYuan: tradeField.isEmpty
          ? tryParseNum(fields.length > 37 ? fields[37] : null)
          : tryParseNum(tradeField.split('/').last),
    );
  }

  StockQuote? _parseSinaQuoteRecord(
    String raw, {
    required String fallbackCode,
    required String fallbackName,
  }) {
    final fields = raw.split(',');
    if (fields.length < 32 || fields.first.trim().isEmpty) {
      return null;
    }
    final currentPrice = tryParseNum(fields[3]);
    final previousClose = tryParseNum(fields[2]);
    final changeAmount = currentPrice == null || previousClose == null
        ? null
        : currentPrice - previousClose;
    final changePct =
        changeAmount == null || previousClose == null || previousClose == 0
        ? null
        : changeAmount / previousClose * 100;
    final date = fields.length > 30 ? fields[30].trim() : '';
    final time = fields.length > 31 ? fields[31].trim() : '';
    return StockQuote(
      code: fallbackCode,
      name: _normalizeQuoteName(fields[0], fallback: fallbackName),
      currentPrice: currentPrice,
      previousClose: previousClose,
      quoteTime: date.isEmpty || time.isEmpty ? null : '$date $time',
      changeAmount: changeAmount,
      changePct: changePct,
      tradeAmountYuan: tryParseNum(fields[9]),
    );
  }

  String _normalizeTencentQuoteCode(String rawCode, String? fallbackCode) {
    final trimmed = rawCode.trim();
    if (trimmed.isEmpty) {
      return fallbackCode ?? '';
    }
    if (trimmed == '.NDX') {
      return fallbackCode ?? 'NDX100';
    }
    if (trimmed.contains('.')) {
      final first = trimmed.split('.').first;
      if (first.isNotEmpty) {
        return first;
      }
    }
    return trimmed;
  }

  int? _parseNullableInt(dynamic value) {
    final parsed = tryParseNum(value);
    return parsed?.toInt();
  }

  StockQuote? _normalizedQuote(StockQuote? quote) {
    if (quote == null) {
      return null;
    }
    final normalizedName = _normalizeQuoteName(
      quote.name,
      fallback: quote.code,
    );
    return quote.copyWith(
      name: stockDisplayNameForCode(quote.code, fallbackName: normalizedName),
    );
  }

  String _normalizeQuoteName(String? rawName, {required String fallback}) {
    final trimmed = rawName?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == '-' || trimmed == '--') {
      return fallback;
    }
    if (_looksLikeMojibake(trimmed)) {
      return fallback;
    }
    return trimmed;
  }

  bool _looksLikeMojibake(String value) {
    if (value.contains('�')) {
      return true;
    }
    return RegExp(
      r'[ÃÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖØÙÚÛÜÝÞßàáâãäåæçèéêëìíîïðñòóôõöøùúûüýþÿ]',
    ).hasMatch(value);
  }

  String _decodeTencentQuoteResponse(http.Response response) {
    if (kIsWeb) {
      return response.body;
    }
    final utf8Text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (!_looksLikeMojibake(utf8Text)) {
      return utf8Text;
    }
    return utf8Text;
  }
}

typedef MarketService = CpoMarketService;
