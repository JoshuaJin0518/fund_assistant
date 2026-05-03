part of '../services.dart';

class EastMoneyEtfFlowRepository implements EtfFlowRepository {
  EastMoneyEtfFlowRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  static const Map<String, String> _headers = <String, String>{
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36',
    'Accept': '*/*',
    'Referer': 'https://quote.eastmoney.com/',
  };
  static const Map<String, String> _h5Headers = <String, String>{
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36',
    'Accept': 'application/json,text/plain,*/*',
    'Referer': 'https://emdatah5.eastmoney.com/dc/zjlx/block',
  };
  static const String _eastMoneyUt = 'b2884a393a59ad64002292a3e90d46a5';
  static const String _eastMoneyBoardFlowUt =
      '8dec03ba335b81bf4ebdf7b29ec27d15';
  static const String _etfFs = 'b:MK0021,b:MK0022';
  static const String _fields = 'f2,f12,f13,f14,f3,f6,f20,f21,f62';
  static const String _topicFields =
      'f12,f14,f2,f3,f6,f62,f24,f25,f109,f110,f149,f160,f184,f66,f69,f72,f75,f78,f81,f84,f87,f204,f205,f124';
  static const String _industryBoardFs = 'm:90+s:4';
  static const String _conceptBoardFs = 'm:90+t:3';
  static const int _topicDisplayLimit = 40;
  static const int _shareDisclosureEtfsPerTheme = 1;
  static const int _shareDisclosureThemeLimit = 10;
  static const Duration _shareDisclosureCacheTtl = Duration(hours: 4);

  final Map<String, _CachedShareDisclosure> _shareDisclosureCache =
      <String, _CachedShareDisclosure>{};
  final Map<String, Map<String, _EtfShareHistoryPoint>> _sseEtfShareCache =
      <String, Map<String, _EtfShareHistoryPoint>>{};

  @override
  Future<EtfFlowSnapshot> fetchSnapshot({
    Map<String, EtfShareBaseline> shareBaselines =
        const <String, EtfShareBaseline>{},
  }) async {
    final now = DateTime.now();
    var baseItems = <EtfFlowItem>[];
    late final SourceStatus etfRealtimeStatus;
    try {
      final rows = await _fetchEtfRows();
      baseItems = rows
          .map((row) => _parseItem(row, shareBaselines: shareBaselines))
          .whereType<EtfFlowItem>()
          .where(_isListedEtf)
          .toList();
      baseItems = _rankAndClassify(baseItems);
      etfRealtimeStatus = SourceStatus(
        id: 'eastmoney_etf_realtime',
        label: '东方财富实时行情',
        quality: baseItems.isEmpty
            ? DataQuality.degraded
            : DataQuality.complete,
        message: baseItems.isEmpty
            ? 'ETF实时列表返回为空，已继续尝试行业/概念板块题材资金。'
            : '已获取${baseItems.length}只场内ETF实时行情、成交额和盘中主力资金。',
        updatedAtIso: now.toIso8601String(),
        details: baseItems.isEmpty
            ? const <String>['东方财富H5行情列表返回为空']
            : const <String>['emdatah5 getZDYLBData', '当前价/成交额/主力净流/涨跌幅'],
      );
    } catch (error) {
      etfRealtimeStatus = SourceStatus(
        id: 'eastmoney_etf_realtime',
        label: '东方财富实时行情',
        quality: DataQuality.degraded,
        message: 'ETF实时列表暂不可用，已继续尝试行业/概念板块题材资金。',
        updatedAtIso: now.toIso8601String(),
        details: <String>[_compactEndpointError(error)],
      );
    }

    var sourceStatuses = <SourceStatus>[etfRealtimeStatus];

    final valuationResult = await _fetchIndexValuationsSafely(now, baseItems);
    sourceStatuses = <SourceStatus>[...sourceStatuses, valuationResult.status];

    final shareDisclosureResult = await _fetchShareDisclosuresSafely(
      baseItems,
      now,
    );
    sourceStatuses = <SourceStatus>[
      ...sourceStatuses,
      shareDisclosureResult.status,
    ];
    final enrichedItems = _rankAndClassify(
      baseItems
          .map(
            (item) => _withShareDisclosure(item, shareDisclosureResult.values),
          )
          .toList(),
    );

    final topicResult = await _fetchTopicSignalsSafely(
      enrichedItems,
      now,
      valuationResult.values,
    );
    sourceStatuses = <SourceStatus>[...sourceStatuses, topicResult.status];

    final buckets = _bucketItems(enrichedItems);
    final themes = _buildThemes(enrichedItems);
    final themeSignals = _buildThemeSignals(
      items: enrichedItems,
      indexValuations: valuationResult.values,
      sourceStatuses: sourceStatuses,
    );
    final digest = _buildRuleDigest(
      updatedAt: now,
      items: enrichedItems,
      themes: themes,
      topicSignals: topicResult.signals,
      themeSignals: themeSignals,
      buckets: buckets,
    );
    return EtfFlowSnapshot(
      updatedAt: now,
      items: enrichedItems,
      themes: themes,
      topicSignals: topicResult.signals,
      themeSignals: themeSignals,
      buckets: buckets,
      digest: digest,
      sourceStatuses: sourceStatuses,
    );
  }

  @visibleForTesting
  EtfFlowSnapshot buildSnapshotFromRows(
    List<Map<String, dynamic>> rows, {
    DateTime? updatedAt,
    Map<String, EtfShareBaseline> shareBaselines =
        const <String, EtfShareBaseline>{},
    Map<String, EtfShareFlowDisclosure> shareDisclosures =
        const <String, EtfShareFlowDisclosure>{},
    Map<String, EtfRunIndexValuation> indexValuations =
        const <String, EtfRunIndexValuation>{},
    List<EtfTopicSignal> topicSignals = const <EtfTopicSignal>[],
  }) {
    final now = updatedAt ?? DateTime.now();
    final baseItems = rows
        .map((row) => _parseItem(row, shareBaselines: shareBaselines))
        .whereType<EtfFlowItem>()
        .where(_isListedEtf)
        .map((item) => _withShareDisclosure(item, shareDisclosures))
        .toList();
    final rankedItems = _rankAndClassify(baseItems);
    final buckets = _bucketItems(rankedItems);
    final themes = _buildThemes(rankedItems);
    final sourceStatuses = <SourceStatus>[
      SourceStatus(
        id: 'eastmoney_etf_realtime',
        label: '东方财富实时行情',
        updatedAtIso: now.toIso8601String(),
      ),
      SourceStatus(
        id: 'eastmoney_fund_share_flow',
        label: '东方财富规模变动',
        quality: shareDisclosures.isEmpty
            ? DataQuality.partial
            : DataQuality.complete,
        message: shareDisclosures.isEmpty ? '测试样本未提供份额流向。' : '测试样本已提供份额流向。',
        updatedAtIso: now.toIso8601String(),
      ),
      SourceStatus(
        id: 'etf_run_index_valuation',
        label: 'ETF.run指数估值',
        quality: indexValuations.isEmpty
            ? DataQuality.partial
            : DataQuality.complete,
        message: indexValuations.isEmpty ? '测试样本未提供位置热度。' : '测试样本已提供位置热度。',
        updatedAtIso: now.toIso8601String(),
      ),
      SourceStatus(
        id: 'eastmoney_topic_board_flow',
        label: '东方财富题材资金',
        quality: topicSignals.isEmpty
            ? DataQuality.partial
            : DataQuality.complete,
        message: topicSignals.isEmpty ? '测试样本使用ETF估算题材。' : '测试样本已提供题材资金。',
        updatedAtIso: now.toIso8601String(),
      ),
    ];
    final themeSignals = _buildThemeSignals(
      items: rankedItems,
      indexValuations: indexValuations,
      sourceStatuses: sourceStatuses,
    );
    final effectiveTopicSignals = topicSignals.isEmpty
        ? _buildFallbackTopicSignalsFromItems(rankedItems)
        : topicSignals;
    return EtfFlowSnapshot(
      updatedAt: now,
      items: rankedItems,
      themes: themes,
      topicSignals: effectiveTopicSignals,
      themeSignals: themeSignals,
      buckets: buckets,
      digest: _buildRuleDigest(
        updatedAt: now,
        items: rankedItems,
        themes: themes,
        topicSignals: effectiveTopicSignals,
        themeSignals: themeSignals,
        buckets: buckets,
      ),
      sourceStatuses: sourceStatuses,
    );
  }

  @visibleForTesting
  List<EtfTopicSignal> buildTopicSignalsFromBoardRowsForTest(
    List<Map<String, dynamic>> rows, {
    List<Map<String, dynamic>> etfRows = const <Map<String, dynamic>>[],
    Map<String, EtfRunIndexValuation> indexValuations =
        const <String, EtfRunIndexValuation>{},
  }) {
    final etfItems = _rankAndClassify(
      etfRows
          .map(
            (row) => _parseItem(
              row,
              shareBaselines: const <String, EtfShareBaseline>{},
            ),
          )
          .whereType<EtfFlowItem>()
          .where(_isListedEtf)
          .toList(),
    );
    final byCode = <String, _TopicBoardRow>{};
    for (final row in rows) {
      final parsed = _parseTopicBoardRow(row, sourceLabel: '测试板块');
      if (parsed != null) {
        byCode[parsed.boardCode] = parsed;
      }
    }
    final signals = <EtfTopicSignal>[];
    final definitionsByCode = <String, _TopicDefinition>{
      for (final definition in _topicDefinitions)
        if (definition.boardCode.isNotEmpty) definition.boardCode: definition,
    };
    for (final definition in _topicDefinitions) {
      final row = byCode[definition.boardCode];
      if (row == null && definition.boardCode.isNotEmpty) {
        continue;
      }
      final signal = row == null
          ? _buildTopicSignalFromRepresentatives(
              definition,
              etfItems,
              indexValuations,
            )
          : _buildTopicSignal(definition, row, etfItems, indexValuations);
      if (signal != null) {
        signals.add(signal);
      }
    }
    for (final row in byCode.values) {
      if (definitionsByCode.containsKey(row.boardCode)) {
        continue;
      }
      final definition = _topicDefinitionForBoardRow(row, definitionsByCode);
      signals.add(
        _buildTopicSignal(definition, row, etfItems, indexValuations),
      );
    }
    signals.sort((left, right) => right.score.compareTo(left.score));
    return signals;
  }

  @visibleForTesting
  Map<String, double> parseTopicHeatScoresForTest(
    List<Map<String, dynamic>> conceptPayloads,
  ) {
    final conceptHits = <String, double>{};
    for (var index = 0; index < conceptPayloads.length; index += 1) {
      final concept = conceptPayloads[index];
      final boardCode = concept['conceptId']?.toString().trim() ?? '';
      if (boardCode.isEmpty) {
        continue;
      }
      final hitCount = tryParseNum(concept['hitCount']) ?? 1;
      conceptHits[boardCode] =
          (conceptHits[boardCode] ?? 0) +
          math.log(hitCount + 1) * math.max(1.0, 101.0 - index);
    }
    return _normalizeTopicHeatScores(conceptHits);
  }

  @visibleForTesting
  Future<Map<String, double>> fetchTopicHeatScoresForTest() {
    return _fetchTopicHeatScores();
  }

  @visibleForTesting
  Future<EtfShareHistoryFlow?> fetchEtfShareHistoryFlowForTest(
    EtfFlowItem item,
  ) {
    return _fetchEtfShareHistoryFlow(item);
  }

  @visibleForTesting
  EtfThemeFlowRow topicFlowRowFromShareChangeForTest({
    required double? shareChangePct5d,
    required double? shareChangeValueYuan5d,
    required EtfTopicCoverageStatus coverageStatus,
  }) {
    return _topicFlowRowFromShareChange(
      shareChangePct5d: shareChangePct5d,
      shareChangeValueYuan5d: shareChangeValueYuan5d,
      coverageStatus: coverageStatus,
    );
  }

  Future<List<Map<String, dynamic>>> _fetchEtfRows() async {
    final payload = await _getFirstPayload(
      _etfUris(),
      callbackPrefix: 'etfFlow',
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

  List<Uri> _etfUris() {
    final query = <String, String>{
      'pn': '1',
      'pz': '5000',
      'po': '1',
      'np': '1',
      'fid': 'f62',
      'fs': _etfFs,
      'fields': _fields,
      'fltt': '2',
      'ut': _eastMoneyUt,
    };
    return <Uri>[
      _eastMoneyH5FlowUri(query),
      Uri.https('push2.eastmoney.com', '/api/qt/clist/get', query),
      Uri.https('76.push2.eastmoney.com', '/api/qt/clist/get', query),
    ];
  }

  Future<_TopicSignalResult> _fetchTopicSignalsSafely(
    List<EtfFlowItem> etfItems,
    DateTime now,
    Map<String, EtfRunIndexValuation> indexValuations,
  ) async {
    try {
      final rows = await _fetchTopicBoardRows();
      final heatByBoardCode = await _fetchTopicHeatScoresSafely();
      final definitionsByCode = <String, _TopicDefinition>{
        for (final definition in _topicDefinitions)
          if (definition.boardCode.isNotEmpty) definition.boardCode: definition,
      };
      final baseSignals = rows.map((row) {
        final definition = _topicDefinitionForBoardRow(row, definitionsByCode);
        return _buildTopicSignal(
          definition,
          row,
          etfItems,
          indexValuations,
          heatPercentile: heatByBoardCode[row.boardCode],
        );
      }).toList();
      final historyCandidates = _selectTopicHistoryCandidates(baseSignals);
      final historyCandidateCodes = historyCandidates
          .map((signal) => signal.boardCode)
          .toSet();
      final candidateRows = rows
          .where((row) => historyCandidateCodes.contains(row.boardCode))
          .toList();
      final shareFlowByTopicKey = await _fetchTopicShareFlowsSafely(
        candidateRows,
        etfItems,
        definitionsByCode,
      );
      final shareCandidates = candidateRows.map((row) {
        final definition = _topicDefinitionForBoardRow(row, definitionsByCode);
        return _buildTopicSignal(
          definition,
          row,
          etfItems,
          indexValuations,
          heatPercentile: heatByBoardCode[row.boardCode],
          shareFlow: shareFlowByTopicKey[definition.key],
        );
      }).toList();
      final enrichedCandidates = await Future.wait(
        shareCandidates.map((signal) => _withTopicHistorySafely(signal)),
      );
      final rankedCandidates = _withTopicReturnRanks(enrichedCandidates);
      final signals = _selectTopTopicCandidates(rankedCandidates);
      signals.sort((left, right) => right.score.compareTo(left.score));
      return _TopicSignalResult(
        signals: signals,
        status: SourceStatus(
          id: 'eastmoney_topic_board_flow',
          label: '东方财富题材资金',
          quality: signals.isEmpty
              ? DataQuality.degraded
              : DataQuality.complete,
          message: signals.isEmpty
              ? '未获取到可展示题材资金，题材矩阵暂不可用。'
              : '已获取${signals.length}个全市场行业/概念板块信号；矩阵行按近5个交易日ETF份额，列按价格位置和近1年涨幅分位。',
          updatedAtIso: now.toIso8601String(),
          details: <String>[
            '行业板块 fs=$_industryBoardFs',
            '概念板块 fs=$_conceptBoardFs',
            heatByBoardCode.isEmpty ? '股吧人气暂未接入' : '股吧前100热门股概念热度已聚合',
            '先按成交/资金/趋势选候选，再用代表ETF份额和板块历史位置落矩阵',
          ],
        ),
      );
    } catch (error) {
      final fallbackSignals = _buildFallbackTopicSignalsFromItems(etfItems);
      return _TopicSignalResult(
        signals: fallbackSignals,
        status: SourceStatus(
          id: 'eastmoney_topic_board_flow',
          label: '东方财富题材资金',
          quality: fallbackSignals.isEmpty
              ? DataQuality.degraded
              : DataQuality.partial,
          message: fallbackSignals.isEmpty
              ? '东方财富板块资金不可用，题材矩阵暂不可用。'
              : '东方财富板块资金不可用，临时用ETF代表产品估算题材，结果仅作参考。',
          updatedAtIso: now.toIso8601String(),
          details: <String>[describeError(error)],
        ),
      );
    }
  }

  Future<List<_TopicBoardRow>> _fetchTopicBoardRows() async {
    final industryRows = await _fetchTopicBoardRowsForSource(
      fs: _industryBoardFs,
      sourceLabel: '行业板块',
      callbackPrefix: 'topicIndustry',
    );
    final conceptRows = await _fetchTopicBoardRowsForSource(
      fs: _conceptBoardFs,
      sourceLabel: '概念板块',
      callbackPrefix: 'topicConcept',
    );
    final byCode = <String, _TopicBoardRow>{};
    for (final row in <_TopicBoardRow>[...industryRows, ...conceptRows]) {
      byCode.putIfAbsent(row.boardCode, () => row);
    }
    return byCode.values.toList();
  }

  Future<List<_TopicBoardRow>> _fetchTopicBoardRowsForSource({
    required String fs,
    required String sourceLabel,
    required String callbackPrefix,
  }) async {
    final rows = <_TopicBoardRow>[];
    var total = 0;
    const pageSize = 100;
    for (var page = 1; page <= 20; page += 1) {
      final payload = await _getFirstPayload(
        _topicBoardUris(fs, page: page, pageSize: pageSize),
        callbackPrefix: callbackPrefix,
      );
      final data = payload['data'] is Map
          ? Map<String, dynamic>.from(payload['data'] as Map)
          : <String, dynamic>{};
      total = intFromJson(data['total']);
      final diff = data['diff'] as List<dynamic>? ?? <dynamic>[];
      rows.addAll(
        diff.whereType<Map>().map((entry) {
          return _parseTopicBoardRow(
            Map<String, dynamic>.from(entry),
            sourceLabel: sourceLabel,
          );
        }).whereType<_TopicBoardRow>(),
      );
      if (diff.length < pageSize || (total > 0 && rows.length >= total)) {
        break;
      }
    }
    return rows;
  }

  List<Uri> _topicBoardUris(
    String fs, {
    required int page,
    int pageSize = 100,
  }) {
    final query = <String, String>{
      'pn': page.toString(),
      'pz': pageSize.toString(),
      'po': '1',
      'np': '1',
      'invt': '2',
      'fid': 'f62',
      'fs': fs,
      'stat': '1',
      'fields': _topicFields,
      'fltt': '2',
      'ut': _eastMoneyBoardFlowUt,
    };
    return <Uri>[
      _eastMoneyH5FlowUri(query),
      Uri.https('push2.eastmoney.com', '/api/qt/clist/get', query),
      Uri.https('76.push2.eastmoney.com', '/api/qt/clist/get', query),
    ];
  }

  Uri _eastMoneyH5FlowUri(Map<String, String> query) {
    return Uri.https('emdatah5.eastmoney.com', '/dc/ZJLX/getZDYLBData', query);
  }

  Future<Map<String, double>> _fetchTopicHeatScoresSafely() async {
    try {
      return await _fetchTopicHeatScores();
    } catch (_) {
      return const <String, double>{};
    }
  }

  Future<Map<String, double>> _fetchTopicHeatScores() async {
    final payload = await _postEastMoneyJson(
      Uri.https('emappdata.eastmoney.com', '/stockrank/getAllCurrentList'),
      body: const <String, dynamic>{
        'appId': 'appId01',
        'globalId': '786e4c21-70dc-435a-93bb-38',
        'marketType': '',
        'pageNo': 1,
        'pageSize': 100,
      },
    );
    final rankRows = _mapRowsFromPayload(payload['data']);
    final conceptHits = <String, double>{};
    final stockRows = rankRows.take(60).toList();
    for (var index = 0; index < stockRows.length; index += 1) {
      final stockCode = stockRows[index]['sc']?.toString().trim() ?? '';
      if (stockCode.isEmpty) {
        continue;
      }
      final weight = math.max(1.0, 101.0 - index);
      try {
        final detail = await _postEastMoneyJson(
          Uri.https(
            'emappdata.eastmoney.com',
            '/stockrank/getHotStockRankList',
          ),
          body: <String, dynamic>{
            'appId': 'appId01',
            'globalId': '786e4c21-70dc-435a-93bb-38',
            'srcSecurityCode': stockCode,
          },
        );
        final concepts = _mapRowsFromPayload(detail['data']);
        for (final concept in concepts.take(6)) {
          final boardCode = concept['conceptId']?.toString().trim() ?? '';
          if (boardCode.isEmpty) {
            continue;
          }
          final hitCount = tryParseNum(concept['hitCount']) ?? 1;
          conceptHits[boardCode] =
              (conceptHits[boardCode] ?? 0) + math.log(hitCount + 1) * weight;
        }
      } catch (_) {
        continue;
      }
    }
    if (conceptHits.isEmpty) {
      return const <String, double>{};
    }
    return _normalizeTopicHeatScores(conceptHits);
  }

  Map<String, double> _normalizeTopicHeatScores(Map<String, double> scores) {
    if (scores.isEmpty) {
      return const <String, double>{};
    }
    final maxHeat = scores.values.fold<double>(0, math.max);
    if (maxHeat <= 0) {
      return const <String, double>{};
    }
    return <String, double>{
      for (final entry in scores.entries)
        entry.key: (entry.value / maxHeat).clamp(0.0, 1.0).toDouble(),
    };
  }

  List<Map<String, dynamic>> _mapRowsFromPayload(Object? value) {
    if (value is! List) {
      return const <Map<String, dynamic>>[];
    }
    final rows = <Map<String, dynamic>>[];
    for (final entry in value) {
      if (entry is Map<String, dynamic>) {
        rows.add(entry);
      } else if (entry is Map) {
        rows.add(Map<String, dynamic>.from(entry));
      }
    }
    return rows;
  }

  Future<Map<String, dynamic>> _postEastMoneyJson(
    Uri uri, {
    required Map<String, dynamic> body,
  }) async {
    if (kIsWeb) {
      return eastMoneyPostJson(uri, body: body);
    }
    final response = await _client
        .post(
          uri,
          headers: const <String, String>{
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36',
            'Accept': 'application/json,text/plain,*/*',
            'Origin': 'https://guba.eastmoney.com',
            'Referer': 'https://guba.eastmoney.com/rank/',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('东财人气接口异常：HTTP ${response.statusCode}');
    }
    return _decodeEastMoneyJson(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );
  }

  _TopicBoardRow? _parseTopicBoardRow(
    Map<String, dynamic> row, {
    required String sourceLabel,
  }) {
    final boardCode = row['f12']?.toString().trim() ?? '';
    final name = row['f14']?.toString().trim() ?? '';
    if (boardCode.isEmpty || name.isEmpty) {
      return null;
    }
    return _TopicBoardRow(
      boardCode: boardCode,
      name: name,
      sourceLabel: sourceLabel,
      currentPrice: tryParseNum(row['f2']),
      changePct: tryParseNum(row['f3']),
      recent60ReturnPct: tryParseNum(row['f24']),
      oneYearReturnPct: tryParseNum(row['f25']),
      recent10ReturnPct: tryParseNum(row['f109']),
      recent20ReturnPct: tryParseNum(row['f110']),
      recent5ReturnPct: tryParseNum(row['f149']),
      yearToDateReturnPct: tryParseNum(row['f160']),
      turnoverAmountYuan: tryParseNum(row['f6']) ?? 0,
      mainNetFlowYuan: tryParseNum(row['f62']) ?? 0,
    );
  }

  EtfTopicSignal _buildTopicSignal(
    _TopicDefinition definition,
    _TopicBoardRow row,
    List<EtfFlowItem> etfItems,
    Map<String, EtfRunIndexValuation> indexValuations, {
    double? heatPercentile,
    _TopicShareFlow? shareFlow,
  }) {
    final representatives = _representativeEtfsForTopic(definition, etfItems);
    final valuation = _valuationForTopicDefinition(
      definition,
      indexValuations,
      representatives,
    );
    final valuationPercentile =
        valuation?.pePercentile ?? valuation?.pbPercentile;
    final positionPercentile = valuationPercentile;
    final oneYearReturn = row.oneYearReturnPct ?? valuation?.return52WeekPct;
    final fallbackPositionPercentile =
        positionPercentile ?? _topicPricePositionFromBoardRow(row);
    final resolvedHeatPercentile = heatPercentile ?? valuation?.heatPercentile;
    final coverageStatus =
        shareFlow?.coverageStatus ??
        (representatives.isEmpty
            ? EtfTopicCoverageStatus.missingRepresentativeEtf
            : EtfTopicCoverageStatus.missingShareHistory);
    final shareFlowScore = shareFlow?.score;
    final rowBucket = _topicFlowRowFromShareChange(
      shareChangePct5d: shareFlow?.shareChangePct5d,
      shareChangeValueYuan5d: shareFlow?.shareChangeValueYuan5d,
      coverageStatus: coverageStatus,
    );
    return EtfTopicSignal(
      key: definition.key,
      name: definition.name,
      boardCode: definition.boardCode,
      sourceLabel: row.sourceLabel,
      mainNetFlowYuan: row.mainNetFlowYuan,
      turnoverAmountYuan: row.turnoverAmountYuan,
      changePct: row.changePct,
      recent60ReturnPct: row.recent60ReturnPct,
      oneYearReturnPct: oneYearReturn,
      return1yPct: oneYearReturn,
      yearToDateReturnPct: row.yearToDateReturnPct,
      valuationPositionPct: fallbackPositionPercentile,
      valuationPercentile: valuationPercentile,
      positionPercentile: fallbackPositionPercentile,
      heatPercentile: resolvedHeatPercentile,
      shareFlowScore: shareFlowScore,
      shareChangePct5d: shareFlow?.shareChangePct5d,
      shareChangeValueYuan5d: shareFlow?.shareChangeValueYuan5d,
      coverageStatus: coverageStatus,
      flowSourceLabel: switch (coverageStatus) {
        EtfTopicCoverageStatus.complete => '近5个交易日代表ETF份额',
        EtfTopicCoverageStatus.missingRepresentativeEtf => '缺代表ETF',
        EtfTopicCoverageStatus.missingShareHistory => '缺近6个交易日份额历史',
      },
      rowBucket: rowBucket,
      styleColumn: _topicStyleColumnFor(
        valuationPositionPct: fallbackPositionPercentile,
        oneYearReturnPct: oneYearReturn,
        return1yRankPct: null,
      ),
      score: _topicScore(
        mainNetFlowYuan: row.mainNetFlowYuan,
        turnoverAmountYuan: row.turnoverAmountYuan,
        changePct: row.changePct,
        recent60ReturnPct: row.recent60ReturnPct,
        oneYearReturnPct: oneYearReturn,
        positionPercentile: fallbackPositionPercentile,
        heatPercentile: resolvedHeatPercentile,
        shareFlowScore: shareFlowScore,
        coverageStatus: coverageStatus,
      ),
      representativeEtfs: representatives,
    );
  }

  _TopicDefinition _topicDefinitionForBoardRow(
    _TopicBoardRow row,
    Map<String, _TopicDefinition> definitionsByCode,
  ) {
    final existing = definitionsByCode[row.boardCode];
    if (existing != null) {
      return existing;
    }
    final matchedThemeKeys = _themeDefinitions
        .where(
          (definition) => definition.aliases.any(
            (alias) => row.name.toUpperCase().contains(alias.toUpperCase()),
          ),
        )
        .map((definition) => definition.key)
        .toList();
    return _TopicDefinition(
      key: 'board_${row.boardCode}',
      name: row.name,
      boardCode: row.boardCode,
      etfThemeKeys: matchedThemeKeys,
      etfAliases: _topicEtfAliasesForBoardName(row.name),
      valuationKeys: <String>[row.name],
    );
  }

  List<String> _topicEtfAliasesForBoardName(String name) {
    final aliases = <String>{name};
    for (final token in _topicNameTokens(name)) {
      if (token.length >= 2) {
        aliases.add(token);
      }
    }
    final normalized = name.toUpperCase();
    void addIfContains(String fragment, Iterable<String> values) {
      if (normalized.contains(fragment.toUpperCase())) {
        aliases.addAll(values);
      }
    }

    addIfContains('CPO', <String>['CPO', '光模块', '光通信', '通信', '5G']);
    addIfContains('光模块', <String>['光模块', 'CPO', '光通信', '通信', '5G']);
    addIfContains('光通信', <String>['光通信', 'CPO', '通信', '5G']);
    addIfContains('算力', <String>['算力', '人工智能', 'AI', '云计算', '数据']);
    addIfContains('数据中心', <String>['数据中心', '云计算', '人工智能', 'AI']);
    addIfContains('数据安全', <String>['数据安全', '云计算', '人工智能', 'AI']);
    addIfContains('AI', <String>['AI', '人工智能', '云计算', '软件']);
    addIfContains('低空', <String>['低空', '航空', '航天', '军工']);
    addIfContains('卫星', <String>['卫星', '航天', '军工', '通信']);
    addIfContains('航天', <String>['航天', '航空', '军工', '卫星']);
    addIfContains('航空', <String>['航空', '航天', '军工']);
    addIfContains('无人机', <String>['无人机', '军工', '航空', '航天']);
    addIfContains('商业航天', <String>['商业航天', '航天', '卫星', '军工']);
    addIfContains('半导体', <String>['半导体', '芯片', '集成电路', '半导']);
    addIfContains('芯片', <String>['芯片', '半导体', '集成电路']);
    addIfContains('封装', <String>['封装', '半导体', '芯片']);
    addIfContains('机器人', <String>['机器人', '智能机器']);
    addIfContains('新能源车', <String>['新能源车', '新能源汽车', '电池', '储能']);
    addIfContains('新能源', <String>['新能源', '电池', '储能', '光伏']);
    addIfContains('储能', <String>['储能', '电池', '新能源电池']);
    addIfContains('电池', <String>['电池', '储能', '新能源电池']);
    addIfContains('光伏', <String>['光伏', '太阳能', '新能源']);
    addIfContains('医疗', <String>['医疗', '医药', '创新药']);
    addIfContains('医药', <String>['医药', '医疗', '创新药']);
    addIfContains('消费电子', <String>['消费电子', '电子']);
    addIfContains('通信', <String>['通信', '5G', 'CPO', '光模块']);
    addIfContains('证券', <String>['证券', '券商']);
    addIfContains('银行', <String>['银行']);
    addIfContains('稀土', <String>['稀土', '有色']);
    addIfContains('有色', <String>['有色', '有色金属', '稀土']);
    addIfContains('黄金', <String>['黄金']);
    return aliases.where((alias) => alias.trim().isNotEmpty).toList();
  }

  List<String> _topicNameTokens(String name) {
    return name
        .split(RegExp(r'[·/、（）()\-\s_]+'))
        .map((token) => token.trim())
        .where((token) => token.isNotEmpty)
        .toList();
  }

  double? _topicPricePositionFromBoardRow(_TopicBoardRow row) {
    final current = row.currentPrice;
    if (current == null || current <= 0) {
      return null;
    }
    final returns = <double>[
      if (row.recent5ReturnPct != null) row.recent5ReturnPct!,
      if (row.recent10ReturnPct != null) row.recent10ReturnPct!,
      if (row.recent20ReturnPct != null) row.recent20ReturnPct!,
      if (row.recent60ReturnPct != null) row.recent60ReturnPct!,
      if (row.yearToDateReturnPct != null) row.yearToDateReturnPct!,
      if (row.oneYearReturnPct != null) row.oneYearReturnPct!,
    ].where((value) => value > -95).toList();
    if (returns.length < 3) {
      return null;
    }
    final impliedBasePrices = returns
        .map((value) => current / (1 + value / 100))
        .where((value) => value.isFinite && value > 0)
        .toList();
    if (impliedBasePrices.isEmpty) {
      return null;
    }
    final low = math.min(
      current,
      impliedBasePrices.fold<double>(current, math.min),
    );
    final high = math.max(
      current,
      impliedBasePrices.fold<double>(current, math.max),
    );
    if (high <= low) {
      return null;
    }
    return ((current - low) / (high - low)).clamp(0.0, 1.0).toDouble();
  }

  EtfTopicSignal? _buildTopicSignalFromRepresentatives(
    _TopicDefinition definition,
    List<EtfFlowItem> etfItems,
    Map<String, EtfRunIndexValuation> indexValuations,
  ) {
    final representatives = _representativeEtfsForTopic(definition, etfItems);
    if (representatives.isEmpty) {
      return null;
    }
    final turnover = representatives.fold<double>(
      0,
      (sum, item) => sum + (item.turnoverAmount ?? 0),
    );
    final netFlow = representatives.fold<double>(
      0,
      (sum, item) => sum + (item.intradayMainNetFlow ?? 0),
    );
    final change = _weightedTopicChange(representatives);
    final valuation = _valuationForTopicDefinition(
      definition,
      indexValuations,
      representatives,
    );
    final valuationPercentile =
        valuation?.pePercentile ?? valuation?.pbPercentile;
    final positionPercentile = valuationPercentile;
    final heatPercentile = valuation?.heatPercentile;
    final coverageStatus = EtfTopicCoverageStatus.missingShareHistory;
    const shareFlowScore = null;
    final rowBucket = _topicFlowRowFromShareChange(
      shareChangePct5d: null,
      shareChangeValueYuan5d: null,
      coverageStatus: coverageStatus,
    );
    return EtfTopicSignal(
      key: definition.key,
      name: definition.name,
      boardCode: definition.boardCode,
      sourceLabel: 'ETF代表产品',
      mainNetFlowYuan: netFlow,
      turnoverAmountYuan: turnover,
      changePct: change,
      oneYearReturnPct: valuation?.return52WeekPct,
      valuationPercentile: valuationPercentile,
      positionPercentile: positionPercentile,
      heatPercentile: heatPercentile,
      shareFlowScore: shareFlowScore,
      flowSourceLabel: '缺近6个交易日份额历史',
      coverageStatus: coverageStatus,
      rowBucket: rowBucket,
      styleColumn: _topicStyleColumnFor(
        valuationPositionPct: positionPercentile,
        oneYearReturnPct: valuation?.return52WeekPct,
        return1yRankPct: null,
      ),
      score: _topicScore(
        mainNetFlowYuan: netFlow,
        turnoverAmountYuan: turnover,
        changePct: change,
        recent60ReturnPct: null,
        oneYearReturnPct: valuation?.return52WeekPct,
        positionPercentile: positionPercentile,
        heatPercentile: heatPercentile,
        shareFlowScore: shareFlowScore,
        coverageStatus: coverageStatus,
      ),
      representativeEtfs: representatives,
    );
  }

  List<EtfFlowItem> _representativeEtfsForTopic(
    _TopicDefinition definition,
    List<EtfFlowItem> etfItems,
  ) {
    if (definition.etfThemeKeys.isEmpty && definition.etfAliases.isEmpty) {
      return const <EtfFlowItem>[];
    }
    final matches = etfItems.where((item) {
      return _topicEtfMatchScore(definition, item) > 0;
    }).toList();
    matches.sort((left, right) {
      final scoreCompare = _topicEtfMatchScore(
        definition,
        right,
      ).compareTo(_topicEtfMatchScore(definition, left));
      if (scoreCompare != 0) {
        return scoreCompare;
      }
      final turnoverCompare = (right.turnoverAmount ?? 0).compareTo(
        left.turnoverAmount ?? 0,
      );
      if (turnoverCompare != 0) {
        return turnoverCompare;
      }
      return right.score.compareTo(left.score);
    });
    return matches.take(3).toList();
  }

  int _topicEtfMatchScore(_TopicDefinition definition, EtfFlowItem item) {
    var score = 0;
    if (definition.etfThemeKeys.contains(item.themeKey)) {
      score += 100;
    }
    final name = item.name.toUpperCase();
    final themeName = item.themeName.toUpperCase();
    for (final alias in definition.etfAliases) {
      final normalizedAlias = alias.toUpperCase().trim();
      if (normalizedAlias.isEmpty) {
        continue;
      }
      if (name.contains(normalizedAlias)) {
        score += math.min(80, normalizedAlias.length * 8);
      } else if (themeName.contains(normalizedAlias)) {
        score += math.min(40, normalizedAlias.length * 5);
      }
    }
    return score;
  }

  EtfRunIndexValuation? _valuationForTopicDefinition(
    _TopicDefinition definition,
    Map<String, EtfRunIndexValuation> valuations,
    List<EtfFlowItem> representatives,
  ) {
    for (final key in definition.valuationKeys) {
      final valuation = valuations[key];
      if (valuation != null) {
        return valuation;
      }
    }
    for (final item in representatives) {
      final valuation = _valuationForTheme(item, valuations);
      if (valuation != null) {
        return valuation;
      }
    }
    return null;
  }

  Future<Map<String, _TopicShareFlow>> _fetchTopicShareFlowsSafely(
    List<_TopicBoardRow> rows,
    List<EtfFlowItem> etfItems,
    Map<String, _TopicDefinition> definitionsByCode,
  ) async {
    final result = <String, _TopicShareFlow>{};
    for (final row in rows) {
      final definition = _topicDefinitionForBoardRow(row, definitionsByCode);
      final representatives = _representativeEtfsForTopic(definition, etfItems);
      if (representatives.isEmpty) {
        result[definition.key] = const _TopicShareFlow(
          coverageStatus: EtfTopicCoverageStatus.missingRepresentativeEtf,
        );
        continue;
      }
      final flows = <_EtfShareHistoryFlow>[];
      for (final item in representatives) {
        try {
          final flow = await _fetchEtfShareHistoryFlow(item);
          if (flow != null) {
            flows.add(flow);
          }
        } catch (_) {
          continue;
        }
      }
      if (flows.isEmpty) {
        result[definition.key] = const _TopicShareFlow(
          coverageStatus: EtfTopicCoverageStatus.missingShareHistory,
        );
        continue;
      }
      result[definition.key] = _weightedTopicShareFlow(flows);
    }
    return result;
  }

  _TopicShareFlow _weightedTopicShareFlow(List<_EtfShareHistoryFlow> flows) {
    var totalWeight = 0.0;
    var weightedPct = 0.0;
    var totalValueYuan = 0.0;
    for (final flow in flows) {
      final weight = math.max(flow.turnoverAmountYuan, 1);
      weightedPct += flow.shareChangePct5d * weight;
      totalValueYuan += flow.shareChangeValueYuan5d;
      totalWeight += weight;
    }
    if (totalWeight <= 0) {
      return const _TopicShareFlow(
        coverageStatus: EtfTopicCoverageStatus.missingShareHistory,
      );
    }
    final pct = weightedPct / totalWeight;
    return _TopicShareFlow(
      coverageStatus: EtfTopicCoverageStatus.complete,
      shareChangePct5d: pct,
      shareChangeValueYuan5d: totalValueYuan,
      score: pct,
    );
  }

  Future<_EtfShareHistoryFlow?> _fetchEtfShareHistoryFlow(
    EtfFlowItem item,
  ) async {
    return _fetchExchangeEtfShareHistoryFlow(item);
  }

  Future<_EtfShareHistoryFlow?> _fetchExchangeEtfShareHistoryFlow(
    EtfFlowItem item,
  ) {
    if (item.market == 1) {
      return _fetchSseEtfShareHistoryFlow(item);
    }
    if (item.market == 0) {
      return _fetchSzseEtfShareHistoryFlow(item);
    }
    return Future<_EtfShareHistoryFlow?>.value();
  }

  Future<_EtfShareHistoryFlow?> _fetchSseEtfShareHistoryFlow(
    EtfFlowItem item,
  ) async {
    final points = <_EtfShareHistoryPoint>[];
    final seenDates = <String>{};
    final now = DateTime.now();
    for (var offset = 0; offset < 35 && points.length < 6; offset += 1) {
      final cursor = now.subtract(Duration(days: offset));
      final date = _compactDate(cursor);
      try {
        final point = await _fetchSseEtfSharePoint(item, date);
        if (point != null && seenDates.add(point.dateKey)) {
          points.add(point);
        }
      } catch (_) {
        continue;
      }
    }
    if (points.length < 6) {
      return null;
    }
    points.sort((left, right) => left.dateKey.compareTo(right.dateKey));
    return _etfShareHistoryFlowFromPoints(
      points.skip(points.length - 6).toList(),
      item,
    );
  }

  Future<_EtfShareHistoryPoint?> _fetchSseEtfSharePoint(
    EtfFlowItem item,
    String statDate,
  ) async {
    final rowsByCode = await _fetchSseEtfSharePointsForDate(statDate);
    return rowsByCode[item.code];
  }

  Future<Map<String, _EtfShareHistoryPoint>> _fetchSseEtfSharePointsForDate(
    String statDate,
  ) async {
    final cached = _sseEtfShareCache[statDate];
    if (cached != null) {
      return cached;
    }
    final payload = await _getJsonPayload(
      Uri.https('query.sse.com.cn', '/commonQuery.do', <String, String>{
        'isPagination': 'true',
        'pageHelp.pageSize': '1200',
        'pageHelp.pageNo': '1',
        'pageHelp.beginPage': '1',
        'pageHelp.cacheSize': '1',
        'pageHelp.endPage': '1',
        'sqlId': 'COMMON_SSE_ZQPZ_ETFZL_XXPL_ETFGM_SEARCH_L',
        'STAT_DATE': _hyphenDate(statDate),
      }),
    );
    final rows = _rowsFromPagedPayload(payload);
    final result = <String, _EtfShareHistoryPoint>{};
    for (final row in rows) {
      final code = row['SEC_CODE']?.toString().trim();
      final sharesWan = tryParseNum(row['TOT_VOL']);
      if (code == null || code.isEmpty || sharesWan == null || sharesWan <= 0) {
        continue;
      }
      result[code] = _EtfShareHistoryPoint(
        dateKey: statDate,
        close: 1,
        turnoverAmountYuan: 0,
        shares: sharesWan * 10000,
      );
    }
    _sseEtfShareCache[statDate] = result;
    return result;
  }

  Future<_EtfShareHistoryFlow?> _fetchSzseEtfShareHistoryFlow(
    EtfFlowItem item,
  ) async {
    final end = DateTime.now();
    final start = end.subtract(const Duration(days: 35));
    final payload = await _getJsonPayload(
      Uri.https('www.szse.cn', '/api/report/ShowReport/data', <String, String>{
        'SHOWTYPE': 'JSON',
        'CATALOGID': 'scsj_fund_jjgm',
        'jjlb': 'ETF',
        'txtDm': item.code,
        'txtStart': _hyphenDate(_compactDate(start)),
        'txtEnd': _hyphenDate(_compactDate(end)),
      }),
    );
    final rows = _rowsFromSzsePayload(payload);
    final points = rows
        .where((row) => row['fund_code']?.toString().trim() == item.code)
        .map((row) => _parseSzseEtfSharePoint(row, item))
        .whereType<_EtfShareHistoryPoint>()
        .toList();
    final unique = <String, _EtfShareHistoryPoint>{};
    for (final point in points) {
      unique[point.dateKey] = point;
    }
    final sorted = unique.values.toList()
      ..sort((left, right) => left.dateKey.compareTo(right.dateKey));
    if (sorted.length < 6) {
      return null;
    }
    return _etfShareHistoryFlowFromPoints(
      sorted.skip(sorted.length - 6).toList(),
      item,
    );
  }

  _EtfShareHistoryPoint? _parseSzseEtfSharePoint(
    Map<String, dynamic> row,
    EtfFlowItem item,
  ) {
    final sharesWan = tryParseNum(row['current_size']);
    final rawDate = row['size_date']?.toString();
    if (sharesWan == null || sharesWan <= 0 || rawDate == null) {
      return null;
    }
    final dateKey = rawDate.replaceAll('-', '');
    if (dateKey.length != 8) {
      return null;
    }
    return _EtfShareHistoryPoint(
      dateKey: dateKey,
      close: item.price ?? 1,
      turnoverAmountYuan: item.turnoverAmount ?? 0,
      shares: sharesWan * 10000,
    );
  }

  _EtfShareHistoryFlow? _etfShareHistoryFlowFromPoints(
    List<_EtfShareHistoryPoint> points,
    EtfFlowItem item,
  ) {
    if (points.length < 6) {
      return null;
    }
    final latest = points.last;
    final base = points[points.length - 6];
    if (base.shares <= 0 || latest.close <= 0) {
      return null;
    }
    final shareChange = latest.shares - base.shares;
    return EtfShareHistoryFlow(
      shareChangePct5d: shareChange / base.shares * 100,
      shareChangeValueYuan5d: shareChange * latest.close,
      turnoverAmountYuan: item.turnoverAmount ?? latest.turnoverAmountYuan,
    );
  }

  Future<dynamic> _getJsonPayload(Uri uri) async {
    if (kIsWeb) {
      return eastMoneyFetchJsonValue(uri);
    }
    final response = await _client
        .get(uri, headers: _exchangeHeadersFor(uri))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('ETF份额接口异常：HTTP ${response.statusCode}');
    }
    return jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
  }

  Map<String, String> _exchangeHeadersFor(Uri uri) {
    if (uri.host == 'query.sse.com.cn') {
      return const <String, String>{
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Accept': 'application/json,text/plain,*/*',
        'Referer': 'https://www.sse.com.cn/market/funddata/volumn/etfvolumn/',
      };
    }
    if (uri.host == 'www.szse.cn') {
      return const <String, String>{
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Accept': 'application/json,text/plain,*/*',
        'Referer': 'https://www.szse.cn/market/fund/volume/etf/index.html',
      };
    }
    return _headers;
  }

  List<Map<String, dynamic>> _rowsFromPagedPayload(dynamic payload) {
    if (payload is! Map) {
      return const <Map<String, dynamic>>[];
    }
    final result = payload['result'];
    if (result is List) {
      return result
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
    }
    final pageHelp = payload['pageHelp'];
    if (pageHelp is Map && pageHelp['data'] is List) {
      return (pageHelp['data'] as List)
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
    }
    return const <Map<String, dynamic>>[];
  }

  List<Map<String, dynamic>> _rowsFromSzsePayload(dynamic payload) {
    if (payload is! List || payload.isEmpty || payload.first is! Map) {
      return const <Map<String, dynamic>>[];
    }
    final first = Map<String, dynamic>.from(payload.first as Map);
    final data = first['data'];
    if (data is! List) {
      return const <Map<String, dynamic>>[];
    }
    return data
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  String _compactDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}'
        '${date.month.toString().padLeft(2, '0')}'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String _hyphenDate(String compactDate) {
    if (compactDate.length != 8) {
      return compactDate;
    }
    return '${compactDate.substring(0, 4)}-'
        '${compactDate.substring(4, 6)}-'
        '${compactDate.substring(6, 8)}';
  }

  Future<EtfTopicSignal> _withTopicHistorySafely(EtfTopicSignal signal) async {
    try {
      final returns = await _fetchTopicHistoryReturns(signal.boardCode);
      final recent60 = signal.recent60ReturnPct ?? returns.recent60ReturnPct;
      final oneYear =
          returns.return1yPct ?? signal.return1yPct ?? signal.oneYearReturnPct;
      final valuationPosition =
          returns.valuationPositionPct ??
          signal.valuationPositionPct ??
          signal.positionPercentile;
      final heat = signal.heatPercentile ?? _heatPercentileFromReturn(oneYear);
      return signal.copyWith(
        recent60ReturnPct: recent60,
        oneYearReturnPct: oneYear,
        return1yPct: oneYear,
        yearToDateReturnPct: returns.yearToDateReturnPct,
        valuationPositionPct: valuationPosition,
        positionPercentile: valuationPosition,
        heatPercentile: heat,
        styleColumn: _topicStyleColumnFor(
          valuationPositionPct: valuationPosition,
          oneYearReturnPct: oneYear,
          return1yRankPct: null,
        ),
        score: _topicScore(
          mainNetFlowYuan: signal.mainNetFlowYuan,
          turnoverAmountYuan: signal.turnoverAmountYuan,
          changePct: signal.changePct,
          recent60ReturnPct: recent60,
          oneYearReturnPct: oneYear,
          positionPercentile: valuationPosition,
          heatPercentile: heat,
          shareFlowScore: signal.shareFlowScore,
          coverageStatus: signal.coverageStatus,
        ),
      );
    } catch (_) {
      final recent60 = signal.recent60ReturnPct;
      final oneYear = signal.return1yPct ?? signal.oneYearReturnPct;
      final valuationPosition =
          signal.valuationPositionPct ?? signal.positionPercentile;
      final heat = signal.heatPercentile ?? _heatPercentileFromReturn(oneYear);
      return signal.copyWith(
        return1yPct: oneYear,
        oneYearReturnPct: oneYear,
        valuationPositionPct: valuationPosition,
        positionPercentile: valuationPosition,
        heatPercentile: heat,
        styleColumn: _topicStyleColumnFor(
          valuationPositionPct: valuationPosition,
          oneYearReturnPct: oneYear,
          return1yRankPct: null,
        ),
        score: _topicScore(
          mainNetFlowYuan: signal.mainNetFlowYuan,
          turnoverAmountYuan: signal.turnoverAmountYuan,
          changePct: signal.changePct,
          recent60ReturnPct: recent60,
          oneYearReturnPct: oneYear,
          positionPercentile: valuationPosition,
          heatPercentile: heat,
          shareFlowScore: signal.shareFlowScore,
          coverageStatus: signal.coverageStatus,
        ),
      );
    }
  }

  List<EtfTopicSignal> _selectTopTopicCandidates(
    List<EtfTopicSignal> signals, {
    int limit = _topicDisplayLimit,
  }) {
    final byCode = <String, EtfTopicSignal>{};
    for (final signal in signals) {
      if (!_isDisplayableTopicSignal(signal)) {
        continue;
      }
      final existing = byCode[signal.boardCode];
      if (existing == null || signal.score > existing.score) {
        byCode[signal.boardCode] = signal;
      }
    }
    final candidates = byCode.values.toList();
    final inflow =
        candidates
            .where((signal) => signal.rowBucket == EtfThemeFlowRow.inflow)
            .toList()
          ..sort(_compareTopicOpportunity);
    final watch =
        candidates
            .where((signal) => signal.rowBucket == EtfThemeFlowRow.watch)
            .toList()
          ..sort(_compareTopicOpportunity);
    final outflow =
        candidates
            .where((signal) => signal.rowBucket == EtfThemeFlowRow.outflow)
            .toList()
          ..sort(_compareTopicRisk);

    final selected = <String, EtfTopicSignal>{};
    void addTopics(Iterable<EtfTopicSignal> values, int maxCount) {
      if (maxCount <= 0 || selected.length >= limit) {
        return;
      }
      var added = 0;
      for (final signal in values) {
        if (selected.containsKey(signal.boardCode)) {
          continue;
        }
        selected[signal.boardCode] = signal;
        added += 1;
        if (selected.length >= limit || added >= maxCount) {
          return;
        }
      }
    }

    addTopics(inflow, math.min(26, limit));
    addTopics(watch, math.min(8, limit - selected.length));
    addTopics(outflow, math.min(6, limit - selected.length));
    final remaining =
        candidates
            .where((signal) => !selected.containsKey(signal.boardCode))
            .toList()
          ..sort(_compareTopicOpportunity);
    addTopics(remaining, limit - selected.length);
    return selected.values.toList();
  }

  List<EtfTopicSignal> _withTopicReturnRanks(List<EtfTopicSignal> signals) {
    final withReturns =
        signals.where((signal) => signal.return1yPct != null).toList()..sort(
          (left, right) => left.return1yPct!.compareTo(right.return1yPct!),
        );
    final rankByCode = <String, double>{};
    if (withReturns.length == 1) {
      rankByCode[withReturns.single.boardCode] = 1;
    } else {
      for (var index = 0; index < withReturns.length; index += 1) {
        rankByCode[withReturns[index].boardCode] =
            index / (withReturns.length - 1);
      }
    }
    return signals.map((signal) {
      final rank = rankByCode[signal.boardCode];
      final styleColumn = _topicStyleColumnFor(
        valuationPositionPct: signal.valuationPositionPct,
        oneYearReturnPct: signal.return1yPct ?? signal.oneYearReturnPct,
        return1yRankPct: rank,
      );
      return signal.copyWith(
        heatPercentile: rank ?? signal.heatPercentile,
        styleColumn: styleColumn,
        score: _topicScore(
          mainNetFlowYuan: signal.mainNetFlowYuan,
          turnoverAmountYuan: signal.turnoverAmountYuan,
          changePct: signal.changePct,
          recent60ReturnPct: signal.recent60ReturnPct,
          oneYearReturnPct: signal.return1yPct ?? signal.oneYearReturnPct,
          positionPercentile: signal.valuationPositionPct,
          heatPercentile: rank ?? signal.heatPercentile,
          shareFlowScore: signal.shareFlowScore,
          coverageStatus: signal.coverageStatus,
        ),
      );
    }).toList();
  }

  List<EtfTopicSignal> _selectTopicHistoryCandidates(
    List<EtfTopicSignal> signals, {
    int limit = 120,
  }) {
    final byCode = <String, EtfTopicSignal>{};
    for (final signal in signals) {
      if (!_isDisplayableTopicSignal(signal)) {
        continue;
      }
      final existing = byCode[signal.boardCode];
      if (existing == null ||
          _topicPreHistoryScore(signal) > _topicPreHistoryScore(existing)) {
        byCode[signal.boardCode] = signal;
      }
    }
    final ranked = byCode.values.toList()
      ..sort(
        (left, right) =>
            _topicPreHistoryScore(right).compareTo(_topicPreHistoryScore(left)),
      );
    return ranked.take(limit).toList();
  }

  bool _isDisplayableTopicSignal(EtfTopicSignal signal) {
    final name = signal.displayName.trim();
    if (name.isEmpty || signal.boardCode.isEmpty) {
      return false;
    }
    if (signal.turnoverAmountYuan < 1000000000) {
      return false;
    }
    return !_isNoisyTopicName(name);
  }

  bool _isNoisyTopicName(String name) {
    final normalized = name.toUpperCase().replaceAll('_', '');
    const blockedFragments = <String>[
      '融资融券',
      '富时罗素',
      '标准普尔',
      'MSCI',
      '沪股通',
      '深股通',
      'HS300',
      '中证500',
      '深成500',
      '上证180',
      '大盘股',
      '大盘成长',
      '大盘价值',
      '机构重仓',
      '基金重仓',
      '昨日',
      '年报预增',
      '预盈预增',
      '东方财富热股',
      '转债标的',
      '最近多板',
      '连板',
      '涨停',
      '首板',
      '破板',
      '一季报扭亏',
      '扭亏',
      '低价股',
      '业绩预增',
      '财报',
    ];
    return blockedFragments.any(normalized.contains);
  }

  int _compareTopicOpportunity(EtfTopicSignal left, EtfTopicSignal right) {
    final scoreCompare = _topicOpportunityScore(
      right,
    ).compareTo(_topicOpportunityScore(left));
    if (scoreCompare != 0) {
      return scoreCompare;
    }
    return right.turnoverAmountYuan.compareTo(left.turnoverAmountYuan);
  }

  int _compareTopicRisk(EtfTopicSignal left, EtfTopicSignal right) {
    final scoreCompare = _topicRiskScore(
      right,
    ).compareTo(_topicRiskScore(left));
    if (scoreCompare != 0) {
      return scoreCompare;
    }
    return left.mainNetFlowYuan.compareTo(right.mainNetFlowYuan);
  }

  double _topicOpportunityScore(EtfTopicSignal signal) {
    final flowYi = signal.mainNetFlowYuan / 100000000;
    final turnoverYi = signal.turnoverAmountYuan / 100000000;
    final change = signal.changePct ?? 0;
    final heat = signal.heatPercentile ?? 0;
    final recent = signal.recent60ReturnPct ?? 0;
    final year = signal.oneYearReturnPct ?? 0;
    final coveragePenalty =
        signal.coverageStatus == EtfTopicCoverageStatus.complete ? 0 : 180;
    return math.max(flowYi, 0) * 18 +
        math.log(math.max(turnoverYi, 1)) * 10 +
        math.max(change, 0) * 5 +
        math.max(recent, 0) * 3.5 +
        math.max(year, 0) * 1.0 +
        heat * 28 +
        math.max(signal.shareFlowScore ?? 0, 0) * 12 -
        coveragePenalty;
  }

  double _topicRiskScore(EtfTopicSignal signal) {
    final flowYi = signal.mainNetFlowYuan / 100000000;
    final turnoverYi = signal.turnoverAmountYuan / 100000000;
    final change = signal.changePct ?? 0;
    final heat = signal.heatPercentile ?? 0;
    final recent = signal.recent60ReturnPct ?? 0;
    final year = signal.oneYearReturnPct ?? 0;
    final coveragePenalty =
        signal.coverageStatus == EtfTopicCoverageStatus.complete ? 0 : 180;
    return math.max(-flowYi, 0) * 2.2 +
        math.log(math.max(turnoverYi, 1)) * 8 +
        math.max(change, 0) * 7 +
        math.max(recent, 0) * 5.5 +
        math.max(year, 0) * 0.8 +
        heat * 18 -
        coveragePenalty;
  }

  double _topicPreHistoryScore(EtfTopicSignal signal) {
    final flowYi = signal.mainNetFlowYuan / 100000000;
    final turnoverYi = signal.turnoverAmountYuan / 100000000;
    final change = signal.changePct ?? 0;
    final heat = signal.heatPercentile ?? 0;
    final recent = signal.recent60ReturnPct ?? 0;
    return math.max(flowYi, 0) * 10 +
        math.max(-flowYi, 0) * 2 +
        math.log(math.max(turnoverYi, 1)) * 12 +
        math.max(change, 0) * 8 +
        math.max(recent, 0) * 4 +
        heat * 30;
  }

  Future<_TopicHistoryReturns> _fetchTopicHistoryReturns(
    String boardCode,
  ) async {
    final query = <String, String>{
      'secid': '90.$boardCode',
      'ut': _eastMoneyUt,
      'fields1': 'f1,f2,f3,f4,f5,f6',
      'fields2': 'f51,f52,f53,f54,f55,f56,f57,f58',
      'klt': '101',
      'fqt': '0',
      'beg': '0',
      'end': '20500101',
      'lmt': '260',
    };
    final payload = await _getFirstPayload(<Uri>[
      Uri.https('91.push2his.eastmoney.com', '/api/qt/stock/kline/get', query),
      Uri.https('push2his.eastmoney.com', '/api/qt/stock/kline/get', query),
      Uri.https('push2.eastmoney.com', '/api/qt/stock/kline/get', query),
    ], callbackPrefix: 'topicKline');
    final data = payload['data'] is Map
        ? Map<String, dynamic>.from(payload['data'] as Map)
        : <String, dynamic>{};
    final klines = data['klines'] as List<dynamic>? ?? <dynamic>[];
    final closes = klines
        .map((entry) => entry.toString().split(','))
        .where((parts) => parts.length >= 3)
        .map((parts) => tryParseNum(parts[2]))
        .whereType<double>()
        .where((value) => value > 0)
        .toList();
    if (closes.length < 2) {
      return const _TopicHistoryReturns();
    }
    final last = closes.last;
    double? returnForLookback(int lookback) {
      if (closes.length <= lookback) {
        return null;
      }
      final base = closes[closes.length - lookback - 1];
      if (base <= 0) {
        return null;
      }
      return (last / base - 1) * 100;
    }

    final lookbackCloses = closes.length > 252
        ? closes.sublist(closes.length - 252)
        : closes;
    final low = lookbackCloses.reduce(math.min);
    final high = lookbackCloses.reduce(math.max);
    final position = high <= low
        ? null
        : ((last - low) / (high - low)).clamp(0.0, 1.0).toDouble();

    return _TopicHistoryReturns(
      recent60ReturnPct: returnForLookback(60),
      return1yPct: returnForLookback(math.min(250, closes.length - 1)),
      valuationPositionPct: position,
      yearToDateReturnPct: _yearToDateReturnPct(klines),
    );
  }

  double? _yearToDateReturnPct(List<dynamic> klines) {
    final parsed = <_TopicHistoryPoint>[];
    for (final entry in klines) {
      final parts = entry.toString().split(',');
      if (parts.length < 3) {
        continue;
      }
      final date = DateTime.tryParse(parts[0]);
      final close = tryParseNum(parts[2]);
      if (date != null && close != null && close > 0) {
        parsed.add(_TopicHistoryPoint(date: date, close: close));
      }
    }
    if (parsed.length < 2) {
      return null;
    }
    final latest = parsed.last;
    final year = latest.date.year;
    _TopicHistoryPoint? firstThisYear;
    for (final point in parsed) {
      if (point.date.year == year) {
        firstThisYear = point;
        break;
      }
    }
    if (firstThisYear == null || firstThisYear.close <= 0) {
      return null;
    }
    return (latest.close / firstThisYear.close - 1) * 100;
  }

  Future<Map<String, dynamic>> _getFirstPayload(
    List<Uri> uris, {
    required String callbackPrefix,
  }) async {
    Object? lastError;
    StackTrace? lastStackTrace;
    for (final uri in uris) {
      try {
        return await _getPayload(uri, callbackPrefix: callbackPrefix);
      } catch (error, stackTrace) {
        lastError = error;
        lastStackTrace = stackTrace;
      }
    }
    if (lastError != null && lastStackTrace != null) {
      Error.throwWithStackTrace(lastError, lastStackTrace);
    }
    throw Exception('ETF资金接口请求失败。');
  }

  String _compactEndpointError(Object error) {
    final text = describeError(error);
    if (text.contains('脚本加载失败')) {
      return '东方财富脚本加载失败';
    }
    if (text.contains('TimeoutException') || text.contains('timed out')) {
      return '接口请求超时';
    }
    return text.replaceAllMapped(RegExp(r'https?://([^\s/?#]+)\S*'), (match) {
      return match.group(1) ?? '接口URL';
    }).trim();
  }

  Future<Map<String, dynamic>> _getPayload(
    Uri uri, {
    required String callbackPrefix,
  }) async {
    final callbackName = _eastMoneyCallbackName(callbackPrefix);
    final isH5FlowUri = _isEastMoneyH5FlowUri(uri);
    final callbackUri = uri.replace(
      queryParameters: <String, String>{
        ...uri.queryParameters,
        if (!isH5FlowUri) 'cb': callbackName,
        '_': DateTime.now().millisecondsSinceEpoch.toString(),
      },
    );
    if (kIsWeb) {
      if (isH5FlowUri) {
        return eastMoneyFetchJson(callbackUri);
      }
      if (_isEastMoneyHistoryUri(uri)) {
        final proxiedPayload = await _tryGetPayloadThroughProxy(
          callbackUri,
          callbackName: callbackName,
        );
        if (proxiedPayload != null) {
          return proxiedPayload;
        }
        return eastMoneyLoadJsonp(callbackUri, callbackName: callbackName);
      }
      return eastMoneyFetchJsonp(callbackUri, callbackName: callbackName);
    }
    final response = await _client
        .get(callbackUri, headers: isH5FlowUri ? _h5Headers : _headers)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('ETF资金接口异常：HTTP ${response.statusCode}');
    }
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    return isH5FlowUri
        ? _decodeEastMoneyJson(body)
        : _decodeEastMoneyPayload(body, callbackName: callbackName);
  }

  Future<Map<String, dynamic>?> _tryGetPayloadThroughProxy(
    Uri uri, {
    required String callbackName,
  }) async {
    try {
      return await eastMoneyFetchJsonp(uri, callbackName: callbackName);
    } catch (_) {
      return null;
    }
  }

  bool _isEastMoneyH5FlowUri(Uri uri) {
    return uri.host == 'emdatah5.eastmoney.com' &&
        uri.path == '/dc/ZJLX/getZDYLBData';
  }

  bool _isEastMoneyHistoryUri(Uri uri) {
    return uri.host.endsWith('push2his.eastmoney.com') &&
        uri.path == '/api/qt/stock/kline/get';
  }

  Map<String, dynamic> _decodeEastMoneyJson(String body) {
    final decoded = jsonDecode(body.trim());
    if (decoded is! Map) {
      throw const FormatException('ETF资金接口返回格式错误');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Map<String, dynamic> _decodeEastMoneyPayload(
    String body, {
    required String callbackName,
  }) {
    final trimmed = body.trim();
    var jsonText = trimmed;
    final prefix = '$callbackName(';
    if (trimmed.startsWith(prefix) && trimmed.endsWith(');')) {
      jsonText = trimmed.substring(prefix.length, trimmed.length - 2);
    } else if (trimmed.startsWith(prefix) && trimmed.endsWith(')')) {
      jsonText = trimmed.substring(prefix.length, trimmed.length - 1);
    }
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map) {
      throw const FormatException('ETF资金接口返回格式错误');
    }
    return Map<String, dynamic>.from(decoded);
  }

  // ignore: unused_element
  Future<_IndexValuationResult> _fetchIndexValuationsSafely(
    DateTime now,
    List<EtfFlowItem> items,
  ) async {
    try {
      final response = await _client
          .get(
            Uri.parse('https://www.etf.run/indexes'),
            headers: const <String, String>{
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
              'Accept': 'text/html,*/*',
            },
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('ETF.run指数估值异常：HTTP ${response.statusCode}');
      }
      final body = utf8.decode(response.bodyBytes, allowMalformed: true);
      final values = parseEtfRunIndexValuations(body);
      if (values.isEmpty) {
        final fallbackValues = _buildIndexHeatFallbackFromItems(items);
        return _IndexValuationResult(
          values: fallbackValues,
          status: SourceStatus(
            id: 'etf_run_index_valuation',
            label: '指数估值/热度',
            quality: fallbackValues.isEmpty
                ? DataQuality.degraded
                : DataQuality.partial,
            message: fallbackValues.isEmpty
                ? 'ETF.run指数表可访问但未解析到估值字段，横轴将降级。'
                : 'ETF.run未解析到估值字段，已用东方财富ETF涨跌和成交估算主题热度；估值分位留空。',
            updatedAtIso: now.toIso8601String(),
            details: const <String>['东方财富ETF涨跌/成交热度兜底', 'PE/PB分位缺失'],
          ),
        );
      }
      return _IndexValuationResult(
        values: values,
        status: SourceStatus(
          id: 'etf_run_index_valuation',
          label: 'ETF.run指数估值',
          quality: DataQuality.complete,
          message: '已解析${values.length}条指数估值/热度数据。',
          updatedAtIso: now.toIso8601String(),
          details: const <String>['指数名/代码', 'PE/PB分位', '52周涨跌/距高点'],
        ),
      );
    } catch (error) {
      final fallbackValues = _buildIndexHeatFallbackFromItems(items);
      if (fallbackValues.isNotEmpty) {
        return _IndexValuationResult(
          values: fallbackValues,
          status: SourceStatus(
            id: 'etf_run_index_valuation',
            label: '指数估值/热度',
            quality: DataQuality.partial,
            message: 'ETF.run指数估值不可读，已用东方财富ETF涨跌和成交估算主题热度；估值分位留空。',
            updatedAtIso: now.toIso8601String(),
            details: <String>['东方财富ETF涨跌/成交热度兜底', describeError(error)],
          ),
        );
      }
      return _IndexValuationResult(
        values: const <String, EtfRunIndexValuation>{},
        status: SourceStatus(
          id: 'etf_run_index_valuation',
          label: '指数估值/热度',
          quality: DataQuality.degraded,
          message: 'ETF.run指数估值不可用，矩阵横轴将降级。',
          updatedAtIso: now.toIso8601String(),
          details: <String>[describeError(error)],
        ),
      );
    }
  }

  Map<String, EtfRunIndexValuation> _buildIndexHeatFallbackFromItems(
    List<EtfFlowItem> items,
  ) {
    final grouped = <String, List<EtfFlowItem>>{};
    for (final item in items) {
      if (item.themeKey == _otherTheme.key) {
        continue;
      }
      grouped.putIfAbsent(item.themeKey, () => <EtfFlowItem>[]).add(item);
    }
    final values = <String, EtfRunIndexValuation>{};
    for (final themeItems in grouped.values) {
      if (themeItems.isEmpty) {
        continue;
      }
      final first = themeItems.first;
      var turnover = 0.0;
      var weightedChange = 0.0;
      for (final item in themeItems) {
        final weight = math.max(item.turnoverAmount ?? 0, 1);
        turnover += weight;
        weightedChange += (item.changePct ?? 0) * weight;
      }
      final valuation = EtfRunIndexValuation(
        name: first.themeName,
        code: first.indexCode,
        updatedLabel: '东方财富实时',
        changePct: turnover <= 0 ? null : weightedChange / turnover,
      );
      if (first.indexCode.trim().isNotEmpty) {
        values[first.indexCode] = valuation;
      }
      values[first.indexName] = valuation;
      values[first.themeName] = valuation;
    }
    return values;
  }

  // ignore: unused_element
  Future<_ShareDisclosureResult> _fetchShareDisclosuresSafely(
    List<EtfFlowItem> items,
    DateTime now,
  ) async {
    final candidates = _shareDisclosureCandidates(items);
    if (candidates.isEmpty) {
      return _ShareDisclosureResult(
        values: const <String, EtfShareFlowDisclosure>{},
        status: SourceStatus(
          id: 'eastmoney_fund_share_flow',
          label: '东方财富规模变动',
          quality: DataQuality.partial,
          message: '未找到可拉取规模变动的代表ETF。',
          updatedAtIso: now.toIso8601String(),
        ),
      );
    }
    final values = <String, EtfShareFlowDisclosure>{};
    final failures = <String>[];
    for (final item in candidates) {
      try {
        final disclosure = await _fetchShareDisclosureCached(item.code, now);
        if (disclosure != null && disclosure.hasData) {
          values[item.code] = disclosure;
        }
      } catch (error) {
        if (failures.length < 4) {
          failures.add('${item.code}: ${describeError(error)}');
        }
      }
    }
    final quality = values.isEmpty
        ? DataQuality.degraded
        : values.length < candidates.length
        ? DataQuality.partial
        : DataQuality.complete;
    return _ShareDisclosureResult(
      values: values,
      status: SourceStatus(
        id: 'eastmoney_fund_share_flow',
        label: '东方财富规模变动',
        quality: quality,
        message: values.isEmpty
            ? '核心代表ETF规模变动暂不可用，份额口径只保留本地估算和低置信度。'
            : '已覆盖${values.length}/${candidates.length}个核心代表ETF披露申赎。',
        updatedAtIso: now.toIso8601String(),
        details: failures.isEmpty
            ? const <String>['FundArchivesDatas gmbd', '披露期申购/赎回/份额']
            : failures,
      ),
    );
  }

  Future<EtfShareFlowDisclosure?> _fetchShareDisclosureCached(
    String code,
    DateTime now,
  ) async {
    final cached = _shareDisclosureCache[code];
    if (cached != null &&
        now.difference(cached.fetchedAt) < _shareDisclosureCacheTtl) {
      if (cached.errorMessage != null) {
        throw Exception(cached.errorMessage);
      }
      return cached.disclosure;
    }
    try {
      final disclosure = await _fetchShareDisclosure(code);
      _shareDisclosureCache[code] = _CachedShareDisclosure(
        disclosure: disclosure,
        fetchedAt: now,
      );
      return disclosure;
    } catch (error) {
      _shareDisclosureCache[code] = _CachedShareDisclosure(
        disclosure: null,
        fetchedAt: now,
        errorMessage: describeError(error),
      );
      rethrow;
    }
  }

  Future<EtfShareFlowDisclosure?> _fetchShareDisclosure(String code) async {
    final uri = Uri.https('fundf10.eastmoney.com', '/FundArchivesDatas.aspx', {
      'type': 'gmbd',
      'code': code,
      'page': '1',
      'per': '8',
    });
    if (kIsWeb) {
      final globals = await eastMoneyLoadGlobals(uri, const <String>[
        'gmbd_apidata',
      ], timeout: const Duration(seconds: 12));
      final content = _shareDisclosureContentFromGlobal(
        globals['gmbd_apidata'],
      );
      if (content.trim().isEmpty) {
        return null;
      }
      return _parseShareFlowDisclosureContent(content);
    }
    final response = await _client
        .get(
          uri,
          headers: const <String, String>{
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
            'Referer': 'https://fundf10.eastmoney.com/',
          },
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('规模变动接口异常：HTTP ${response.statusCode}');
    }
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    return parseShareFlowDisclosure(body);
  }

  String _shareDisclosureContentFromGlobal(Object? raw) {
    if (raw is Map) {
      final content = raw['content'] ?? raw['Content'];
      return content?.toString() ?? '';
    }
    if (raw is String) {
      return _extractEastMoneyContentHtml(raw);
    }
    return '';
  }

  @visibleForTesting
  List<EtfFlowItem> selectShareDisclosureCandidatesForTest(
    List<EtfFlowItem> items,
  ) {
    return _shareDisclosureCandidates(items);
  }

  List<EtfFlowItem> _shareDisclosureCandidates(List<EtfFlowItem> items) {
    final byTheme = <String, List<EtfFlowItem>>{};
    for (final item in items) {
      byTheme.putIfAbsent(item.themeKey, () => <EtfFlowItem>[]).add(item);
    }
    var themeEntries = byTheme.entries
        .where((entry) => entry.key != _otherTheme.key)
        .toList();
    if (themeEntries.isEmpty) {
      themeEntries = byTheme.entries.toList();
    }
    themeEntries.sort((left, right) {
      final leftTurnover = left.value.fold<double>(
        0,
        (sum, item) => sum + (item.turnoverAmount ?? 0),
      );
      final rightTurnover = right.value.fold<double>(
        0,
        (sum, item) => sum + (item.turnoverAmount ?? 0),
      );
      return rightTurnover.compareTo(leftTurnover);
    });
    final candidates = <EtfFlowItem>[];
    for (final entry in themeEntries.take(_shareDisclosureThemeLimit)) {
      final themeItems = List<EtfFlowItem>.from(entry.value)
        ..sort((left, right) {
          final turnoverCompare = (right.turnoverAmount ?? 0).compareTo(
            left.turnoverAmount ?? 0,
          );
          if (turnoverCompare != 0) {
            return turnoverCompare;
          }
          return right.score.compareTo(left.score);
        });
      candidates.addAll(themeItems.take(_shareDisclosureEtfsPerTheme));
    }
    return candidates;
  }

  EtfFlowItem? _parseItem(
    Map<String, dynamic> row, {
    required Map<String, EtfShareBaseline> shareBaselines,
  }) {
    final code = row['f12']?.toString().trim() ?? '';
    final name = _normalizeEtfName(row['f14']?.toString() ?? '');
    final market = intFromJson(row['f13'], -1);
    if (code.isEmpty || name.isEmpty || market < 0) {
      return null;
    }
    final turnover = tryParseNum(row['f6']);
    final flow = tryParseNum(row['f62']);
    final price = tryParseNum(row['f2']);
    final totalMarketValue = tryParseNum(row['f20']);
    final estimatedShares =
        price == null || price <= 0 || totalMarketValue == null
        ? null
        : totalMarketValue / price;
    final estimatedShareChange =
        estimatedShares == null || shareBaselines[code] == null
        ? null
        : estimatedShares - shareBaselines[code]!.estimatedShares;
    final theme = classifyEtfThemeDefinition(name);
    return EtfFlowItem(
      code: code,
      market: market,
      name: name,
      quoteUrl: 'https://quote.eastmoney.com/unify/r/$market.$code',
      price: price,
      changePct: tryParseNum(row['f3']),
      turnoverAmount: turnover,
      totalMarketValue: totalMarketValue,
      freeFloatMarketValue: tryParseNum(row['f21']),
      intradayMainNetFlow: flow,
      netFlowTurnoverRatio:
          turnover == null || turnover.abs() <= 0 || flow == null
          ? null
          : flow / turnover,
      estimatedShares: estimatedShares,
      estimatedShareChange: estimatedShareChange,
      shareFlowConfidence: estimatedShareChange == null ? 0 : 0.35,
      themeKey: theme.key,
      themeName: theme.name,
      indexCode: theme.indexCode,
      indexName: theme.indexName,
      theme: theme.name,
    );
  }

  EtfFlowItem _withShareDisclosure(
    EtfFlowItem item,
    Map<String, EtfShareFlowDisclosure> disclosures,
  ) {
    final disclosure = disclosures[item.code];
    final confidence = disclosure == null
        ? item.shareFlowConfidence
        : item.estimatedShareChange == null
        ? 0.85
        : 0.95;
    return item.copyWith(
      shareFlowDisclosure: disclosure,
      shareFlowConfidence: confidence,
    );
  }

  @visibleForTesting
  static String classifyEtfTheme(String name) {
    return classifyEtfThemeDefinition(name).name;
  }

  @visibleForTesting
  static EtfThemeDefinition classifyEtfThemeDefinition(String name) {
    final normalized = name.toUpperCase();
    EtfThemeDefinition? best;
    var bestLength = -1;
    for (final definition in _themeDefinitions) {
      for (final alias in definition.aliases) {
        final normalizedAlias = alias.toUpperCase();
        if (normalized.contains(normalizedAlias) &&
            normalizedAlias.length > bestLength) {
          best = definition;
          bestLength = normalizedAlias.length;
        }
      }
    }
    return best ?? _otherTheme;
  }

  bool _isListedEtf(EtfFlowItem item) {
    final name = item.name;
    if (!name.toUpperCase().contains('ETF')) {
      return false;
    }
    if (RegExp(r'联接|连接|基金吧|LOF|FOF|QDII基金').hasMatch(name)) {
      return false;
    }
    if (item.turnoverAmount != null && item.turnoverAmount! <= 0) {
      return false;
    }
    return true;
  }

  String _normalizeEtfName(String raw) {
    return raw
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('交易型开放式指数证券投资基金', 'ETF')
        .trim();
  }

  List<EtfFlowItem> _rankAndClassify(List<EtfFlowItem> items) {
    final flowSorted = List<EtfFlowItem>.from(items)
      ..sort(
        (left, right) => (right.netFlowTurnoverRatio ?? -999).compareTo(
          left.netFlowTurnoverRatio ?? -999,
        ),
      );
    final turnoverSorted = List<EtfFlowItem>.from(items)
      ..sort(
        (left, right) =>
            (right.turnoverAmount ?? -1).compareTo(left.turnoverAmount ?? -1),
      );
    final changeSorted = List<EtfFlowItem>.from(items)
      ..sort(
        (left, right) =>
            (right.changePct ?? -999).compareTo(left.changePct ?? -999),
      );
    final flowRank = _rankMap(flowSorted);
    final turnoverRank = _rankMap(turnoverSorted);
    final changeRank = _rankMap(changeSorted);
    final themeRank = _themeRankMap(items);
    final total = items.length;
    final ranked = items.map((item) {
      final next = item.copyWith(
        flowRatioRank: flowRank[item.code] ?? total,
        turnoverRank: turnoverRank[item.code] ?? total,
        changePctRank: changeRank[item.code] ?? total,
        themeRank: themeRank[item.code] ?? total,
        flowRatioPercentile: _percentileFromRank(flowRank[item.code], total),
        turnoverPercentile: _percentileFromRank(turnoverRank[item.code], total),
        changePctPercentile: _percentileFromRank(changeRank[item.code], total),
      );
      final bucket = _classifyBucket(next);
      final score = _scoreItem(next, bucket);
      return next.copyWith(
        bucket: bucket,
        score: score,
        evidence: _buildEvidence(next, bucket),
      );
    }).toList();
    ranked.sort((left, right) {
      final bucketCompare =
          etfFlowBucketOrder.indexOf(left.bucket) -
          etfFlowBucketOrder.indexOf(right.bucket);
      if (bucketCompare != 0) {
        return bucketCompare;
      }
      return right.score.compareTo(left.score);
    });
    return ranked;
  }

  Map<String, int> _rankMap(List<EtfFlowItem> sorted) {
    return <String, int>{
      for (var index = 0; index < sorted.length; index += 1)
        sorted[index].code: index + 1,
    };
  }

  Map<String, int> _themeRankMap(List<EtfFlowItem> items) {
    final byTheme = <String, List<EtfFlowItem>>{};
    for (final item in items) {
      byTheme.putIfAbsent(item.themeKey, () => <EtfFlowItem>[]).add(item);
    }
    final result = <String, int>{};
    for (final themeItems in byTheme.values) {
      themeItems.sort(
        (left, right) => (right.netFlowTurnoverRatio ?? -999).compareTo(
          left.netFlowTurnoverRatio ?? -999,
        ),
      );
      for (var index = 0; index < themeItems.length; index += 1) {
        result[themeItems[index].code] = index + 1;
      }
    }
    return result;
  }

  double _percentileFromRank(int? rank, int total) {
    if (rank == null || total <= 1) {
      return 0;
    }
    return (total - rank) / (total - 1);
  }

  EtfFlowBucket _classifyBucket(EtfFlowItem item) {
    final ratio = item.netFlowTurnoverRatio ?? 0;
    final flowPct = item.flowRatioPercentile;
    final turnoverPct = item.turnoverPercentile;
    final changePct = item.changePctPercentile;
    final change = item.changePct ?? 0;
    if (ratio < 0 &&
        flowPct <= 0.28 &&
        (change <= -0.6 || turnoverPct >= 0.62)) {
      return EtfFlowBucket.outflow;
    }
    if (ratio > 0 &&
        flowPct >= 0.78 &&
        turnoverPct >= 0.72 &&
        changePct >= 0.82 &&
        change >= 2.5) {
      return EtfFlowBucket.overheated;
    }
    if (ratio > 0 && flowPct >= 0.72 && turnoverPct >= 0.62 && change < 4.5) {
      return EtfFlowBucket.inflow;
    }
    if (ratio > 0 &&
        flowPct >= 0.58 &&
        turnoverPct >= 0.55 &&
        changePct < 0.75 &&
        change < 2.5) {
      return EtfFlowBucket.mildVolume;
    }
    return EtfFlowBucket.watch;
  }

  double _scoreItem(EtfFlowItem item, EtfFlowBucket bucket) {
    final flowStrength = item.netFlowTurnoverRatio == null
        ? 0.0
        : item.netFlowTurnoverRatio!.abs().clamp(0.0, 0.18) / 0.18;
    final themeBonus = item.themeRank > 0 ? 1 / item.themeRank : 0;
    final base =
        item.flowRatioPercentile * 46 +
        item.turnoverPercentile * 28 +
        flowStrength * 16 +
        themeBonus * 10;
    switch (bucket) {
      case EtfFlowBucket.overheated:
        return base + item.changePctPercentile * 12;
      case EtfFlowBucket.outflow:
        return base + (1 - item.flowRatioPercentile) * 32;
      case EtfFlowBucket.mildVolume:
        return base + (1 - item.changePctPercentile).clamp(0, 1) * 8;
      case EtfFlowBucket.inflow:
      case EtfFlowBucket.watch:
        return base;
    }
  }

  String _buildEvidence(EtfFlowItem item, EtfFlowBucket bucket) {
    final ratioPct = ((item.netFlowTurnoverRatio ?? 0) * 100).toStringAsFixed(
      2,
    );
    final flowYi = ((item.intradayMainNetFlow ?? 0) / 100000000)
        .toStringAsFixed(1);
    final turnoverYi = ((item.turnoverAmount ?? 0) / 100000000).toStringAsFixed(
      1,
    );
    final change = item.changePct?.toStringAsFixed(2) ?? '--';
    final shareSuffix = item.shareFlowDisclosure?.netPurchaseSharesYi == null
        ? item.estimatedShareChange == null
              ? ''
              : ' 近端估算份额变化${(item.estimatedShareChange! / 100000000).toStringAsFixed(2)}亿份。'
        : ' 披露期净申赎${item.shareFlowDisclosure!.netPurchaseSharesYi!.toStringAsFixed(2)}亿份。';
    switch (bucket) {
      case EtfFlowBucket.inflow:
        return '主力净流$flowYi亿，占成交$ratioPct%，成交额$turnoverYi亿，涨幅$change%。$shareSuffix';
      case EtfFlowBucket.mildVolume:
        return '净流和成交同步放大，但涨幅$change%，暂未进入强过热区。$shareSuffix';
      case EtfFlowBucket.overheated:
        return '涨幅$change%、成交额和净流强度同处前排，短线拥挤度偏高。$shareSuffix';
      case EtfFlowBucket.outflow:
        return '主力净流$flowYi亿，占成交$ratioPct%，价格/成交配合偏退潮。$shareSuffix';
      case EtfFlowBucket.watch:
        return '资金、成交和涨跌幅信号不够一致，先纳入观察。$shareSuffix';
    }
  }

  Map<EtfFlowBucket, List<EtfFlowItem>> _bucketItems(List<EtfFlowItem> items) {
    final buckets = <EtfFlowBucket, List<EtfFlowItem>>{
      for (final bucket in etfFlowBucketOrder) bucket: <EtfFlowItem>[],
    };
    for (final item in items) {
      buckets[item.bucket]!.add(item);
    }
    for (final bucketItems in buckets.values) {
      bucketItems.sort((left, right) => right.score.compareTo(left.score));
    }
    return buckets;
  }

  List<EtfTopicSignal> _buildFallbackTopicSignalsFromItems(
    List<EtfFlowItem> items,
  ) {
    final grouped = <String, List<EtfFlowItem>>{};
    for (final item in items) {
      if (item.themeKey == _otherTheme.key) {
        continue;
      }
      grouped.putIfAbsent(item.themeKey, () => <EtfFlowItem>[]).add(item);
    }
    final signals = <EtfTopicSignal>[];
    for (final entry in grouped.entries) {
      final themeItems = entry.value;
      if (themeItems.isEmpty) {
        continue;
      }
      final first = themeItems.first;
      final turnover = themeItems.fold<double>(
        0,
        (sum, item) => sum + (item.turnoverAmount ?? 0),
      );
      final netFlow = themeItems.fold<double>(
        0,
        (sum, item) => sum + (item.intradayMainNetFlow ?? 0),
      );
      final weightedChange = _weightedTopicChange(themeItems);
      final coverageStatus = EtfTopicCoverageStatus.missingShareHistory;
      const shareFlowScore = null;
      final rowBucket = _topicFlowRowFromShareChange(
        shareChangePct5d: null,
        shareChangeValueYuan5d: null,
        coverageStatus: coverageStatus,
      );
      final representatives = List<EtfFlowItem>.from(themeItems)
        ..sort((left, right) {
          final turnoverCompare = (right.turnoverAmount ?? 0).compareTo(
            left.turnoverAmount ?? 0,
          );
          if (turnoverCompare != 0) {
            return turnoverCompare;
          }
          return right.score.compareTo(left.score);
        });
      signals.add(
        EtfTopicSignal(
          key: first.themeKey,
          name: first.themeName,
          boardCode: first.indexCode,
          sourceLabel: 'ETF代表产品估算',
          mainNetFlowYuan: netFlow,
          turnoverAmountYuan: turnover,
          changePct: weightedChange,
          recent60ReturnPct: weightedChange,
          oneYearReturnPct: weightedChange,
          return1yPct: weightedChange,
          heatPercentile: _heatPercentileFromReturn(weightedChange),
          shareFlowScore: shareFlowScore,
          coverageStatus: coverageStatus,
          flowSourceLabel: '缺近6个交易日份额历史',
          rowBucket: rowBucket,
          styleColumn: _topicStyleColumnFor(
            oneYearReturnPct: weightedChange,
            return1yRankPct: null,
            valuationPositionPct: null,
          ),
          score: _topicScore(
            mainNetFlowYuan: netFlow,
            turnoverAmountYuan: turnover,
            changePct: weightedChange,
            recent60ReturnPct: weightedChange,
            oneYearReturnPct: weightedChange,
            positionPercentile: null,
            heatPercentile: _heatPercentileFromReturn(weightedChange),
            shareFlowScore: shareFlowScore,
            coverageStatus: coverageStatus,
          ),
          representativeEtfs: representatives.take(3).toList(),
        ),
      );
    }
    signals.sort((left, right) => right.score.compareTo(left.score));
    return signals.take(18).toList();
  }

  double? _weightedTopicChange(List<EtfFlowItem> items) {
    var weighted = 0.0;
    var totalWeight = 0.0;
    for (final item in items) {
      final change = item.changePct;
      if (change == null) {
        continue;
      }
      final weight = math.max(item.turnoverAmount ?? 0, 1);
      weighted += change * weight;
      totalWeight += weight;
    }
    if (totalWeight <= 0) {
      return null;
    }
    return weighted / totalWeight;
  }

  EtfThemeFlowRow _topicFlowRowFromShareChange({
    required double? shareChangePct5d,
    required double? shareChangeValueYuan5d,
    required EtfTopicCoverageStatus coverageStatus,
  }) {
    if (coverageStatus != EtfTopicCoverageStatus.complete) {
      return EtfThemeFlowRow.watch;
    }
    final pct = shareChangePct5d ?? 0;
    final value = shareChangeValueYuan5d ?? 0;
    const strongPctThreshold = 0.8;
    const valueThreshold = 300000000.0;
    const valueConfirmingPctThreshold = 0.25;
    if (pct >= strongPctThreshold ||
        (pct >= valueConfirmingPctThreshold && value >= valueThreshold)) {
      return EtfThemeFlowRow.inflow;
    }
    if (pct <= -strongPctThreshold ||
        (pct <= -valueConfirmingPctThreshold && value <= -valueThreshold)) {
      return EtfThemeFlowRow.outflow;
    }
    return EtfThemeFlowRow.watch;
  }

  EtfTopicStyleColumn _topicStyleColumnFor({
    required double? valuationPositionPct,
    required double? oneYearReturnPct,
    required double? return1yRankPct,
  }) {
    final position = valuationPositionPct;
    if (position == null) {
      return EtfTopicStyleColumn.potential;
    }
    final rank =
        return1yRankPct ?? _heatPercentileFromReturn(oneYearReturnPct) ?? 0.5;
    if (position >= 0.70 && rank >= 0.70) {
      return EtfTopicStyleColumn.highRichHandsome;
    }
    if (position >= 0.35 && position < 0.70 && rank >= 0.70) {
      return EtfTopicStyleColumn.newPower;
    }
    if (position < 0.35) {
      return EtfTopicStyleColumn.potential;
    }
    if (position >= 0.70 && rank < 0.50) {
      return EtfTopicStyleColumn.coldBench;
    }
    return EtfTopicStyleColumn.newPower;
  }

  double? _heatPercentileFromReturn(double? returnPct) {
    if (returnPct == null) {
      return null;
    }
    return ((returnPct + 30) / 130).clamp(0.0, 1.0).toDouble();
  }

  double _topicScore({
    required double mainNetFlowYuan,
    required double turnoverAmountYuan,
    required double? changePct,
    required double? recent60ReturnPct,
    required double? oneYearReturnPct,
    required double? positionPercentile,
    required double? heatPercentile,
    required double? shareFlowScore,
    required EtfTopicCoverageStatus coverageStatus,
  }) {
    final flowYi = mainNetFlowYuan.abs() / 100000000;
    final turnoverYi = turnoverAmountYuan / 100000000;
    final recent = (recent60ReturnPct ?? 0).clamp(-60, 120).toDouble();
    final year = (oneYearReturnPct ?? 0).clamp(-80, 250).toDouble();
    final change = (changePct ?? 0).clamp(-20, 20).toDouble();
    final heatBonus = (heatPercentile ?? 0.45) * 16;
    final valuationBonus = positionPercentile == null
        ? 0
        : (1 - positionPercentile).clamp(0.0, 1.0) * 8;
    final shareFlowBonus = (shareFlowScore ?? 0).abs() * 16;
    final coverageBonus = coverageStatus == EtfTopicCoverageStatus.complete
        ? 40
        : -120;
    return flowYi * 18 +
        math.log(math.max(turnoverYi, 1)) * 10 +
        recent.abs() * 0.9 +
        year.abs() * 0.35 +
        change.abs() * 3 +
        heatBonus +
        valuationBonus +
        shareFlowBonus +
        coverageBonus;
  }

  List<EtfThemeFlow> _buildThemes(List<EtfFlowItem> items) {
    final grouped = <String, List<EtfFlowItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.themeKey, () => <EtfFlowItem>[]).add(item);
    }
    final themes = grouped.entries.map((entry) {
      final themeItems = entry.value;
      final turnover = themeItems.fold<double>(
        0,
        (sum, item) => sum + (item.turnoverAmount ?? 0),
      );
      final netFlow = themeItems.fold<double>(
        0,
        (sum, item) => sum + (item.intradayMainNetFlow ?? 0),
      );
      final risingCount = themeItems
          .where((item) => (item.changePct ?? 0) > 0)
          .length;
      final sortedRepresentatives = List<EtfFlowItem>.from(themeItems)
        ..sort((left, right) => right.score.compareTo(left.score));
      final ratioScore = turnover <= 0 ? 0 : (netFlow / turnover) * 100;
      final turnoverScore = turnover / 100000000;
      final strength =
          ratioScore * 3 +
          math.log(math.max(turnoverScore, 1)) * 8 +
          (risingCount / math.max(themeItems.length, 1)) * 18;
      return EtfThemeFlow(
        themeName: themeItems.first.themeName,
        etfCount: themeItems.length,
        turnoverAmount: turnover,
        netFlow: netFlow,
        risingRatio: themeItems.isEmpty ? 0 : risingCount / themeItems.length,
        representativeEtfs: sortedRepresentatives
            .take(4)
            .map((item) => item.name)
            .toList(),
        strengthScore: strength,
      );
    }).toList();
    themes.sort((left, right) {
      final flowCompare = right.netFlow.compareTo(left.netFlow);
      if (flowCompare != 0) {
        return flowCompare;
      }
      return right.turnoverAmount.compareTo(left.turnoverAmount);
    });
    return themes;
  }

  List<EtfThemeSignal> _buildThemeSignals({
    required List<EtfFlowItem> items,
    required Map<String, EtfRunIndexValuation> indexValuations,
    required List<SourceStatus> sourceStatuses,
  }) {
    final grouped = <String, List<EtfFlowItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.themeKey, () => <EtfFlowItem>[]).add(item);
    }
    final signals = <EtfThemeSignal>[];
    for (final themeItems in grouped.values) {
      if (themeItems.isEmpty) {
        continue;
      }
      final first = themeItems.first;
      final representatives = List<EtfFlowItem>.from(themeItems)
        ..sort((left, right) {
          final turnoverCompare = (right.turnoverAmount ?? 0).compareTo(
            left.turnoverAmount ?? 0,
          );
          if (turnoverCompare != 0) {
            return turnoverCompare;
          }
          return right.score.compareTo(left.score);
        });
      final valuation = _valuationForTheme(first, indexValuations);
      final valuationPercentile =
          valuation?.pePercentile ?? valuation?.pbPercentile;
      final heatPercentile = valuation?.heatPercentile;
      final turnover = themeItems.fold<double>(
        0,
        (sum, item) => sum + (item.turnoverAmount ?? 0),
      );
      final intradayFlow = themeItems.fold<double>(
        0,
        (sum, item) => sum + (item.intradayMainNetFlow ?? 0),
      );
      final estimatedShareChange = themeItems.fold<double>(
        0,
        (sum, item) => sum + (item.estimatedShareChange ?? 0),
      );
      final disclosedNetShareFlowYi = _weightedDisclosureNetShareFlow(
        themeItems,
      );
      final intradayScore = turnover <= 0
          ? 0.0
          : (intradayFlow / turnover) * 100;
      final shareFlowScore = _shareFlowScore(themeItems);
      for (final mode in etfFlowModeOrder) {
        final row = _themeRowForMode(
          mode: mode,
          shareFlowScore: shareFlowScore,
          intradayFlowScore: intradayScore,
        );
        final column = _themeColumnFor(
          valuationPercentile: valuationPercentile,
          heatPercentile: heatPercentile,
        );
        final confidence = _themeConfidence(
          mode: mode,
          items: themeItems,
          valuation: valuation,
          shareFlowScore: shareFlowScore,
        );
        final score = _themeSignalScore(
          mode: mode,
          row: row,
          confidence: confidence,
          turnover: turnover,
          shareFlowScore: shareFlowScore,
          intradayFlowScore: intradayScore,
          valuationPercentile: valuationPercentile,
          heatPercentile: heatPercentile,
        );
        signals.add(
          EtfThemeSignal(
            themeKey: first.themeKey,
            themeName: first.themeName,
            indexCode: valuation?.code ?? first.indexCode,
            indexName: valuation?.name ?? first.indexName,
            flowMode: mode,
            rowBucket: row,
            columnBucket: column,
            valuationPercentile: valuationPercentile,
            heatPercentile: heatPercentile,
            shareFlowScore: shareFlowScore,
            intradayFlowScore: intradayScore,
            turnoverAmount: turnover,
            intradayMainNetFlow: intradayFlow,
            disclosedNetShareFlowYi: disclosedNetShareFlowYi,
            estimatedShareChange: estimatedShareChange,
            confidence: confidence,
            score: score,
            representativeEtfs: representatives.take(5).toList(),
            evidenceLines: _themeEvidenceLines(
              mode: mode,
              themeItems: themeItems,
              valuation: valuation,
              shareFlowScore: shareFlowScore,
              intradayScore: intradayScore,
              disclosedNetShareFlowYi: disclosedNetShareFlowYi,
              estimatedShareChange: estimatedShareChange,
            ),
            sourceStatuses: sourceStatuses,
          ),
        );
      }
    }
    signals.sort((left, right) => right.score.compareTo(left.score));
    return signals;
  }

  EtfRunIndexValuation? _valuationForTheme(
    EtfFlowItem item,
    Map<String, EtfRunIndexValuation> valuations,
  ) {
    return valuations[item.indexCode] ??
        valuations[item.indexName] ??
        valuations[item.themeName];
  }

  double? _weightedDisclosureNetShareFlow(List<EtfFlowItem> items) {
    var totalWeight = 0.0;
    var weighted = 0.0;
    for (final item in items) {
      final net = item.shareFlowDisclosure?.netPurchaseSharesYi;
      if (net == null) {
        continue;
      }
      final weight = math.max(item.turnoverAmount ?? 0, 1);
      weighted += net * weight;
      totalWeight += weight;
    }
    if (totalWeight <= 0) {
      return null;
    }
    return weighted / totalWeight;
  }

  double _shareFlowScore(List<EtfFlowItem> items) {
    var disclosedWeighted = 0.0;
    var disclosedWeight = 0.0;
    var estimatedWeighted = 0.0;
    var estimatedWeight = 0.0;
    for (final item in items) {
      final weight = math.max(item.turnoverAmount ?? 0, 1);
      final disclosure = item.shareFlowDisclosure;
      if (disclosure?.netPurchaseSharesYi != null &&
          (disclosure?.endingSharesYi ?? 0) > 0) {
        disclosedWeighted +=
            (disclosure!.netPurchaseSharesYi! / disclosure.endingSharesYi!) *
            100 *
            weight;
        disclosedWeight += weight;
      }
      if (item.estimatedShareChange != null &&
          (item.estimatedShares ?? 0) > 0) {
        estimatedWeighted +=
            (item.estimatedShareChange! / item.estimatedShares!) * 100 * weight;
        estimatedWeight += weight;
      }
    }
    final disclosedScore = disclosedWeight <= 0
        ? null
        : disclosedWeighted / disclosedWeight;
    final estimatedScore = estimatedWeight <= 0
        ? null
        : estimatedWeighted / estimatedWeight;
    if (disclosedScore != null && estimatedScore != null) {
      return disclosedScore * 0.8 + estimatedScore * 0.2;
    }
    return disclosedScore ?? estimatedScore ?? 0;
  }

  EtfThemeFlowRow _themeRowForMode({
    required EtfFlowMode mode,
    required double shareFlowScore,
    required double intradayFlowScore,
  }) {
    final score = switch (mode) {
      EtfFlowMode.shareFlow => shareFlowScore,
      EtfFlowMode.intradayMainFlow => intradayFlowScore,
    };
    final threshold = mode == EtfFlowMode.shareFlow ? 0.8 : 0.45;
    if (score >= threshold) {
      return EtfThemeFlowRow.inflow;
    }
    if (score <= -threshold) {
      return EtfThemeFlowRow.outflow;
    }
    return EtfThemeFlowRow.watch;
  }

  EtfThemeMatrixColumn _themeColumnFor({
    required double? valuationPercentile,
    required double? heatPercentile,
  }) {
    final heat = heatPercentile ?? 0.5;
    if (valuationPercentile == null) {
      if (heat >= 0.70) {
        return EtfThemeMatrixColumn.heatRelay;
      }
      return EtfThemeMatrixColumn.lowValuationPotential;
    }
    if (valuationPercentile >= 0.70 && heat >= 0.70) {
      return EtfThemeMatrixColumn.highValuationHighHeat;
    }
    if (valuationPercentile >= 0.70 && heat <= 0.40) {
      return EtfThemeMatrixColumn.highValuationLowHeat;
    }
    if (valuationPercentile <= 0.30 && heat < 0.70) {
      return EtfThemeMatrixColumn.lowValuationPotential;
    }
    if (heat >= 0.70) {
      return EtfThemeMatrixColumn.heatRelay;
    }
    if (valuationPercentile >= 0.70) {
      return EtfThemeMatrixColumn.highValuationLowHeat;
    }
    return EtfThemeMatrixColumn.lowValuationPotential;
  }

  double _themeConfidence({
    required EtfFlowMode mode,
    required List<EtfFlowItem> items,
    required EtfRunIndexValuation? valuation,
    required double shareFlowScore,
  }) {
    var confidence = 0.9;
    if (valuation == null ||
        (valuation.pePercentile == null && valuation.pbPercentile == null)) {
      confidence -= 0.22;
    }
    if (valuation == null || valuation.heatPercentile == null) {
      confidence -= 0.14;
    }
    if (mode == EtfFlowMode.shareFlow) {
      final disclosedCount = items
          .where(
            (item) => item.shareFlowDisclosure?.netPurchaseSharesYi != null,
          )
          .length;
      if (disclosedCount == 0) {
        confidence -= shareFlowScore == 0 ? 0.32 : 0.24;
      } else if (disclosedCount < math.min(2, items.length)) {
        confidence -= 0.12;
      }
    }
    if (items.length == 1) {
      confidence -= 0.05;
    }
    return confidence.clamp(0.18, 0.98);
  }

  double _themeSignalScore({
    required EtfFlowMode mode,
    required EtfThemeFlowRow row,
    required double confidence,
    required double turnover,
    required double shareFlowScore,
    required double intradayFlowScore,
    required double? valuationPercentile,
    required double? heatPercentile,
  }) {
    final activeScore = mode == EtfFlowMode.shareFlow
        ? shareFlowScore
        : intradayFlowScore;
    final valuationBonus = valuationPercentile == null
        ? 0
        : (1 - valuationPercentile).clamp(0.0, 1.0) * 10;
    final heatBonus = (heatPercentile ?? 0.45) * 8;
    final rowBonus = row == EtfThemeFlowRow.watch ? 0 : 8;
    return activeScore.abs() * 30 +
        confidence * 32 +
        math.log(math.max(turnover / 100000000, 1)) * 8 +
        valuationBonus +
        heatBonus +
        rowBonus;
  }

  List<String> _themeEvidenceLines({
    required EtfFlowMode mode,
    required List<EtfFlowItem> themeItems,
    required EtfRunIndexValuation? valuation,
    required double shareFlowScore,
    required double intradayScore,
    required double? disclosedNetShareFlowYi,
    required double estimatedShareChange,
  }) {
    final representative = themeItems
        .take(3)
        .map((item) => item.name)
        .join('、');
    final turnover = themeItems.fold<double>(
      0,
      (sum, item) => sum + (item.turnoverAmount ?? 0),
    );
    final intradayFlow = themeItems.fold<double>(
      0,
      (sum, item) => sum + (item.intradayMainNetFlow ?? 0),
    );
    final lines = <String>[
      '代表ETF：$representative。',
      '盘中主力净流${(intradayFlow / 100000000).toStringAsFixed(2)}亿，成交${(turnover / 100000000).toStringAsFixed(1)}亿，盘中分数${intradayScore.toStringAsFixed(2)}。',
    ];
    if (disclosedNetShareFlowYi != null) {
      lines.add(
        '披露期净申赎${disclosedNetShareFlowYi.toStringAsFixed(2)}亿份，份额分数${shareFlowScore.toStringAsFixed(2)}。',
      );
    } else if (estimatedShareChange != 0) {
      lines.add(
        '暂无披露申赎，近端估算份额变化${(estimatedShareChange / 100000000).toStringAsFixed(2)}亿份，置信度降低。',
      );
    } else {
      lines.add('暂无可用披露申赎和本地基线，份额口径仅作观察。');
    }
    if (valuation != null) {
      final valuationLabel = valuation.pePercentile ?? valuation.pbPercentile;
      lines.add(
        '${valuation.name}估值分位${_percentLabel(valuationLabel)}，热度${_percentLabel(valuation.heatPercentile)}，更新${valuation.updatedLabel.isEmpty ? '未知' : valuation.updatedLabel}。',
      );
    } else {
      lines.add('指数估值未匹配，横轴按热度/默认规则降级。');
    }
    if (mode == EtfFlowMode.shareFlow) {
      lines.add('当前矩阵使用份额净申赎口径，披露数据优先于实时估算。');
    } else {
      lines.add('当前矩阵使用盘中主力资金口径，偏短线热度观察。');
    }
    return lines;
  }

  String _percentLabel(double? value) {
    if (value == null) {
      return '--';
    }
    return '${(value * 100).toStringAsFixed(0)}%';
  }

  EtfFlowDigest _buildRuleDigest({
    required DateTime updatedAt,
    required List<EtfFlowItem> items,
    required List<EtfThemeFlow> themes,
    required List<EtfTopicSignal> topicSignals,
    required List<EtfThemeSignal> themeSignals,
    required Map<EtfFlowBucket, List<EtfFlowItem>> buckets,
  }) {
    if (items.isEmpty && topicSignals.isEmpty) {
      return EtfFlowDigest(
        generatedAtIso: updatedAt.toIso8601String(),
        headline: 'ETF资金矩阵暂无数据',
        summary: '本次未获取到可用场内ETF资金数据。',
        risks: const <String>['数据源为空时不做方向判断。'],
      );
    }
    final inflowTopics =
        topicSignals
            .where((signal) => signal.rowBucket == EtfThemeFlowRow.inflow)
            .toList()
          ..sort(
            (left, right) =>
                right.mainNetFlowYuan.compareTo(left.mainNetFlowYuan),
          );
    final outflowTopics =
        topicSignals
            .where((signal) => signal.rowBucket == EtfThemeFlowRow.outflow)
            .toList()
          ..sort(
            (left, right) =>
                left.mainNetFlowYuan.compareTo(right.mainNetFlowYuan),
          );
    final topTopic = inflowTopics.isNotEmpty
        ? inflowTopics.first
        : topicSignals.isNotEmpty
        ? topicSignals.first
        : null;
    if (items.isEmpty) {
      return EtfFlowDigest(
        generatedAtIso: updatedAt.toIso8601String(),
        headline: topTopic == null
            ? '题材资金矩阵已更新'
            : '主线流入：${topTopic.displayName}',
        summary: 'ETF实时列表暂不可用，本次先按东方财富行业/概念板块主力资金展示题材矩阵。',
        bullets: <String>[
          if (topTopic != null)
            '${topTopic.displayName}：主力净流${(topTopic.mainNetFlowYuan / 100000000).toStringAsFixed(1)}亿，位于${etfTopicFlowRowLabel(topTopic.rowBucket)} / ${etfTopicStyleColumnLabel(topTopic.styleColumn)}。',
          if (inflowTopics.length > 1)
            '其他流入题材：${inflowTopics.skip(1).take(3).map((signal) => signal.displayName).join('、')}。',
          if (outflowTopics.isNotEmpty)
            '流出题材：${outflowTopics.take(3).map((signal) => signal.displayName).join('、')}。',
        ],
        opportunities: inflowTopics
            .take(3)
            .map(
              (signal) =>
                  '${signal.displayName}：${etfTopicStyleColumnLabel(signal.styleColumn)}，主力净流${(signal.mainNetFlowYuan / 100000000).toStringAsFixed(1)}亿。',
            )
            .toList(),
        risks: <String>[
          ...outflowTopics
              .take(3)
              .map(
                (signal) =>
                    '${signal.displayName}：主力净流${(signal.mainNetFlowYuan / 100000000).toStringAsFixed(1)}亿。',
              ),
          'ETF实时列表不可用时，代表ETF会暂时缺失，先看题材板块资金方向。',
        ],
        suggestedAction: '先看矩阵确认资金流向，再看气泡图判断它是强势延续还是低位刚启动。',
      );
    }
    final totalFlow = items.fold<double>(
      0,
      (sum, item) => sum + (item.intradayMainNetFlow ?? 0),
    );
    final totalTurnover = items.fold<double>(
      0,
      (sum, item) => sum + (item.turnoverAmount ?? 0),
    );
    final flowYi = (totalFlow / 100000000).toStringAsFixed(1);
    final turnoverYi = (totalTurnover / 100000000).toStringAsFixed(1);
    final direction = totalFlow >= 0 ? '净流入' : '净流出';
    return EtfFlowDigest(
      generatedAtIso: updatedAt.toIso8601String(),
      headline: topTopic == null ? '题材资金矩阵已更新' : '主线流入：${topTopic.displayName}',
      summary:
          '全市场ETF成交$turnoverYi亿，ETF盘中主力$direction$flowYi亿。题材矩阵以东方财富行业/概念板块主力资金为主，ETF仅作为代表产品参考。',
      bullets: <String>[
        if (topTopic != null)
          '${topTopic.displayName}：主力净流${(topTopic.mainNetFlowYuan / 100000000).toStringAsFixed(1)}亿，位于${etfTopicFlowRowLabel(topTopic.rowBucket)} / ${etfTopicStyleColumnLabel(topTopic.styleColumn)}。',
        if (inflowTopics.length > 1)
          '其他流入题材：${inflowTopics.skip(1).take(3).map((signal) => signal.displayName).join('、')}。',
        if (outflowTopics.isNotEmpty)
          '流出题材：${outflowTopics.take(3).map((signal) => signal.displayName).join('、')}。',
      ],
      opportunities: inflowTopics
          .take(3)
          .map(
            (signal) =>
                '${signal.displayName}：${etfTopicStyleColumnLabel(signal.styleColumn)}，主力净流${(signal.mainNetFlowYuan / 100000000).toStringAsFixed(1)}亿。',
          )
          .toList(),
      risks: <String>[
        ...outflowTopics
            .take(3)
            .map(
              (signal) =>
                  '${signal.displayName}：主力净流${(signal.mainNetFlowYuan / 100000000).toStringAsFixed(1)}亿。',
            ),
        '题材板块和ETF产品不是一回事，代表ETF仅用于辅助查看可交易载体。',
      ],
      suggestedAction: '先看矩阵确认资金流向，再看气泡图判断它是强势延续还是低位刚启动。',
    );
  }

  @visibleForTesting
  EtfShareFlowDisclosure? parseShareFlowDisclosure(String body) {
    final content = _extractEastMoneyContentHtml(body);
    if (content.trim().isEmpty) {
      return null;
    }
    return _parseShareFlowDisclosureContent(content);
  }

  EtfShareFlowDisclosure? _parseShareFlowDisclosureContent(String content) {
    final fragment = html_parser.parseFragment(content);
    final firstRow =
        fragment.querySelector('tbody tr') ?? fragment.querySelector('tr');
    if (firstRow == null) {
      return null;
    }
    final cells = firstRow.querySelectorAll('td');
    if (cells.length < 5) {
      return null;
    }
    return EtfShareFlowDisclosure(
      disclosedAt: cells[0].text.trim(),
      purchaseSharesYi: _parseLooseNumber(cells[1].text),
      redemptionSharesYi: _parseLooseNumber(cells[2].text),
      endingSharesYi: _parseLooseNumber(cells[3].text),
      endingNetAssetYi: _parseLooseNumber(cells[4].text),
    );
  }

  String _extractEastMoneyContentHtml(String body) {
    final match = RegExp(
      r'content\s*:\s*"([\s\S]*?)"\s*,\s*records',
    ).firstMatch(body);
    if (match == null) {
      return '';
    }
    final raw = match.group(1) ?? '';
    return raw
        .replaceAll(r'\"', '"')
        .replaceAll(r"\'", "'")
        .replaceAll(r'\/', '/')
        .replaceAll(r'\n', '')
        .replaceAll(r'\t', '');
  }

  @visibleForTesting
  Map<String, EtfRunIndexValuation> parseEtfRunIndexValuations(String body) {
    final document = html_parser.parse(body);
    final rows = document.querySelectorAll('tr');
    final values = <String, EtfRunIndexValuation>{};
    for (final row in rows) {
      final cells = row.querySelectorAll('td');
      if (cells.length < 11) {
        continue;
      }
      final name =
          row.querySelector('td a')?.text.trim() ??
          cells[0].text.replaceAll(RegExp(r'更新至.*'), '').trim();
      final code = cells[1].text.trim();
      if (name.isEmpty || code.isEmpty) {
        continue;
      }
      final valuation = EtfRunIndexValuation(
        name: name,
        code: code,
        updatedLabel: _extractEtfRunUpdatedLabel(cells[0].text),
        close: _parseLooseNumber(cells[2].text),
        changePct: _parsePercent(cells[3].text),
        return52WeekPct: _parsePercent(cells[4].text),
        historicalHigh: _parseLooseNumber(cells[5].text),
        distanceFromHighPct: _parsePercent(cells[6].text),
        pe: _parseLooseNumber(cells[7].text),
        pePercentile: _parsePercentile(cells[8].text),
        pb: _parseLooseNumber(cells[9].text),
        pbPercentile: _parsePercentile(cells[10].text),
      );
      values[code] = valuation;
      values[name] = valuation;
    }
    return values;
  }

  String _extractEtfRunUpdatedLabel(String text) {
    final match = RegExp(r'更新至\s*([0-9/.-]+)').firstMatch(text);
    return match?.group(1) ?? '';
  }

  double? _parsePercentile(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed == '-') {
      return null;
    }
    final value = _parsePercent(trimmed);
    if (value == null) {
      return null;
    }
    if (value.abs() <= 1) {
      return value.clamp(0, 1);
    }
    return (value / 100).clamp(0, 1);
  }

  double? _parsePercent(String text) {
    final value = _parseLooseNumber(text.replaceAll('%', ''));
    return value;
  }

  double? _parseLooseNumber(String text) {
    final normalized = text
        .replaceAll(',', '')
        .replaceAll('%', '')
        .replaceAll('亿份', '')
        .replaceAll('亿元', '')
        .replaceAll('亿', '')
        .trim();
    if (normalized.isEmpty || normalized == '-' || normalized == '--') {
      return null;
    }
    return double.tryParse(normalized);
  }
}

class EtfRunIndexValuation {
  const EtfRunIndexValuation({
    required this.name,
    required this.code,
    this.updatedLabel = '',
    this.close,
    this.changePct,
    this.return52WeekPct,
    this.historicalHigh,
    this.distanceFromHighPct,
    this.pe,
    this.pePercentile,
    this.pb,
    this.pbPercentile,
  });

  final String name;
  final String code;
  final String updatedLabel;
  final double? close;
  final double? changePct;
  final double? return52WeekPct;
  final double? historicalHigh;
  final double? distanceFromHighPct;
  final double? pe;
  final double? pePercentile;
  final double? pb;
  final double? pbPercentile;

  double? get heatPercentile {
    final scores = <double>[];
    if (return52WeekPct != null) {
      scores.add(((return52WeekPct! + 30) / 130).clamp(0.0, 1.0));
    }
    if (distanceFromHighPct != null) {
      scores.add((1 - distanceFromHighPct!.abs() / 60).clamp(0.0, 1.0));
    }
    if (changePct != null) {
      scores.add(((changePct! + 3) / 9).clamp(0.0, 1.0));
    }
    if (scores.isEmpty) {
      return null;
    }
    return scores.reduce((left, right) => left + right) / scores.length;
  }
}

class EtfThemeDefinition {
  const EtfThemeDefinition({
    required this.key,
    required this.name,
    required this.indexCode,
    required this.indexName,
    required this.aliases,
  });

  final String key;
  final String name;
  final String indexCode;
  final String indexName;
  final List<String> aliases;
}

class _IndexValuationResult {
  const _IndexValuationResult({required this.values, required this.status});

  final Map<String, EtfRunIndexValuation> values;
  final SourceStatus status;
}

class _ShareDisclosureResult {
  const _ShareDisclosureResult({required this.values, required this.status});

  final Map<String, EtfShareFlowDisclosure> values;
  final SourceStatus status;
}

class _TopicSignalResult {
  const _TopicSignalResult({required this.signals, required this.status});

  final List<EtfTopicSignal> signals;
  final SourceStatus status;
}

class _TopicBoardRow {
  const _TopicBoardRow({
    required this.boardCode,
    required this.name,
    required this.sourceLabel,
    required this.mainNetFlowYuan,
    required this.turnoverAmountYuan,
    this.currentPrice,
    this.changePct,
    this.recent5ReturnPct,
    this.recent10ReturnPct,
    this.recent20ReturnPct,
    this.recent60ReturnPct,
    this.oneYearReturnPct,
    this.yearToDateReturnPct,
  });

  final String boardCode;
  final String name;
  final String sourceLabel;
  final double mainNetFlowYuan;
  final double turnoverAmountYuan;
  final double? currentPrice;
  final double? changePct;
  final double? recent5ReturnPct;
  final double? recent10ReturnPct;
  final double? recent20ReturnPct;
  final double? recent60ReturnPct;
  final double? oneYearReturnPct;
  final double? yearToDateReturnPct;
}

class _TopicHistoryReturns {
  const _TopicHistoryReturns({
    this.recent60ReturnPct,
    this.return1yPct,
    this.valuationPositionPct,
    this.yearToDateReturnPct,
  });

  final double? recent60ReturnPct;
  final double? return1yPct;
  final double? valuationPositionPct;
  final double? yearToDateReturnPct;
}

class _TopicHistoryPoint {
  const _TopicHistoryPoint({required this.date, required this.close});

  final DateTime date;
  final double close;
}

class _TopicShareFlow {
  const _TopicShareFlow({
    required this.coverageStatus,
    this.shareChangePct5d,
    this.shareChangeValueYuan5d,
    this.score,
  });

  final EtfTopicCoverageStatus coverageStatus;
  final double? shareChangePct5d;
  final double? shareChangeValueYuan5d;
  final double? score;
}

@visibleForTesting
class EtfShareHistoryFlow {
  const EtfShareHistoryFlow({
    required this.shareChangePct5d,
    required this.shareChangeValueYuan5d,
    required this.turnoverAmountYuan,
  });

  final double shareChangePct5d;
  final double shareChangeValueYuan5d;
  final double turnoverAmountYuan;
}

typedef _EtfShareHistoryFlow = EtfShareHistoryFlow;

class _EtfShareHistoryPoint {
  const _EtfShareHistoryPoint({
    required this.dateKey,
    required this.close,
    required this.turnoverAmountYuan,
    required this.shares,
  });

  final String dateKey;
  final double close;
  final double turnoverAmountYuan;
  final double shares;
}

class _TopicDefinition {
  const _TopicDefinition({
    required this.key,
    required this.name,
    this.boardCode = '',
    this.etfThemeKeys = const <String>[],
    this.etfAliases = const <String>[],
    this.valuationKeys = const <String>[],
  });

  final String key;
  final String name;
  final String boardCode;
  final List<String> etfThemeKeys;
  final List<String> etfAliases;
  final List<String> valuationKeys;
}

class _CachedShareDisclosure {
  const _CachedShareDisclosure({
    required this.disclosure,
    required this.fetchedAt,
    this.errorMessage,
  });

  final EtfShareFlowDisclosure? disclosure;
  final DateTime fetchedAt;
  final String? errorMessage;
}

const EtfThemeDefinition _otherTheme = EtfThemeDefinition(
  key: 'other',
  name: '其他',
  indexCode: '',
  indexName: '其他',
  aliases: <String>[],
);

const List<_TopicDefinition> _topicDefinitions = <_TopicDefinition>[
  _TopicDefinition(
    key: 'commercial_space',
    name: '商业航天',
    boardCode: 'BK0963',
    etfThemeKeys: <String>['defense'],
    etfAliases: <String>['商业航天', '卫星', '航天', '军工'],
    valuationKeys: <String>['399967', '军工/航天', '中证军工'],
  ),
  _TopicDefinition(
    key: 'semiconductor',
    name: '半导体',
    boardCode: 'BK1036',
    etfThemeKeys: <String>['semiconductor', 'star_chip'],
    etfAliases: <String>['半导体', '芯片', '科创芯片'],
    valuationKeys: <String>['931865', '中证半导', '半导体'],
  ),
  _TopicDefinition(
    key: 'chip',
    name: '国证芯片',
    boardCode: 'BK0891',
    etfThemeKeys: <String>['semiconductor', 'star_chip'],
    etfAliases: <String>['芯片', '集成电路', '科创芯片'],
    valuationKeys: <String>['000685', '科创芯片', '国证芯片'],
  ),
  _TopicDefinition(
    key: 'advanced_packaging',
    name: '先进封装',
    boardCode: 'BK1101',
    etfThemeKeys: <String>['semiconductor'],
    etfAliases: <String>['封装', '芯片'],
    valuationKeys: <String>['931865', '中证半导', '半导体'],
  ),
  _TopicDefinition(
    key: 'semiconductor_materials',
    name: '半导体材料',
    boardCode: 'BK1325',
    etfThemeKeys: <String>['semiconductor', 'star_chip'],
    etfAliases: <String>['半导体', '芯片', '科创芯片'],
    valuationKeys: <String>['931865', '中证半导', '半导体', '000685', '科创芯片'],
  ),
  _TopicDefinition(
    key: 'satellite_internet',
    name: '卫星通信',
    boardCode: 'BK0921',
    etfThemeKeys: <String>['defense'],
    etfAliases: <String>['卫星', '航天', '军工'],
    valuationKeys: <String>['399967', '军工/航天', '中证军工'],
  ),
  _TopicDefinition(
    key: 'defense',
    name: '中证军工',
    boardCode: 'BK0490',
    etfThemeKeys: <String>['defense'],
    etfAliases: <String>['军工', '国防'],
    valuationKeys: <String>['399967', '军工/航天', '中证军工'],
  ),
  _TopicDefinition(
    key: 'aerospace',
    name: '航天航空',
    boardCode: 'BK0480',
    etfThemeKeys: <String>['defense'],
    etfAliases: <String>['航天', '航空', '军工'],
    valuationKeys: <String>['399967', '军工/航天', '中证军工'],
  ),
  _TopicDefinition(
    key: 'low_altitude',
    name: '低空经济',
    boardCode: 'BK1166',
    etfThemeKeys: <String>['defense'],
    etfAliases: <String>['低空', '航空', '军工'],
    valuationKeys: <String>['399967', '军工/航天', '中证军工'],
  ),
  _TopicDefinition(
    key: 'artificial_intelligence',
    name: '人工智能',
    boardCode: 'BK0735',
    etfThemeKeys: <String>['ai_tech'],
    etfAliases: <String>['人工智能', 'AI', '计算机', '软件'],
    valuationKeys: <String>['930713', '中证人工智能', '人工智能'],
  ),
  _TopicDefinition(
    key: 'robot',
    name: '机器人',
    boardCode: 'BK1184',
    etfThemeKeys: <String>['robot'],
    etfAliases: <String>['机器人'],
    valuationKeys: <String>['H30590', '中证机器人', '机器人'],
  ),
  _TopicDefinition(
    key: 'real_estate',
    name: '房地产',
    boardCode: 'BK1202',
    etfAliases: <String>['房地产', '地产'],
    valuationKeys: <String>['房地产'],
  ),
  _TopicDefinition(
    key: 'broker',
    name: '证券公司',
    boardCode: 'BK0473',
    etfThemeKeys: <String>['broker'],
    etfAliases: <String>['证券', '券商'],
    valuationKeys: <String>['399975', '证券公司', '证券'],
  ),
  _TopicDefinition(
    key: 'bank',
    name: '中证银行',
    boardCode: 'BK0475',
    etfThemeKeys: <String>['bank'],
    etfAliases: <String>['银行'],
    valuationKeys: <String>['399986', '中证银行', '银行'],
  ),
  _TopicDefinition(
    key: 'medical_device',
    name: '医疗器械',
    boardCode: 'BK1045',
    etfThemeKeys: <String>['medicine'],
    etfAliases: <String>['医疗', '医药'],
    valuationKeys: <String>['000933', '中证医药', '医疗器械'],
  ),
  _TopicDefinition(
    key: 'consumer_electronics',
    name: '消费电子',
    boardCode: 'BK1037',
    etfThemeKeys: <String>['consumer'],
    etfAliases: <String>['消费电子', '电子'],
    valuationKeys: <String>['消费电子'],
  ),
  _TopicDefinition(
    key: 'game',
    name: '动漫游戏',
    boardCode: 'BK1046',
    etfThemeKeys: <String>['game'],
    etfAliases: <String>['游戏', '动漫'],
    valuationKeys: <String>['930901', '动漫游戏', '游戏'],
  ),
  _TopicDefinition(
    key: 'battery',
    name: '中证电池',
    boardCode: 'BK1033',
    etfThemeKeys: <String>['storage'],
    etfAliases: <String>['电池', '储能'],
    valuationKeys: <String>['931746', '中证储能', '中证电池', '电池'],
  ),
  _TopicDefinition(
    key: 'storage_battery',
    name: '储能电池',
    boardCode: 'BK1033',
    etfThemeKeys: <String>['storage'],
    etfAliases: <String>['储能', '电池', '新能源电池'],
    valuationKeys: <String>['931746', '中证储能', '储能电池'],
  ),
  _TopicDefinition(
    key: 'rare_earth',
    name: '稀土产业',
    boardCode: 'BK0578',
    etfThemeKeys: <String>['commodity'],
    etfAliases: <String>['稀土', '有色'],
    valuationKeys: <String>['稀土产业', '稀土永磁'],
  ),
  _TopicDefinition(
    key: 'gold',
    name: '黄金股票',
    boardCode: 'BK0547',
    etfThemeKeys: <String>['commodity'],
    etfAliases: <String>['黄金'],
    valuationKeys: <String>['黄金股票', '黄金概念'],
  ),
  _TopicDefinition(
    key: 'coal',
    name: '中证煤炭',
    boardCode: 'BK0437',
    etfThemeKeys: <String>['coal'],
    etfAliases: <String>['煤炭'],
    valuationKeys: <String>['399998', '中证煤炭', '煤炭'],
  ),
  _TopicDefinition(
    key: 'power_grid',
    name: '电网设备',
    boardCode: 'BK0457',
    etfAliases: <String>['电网', '电力设备'],
    valuationKeys: <String>['电网设备', '电力设备'],
  ),
  _TopicDefinition(
    key: 'communication_equipment',
    name: '通信设备',
    boardCode: 'BK0485',
    etfThemeKeys: <String>['communication'],
    etfAliases: <String>['通信', '5G'],
    valuationKeys: <String>['931160', 'CS通信', '通信设备'],
  ),
  _TopicDefinition(
    key: 'dividend',
    name: '中证红利',
    etfThemeKeys: <String>['dividend'],
    etfAliases: <String>['红利', '红利低波', '股息'],
    valuationKeys: <String>['000922', '中证红利', '红利'],
  ),
  _TopicDefinition(
    key: 'photovoltaic',
    name: '光伏产业',
    etfThemeKeys: <String>['storage'],
    etfAliases: <String>['光伏', '太阳能'],
    valuationKeys: <String>['光伏产业', '光伏'],
  ),
  _TopicDefinition(
    key: 'liquor',
    name: '中证酒',
    etfThemeKeys: <String>['consumer'],
    etfAliases: <String>['酒', '白酒'],
    valuationKeys: <String>['中证酒', '白酒', '酒'],
  ),
  _TopicDefinition(
    key: 'animal_husbandry',
    name: '中证畜牧',
    etfThemeKeys: <String>['consumer'],
    etfAliases: <String>['畜牧', '养殖', '农业'],
    valuationKeys: <String>['中证畜牧', '畜牧', '养殖'],
  ),
  _TopicDefinition(
    key: 'consumer_leader',
    name: '消费龙头',
    etfThemeKeys: <String>['consumer'],
    etfAliases: <String>['消费', '食品饮料'],
    valuationKeys: <String>['000932', '中证消费', '消费龙头'],
  ),
  _TopicDefinition(
    key: 'hang_seng_tech',
    name: '恒生科技',
    etfThemeKeys: <String>['cross_border'],
    etfAliases: <String>['恒生科技', '港股科技', '港股通互联网'],
    valuationKeys: <String>['恒生科技', '港股科技'],
  ),
  _TopicDefinition(
    key: 'hong_kong_innovative_drug',
    name: '港股创新药',
    etfThemeKeys: <String>['medicine', 'cross_border'],
    etfAliases: <String>['港股创新药', '创新药', '恒生医药'],
    valuationKeys: <String>['港股创新药', '创新药'],
  ),
  _TopicDefinition(
    key: 'nonferrous',
    name: '有色金属',
    etfThemeKeys: <String>['commodity'],
    etfAliases: <String>['有色', '有色金属'],
    valuationKeys: <String>['有色金属', '有色'],
  ),
  _TopicDefinition(
    key: 'shipbuilding',
    name: '智选船舶产业',
    etfThemeKeys: <String>['defense'],
    etfAliases: <String>['船舶', '航运'],
    valuationKeys: <String>['船舶产业', '船舶'],
  ),
  _TopicDefinition(
    key: 'chemical',
    name: '细分化工',
    etfAliases: <String>['化工'],
    valuationKeys: <String>['细分化工', '化工'],
  ),
];

const List<EtfThemeDefinition> _themeDefinitions = <EtfThemeDefinition>[
  EtfThemeDefinition(
    key: 'star_chip',
    name: '科创芯片',
    indexCode: '000685',
    indexName: '科创芯片',
    aliases: <String>['科创芯片'],
  ),
  EtfThemeDefinition(
    key: 'coal',
    name: '煤炭',
    indexCode: '399998',
    indexName: '中证煤炭',
    aliases: <String>['中证煤炭', '煤炭'],
  ),
  EtfThemeDefinition(
    key: 'dividend',
    name: '红利',
    indexCode: '000922',
    indexName: '中证红利',
    aliases: <String>['中证红利', '红利低波', '红利', '股息', '低波红利'],
  ),
  EtfThemeDefinition(
    key: 'star_growth',
    name: '科创成长',
    indexCode: '000688',
    indexName: '科创成长',
    aliases: <String>['科创50ETF', '科创板50', '科创50', '科创100ETF', '科创100'],
  ),
  EtfThemeDefinition(
    key: 'semiconductor',
    name: '半导体',
    indexCode: '931865',
    indexName: '中证半导',
    aliases: <String>['半导体', '集成电路', '芯片', '半导'],
  ),
  EtfThemeDefinition(
    key: 'storage',
    name: '储能',
    indexCode: '931746',
    indexName: '中证储能',
    aliases: <String>['储能', '电池', '新能源电池'],
  ),
  EtfThemeDefinition(
    key: 'communication',
    name: '通信',
    indexCode: '931160',
    indexName: 'CS通信',
    aliases: <String>['通信', '5G', '通讯', '电信', 'CPO', '光模块', '光通信'],
  ),
  EtfThemeDefinition(
    key: 'bank',
    name: '银行',
    indexCode: '399986',
    indexName: '中证银行',
    aliases: <String>['银行'],
  ),
  EtfThemeDefinition(
    key: 'broker',
    name: '证券',
    indexCode: '399975',
    indexName: '证券公司',
    aliases: <String>['证券公司', '证券', '券商', '非银'],
  ),
  EtfThemeDefinition(
    key: 'defense',
    name: '军工/航天',
    indexCode: '399967',
    indexName: '军工/航天',
    aliases: <String>['中证军工', '军工', '国防', '航天', '航空', '卫星'],
  ),
  EtfThemeDefinition(
    key: 'robot',
    name: '机器人',
    indexCode: 'H30590',
    indexName: '中证机器人',
    aliases: <String>['机器人', '智能机器'],
  ),
  EtfThemeDefinition(
    key: 'game',
    name: '游戏',
    indexCode: '930901',
    indexName: '动漫游戏',
    aliases: <String>['游戏', '动漫游戏', '传媒游戏'],
  ),
  EtfThemeDefinition(
    key: 'medicine',
    name: '医药',
    indexCode: '000933',
    indexName: '中证医药',
    aliases: <String>['医药', '医疗', '创新药', '生物', '疫苗', '中药'],
  ),
  EtfThemeDefinition(
    key: 'consumer',
    name: '消费',
    indexCode: '000932',
    indexName: '中证消费',
    aliases: <String>['消费', '食品', '酒', '家电', '农业', '养殖', '旅游'],
  ),
  EtfThemeDefinition(
    key: 'ai_tech',
    name: '科技/AI',
    indexCode: '930713',
    indexName: '中证人工智能',
    aliases: <String>['人工智能', 'AI', '云计算', '软件', '算力', '数据', '互联网', '科技'],
  ),
  EtfThemeDefinition(
    key: 'csi300',
    name: '沪深300',
    indexCode: '000300',
    indexName: '沪深300',
    aliases: <String>['沪深300', '300ETF'],
  ),
  EtfThemeDefinition(
    key: 'csi500',
    name: '中证500',
    indexCode: '000905',
    indexName: '中证500',
    aliases: <String>['中证500'],
  ),
  EtfThemeDefinition(
    key: 'csi1000',
    name: '中证1000',
    indexCode: '000852',
    indexName: '中证1000',
    aliases: <String>['中证1000'],
  ),
  EtfThemeDefinition(
    key: 'a500',
    name: '中证A500',
    indexCode: '000510',
    indexName: '中证A500',
    aliases: <String>['中证A500', 'A500'],
  ),
  EtfThemeDefinition(
    key: 'sse50',
    name: '上证50',
    indexCode: '000016',
    indexName: '上证50',
    aliases: <String>['上证50'],
  ),
  EtfThemeDefinition(
    key: 'broad',
    name: '宽基',
    indexCode: '000300',
    indexName: '宽基指数',
    aliases: <String>['中证2000', '上证', '深证', '创业板', 'A100', '宽基', '2000ETF'],
  ),
  EtfThemeDefinition(
    key: 'cross_border',
    name: '跨境',
    indexCode: '',
    indexName: '跨境指数',
    aliases: <String>[
      '纳指',
      '纳斯达克',
      'NASDAQ',
      '标普',
      'S&P',
      '恒生',
      '港股',
      '日经',
      '德国',
      '法国',
      '海外',
      '中概',
      '东南亚',
      '亚太',
      '韩国',
      '印度',
    ],
  ),
  EtfThemeDefinition(
    key: 'bond',
    name: '债券',
    indexCode: '',
    indexName: '债券',
    aliases: <String>['债', '国开', '国债', '信用', '可转债', '转债', '城投', '政金', '利率'],
  ),
  EtfThemeDefinition(
    key: 'commodity',
    name: '商品',
    indexCode: '',
    indexName: '商品',
    aliases: <String>[
      '黄金',
      '有色',
      '能源',
      '豆粕',
      '商品',
      '原油',
      '油气',
      '矿业',
      '稀土',
      '钢铁',
    ],
  ),
];
