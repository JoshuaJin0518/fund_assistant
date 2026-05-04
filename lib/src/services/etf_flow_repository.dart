part of '../services.dart';

enum EtfFlowFetchProfile { full, mobile, mobileEnhanced }

class EastMoneyEtfFlowRepository implements EtfFlowRepository {
  EastMoneyEtfFlowRepository({
    http.Client? client,
    this.fetchProfile = EtfFlowFetchProfile.full,
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final EtfFlowFetchProfile fetchProfile;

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
  static const int _topicMatrixMinimumCount = 24;
  static const int _topicRepresentativeEtfLimit = 5;
  static const int _firstRefreshShareHistoryLimit = 360;
  static const int _etfSubjectFetchLimit = 96;
  static const int _eastMoneyPageSize = 100;
  static const int _eastMoneyPageHardLimit = 200;
  static const int _exchangePageHardLimit = 200;
  static const int _szseShareHistoryPageSize = 500;
  static const int _topicHeatStockLimit = 20;
  static const int _topicComponentBoardLimit = 24;
  static const int _topicComponentEtfLimit = 8;
  static const int _topicHistoryEnrichLimit = 36;
  static const int _shareDisclosureEtfsPerTheme = 1;
  static const int _shareDisclosureThemeLimit = 10;
  static const Duration _shareDisclosureCacheTtl = Duration(hours: 4);
  static const Duration _etfSubjectCacheTtl = Duration(hours: 12);

  bool get _usesMobileBudget => fetchProfile == EtfFlowFetchProfile.mobile;
  bool get _usesMobileEnhancedBudget =>
      fetchProfile == EtfFlowFetchProfile.mobileEnhanced;

  int get _firstRefreshShareHistoryBudget => _usesMobileBudget
      ? 40
      : _usesMobileEnhancedBudget
      ? 120
      : _firstRefreshShareHistoryLimit;
  int get _etfSubjectFetchBudget => _usesMobileBudget
      ? 0
      : _usesMobileEnhancedBudget
      ? _etfSubjectFetchLimit
      : _etfSubjectFetchLimit;
  int get _topicHeatStockBudget => _usesMobileBudget
      ? 0
      : _usesMobileEnhancedBudget
      ? _topicHeatStockLimit
      : _topicHeatStockLimit;
  int get _topicComponentBoardBudget => _usesMobileBudget
      ? 0
      : _usesMobileEnhancedBudget
      ? 16
      : _topicComponentBoardLimit;
  int get _topicComponentEtfBudget => _usesMobileBudget
      ? 0
      : _usesMobileEnhancedBudget
      ? 5
      : _topicComponentEtfLimit;
  int get _topicHistoryEnrichBudget => _usesMobileBudget
      ? 12
      : _usesMobileEnhancedBudget
      ? _topicHistoryEnrichLimit
      : _topicHistoryEnrichLimit;
  int get _shareDisclosureThemeBudget => _usesMobileBudget
      ? 4
      : _usesMobileEnhancedBudget
      ? 6
      : _shareDisclosureThemeLimit;
  int get _etfLedSeedBudget => _usesMobileBudget
      ? 72
      : _usesMobileEnhancedBudget
      ? 120
      : 120;
  int get _etfLedRowSeedBudget => _usesMobileBudget
      ? 40
      : _usesMobileEnhancedBudget
      ? 80
      : 80;
  int get _etfLedBroadRowBudget => _usesMobileBudget
      ? 28
      : _usesMobileEnhancedBudget
      ? 40
      : 40;
  int get _topicMatrixMinimumBudget => _topicMatrixMinimumCount;
  int get _shareHistoryConcurrency => _usesMobileBudget
      ? 4
      : _usesMobileEnhancedBudget
      ? 6
      : 8;
  int get _disclosureConcurrency => _usesMobileBudget
      ? 3
      : _usesMobileEnhancedBudget
      ? 4
      : 5;
  int get _shareHistoryLookbackDays => _usesMobileBudget
      ? 35
      : _usesMobileEnhancedBudget
      ? 35
      : 35;

  Duration get _eastMoneyRequestTimeout => _usesMobileBudget
      ? const Duration(seconds: 6)
      : _usesMobileEnhancedBudget
      ? const Duration(seconds: 10)
      : const Duration(seconds: 15);
  Duration get _exchangeRequestTimeout => _usesMobileBudget
      ? const Duration(seconds: 10)
      : _usesMobileEnhancedBudget
      ? const Duration(seconds: 15)
      : const Duration(seconds: 15);
  Duration get _fundArchiveRequestTimeout => _usesMobileBudget
      ? const Duration(seconds: 8)
      : _usesMobileEnhancedBudget
      ? const Duration(seconds: 12)
      : const Duration(seconds: 12);
  Duration get _subjectRequestTimeout => _usesMobileBudget
      ? const Duration(seconds: 4)
      : _usesMobileEnhancedBudget
      ? const Duration(seconds: 8)
      : const Duration(seconds: 10);

  final Map<String, _CachedShareDisclosure> _shareDisclosureCache =
      <String, _CachedShareDisclosure>{};
  final Map<String, Map<String, _EtfShareHistoryPoint>> _sseEtfShareCache =
      <String, Map<String, _EtfShareHistoryPoint>>{};
  final Map<String, Map<String, List<_EtfShareHistoryPoint>>>
  _szseEtfShareHistoryRangeCache =
      <String, Map<String, List<_EtfShareHistoryPoint>>>{};
  final Map<String, List<_TopicComponent>> _topicComponentCache =
      <String, List<_TopicComponent>>{};
  final Map<String, _EtfHoldingSnapshot?> _etfHoldingCache =
      <String, _EtfHoldingSnapshot?>{};
  final Map<String, _CachedEtfSubjects> _etfSubjectCache =
      <String, _CachedEtfSubjects>{};

  @override
  Future<EtfFlowSnapshot> fetchSnapshot({
    Map<String, EtfShareBaseline> shareBaselines =
        const <String, EtfShareBaseline>{},
    EtfFlowFetchProfile? fetchProfile,
  }) async {
    if (fetchProfile != null && fetchProfile != this.fetchProfile) {
      return EastMoneyEtfFlowRepository(
        client: _client,
        fetchProfile: fetchProfile,
      ).fetchSnapshot(shareBaselines: shareBaselines);
    }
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

    final shareHistoryResult = await _fetchFirstRefreshShareHistorySafely(
      baseItems,
      now,
      shareBaselines: shareBaselines,
    );
    sourceStatuses = <SourceStatus>[
      ...sourceStatuses,
      shareHistoryResult.status,
    ];
    final historyEnrichedBaseItems = _rankAndClassify(
      baseItems
          .map(
            (item) => _withExchangeShareHistory(
              item,
              shareHistoryResult.values[item.code],
            ),
          )
          .toList(),
    );

    final shareDisclosureResult = await _fetchShareDisclosuresSafely(
      historyEnrichedBaseItems,
      now,
      shareHistoryStatus: shareHistoryResult.status,
    );
    sourceStatuses = <SourceStatus>[
      ...sourceStatuses,
      shareDisclosureResult.status,
    ];
    final enrichedItems = _rankAndClassify(
      historyEnrichedBaseItems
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
        ? _buildFallbackTopicSignalsFromItems(
            rankedItems,
            topicMatrixOnly: true,
            indexValuations: indexValuations,
          )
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
  Future<Map<String, EtfShareHistoryFlow>> fetchFirstRefreshShareHistoryForTest(
    List<EtfFlowItem> items,
  ) async {
    final result = await _fetchFirstRefreshShareHistorySafely(
      items,
      DateTime.now(),
    );
    return result.values;
  }

  @visibleForTesting
  int get firstRefreshShareHistoryBudgetForTest =>
      _firstRefreshShareHistoryBudget;

  @visibleForTesting
  int get shareHistoryLookbackDaysForTest => _shareHistoryLookbackDays;

  @visibleForTesting
  Duration get exchangeRequestTimeoutForTest => _exchangeRequestTimeout;

  @visibleForTesting
  Future<EtfShareFlowDisclosure?> fetchShareDisclosureForTest(String code) {
    return _fetchShareDisclosure(code);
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
    final rows = <Map<String, dynamic>>[];
    var total = 0;
    for (var page = 1; page <= _eastMoneyPageHardLimit; page += 1) {
      final payload = await _getFirstPayload(
        _etfUris(page: page, pageSize: _eastMoneyPageSize),
        callbackPrefix: 'etfFlow',
      );
      final data = payload['data'] is Map
          ? Map<String, dynamic>.from(payload['data'] as Map)
          : <String, dynamic>{};
      total = _pagedTotal(data, fallback: total);
      final diff = data['diff'] as List<dynamic>? ?? <dynamic>[];
      rows.addAll(
        diff.whereType<Map>().map((entry) => Map<String, dynamic>.from(entry)),
      );
      if (_isEastMoneyLastPage(
        page: page,
        pageSize: _eastMoneyPageSize,
        rowCount: diff.length,
        total: total,
        fetchedCount: rows.length,
      )) {
        break;
      }
    }
    final byCode = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final code = row['f12']?.toString().trim() ?? '';
      if (code.isNotEmpty) {
        byCode.putIfAbsent(code, () => row);
      }
    }
    return byCode.values.toList();
  }

  List<Uri> _etfUris({required int page, required int pageSize}) {
    final query = <String, String>{
      'pn': page.toString(),
      'pz': pageSize.toString(),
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

  int _pagedTotal(Map<String, dynamic> data, {int fallback = 0}) {
    return intFromJson(
      data['total'] ??
          data['count'] ??
          data['recordCount'] ??
          data['recordcount'],
      fallback,
    );
  }

  bool _isEastMoneyLastPage({
    required int page,
    required int pageSize,
    required int rowCount,
    required int total,
    required int fetchedCount,
  }) {
    if (rowCount == 0) {
      return true;
    }
    if (total > 0) {
      return fetchedCount >= total || page >= (total / pageSize).ceil();
    }
    return rowCount < pageSize;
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
      if (etfItems.isEmpty) {
        return await _fetchBoardOnlyTopicSignalsSafely(
          rows: rows,
          now: now,
          indexValuations: indexValuations,
          heatByBoardCode: heatByBoardCode,
          definitionsByCode: definitionsByCode,
        );
      }
      final subjectTagResult = await _fetchEtfSubjectTagsSafely(
        etfItems,
        now,
        knownTopicRows: rows,
      );
      final seeds = _buildEtfLedTopicSeeds(
        etfItems,
        subjectTagResult.tagsByEtfCode,
        limit: _etfLedSeedBudget,
      );
      final candidateRows = _selectRowsForEtfLedSeeds(
        seeds,
        rows,
        definitionsByCode,
      );
      final componentMatches = await _fetchTopicEtfComponentMatchesSafely(
        candidateRows,
        etfItems,
        definitionsByCode,
      );
      final shareCandidates = <EtfTopicSignal>[];
      for (final seed in seeds) {
        final signal = _buildEtfLedTopicSignal(
          seed,
          candidateRows,
          definitionsByCode,
          indexValuations,
          heatByBoardCode: heatByBoardCode,
          componentMatchesByTopicKey: componentMatches,
        );
        if (signal != null) {
          shareCandidates.add(signal);
        }
      }
      final historyCandidates = _selectTopicHistoryCandidates(
        shareCandidates,
        limit: _topicHistoryEnrichBudget,
      );
      final historyCandidateKeys = historyCandidates
          .map(_topicSignalDedupeKey)
          .toSet();
      final enrichedCandidates = <EtfTopicSignal>[
        ...await Future.wait(
          historyCandidates.map((signal) => _withTopicHistorySafely(signal)),
        ),
        ...shareCandidates.where(
          (signal) =>
              !historyCandidateKeys.contains(_topicSignalDedupeKey(signal)),
        ),
      ];
      final fallbackCandidates = _buildFallbackTopicSignalsFromItems(
        etfItems,
        topicMatrixOnly: true,
        indexValuations: indexValuations,
      );
      final fallbackHistoryCandidates = _selectTopicHistoryCandidates(
        fallbackCandidates,
        limit: math.max(
          0,
          _topicHistoryEnrichBudget - historyCandidates.length,
        ),
      );
      final fallbackHistoryKeys = fallbackHistoryCandidates
          .map(_topicSignalDedupeKey)
          .toSet();
      final enrichedFallbacks = <EtfTopicSignal>[
        ...await Future.wait(
          fallbackHistoryCandidates.map(
            (signal) => _withTopicHistorySafely(signal),
          ),
        ),
        ...fallbackCandidates.where(
          (signal) =>
              !fallbackHistoryKeys.contains(_topicSignalDedupeKey(signal)),
        ),
      ];
      final rankedCandidates = _withTopicReturnRanks(
        _mergeTopicSignalCandidates(<EtfTopicSignal>[
          ...enrichedCandidates,
          ...enrichedFallbacks,
        ]),
      );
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
              : '已按ETF近5日份额净申赎和成交强度筛出${signals.length}个方向，再反向映射行业/概念板块作解释标签。',
          updatedAtIso: now.toIso8601String(),
          details: <String>[
            'ETF-first候选：${seeds.length}组代表产品',
            subjectTagResult.statusDetail,
            '行业板块 fs=$_industryBoardFs',
            '概念板块 fs=$_conceptBoardFs',
            heatByBoardCode.isEmpty ? '股吧人气暂未接入' : '股吧前100热门股概念热度已聚合',
            '先按ETF份额净申赎/成交排序，再用基金主题标签、名称别名和成分重合度映射板块',
            if (componentMatches.isEmpty)
              'ETF成分映射未命中'
            else
              '板块成分与ETF持仓重合度已参与匹配',
          ],
        ),
      );
    } catch (error) {
      final fallbackSignals = _buildFallbackTopicSignalsFromItems(
        etfItems,
        indexValuations: indexValuations,
      );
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

  Future<_TopicSignalResult> _fetchBoardOnlyTopicSignalsSafely({
    required List<_TopicBoardRow> rows,
    required DateTime now,
    required Map<String, EtfRunIndexValuation> indexValuations,
    required Map<String, double> heatByBoardCode,
    required Map<String, _TopicDefinition> definitionsByCode,
  }) async {
    final baseSignals = rows.map((row) {
      final definition = _topicDefinitionForBoardRow(row, definitionsByCode);
      return _buildTopicSignal(
        definition,
        row,
        const <EtfFlowItem>[],
        indexValuations,
        heatPercentile: heatByBoardCode[row.boardCode],
      );
    }).toList();
    final historyCandidates = _selectTopicHistoryCandidates(baseSignals);
    final enrichedCandidates = await Future.wait(
      historyCandidates.map((signal) => _withTopicHistorySafely(signal)),
    );
    final rankedCandidates = _withTopicReturnRanks(enrichedCandidates);
    final signals = _selectTopTopicCandidates(rankedCandidates);
    signals.sort((left, right) => right.score.compareTo(left.score));
    return _TopicSignalResult(
      signals: signals,
      status: SourceStatus(
        id: 'eastmoney_topic_board_flow',
        label: '东方财富题材资金',
        quality: signals.isEmpty ? DataQuality.degraded : DataQuality.partial,
        message: signals.isEmpty
            ? 'ETF实时列表和板块题材均不可用，题材矩阵暂不可用。'
            : 'ETF实时列表不可用，临时退回东方财富行业/概念板块资金；缺少ETF份额流向。',
        updatedAtIso: now.toIso8601String(),
        details: const <String>['ETF-first候选不可用', '板块资金兜底'],
      ),
    );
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
    for (var page = 1; page <= _eastMoneyPageHardLimit; page += 1) {
      final payload = await _getFirstPayload(
        _topicBoardUris(fs, page: page, pageSize: _eastMoneyPageSize),
        callbackPrefix: callbackPrefix,
      );
      final data = payload['data'] is Map
          ? Map<String, dynamic>.from(payload['data'] as Map)
          : <String, dynamic>{};
      total = _pagedTotal(data, fallback: total);
      final diff = data['diff'] as List<dynamic>? ?? <dynamic>[];
      rows.addAll(
        diff.whereType<Map>().map((entry) {
          return _parseTopicBoardRow(
            Map<String, dynamic>.from(entry),
            sourceLabel: sourceLabel,
          );
        }).whereType<_TopicBoardRow>(),
      );
      if (_isEastMoneyLastPage(
        page: page,
        pageSize: _eastMoneyPageSize,
        rowCount: diff.length,
        total: total,
        fetchedCount: rows.length,
      )) {
        break;
      }
    }
    return rows;
  }

  Future<List<_TopicComponent>> _fetchTopicComponents(String boardCode) async {
    final cached = _topicComponentCache[boardCode];
    if (cached != null) {
      return cached;
    }
    final query = <String, String>{
      'pn': '1',
      'pz': '80',
      'po': '1',
      'np': '1',
      'fid': 'f62',
      'fs': 'b:$boardCode',
      'fields': 'f12,f14,f3,f6,f62,f124',
      'fltt': '2',
      'ut': _eastMoneyUt,
    };
    final payload = await _getFirstPayload(<Uri>[
      Uri.https('push2.eastmoney.com', '/api/qt/clist/get', query),
      Uri.https('76.push2.eastmoney.com', '/api/qt/clist/get', query),
    ], callbackPrefix: 'topicComponents');
    final data = payload['data'] is Map
        ? Map<String, dynamic>.from(payload['data'] as Map)
        : <String, dynamic>{};
    final diff = data['diff'] as List<dynamic>? ?? <dynamic>[];
    final components = diff
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .map(_parseTopicComponent)
        .whereType<_TopicComponent>()
        .toList();
    _topicComponentCache[boardCode] = components;
    return components;
  }

  _TopicComponent? _parseTopicComponent(Map<String, dynamic> row) {
    final code = row['f12']?.toString().trim() ?? '';
    final name = row['f14']?.toString().trim() ?? '';
    if (code.isEmpty || name.isEmpty) {
      return null;
    }
    return _TopicComponent(code: code, name: name);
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
    if (_topicHeatStockBudget <= 0) {
      return const <String, double>{};
    }
    try {
      return await _fetchTopicHeatScores();
    } catch (_) {
      return const <String, double>{};
    }
  }

  Future<Map<String, double>> _fetchTopicHeatScores() async {
    final payload = await _postEastMoneyJson(
      Uri.https('emappdata.eastmoney.com', '/stockrank/getAllCurrentList'),
      body: <String, dynamic>{
        'appId': 'appId01',
        'globalId': '786e4c21-70dc-435a-93bb-38',
        'marketType': '',
        'pageNo': 1,
        'pageSize': _topicHeatStockBudget,
      },
    );
    final rankRows = _mapRowsFromPayload(payload['data']);
    final conceptHits = <String, double>{};
    final stockRows = rankRows.take(_topicHeatStockBudget).toList();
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

  Future<_EtfSubjectTagFetchResult> _fetchEtfSubjectTagsSafely(
    List<EtfFlowItem> etfItems,
    DateTime now, {
    List<_TopicBoardRow> knownTopicRows = const <_TopicBoardRow>[],
  }) async {
    final candidates = _etfSubjectCandidates(
      etfItems,
      knownTopicRows: knownTopicRows,
    );
    if (candidates.isEmpty) {
      return const _EtfSubjectTagFetchResult(
        tagsByEtfCode: <String, List<_EtfSubjectTag>>{},
        requestedCount: 0,
        failedCount: 0,
      );
    }
    final result = <String, List<_EtfSubjectTag>>{};
    var failed = 0;
    String? firstError;
    await _concurrentForEach(
      candidates,
      (item) async {
        try {
          final tags = await _fetchEtfSubjectTagsCached(item, now);
          if (tags.isNotEmpty) {
            result[item.code] = tags;
          }
        } catch (error) {
          failed += 1;
          firstError ??= _compactEndpointError(error);
        }
      },
      concurrency: _shareHistoryConcurrency,
    );
    return _EtfSubjectTagFetchResult(
      tagsByEtfCode: result,
      requestedCount: candidates.length,
      failedCount: failed,
      firstError: firstError,
    );
  }

  List<EtfFlowItem> _etfSubjectCandidates(
    List<EtfFlowItem> etfItems, {
    List<_TopicBoardRow> knownTopicRows = const <_TopicBoardRow>[],
  }) {
    final byCode = <String, EtfFlowItem>{};
    void add(EtfFlowItem item) {
      if (byCode.length >= _etfSubjectFetchBudget) {
        return;
      }
      byCode.putIfAbsent(item.code, () => item);
    }

    if (_etfSubjectFetchBudget <= 0) {
      return const <EtfFlowItem>[];
    }

    final seededCodes = _topicSeedEtfCodes.values
        .expand((codes) => codes)
        .toSet();
    for (final item in etfItems) {
      if (seededCodes.contains(item.code)) {
        add(item);
      }
    }

    final topicNames = knownTopicRows
        .map((row) => row.name)
        .where((name) => !_isNoisyTopicName(name))
        .take(80)
        .toList();
    for (final definition in _topicDefinitions) {
      final hasBoardSignal =
          definition.boardCode.isNotEmpty &&
          knownTopicRows.any((row) => row.boardCode == definition.boardCode);
      final hasTextSignal = topicNames.any(
        (name) => _topicNameMatchesDefinition(name, definition),
      );
      if (!hasBoardSignal && !hasTextSignal) {
        continue;
      }
      final reps = _representativeEtfsForTopic(definition, etfItems);
      for (final item in reps.take(2)) {
        add(item);
      }
    }

    final ranked = List<EtfFlowItem>.from(etfItems)
      ..sort(_compareEtfLedRepresentatives);
    for (final item in ranked) {
      if (!_isStandaloneEtfLedTopicCandidate(item)) {
        continue;
      }
      final itemTokens = <String>{
        ..._topicNameTokens(item.name),
        ..._topicNameTokens(item.themeName),
      };
      final hasKnownBoardMatch = topicNames.any((name) {
        return itemTokens.any((token) => _topicTextOverlaps(name, token));
      });
      if (hasKnownBoardMatch || byCode.length < _topicDefinitions.length) {
        add(item);
      }
      if (byCode.length >= _etfSubjectFetchBudget) {
        break;
      }
    }
    return byCode.values.toList();
  }

  bool _topicNameMatchesDefinition(String name, _TopicDefinition definition) {
    if (_normalizeTopicText(name) == _normalizeTopicText(definition.name)) {
      return true;
    }
    return definition.etfAliases.any(
      (alias) => _topicTextOverlaps(name, alias),
    );
  }

  Future<List<_EtfSubjectTag>> _fetchEtfSubjectTagsCached(
    EtfFlowItem item,
    DateTime now,
  ) async {
    final cached = _etfSubjectCache[item.code];
    if (cached != null &&
        now.difference(cached.fetchedAt) < _etfSubjectCacheTtl) {
      return cached.tags;
    }
    final tags = await _fetchEtfSubjectTags(item);
    _etfSubjectCache[item.code] = _CachedEtfSubjects(
      tags: tags,
      fetchedAt: now,
    );
    return tags;
  }

  Future<List<_EtfSubjectTag>> _fetchEtfSubjectTags(EtfFlowItem item) async {
    final payload = await _getEtfSubjectPayload(item.code);
    return _parseEtfSubjectTags(payload, item.code);
  }

  Future<Map<String, dynamic>> _getEtfSubjectPayload(String code) async {
    final uri = _etfSubjectSearchUri(code);
    if (kIsWeb) {
      return eastMoneyFetchJsonValue(uri).then((value) {
        if (value is Map<String, dynamic>) {
          return value;
        }
        if (value is Map) {
          return Map<String, dynamic>.from(value);
        }
        throw const FormatException('基金主题标签接口返回格式错误');
      });
    }
    final response = await _client
        .get(uri, headers: _fundSubjectHeaders)
        .timeout(_subjectRequestTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('基金主题标签接口异常：HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );
    if (decoded is! Map) {
      throw const FormatException('基金主题标签接口返回格式错误');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Uri _etfSubjectSearchUri(String code) {
    return Uri.https(
      'fundsuggest.eastmoney.com',
      '/FundSearch/api/FundSearchAPI.ashx',
      <String, String>{
        'm': '1',
        'key': code,
        'product': 'EFund',
        'deviceid': 'fund_assistant',
        'MobileKey': 'fund_assistant',
        'plat': 'Iphone',
        'PhoneType': 'IOS15.1.0',
        'OSVersion': '15.5',
        'version': '6.5.5',
        'ServerVersion': '6.5.5',
        'Version': '6.5.5',
        'appVersion': '6.5.5',
      },
    );
  }

  static const Map<String, String> _fundSubjectHeaders = <String, String>{
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
    'Accept': 'application/json,text/plain,*/*',
    'Referer': 'https://fund.eastmoney.com/',
  };

  List<_EtfSubjectTag> _parseEtfSubjectTags(
    Map<String, dynamic> payload,
    String code,
  ) {
    final datas = payload['Datas'];
    if (datas is! List) {
      return const <_EtfSubjectTag>[];
    }
    Map<String, dynamic>? matched;
    for (final entry in datas.whereType<Map>()) {
      final row = Map<String, dynamic>.from(entry);
      final rowCode =
          row['CODE']?.toString() ??
          row['_id']?.toString() ??
          row['BACKCODE']?.toString() ??
          '';
      if (rowCode.trim() == code) {
        matched = row;
        break;
      }
    }
    matched ??= datas.whereType<Map>().isEmpty
        ? null
        : Map<String, dynamic>.from(datas.whereType<Map>().first);
    final rawTags = matched?['ZTJJInfo'];
    if (rawTags is! List) {
      return const <_EtfSubjectTag>[];
    }
    return rawTags
        .whereType<Map>()
        .map((entry) {
          final row = Map<String, dynamic>.from(entry);
          final code = row['TTYPE']?.toString().trim() ?? '';
          final name = row['TTYPENAME']?.toString().trim() ?? '';
          if (name.isEmpty) {
            return null;
          }
          return _EtfSubjectTag(code: code, name: name);
        })
        .whereType<_EtfSubjectTag>()
        .toList();
  }

  List<_EtfLedTopicSeed> _buildEtfLedTopicSeeds(
    List<EtfFlowItem> etfItems,
    Map<String, List<_EtfSubjectTag>> subjectsByEtfCode, {
    int limit = 120,
  }) {
    final grouped = <String, List<EtfFlowItem>>{};
    final subjectByKey = <String, _EtfSubjectTag>{};
    for (final item in etfItems) {
      final subjectTags =
          subjectsByEtfCode[item.code] ?? const <_EtfSubjectTag>[];
      for (final tag in subjectTags) {
        final normalized = _normalizeTopicText(tag.name);
        if (normalized.length < 2 || _isNoisyTopicName(tag.name)) {
          continue;
        }
        final key = 'subject_$normalized';
        subjectByKey.putIfAbsent(key, () => tag);
        grouped.putIfAbsent(key, () => <EtfFlowItem>[]).add(item);
      }
      if (item.themeKey == _otherTheme.key) {
        if (_isStandaloneEtfLedTopicCandidate(item)) {
          grouped
              .putIfAbsent('etf_${item.code}', () => <EtfFlowItem>[])
              .add(item);
        }
        continue;
      }
      if (!_isTopicMatrixThemeKey(item.themeKey)) {
        continue;
      }
      grouped
          .putIfAbsent('theme_${item.themeKey}', () => <EtfFlowItem>[])
          .add(item);
    }
    _addThemeAliasLedSeedItems(grouped, etfItems);
    final rawSeeds = <_EtfLedTopicSeed>[];
    for (final entry in grouped.entries) {
      final representatives = List<EtfFlowItem>.from(entry.value)
        ..sort(_compareEtfLedRepresentatives);
      if (representatives.isEmpty) {
        continue;
      }
      rawSeeds.add(
        _buildEtfLedTopicSeed(
          entry.key,
          representatives.take(_topicRepresentativeEtfLimit).toList(),
          subjectTag: subjectByKey[entry.key],
        ),
      );
    }
    final seeds = _dedupeEtfLedTopicSeeds(rawSeeds);
    seeds.sort((left, right) => right.score.compareTo(left.score));
    return seeds.take(limit).toList();
  }

  List<_EtfLedTopicSeed> _dedupeEtfLedTopicSeeds(List<_EtfLedTopicSeed> seeds) {
    final byKey = <String, _EtfLedTopicSeed>{};
    for (final seed in seeds) {
      final key = _etfLedSeedDedupeKey(seed);
      if (key.isEmpty) {
        continue;
      }
      final existing = byKey[key];
      if (existing == null ||
          _seedSpecificityScore(seed) > _seedSpecificityScore(existing)) {
        byKey[key] = seed;
      }
    }
    return byKey.values.toList();
  }

  String _etfLedSeedDedupeKey(_EtfLedTopicSeed seed) {
    final etfSetKey = _representativeEtfSetKey(seed.representatives);
    if (etfSetKey.isEmpty) {
      return seed.key;
    }
    final subjectName = seed.subjectTag?.name;
    if (subjectName != null && subjectName.trim().isNotEmpty) {
      return 'subject:${_normalizeTopicText(subjectName)}|etfs:$etfSetKey';
    }
    return '${seed.key}|etfs:$etfSetKey';
  }

  double _seedSpecificityScore(_EtfLedTopicSeed seed) {
    var score = seed.score;
    if (seed.key.startsWith('definition_')) {
      score += 120;
    }
    if (seed.subjectTag != null) {
      score += 80;
    }
    if (seed.key.startsWith('theme_')) {
      score += 40;
    }
    score += math.min(30, _normalizeTopicText(seed.name).length.toDouble());
    return score;
  }

  bool _isStandaloneEtfLedTopicCandidate(EtfFlowItem item) {
    if (!_isTopicMatrixEtf(item)) {
      return false;
    }
    final turnover = item.turnoverAmount ?? 0;
    if (turnover >= 1500000000) {
      return true;
    }
    return _etfLedShareValueYuan(item).abs() >= 300000000 || item.score >= 70;
  }

  void _addThemeAliasLedSeedItems(
    Map<String, List<EtfFlowItem>> grouped,
    List<EtfFlowItem> etfItems,
  ) {
    for (final item in etfItems) {
      if (!_isTopicMatrixThemeKey(item.themeKey)) {
        continue;
      }
      for (final definition in _topicDefinitions) {
        if (!definition.etfThemeKeys.contains(item.themeKey)) {
          continue;
        }
        if (_topicEtfMatchScore(definition, item) <= 0) {
          continue;
        }
        grouped
            .putIfAbsent('definition_${definition.key}', () => <EtfFlowItem>[])
            .add(item);
      }
    }
  }

  bool _isTopicMatrixEtf(EtfFlowItem item) {
    return _isTopicMatrixThemeKey(item.themeKey) ||
        item.themeKey == _otherTheme.key;
  }

  bool _isTopicMatrixThemeKey(String themeKey) {
    const blocked = <String>{
      'csi300',
      'csi500',
      'csi1000',
      'a500',
      'sse50',
      'broad',
      'cross_border',
      'bond',
    };
    return !blocked.contains(themeKey);
  }

  _EtfLedTopicSeed _buildEtfLedTopicSeed(
    String key,
    List<EtfFlowItem> representatives, {
    _EtfSubjectTag? subjectTag,
  }) {
    final first = representatives.first;
    final definition = _topicDefinitionForEtfSeedKey(key);
    final turnover = representatives.fold<double>(
      0,
      (sum, item) => sum + (item.turnoverAmount ?? 0),
    );
    final netFlow = representatives.fold<double>(
      0,
      (sum, item) => sum + (item.intradayMainNetFlow ?? 0),
    );
    final weightedChange = _weightedTopicChange(representatives);
    final shareFlow = _topicShareFlowFromRepresentatives(representatives);
    final shareValueYi =
        (shareFlow?.shareChangeValueYuan5d ?? 0).abs() / 100000000;
    final sharePct = (shareFlow?.shareChangePct5d ?? 0).abs();
    final turnoverYi = turnover / 100000000;
    final flowRatioPct = turnover <= 0 ? 0.0 : (netFlow / turnover) * 100;
    final representativeScore =
        representatives.fold<double>(0, (sum, item) => sum + item.score) /
        math.max(representatives.length, 1);
    final score =
        shareValueYi * 22 +
        sharePct * 28 +
        math.log(math.max(turnoverYi, 1)) * 14 +
        flowRatioPct.abs() * 5 +
        (weightedChange ?? 0).abs() * 4 +
        representativeScore * 0.45;
    return _EtfLedTopicSeed(
      key: key,
      name:
          subjectTag?.name ??
          definition?.name ??
          (first.themeKey == _otherTheme.key ? first.name : first.themeName),
      boardCode: subjectTag == null
          ? (definition?.boardCode.trim().isNotEmpty == true
                ? definition!.boardCode
                : first.indexCode.trim().isNotEmpty
                ? first.indexCode
                : 'ETF_${first.code}')
          : 'SUBJECT_${_normalizeTopicText(subjectTag.name)}',
      themeKey: first.themeKey,
      themeName: first.themeName,
      subjectTag: subjectTag,
      aliases: _etfLedTopicAliases(representatives, subjectTag: subjectTag),
      representatives: representatives,
      mainNetFlowYuan: netFlow,
      turnoverAmountYuan: turnover,
      changePct: weightedChange,
      shareFlow: shareFlow,
      score: score,
    );
  }

  _TopicDefinition? _topicDefinitionForEtfSeedKey(String key) {
    if (!key.startsWith('definition_')) {
      return null;
    }
    final definitionKey = key.substring('definition_'.length);
    for (final definition in _topicDefinitions) {
      if (definition.key == definitionKey) {
        return definition;
      }
    }
    return null;
  }

  int _compareEtfLedRepresentatives(EtfFlowItem left, EtfFlowItem right) {
    final shareCompare = _etfLedItemFlowStrength(
      right,
    ).compareTo(_etfLedItemFlowStrength(left));
    if (shareCompare != 0) {
      return shareCompare;
    }
    final turnoverCompare = (right.turnoverAmount ?? 0).compareTo(
      left.turnoverAmount ?? 0,
    );
    if (turnoverCompare != 0) {
      return turnoverCompare;
    }
    return right.score.compareTo(left.score);
  }

  double _etfLedItemFlowStrength(EtfFlowItem item) {
    final shareValueYi = _etfLedShareValueYuan(item).abs() / 100000000;
    final sharePct =
        item.estimatedShareChange == null || (item.estimatedShares ?? 0) <= 0
        ? 0.0
        : (item.estimatedShareChange! / item.estimatedShares! * 100).abs();
    final disclosure = item.shareFlowDisclosure;
    final disclosurePct =
        disclosure?.netPurchaseSharesYi == null ||
            (disclosure?.endingSharesYi ?? 0) <= 0
        ? 0.0
        : (disclosure!.netPurchaseSharesYi! / disclosure.endingSharesYi! * 100)
              .abs();
    return shareValueYi * 10 +
        math.max(sharePct, disclosurePct) * 16 +
        (item.turnoverPercentile * 8) +
        item.score * 0.08;
  }

  double _etfLedShareValueYuan(EtfFlowItem item) {
    if (item.estimatedShareChange != null && (item.price ?? 0) > 0) {
      return item.estimatedShareChange! * item.price!;
    }
    final disclosure = item.shareFlowDisclosure;
    if (disclosure?.netPurchaseSharesYi != null && (item.price ?? 0) > 0) {
      return disclosure!.netPurchaseSharesYi! * 100000000 * item.price!;
    }
    return 0;
  }

  Set<String> _etfLedTopicAliases(
    List<EtfFlowItem> representatives, {
    _EtfSubjectTag? subjectTag,
  }) {
    final aliases = <String>{};
    if (subjectTag != null) {
      aliases.add(subjectTag.name);
      aliases.addAll(_topicNameTokens(subjectTag.name));
    }
    for (final item in representatives) {
      aliases.add(item.name);
      aliases.add(item.themeName);
      aliases.add(item.indexName);
      aliases.addAll(_topicNameTokens(item.name.replaceAll('ETF', '')));
      aliases.addAll(_topicNameTokens(item.themeName));
      aliases.addAll(_topicNameTokens(item.indexName));
      final definition = _themeDefinitionForKey(item.themeKey);
      if (definition != null) {
        aliases.add(definition.name);
        aliases.add(definition.indexName);
        aliases.addAll(definition.aliases);
      }
    }
    return aliases
        .map((alias) => alias.trim())
        .where((alias) => alias.length >= 2)
        .toSet();
  }

  EtfThemeDefinition? _themeDefinitionForKey(String themeKey) {
    for (final definition in _themeDefinitions) {
      if (definition.key == themeKey) {
        return definition;
      }
    }
    return null;
  }

  List<_TopicBoardRow> _selectRowsForEtfLedSeeds(
    List<_EtfLedTopicSeed> seeds,
    List<_TopicBoardRow> rows,
    Map<String, _TopicDefinition> definitionsByCode,
  ) {
    final selected = <String, _TopicBoardRow>{};
    void add(_TopicBoardRow row) {
      if (!_isNoisyTopicName(row.name)) {
        selected[row.boardCode] = row;
      }
    }

    for (final seed in seeds.take(_etfLedRowSeedBudget)) {
      final ranked = List<_TopicBoardRow>.from(rows)
        ..sort((left, right) {
          final leftDefinition = _topicDefinitionForBoardRow(
            left,
            definitionsByCode,
          );
          final rightDefinition = _topicDefinitionForBoardRow(
            right,
            definitionsByCode,
          );
          return _etfLedTopicRowScore(
            seed,
            right,
            rightDefinition,
          ).compareTo(_etfLedTopicRowScore(seed, left, leftDefinition));
        });
      var added = 0;
      for (final row in ranked) {
        final definition = _topicDefinitionForBoardRow(row, definitionsByCode);
        final score = _etfLedTopicRowScore(seed, row, definition);
        if (score < 45) {
          break;
        }
        add(row);
        added += 1;
        if (added >= 6) {
          break;
        }
      }
    }
    final broadRows = List<_TopicBoardRow>.from(rows)
      ..sort((left, right) {
        final turnoverCompare = right.turnoverAmountYuan.compareTo(
          left.turnoverAmountYuan,
        );
        if (turnoverCompare != 0) {
          return turnoverCompare;
        }
        return right.mainNetFlowYuan.abs().compareTo(
          left.mainNetFlowYuan.abs(),
        );
      });
    for (final row in broadRows.take(_etfLedBroadRowBudget)) {
      add(row);
    }
    return selected.values.toList();
  }

  EtfTopicSignal? _buildEtfLedTopicSignal(
    _EtfLedTopicSeed seed,
    List<_TopicBoardRow> candidateRows,
    Map<String, _TopicDefinition> definitionsByCode,
    Map<String, EtfRunIndexValuation> indexValuations, {
    required Map<String, double> heatByBoardCode,
    required Map<String, Map<String, _TopicEtfComponentMatch>>
    componentMatchesByTopicKey,
  }) {
    final row = _bestEtfLedTopicRow(
      seed,
      candidateRows,
      definitionsByCode,
      componentMatchesByTopicKey,
    );
    final definition = row == null
        ? _topicDefinitionForEtfLedSeed(seed)
        : _topicDefinitionForBoardRow(row, definitionsByCode);
    final componentMatches =
        componentMatchesByTopicKey[definition.key] ??
        const <String, _TopicEtfComponentMatch>{};
    final representatives = row == null
        ? seed.representatives
        : _representativesForEtfLedMapping(seed, definition, componentMatches);
    if (representatives.isEmpty) {
      return null;
    }
    final shareFlow =
        _topicShareFlowFromRepresentatives(representatives) ?? seed.shareFlow;
    final coverageStatus =
        shareFlow?.coverageStatus ?? EtfTopicCoverageStatus.missingShareHistory;
    final rowBucket = _topicFlowRowFromShareChange(
      shareChangePct5d: shareFlow?.shareChangePct5d,
      shareChangeValueYuan5d: shareFlow?.shareChangeValueYuan5d,
      coverageStatus: coverageStatus,
    );
    final turnover = representatives.fold<double>(
      0,
      (sum, item) => sum + (item.turnoverAmount ?? 0),
    );
    final netFlow = representatives.fold<double>(
      0,
      (sum, item) => sum + (item.intradayMainNetFlow ?? 0),
    );
    final weightedChange = _weightedTopicChange(representatives);
    final valuation = _valuationForTopicDefinition(
      definition,
      indexValuations,
      representatives,
    );
    final valuationPercentile =
        valuation?.pePercentile ?? valuation?.pbPercentile;
    final boardPosition = row == null
        ? null
        : _topicPricePositionFromBoardRow(row);
    final positionPercentile = valuationPercentile ?? boardPosition;
    final oneYearReturn =
        row?.oneYearReturnPct ?? valuation?.return52WeekPct ?? weightedChange;
    final heatPercentile =
        (row == null ? null : heatByBoardCode[row.boardCode]) ??
        valuation?.heatPercentile ??
        _heatPercentileFromReturn(oneYearReturn);
    final score =
        _topicScore(
          mainNetFlowYuan: netFlow,
          turnoverAmountYuan: turnover,
          changePct: weightedChange,
          recent60ReturnPct: row?.recent60ReturnPct,
          oneYearReturnPct: oneYearReturn,
          positionPercentile: positionPercentile,
          heatPercentile: heatPercentile,
          shareFlowScore: shareFlow?.score,
          coverageStatus: coverageStatus,
        ) +
        seed.score * 0.65;
    return EtfTopicSignal(
      key: row == null ? seed.key : definition.key,
      name: row == null ? seed.name : definition.name,
      boardCode: row == null ? seed.boardCode : definition.boardCode,
      sourceLabel: row == null ? 'ETF聚合' : 'ETF映射·${row.sourceLabel}',
      mainNetFlowYuan: netFlow,
      turnoverAmountYuan: turnover,
      changePct: weightedChange,
      recent60ReturnPct: row?.recent60ReturnPct,
      oneYearReturnPct: oneYearReturn,
      return1yPct: oneYearReturn,
      yearToDateReturnPct: row?.yearToDateReturnPct,
      valuationPercentile: valuationPercentile,
      positionPercentile: positionPercentile,
      valuationPositionPct: positionPercentile,
      heatPercentile: heatPercentile,
      shareFlowScore: shareFlow?.score,
      shareChangePct5d: shareFlow?.shareChangePct5d,
      shareChangeValueYuan5d: shareFlow?.shareChangeValueYuan5d,
      coverageStatus: coverageStatus,
      flowSourceLabel: coverageStatus == EtfTopicCoverageStatus.complete
          ? '先按代表ETF近5日份额净申赎排序，再反向映射可能板块；板块资金仅作参考'
          : '代表ETF缺近6个交易日份额历史；当前只按ETF成交和盘中资金估算，再反向映射板块',
      themeKey: seed.themeKey,
      rowBucket: rowBucket,
      styleColumn: _topicStyleColumnFor(
        valuationPositionPct: positionPercentile,
        oneYearReturnPct: oneYearReturn,
        return1yRankPct: null,
      ),
      score: score,
      representativeEtfs: representatives,
    );
  }

  _TopicBoardRow? _bestEtfLedTopicRow(
    _EtfLedTopicSeed seed,
    List<_TopicBoardRow> rows,
    Map<String, _TopicDefinition> definitionsByCode,
    Map<String, Map<String, _TopicEtfComponentMatch>>
    componentMatchesByTopicKey,
  ) {
    _TopicBoardRow? bestRow;
    var bestScore = 0;
    for (final row in rows) {
      final definition = _topicDefinitionForBoardRow(row, definitionsByCode);
      final score = _etfLedTopicRowScore(
        seed,
        row,
        definition,
        componentMatches:
            componentMatchesByTopicKey[definition.key] ??
            const <String, _TopicEtfComponentMatch>{},
      );
      if (score > bestScore) {
        bestScore = score;
        bestRow = row;
      }
    }
    final minScore = seed.subjectTag == null ? 70 : 260;
    return bestScore >= minScore ? bestRow : null;
  }

  int _etfLedTopicRowScore(
    _EtfLedTopicSeed seed,
    _TopicBoardRow row,
    _TopicDefinition definition, {
    Map<String, _TopicEtfComponentMatch> componentMatches =
        const <String, _TopicEtfComponentMatch>{},
  }) {
    if (_isNoisyTopicName(row.name)) {
      return -100000;
    }
    var score = 0;
    var subjectAligned = seed.subjectTag == null;
    if (seed.subjectTag != null) {
      final isExactSubjectMatch =
          _normalizeTopicText(row.name) ==
          _normalizeTopicText(seed.subjectTag!.name);
      final isOverSpecificSubjectMatch = _isOverSpecificTopicMatch(
        row.name,
        seed.subjectTag!.name,
      );
      if (isExactSubjectMatch) {
        score += 420;
        subjectAligned = true;
      } else if (_topicTextOverlaps(row.name, seed.subjectTag!.name)) {
        score += isOverSpecificSubjectMatch ? 40 : 220;
        subjectAligned = !isOverSpecificSubjectMatch;
      }
      final aliasAligned =
          !isOverSpecificSubjectMatch &&
          definition.etfAliases.any(
            (alias) => _topicTextOverlaps(alias, seed.subjectTag!.name),
          );
      if (aliasAligned) {
        score += 180;
        subjectAligned = true;
      }
    }
    if (seed.subjectTag != null && !subjectAligned) {
      return score;
    }
    if (definition.etfThemeKeys.contains(seed.themeKey)) {
      score += 150;
    }
    final rowName = row.name.toUpperCase();
    for (final alias in seed.aliases) {
      final normalized = alias.toUpperCase().trim();
      if (normalized.length < 2) {
        continue;
      }
      if (rowName.contains(normalized)) {
        score += math.min(100, normalized.length * 10);
      }
    }
    for (final alias in definition.etfAliases) {
      final normalized = alias.toUpperCase().trim();
      if (normalized.length < 2) {
        continue;
      }
      final matched = seed.aliases.any((seedAlias) {
        final normalizedSeed = seedAlias.toUpperCase();
        return normalizedSeed.contains(normalized) ||
            normalized.contains(normalizedSeed);
      });
      if (matched) {
        score += math.min(90, normalized.length * 9);
      }
    }
    for (final item in seed.representatives) {
      final itemScore = _topicEtfMatchScore(
        definition,
        item,
        componentMatch: componentMatches[item.code],
      );
      score += math.min(280, itemScore);
      final componentMatch = componentMatches[item.code];
      if (componentMatch != null) {
        score += componentMatch.strongMatch ? 260 : 170;
      }
    }
    final boardFlowYi = row.mainNetFlowYuan.abs() / 100000000;
    score += math.min(40, math.log(math.max(boardFlowYi, 1)) * 8).round();
    return score;
  }

  bool _isOverSpecificTopicMatch(String rowName, String subjectName) {
    final row = _normalizeTopicText(rowName);
    final subject = _normalizeTopicText(subjectName);
    if (row.length < 2 || subject.length < 2 || row == subject) {
      return false;
    }
    return row.contains(subject) && row.length >= subject.length + 2;
  }

  List<EtfFlowItem> _representativesForEtfLedMapping(
    _EtfLedTopicSeed seed,
    _TopicDefinition definition,
    Map<String, _TopicEtfComponentMatch> componentMatches,
  ) {
    final matches = seed.representatives.where((item) {
      return _topicEtfMatchScore(
            definition,
            item,
            componentMatch: componentMatches[item.code],
          ) >
          0;
    }).toList();
    if (matches.isEmpty) {
      return seed.representatives;
    }
    matches.sort((left, right) {
      final scoreCompare =
          _topicEtfMatchScore(
            definition,
            right,
            componentMatch: componentMatches[right.code],
          ).compareTo(
            _topicEtfMatchScore(
              definition,
              left,
              componentMatch: componentMatches[left.code],
            ),
          );
      if (scoreCompare != 0) {
        return scoreCompare;
      }
      return _compareEtfLedRepresentatives(left, right);
    });
    return matches.take(_topicRepresentativeEtfLimit).toList();
  }

  _TopicDefinition _topicDefinitionForEtfLedSeed(_EtfLedTopicSeed seed) {
    final definition = _topicDefinitionForEtfSeedKey(seed.key);
    if (definition != null) {
      return _TopicDefinition(
        key: definition.key,
        name: definition.name,
        boardCode: definition.boardCode,
        etfThemeKeys: definition.etfThemeKeys,
        etfAliases: <String>[...definition.etfAliases, ...seed.aliases],
        valuationKeys: <String>[
          ...definition.valuationKeys,
          seed.boardCode,
          seed.name,
          seed.themeName,
        ],
      );
    }
    return _TopicDefinition(
      key: seed.key,
      name: seed.subjectTag?.name ?? seed.name,
      boardCode: seed.boardCode,
      etfThemeKeys: seed.themeKey == _otherTheme.key
          ? const <String>[]
          : <String>[seed.themeKey],
      etfAliases: seed.aliases.toList(),
      valuationKeys: <String>[
        seed.boardCode,
        seed.name,
        seed.themeName,
        if (seed.subjectTag != null) seed.subjectTag!.name,
      ],
    );
  }

  EtfTopicSignal _buildTopicSignal(
    _TopicDefinition definition,
    _TopicBoardRow row,
    List<EtfFlowItem> etfItems,
    Map<String, EtfRunIndexValuation> indexValuations, {
    double? heatPercentile,
    _TopicShareFlow? shareFlow,
    Map<String, _TopicEtfComponentMatch> componentMatches =
        const <String, _TopicEtfComponentMatch>{},
  }) {
    final representatives = _representativeEtfsForTopic(
      definition,
      etfItems,
      componentMatches: componentMatches,
    );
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
        EtfTopicCoverageStatus.complete => '近5日代表ETF份额净申赎；板块行情仅作标签和盘中解释',
        EtfTopicCoverageStatus.missingRepresentativeEtf =>
          '缺代表ETF；板块行情只保留为异常兜底',
        EtfTopicCoverageStatus.missingShareHistory =>
          '缺近6个交易日代表ETF份额历史；板块行情只保留为异常兜底',
      },
      themeKey: representatives.isEmpty ? '' : representatives.first.themeKey,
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
    addIfContains('光模块', <String>['光模块', 'CPO', '光通信', '通信', '5G', '算力']);
    addIfContains('光通信', <String>['光通信', 'CPO', '光模块', '通信', '5G', '算力']);
    addIfContains('算力', <String>['算力', '人工智能', 'AI', '云计算', '数据', '通信', '光模块']);
    addIfContains('数据中心', <String>['数据中心', '云计算', '人工智能', 'AI', '算力', '通信']);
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
    addIfContains('通信', <String>['通信', '5G', 'CPO', '光模块', '光通信']);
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

  String _normalizeTopicText(String value) {
    return value
        .toUpperCase()
        .replaceAll(RegExp(r'ETF|Ⅱ|II|概念|板块|指数|中证|国证|上证|深证'), '')
        .replaceAll(RegExp(r'[^0-9A-Z\u4e00-\u9fa5]+'), '')
        .trim();
  }

  bool _topicTextOverlaps(String left, String right) {
    final normalizedLeft = _normalizeTopicText(left);
    final normalizedRight = _normalizeTopicText(right);
    if (normalizedLeft.length < 2 || normalizedRight.length < 2) {
      return false;
    }
    return normalizedLeft.contains(normalizedRight) ||
        normalizedRight.contains(normalizedLeft);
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
    Map<String, EtfRunIndexValuation> indexValuations, {
    Map<String, _TopicEtfComponentMatch> componentMatches =
        const <String, _TopicEtfComponentMatch>{},
  }) {
    final representatives = _representativeEtfsForTopic(
      definition,
      etfItems,
      componentMatches: componentMatches,
    );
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
      flowSourceLabel: '缺近6个交易日代表ETF份额历史；ETF代表产品盘中主力资金仅作参考',
      coverageStatus: coverageStatus,
      themeKey: representatives.isEmpty ? '' : representatives.first.themeKey,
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
    List<EtfFlowItem> etfItems, {
    Map<String, _TopicEtfComponentMatch> componentMatches =
        const <String, _TopicEtfComponentMatch>{},
  }) {
    if (definition.etfThemeKeys.isEmpty && definition.etfAliases.isEmpty) {
      return const <EtfFlowItem>[];
    }
    final matches = etfItems.where((item) {
      return _topicEtfMatchScore(
            definition,
            item,
            componentMatch: componentMatches[item.code],
          ) >
          0;
    }).toList();
    matches.sort((left, right) {
      final scoreCompare =
          _topicEtfMatchScore(
            definition,
            right,
            componentMatch: componentMatches[right.code],
          ).compareTo(
            _topicEtfMatchScore(
              definition,
              left,
              componentMatch: componentMatches[left.code],
            ),
          );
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
    return matches.take(_topicRepresentativeEtfLimit).toList();
  }

  int _topicEtfMatchScore(
    _TopicDefinition definition,
    EtfFlowItem item, {
    _TopicEtfComponentMatch? componentMatch,
  }) {
    var score = 0;
    if (_topicSeedEtfCodes[definition.key]?.contains(item.code) == true) {
      score += 260;
    }
    if (componentMatch != null) {
      score += componentMatch.strongMatch ? 220 : 150;
      score += math.min(120, (componentMatch.overlapWeightPct * 4).round());
      score += math.min(80, componentMatch.overlapCount * 16);
    }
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

  Future<Map<String, Map<String, _TopicEtfComponentMatch>>>
  _fetchTopicEtfComponentMatchesSafely(
    List<_TopicBoardRow> rows,
    List<EtfFlowItem> etfItems,
    Map<String, _TopicDefinition> definitionsByCode,
  ) async {
    if (_topicComponentBoardBudget <= 0 || _topicComponentEtfBudget <= 0) {
      return const <String, Map<String, _TopicEtfComponentMatch>>{};
    }
    final result = <String, Map<String, _TopicEtfComponentMatch>>{};
    final boardRows = rows
        .where((row) => !_isNoisyTopicName(row.name))
        .take(_topicComponentBoardBudget)
        .toList();
    for (final row in boardRows) {
      final definition = _topicDefinitionForBoardRow(row, definitionsByCode);
      try {
        final components = await _fetchTopicComponents(row.boardCode);
        if (components.isEmpty) {
          continue;
        }
        final candidateEtfs = _componentMatchCandidateEtfs(
          definition,
          etfItems,
        );
        final matches = <String, _TopicEtfComponentMatch>{};
        for (final item in candidateEtfs) {
          try {
            final holding = await _fetchEtfHoldingSnapshot(item.code);
            if (holding == null || holding.holdings.isEmpty) {
              continue;
            }
            final match = _topicEtfComponentMatch(components, holding);
            if (match != null) {
              matches[item.code] = match;
            }
          } catch (_) {
            continue;
          }
        }
        if (matches.isNotEmpty) {
          result[definition.key] = matches;
        }
      } catch (_) {
        continue;
      }
    }
    return result;
  }

  List<EtfFlowItem> _componentMatchCandidateEtfs(
    _TopicDefinition definition,
    List<EtfFlowItem> etfItems,
  ) {
    final byCode = <String, EtfFlowItem>{};
    void add(EtfFlowItem item) {
      byCode.putIfAbsent(item.code, () => item);
    }

    final seedCodes = _topicSeedEtfCodes[definition.key] ?? const <String>{};
    for (final item in etfItems) {
      if (seedCodes.contains(item.code)) {
        add(item);
      }
    }
    final aliasMatches =
        List<EtfFlowItem>.from(
          etfItems.where((item) => _topicEtfMatchScore(definition, item) > 0),
        )..sort((left, right) {
          final scoreCompare = _topicEtfMatchScore(
            definition,
            right,
          ).compareTo(_topicEtfMatchScore(definition, left));
          if (scoreCompare != 0) {
            return scoreCompare;
          }
          return (right.turnoverAmount ?? 0).compareTo(
            left.turnoverAmount ?? 0,
          );
        });
    for (final item in aliasMatches.take(_topicComponentEtfBudget)) {
      add(item);
    }
    final themeMatches =
        List<EtfFlowItem>.from(
          etfItems.where(
            (item) => definition.etfThemeKeys.contains(item.themeKey),
          ),
        )..sort((left, right) {
          final turnoverCompare = (right.turnoverAmount ?? 0).compareTo(
            left.turnoverAmount ?? 0,
          );
          if (turnoverCompare != 0) {
            return turnoverCompare;
          }
          return right.score.compareTo(left.score);
        });
    for (final item in themeMatches.take(_topicComponentEtfBudget)) {
      add(item);
    }
    return byCode.values.take(_topicComponentEtfBudget).toList();
  }

  _TopicEtfComponentMatch? _topicEtfComponentMatch(
    List<_TopicComponent> components,
    _EtfHoldingSnapshot holding,
  ) {
    final componentCodes = components.map((item) => item.code).toSet();
    var overlapCount = 0;
    var overlapWeightPct = 0.0;
    final overlapNames = <String>[];
    for (final entry in holding.holdings) {
      if (!componentCodes.contains(entry.stockCode)) {
        continue;
      }
      overlapCount += 1;
      overlapWeightPct += entry.weightPct ?? 0;
      if (overlapNames.length < 4) {
        overlapNames.add(entry.stockName);
      }
    }
    if (overlapCount < 2 && overlapWeightPct < 10) {
      return null;
    }
    return _TopicEtfComponentMatch(
      overlapCount: overlapCount,
      overlapWeightPct: overlapWeightPct,
      strongMatch: overlapWeightPct >= 20,
      overlapNames: overlapNames,
    );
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

  // ignore: unused_element
  Future<Map<String, _TopicShareFlow>> _fetchTopicShareFlowsSafely(
    List<_TopicBoardRow> rows,
    List<EtfFlowItem> etfItems,
    Map<String, _TopicDefinition> definitionsByCode, {
    Map<String, Map<String, _TopicEtfComponentMatch>>
        componentMatchesByTopicKey =
        const <String, Map<String, _TopicEtfComponentMatch>>{},
  }) async {
    final result = <String, _TopicShareFlow>{};
    for (final row in rows) {
      final definition = _topicDefinitionForBoardRow(row, definitionsByCode);
      final representatives = _representativeEtfsForTopic(
        definition,
        etfItems,
        componentMatches:
            componentMatchesByTopicKey[definition.key] ??
            const <String, _TopicEtfComponentMatch>{},
      );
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

  /// Processes [items] in parallel with at most [concurrency] pending tasks.
  /// Each [task] is invoked on one item; errors from tasks are silently dropped
  /// (individual callers track failures themselves inside their task closures).
  Future<void> _concurrentForEach<T>(
    List<T> items,
    Future<void> Function(T) task, {
    required int concurrency,
  }) async {
    if (items.isEmpty) {
      return;
    }
    var index = 0;
    final limit = math.min(concurrency, items.length);
    final workers = List<Future<void>>.generate(limit, (_) async {
      while (index < items.length) {
        final i = index++;
        await task(items[i]);
      }
    });
    await Future.wait(workers);
  }

  Future<_ShareHistoryResult> _fetchFirstRefreshShareHistorySafely(
    List<EtfFlowItem> items,
    DateTime now, {
    Map<String, EtfShareBaseline> shareBaselines =
        const <String, EtfShareBaseline>{},
  }) async {
    final candidates = _firstRefreshShareHistoryCandidates(items);
    if (candidates.isEmpty) {
      return _ShareHistoryResult(
        values: const <String, EtfShareHistoryFlow>{},
        status: SourceStatus(
          id: 'exchange_etf_share_history',
          label: '交易所ETF份额历史',
          quality: DataQuality.partial,
          message: '未找到可拉取近5日份额历史的ETF。',
          updatedAtIso: now.toIso8601String(),
        ),
      );
    }
    final values = <String, EtfShareHistoryFlow>{};
    final failures = <String>[];
    await _concurrentForEach(
      candidates,
      (item) async {
        try {
          final flow = await _fetchEtfShareHistoryFlow(item);
          if (flow != null) {
            values[item.code] = flow;
          }
        } catch (error) {
          if (failures.length < 4) {
            failures.add('${item.code}: ${describeError(error)}');
          }
        }
      },
      concurrency: _shareHistoryConcurrency,
    );
    final firstRefreshCount = candidates
        .where((item) => shareBaselines[item.code] == null)
        .length;
    final quality = values.isEmpty
        ? DataQuality.degraded
        : values.length < candidates.length
        ? DataQuality.partial
        : DataQuality.complete;
    return _ShareHistoryResult(
      values: values,
      status: SourceStatus(
        id: 'exchange_etf_share_history',
        label: '交易所ETF份额历史',
        quality: quality,
        message: values.isEmpty
            ? '交易所近5日份额历史暂不可用，继续使用披露数据和本地基线兜底。'
            : '已覆盖${values.length}/${candidates.length}只ETF近5日份额历史，其中$firstRefreshCount只不依赖本地基线。',
        updatedAtIso: now.toIso8601String(),
        details: failures.isEmpty
            ? const <String>['上交所/深交所 ETF 份额历史', '近6个有效交易日']
            : failures,
      ),
    );
  }

  List<EtfFlowItem> _firstRefreshShareHistoryCandidates(
    List<EtfFlowItem> items,
  ) {
    final byCode = <String, EtfFlowItem>{};
    void add(EtfFlowItem item) {
      if (byCode.length >= _firstRefreshShareHistoryBudget) {
        return;
      }
      byCode.putIfAbsent(item.code, () => item);
    }

    final seededCodes = _topicSeedEtfCodes.values
        .expand((codes) => codes)
        .toSet();
    for (final item in items) {
      if (seededCodes.contains(item.code)) {
        add(item);
      }
    }
    final representatives = <EtfFlowItem>[];
    for (final definition in _topicDefinitions) {
      representatives.addAll(_representativeEtfsForTopic(definition, items));
    }
    representatives.sort((left, right) {
      final turnoverCompare = (right.turnoverAmount ?? 0).compareTo(
        left.turnoverAmount ?? 0,
      );
      if (turnoverCompare != 0) {
        return turnoverCompare;
      }
      return right.score.compareTo(left.score);
    });
    for (final item in representatives) {
      add(item);
    }
    final ranked = List<EtfFlowItem>.from(items)
      ..sort((left, right) {
        final turnoverCompare = (right.turnoverAmount ?? 0).compareTo(
          left.turnoverAmount ?? 0,
        );
        if (turnoverCompare != 0) {
          return turnoverCompare;
        }
        return right.score.compareTo(left.score);
      });
    for (final item in ranked) {
      add(item);
    }
    return byCode.values.toList();
  }

  EtfFlowItem _withExchangeShareHistory(
    EtfFlowItem item,
    EtfShareHistoryFlow? flow,
  ) {
    if (flow == null) {
      return item;
    }
    return item.copyWith(
      estimatedShareChange: flow.shareChangeShares ?? item.estimatedShareChange,
      shareFlowConfidence: item.estimatedShareChange == null
          ? 0.75
          : math.max(item.shareFlowConfidence, 0.75),
    );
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
    for (
      var offset = 0;
      offset < _shareHistoryLookbackDays && points.length < 6;
      offset += 1
    ) {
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
    final result = <String, _EtfShareHistoryPoint>{};
    var pageCount = 0;
    const pageSize = 1200;
    for (var page = 1; page <= _exchangePageHardLimit; page += 1) {
      final payload = await _getJsonPayload(
        Uri.https('query.sse.com.cn', '/commonQuery.do', <String, String>{
          'isPagination': 'true',
          'pageHelp.pageSize': '$pageSize',
          'pageHelp.pageNo': '$page',
          'pageHelp.beginPage': '$page',
          'pageHelp.cacheSize': '1',
          'pageHelp.endPage': '$page',
          'sqlId': 'COMMON_SSE_ZQPZ_ETFZL_XXPL_ETFGM_SEARCH_L',
          'STAT_DATE': _hyphenDate(statDate),
        }),
      );
      final rows = _rowsFromPagedPayload(payload);
      pageCount = _pageHelpCount(payload, fallback: pageCount);
      if (rows.isEmpty) {
        break;
      }
      for (final row in rows) {
        final code = row['SEC_CODE']?.toString().trim();
        final sharesWan = tryParseNum(row['TOT_VOL']);
        if (code == null ||
            code.isEmpty ||
            sharesWan == null ||
            sharesWan <= 0) {
          continue;
        }
        result[code] = _EtfShareHistoryPoint(
          dateKey: statDate,
          close: 1,
          turnoverAmountYuan: 0,
          shares: sharesWan * 10000,
        );
      }
      if (pageCount > 0) {
        if (page >= pageCount) {
          break;
        }
      } else if (rows.length < pageSize) {
        break;
      }
    }
    _sseEtfShareCache[statDate] = result;
    return result;
  }

  Future<_EtfShareHistoryFlow?> _fetchSzseEtfShareHistoryFlow(
    EtfFlowItem item,
  ) async {
    final end = DateTime.now();
    final start = end.subtract(Duration(days: _shareHistoryLookbackDays));
    final rowsByCode = await _fetchSzseEtfShareHistoryByCode(start, end);
    final cachedPoints = rowsByCode[item.code];
    if (cachedPoints != null && cachedPoints.length >= 6) {
      return _etfShareHistoryFlowFromPoints(
        cachedPoints.skip(cachedPoints.length - 6).toList(),
        item,
      );
    }
    return null;
  }

  Future<Map<String, List<_EtfShareHistoryPoint>>>
  _fetchSzseEtfShareHistoryByCode(DateTime start, DateTime end) async {
    final startKey = _compactDate(start);
    final endKey = _compactDate(end);
    final cacheKey = '$startKey-$endKey';
    final cached = _szseEtfShareHistoryRangeCache[cacheKey];
    if (cached != null) {
      return cached;
    }

    final result = <String, Map<String, _EtfShareHistoryPoint>>{};
    var total = 0;
    for (var page = 1; page <= _exchangePageHardLimit; page += 1) {
      final query = <String, String>{
        'SHOWTYPE': 'JSON',
        'CATALOGID': 'scsj_fund_jjgm',
        'jjlb': 'ETF',
        'txtStart': _hyphenDate(startKey),
        'txtEnd': _hyphenDate(endKey),
        'PAGENO': '$page',
        'PAGESIZE': '$_szseShareHistoryPageSize',
        'random': DateTime.now().millisecondsSinceEpoch.toString(),
      };
      final payload = await _getJsonPayload(
        Uri.https('www.szse.cn', '/api/report/ShowReport/data', query),
      );
      final rows = _rowsFromSzsePayload(payload);
      total = _szsePayloadTotal(payload, fallback: total);
      if (rows.isEmpty) {
        break;
      }
      for (final row in rows) {
        final code = row['fund_code']?.toString().trim();
        if (code == null || code.isEmpty) {
          continue;
        }
        final point = _parseSzseEtfSharePoint(row);
        if (point == null) {
          continue;
        }
        result.putIfAbsent(
          code,
          () => <String, _EtfShareHistoryPoint>{},
        )[point.dateKey] = point;
      }
      if (_isSzseLastPage(
        page: page,
        pageSize: _szseShareHistoryPageSize,
        rowCount: rows.length,
        total: total,
      )) {
        break;
      }
    }

    final normalized = <String, List<_EtfShareHistoryPoint>>{};
    for (final entry in result.entries) {
      final points = entry.value.values.toList()
        ..sort((left, right) => left.dateKey.compareTo(right.dateKey));
      normalized[entry.key] = points;
    }
    _szseEtfShareHistoryRangeCache[cacheKey] = normalized;
    return normalized;
  }

  _EtfShareHistoryPoint? _parseSzseEtfSharePoint(Map<String, dynamic> row) {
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
      close: 1,
      turnoverAmountYuan: 0,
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
    final effectiveClose = (latest.close > 0 ? latest.close : item.price) ?? 0;
    if (base.shares <= 0 || effectiveClose <= 0) {
      return null;
    }
    final shareChange = latest.shares - base.shares;
    return EtfShareHistoryFlow(
      shareChangePct5d: shareChange / base.shares * 100,
      shareChangeValueYuan5d: shareChange * effectiveClose,
      turnoverAmountYuan: item.turnoverAmount ?? latest.turnoverAmountYuan,
      shareChangeShares: shareChange,
    );
  }

  Future<dynamic> _getJsonPayload(Uri uri) async {
    if (kIsWeb) {
      return eastMoneyFetchJsonValue(uri);
    }
    final response = await _client
        .get(uri, headers: _exchangeHeadersFor(uri))
        .timeout(_exchangeRequestTimeout);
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

  int _pageHelpCount(dynamic payload, {int fallback = 0}) {
    if (payload is! Map) {
      return fallback;
    }
    final pageHelp = payload['pageHelp'];
    if (pageHelp is Map) {
      final direct = intFromJson(pageHelp['pageCount'], 0);
      if (direct > 0) {
        return direct;
      }
      final total = intFromJson(pageHelp['total'], 0);
      final pageSize = intFromJson(pageHelp['pageSize'], 0);
      if (total > 0 && pageSize > 0) {
        return (total / pageSize).ceil();
      }
    }
    return fallback;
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

  int _szsePayloadTotal(dynamic payload, {int fallback = 0}) {
    if (payload is! List || payload.isEmpty || payload.first is! Map) {
      return fallback;
    }
    final first = payload.first as Map;
    return intFromJson(
      first['metadata_total'] ??
          first['total'] ??
          first['recordCount'] ??
          first['recordsTotal'],
      fallback,
    );
  }

  bool _isSzseLastPage({
    required int page,
    required int pageSize,
    required int rowCount,
    required int total,
  }) {
    if (rowCount == 0) {
      return true;
    }
    if (total > 0) {
      return page >= (total / pageSize).ceil() || page * pageSize >= total;
    }
    return rowCount < pageSize;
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
    final candidates = _mergeTopicSignalCandidates(signals);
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

  List<EtfTopicSignal> _mergeTopicSignalCandidates(
    List<EtfTopicSignal> signals,
  ) {
    final byKey = <String, EtfTopicSignal>{};
    for (final signal in signals) {
      if (!_isDisplayableTopicSignal(signal)) {
        continue;
      }
      final key = _topicSignalDedupeKey(signal);
      final existing = byKey[key];
      if (existing == null ||
          _topicCandidateCompletenessScore(signal) >
              _topicCandidateCompletenessScore(existing)) {
        byKey[key] = signal;
      }
    }
    return byKey.values.toList();
  }

  String _topicSignalDedupeKey(EtfTopicSignal signal) {
    final normalizedName = _normalizeTopicText(signal.displayName);
    final etfSetKey = _representativeEtfSetKey(signal.representativeEtfs);
    if (etfSetKey.isNotEmpty) {
      if (signal.boardCode.isNotEmpty) {
        return 'etfs:$etfSetKey|board:${signal.boardCode}';
      }
      if (normalizedName.isNotEmpty) {
        return 'etfs:$etfSetKey|name:$normalizedName';
      }
      return 'etfs:$etfSetKey|key:${signal.key}';
    }
    if (signal.boardCode.isNotEmpty) {
      return 'board:${signal.boardCode}';
    }
    if (normalizedName.isNotEmpty) {
      return 'name:$normalizedName';
    }
    return signal.key;
  }

  String _representativeEtfSetKey(List<EtfFlowItem> items) {
    final codes =
        items
            .map((item) => item.code.trim())
            .where((code) => code.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    return codes.join('|');
  }

  double _topicCandidateCompletenessScore(EtfTopicSignal signal) {
    var score = signal.score;
    if (signal.sourceLabel.contains('ETF映射')) {
      score += 18;
    }
    if (signal.sourceLabel.contains('ETF聚合')) {
      score += 12;
    }
    if (signal.coverageStatus == EtfTopicCoverageStatus.complete) {
      score += 24;
    }
    if (signal.valuationPositionPct != null) {
      score += 8;
    }
    if (signal.return1yPct != null || signal.oneYearReturnPct != null) {
      score += 8;
    }
    return score;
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
    if (!_isTopicMatrixThemeKey(signal.themeKey)) {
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
    final flowYi = (signal.shareChangeValueYuan5d ?? 0) / 100000000;
    final turnoverYi = signal.turnoverAmountYuan / 100000000;
    final change = signal.changePct ?? 0;
    final heat = signal.heatPercentile ?? 0;
    final recent = signal.recent60ReturnPct ?? 0;
    final year = signal.oneYearReturnPct ?? 0;
    final coveragePenalty = _topicCoveragePenalty(signal.coverageStatus);
    return math.max(flowYi, 0) * 20 +
        math.log(math.max(turnoverYi, 1)) * 10 +
        math.max(change, 0) * 5 +
        math.max(recent, 0) * 3.5 +
        math.max(year, 0) * 1.0 +
        heat * 28 +
        math.max(signal.shareFlowScore ?? 0, 0) * 18 -
        coveragePenalty;
  }

  double _topicRiskScore(EtfTopicSignal signal) {
    final flowYi = (signal.shareChangeValueYuan5d ?? 0) / 100000000;
    final turnoverYi = signal.turnoverAmountYuan / 100000000;
    final change = signal.changePct ?? 0;
    final heat = signal.heatPercentile ?? 0;
    final recent = signal.recent60ReturnPct ?? 0;
    final year = signal.oneYearReturnPct ?? 0;
    final coveragePenalty = _topicCoveragePenalty(signal.coverageStatus);
    return math.max(-flowYi, 0) * 14 +
        math.log(math.max(turnoverYi, 1)) * 8 +
        math.max(change, 0) * 7 +
        math.max(recent, 0) * 5.5 +
        math.max(year, 0) * 0.8 +
        heat * 18 -
        coveragePenalty;
  }

  double _topicCoveragePenalty(EtfTopicCoverageStatus status) {
    switch (status) {
      case EtfTopicCoverageStatus.complete:
        return 0;
      case EtfTopicCoverageStatus.missingShareHistory:
        return 18;
      case EtfTopicCoverageStatus.missingRepresentativeEtf:
        return 32;
    }
  }

  double _topicPreHistoryScore(EtfTopicSignal signal) {
    final flowYi = signal.mainNetFlowYuan / 100000000;
    final turnoverYi = signal.turnoverAmountYuan / 100000000;
    final change = signal.changePct ?? 0;
    final heat = signal.heatPercentile ?? 0;
    final recent = signal.recent60ReturnPct ?? 0;
    return math.max(flowYi, 0) * 5 +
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
        .timeout(_eastMoneyRequestTimeout);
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
    DateTime now, {
    SourceStatus? shareHistoryStatus,
  }) async {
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
    await _concurrentForEach(
      candidates,
      (item) async {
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
      },
      concurrency: _disclosureConcurrency,
    );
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
            ? '核心代表ETF规模披露暂不可用，交易所近5日份额历史会继续作为矩阵主口径。'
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
      ], timeout: _fundArchiveRequestTimeout);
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
        .timeout(_fundArchiveRequestTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('规模变动接口异常：HTTP ${response.statusCode}');
    }
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    return parseShareFlowDisclosure(body);
  }

  Future<_EtfHoldingSnapshot?> _fetchEtfHoldingSnapshot(String code) async {
    if (_etfHoldingCache.containsKey(code)) {
      return _etfHoldingCache[code];
    }
    try {
      final uri =
          Uri.https('fundf10.eastmoney.com', '/FundArchivesDatas.aspx', {
            'type': 'jjcc',
            'code': code,
            'topline': '10',
            'year': '',
            'month': '',
            '_': DateTime.now().millisecondsSinceEpoch.toString(),
          });
      final content = kIsWeb
          ? _shareDisclosureContentFromGlobal(
              (await eastMoneyLoadGlobals(uri, const <String>[
                'apidata',
              ], timeout: const Duration(seconds: 12)))['apidata'],
            )
          : _extractEastMoneyContentHtml(
              utf8.decode(
                (await _client
                        .get(
                          uri,
                          headers: const <String, String>{
                            'User-Agent':
                                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
                            'Referer': 'https://fundf10.eastmoney.com/',
                          },
                        )
                        .timeout(_fundArchiveRequestTimeout))
                    .bodyBytes,
                allowMalformed: true,
              ),
            );
      if (content.trim().isEmpty) {
        _etfHoldingCache[code] = null;
        return null;
      }
      final snapshot = _parseEtfHoldingSnapshot(content);
      _etfHoldingCache[code] = snapshot;
      return snapshot;
    } catch (_) {
      _etfHoldingCache[code] = null;
      return null;
    }
  }

  _EtfHoldingSnapshot? _parseEtfHoldingSnapshot(String html) {
    final rows = RegExp(
      r'<tr[^>]*>(.*?)</tr>',
      dotAll: true,
    ).allMatches(html).map((match) => match.group(1) ?? '').toList();
    final holdings = <_EtfHolding>[];
    for (final row in rows) {
      final cells = RegExp(r'<td[^>]*>(.*?)</td>', dotAll: true)
          .allMatches(row)
          .map((match) => _stripEtfHoldingHtml(match.group(1) ?? ''))
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .toList();
      if (cells.length < 4 || int.tryParse(cells.first) == null) {
        continue;
      }
      final codeIndex = cells.indexWhere(
        (value) => RegExp(r'^\d{6}$').hasMatch(value),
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
      holdings.add(
        _EtfHolding(
          stockCode: cells[codeIndex],
          stockName: cells[codeIndex + 1],
          weightPct: tryParseNum(
            cells[effectiveWeightIndex].replaceAll('%', ''),
          ),
        ),
      );
    }
    if (holdings.isEmpty) {
      return null;
    }
    return _EtfHoldingSnapshot(holdings: holdings);
  }

  String _stripEtfHoldingHtml(String value) {
    return html_parser.parseFragment(value).text?.trim() ?? '';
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
    for (final entry in themeEntries.take(_shareDisclosureThemeBudget)) {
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
    List<EtfFlowItem> items, {
    bool topicMatrixOnly = false,
    Map<String, EtfRunIndexValuation> indexValuations =
        const <String, EtfRunIndexValuation>{},
  }) {
    final grouped = <String, List<EtfFlowItem>>{};
    for (final item in items) {
      if (item.themeKey == _otherTheme.key) {
        continue;
      }
      if (topicMatrixOnly && !_isTopicMatrixThemeKey(item.themeKey)) {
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
      final shareFlow = _topicShareFlowFromRepresentatives(themeItems);
      final coverageStatus =
          shareFlow?.coverageStatus ??
          EtfTopicCoverageStatus.missingShareHistory;
      final shareFlowScore = shareFlow?.score;
      final valuation =
          indexValuations[first.indexCode] ??
          indexValuations[first.indexName] ??
          indexValuations[first.themeName];
      final valuationPosition =
          valuation?.pePercentile ??
          valuation?.pbPercentile ??
          _etfThemeProxyPosition(themeItems);
      final proxyReturn = _etfThemeProxyReturn(themeItems);
      final oneYearReturn = valuation?.return52WeekPct ?? proxyReturn;
      final heat =
          valuation?.heatPercentile ?? _heatPercentileFromReturn(proxyReturn);
      final rowBucket = _topicFlowRowFromShareChange(
        shareChangePct5d: shareFlow?.shareChangePct5d,
        shareChangeValueYuan5d: shareFlow?.shareChangeValueYuan5d,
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
          sourceLabel: topicMatrixOnly ? 'ETF聚合' : 'ETF代表产品估算',
          mainNetFlowYuan: netFlow,
          turnoverAmountYuan: turnover,
          changePct: weightedChange,
          recent60ReturnPct: weightedChange,
          oneYearReturnPct: oneYearReturn,
          return1yPct: oneYearReturn,
          valuationPositionPct: valuationPosition,
          positionPercentile: valuationPosition,
          heatPercentile: heat,
          shareFlowScore: shareFlowScore,
          shareChangePct5d: shareFlow?.shareChangePct5d,
          shareChangeValueYuan5d: shareFlow?.shareChangeValueYuan5d,
          coverageStatus: coverageStatus,
          flowSourceLabel: coverageStatus == EtfTopicCoverageStatus.complete
              ? '近5日同主题ETF份额净申赎；ETF代表产品盘中主力资金仅作参考'
              : '缺近6个交易日同主题ETF份额历史；ETF代表产品盘中主力资金仅作参考',
          themeKey: first.themeKey,
          rowBucket: rowBucket,
          styleColumn: _topicStyleColumnFor(
            oneYearReturnPct: oneYearReturn,
            return1yRankPct: null,
            valuationPositionPct: valuationPosition,
          ),
          score: _topicScore(
            mainNetFlowYuan: netFlow,
            turnoverAmountYuan: turnover,
            changePct: weightedChange,
            recent60ReturnPct: weightedChange,
            oneYearReturnPct: oneYearReturn,
            positionPercentile: valuationPosition,
            heatPercentile: heat,
            shareFlowScore: shareFlowScore,
            coverageStatus: coverageStatus,
          ),
          representativeEtfs: representatives.take(5).toList(),
        ),
      );
    }
    signals.sort((left, right) => right.score.compareTo(left.score));
    return signals
        .take(topicMatrixOnly ? _topicMatrixMinimumBudget : 18)
        .toList();
  }

  _TopicShareFlow? _topicShareFlowFromRepresentatives(List<EtfFlowItem> items) {
    final flows = <_EtfShareHistoryFlow>[];
    for (final item in items) {
      final estimatedShares = item.estimatedShares;
      final estimatedChange = item.estimatedShareChange;
      final price = item.price;
      if (estimatedShares == null ||
          estimatedShares <= 0 ||
          estimatedChange == null ||
          price == null ||
          price <= 0) {
        continue;
      }
      flows.add(
        EtfShareHistoryFlow(
          shareChangePct5d: estimatedChange / estimatedShares * 100,
          shareChangeValueYuan5d: estimatedChange * price,
          turnoverAmountYuan: item.turnoverAmount ?? 0,
          shareChangeShares: estimatedChange,
        ),
      );
    }
    if (flows.isEmpty) {
      return null;
    }
    return _weightedTopicShareFlow(flows);
  }

  double? _etfThemeProxyReturn(List<EtfFlowItem> items) {
    var weighted = 0.0;
    var totalWeight = 0.0;
    for (final item in items) {
      final change = item.changePct;
      if (change == null) {
        continue;
      }
      final weight = math.max(item.turnoverAmount ?? 0, 1);
      final annualizedProxy = change * 45;
      weighted += annualizedProxy.clamp(-40, 120) * weight;
      totalWeight += weight;
    }
    if (totalWeight <= 0) {
      return null;
    }
    return weighted / totalWeight;
  }

  double? _etfThemeProxyPosition(List<EtfFlowItem> items) {
    final proxyReturn = _etfThemeProxyReturn(items);
    final heat = _heatPercentileFromReturn(proxyReturn);
    if (heat == null) {
      return null;
    }
    return heat.clamp(0.15, 0.92);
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
    final coverageBonus = switch (coverageStatus) {
      EtfTopicCoverageStatus.complete => 18,
      EtfTopicCoverageStatus.missingShareHistory => -8,
      EtfTopicCoverageStatus.missingRepresentativeEtf => -18,
    };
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
          ..sort(_compareTopicDigestOpportunity);
    final outflowTopics =
        topicSignals
            .where((signal) => signal.rowBucket == EtfThemeFlowRow.outflow)
            .toList()
          ..sort(_compareTopicDigestRisk);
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
        summary: 'ETF实时列表暂不可用，本次先展示题材板块位置；缺代表ETF份额时不做流入/流出判断。',
        bullets: <String>[
          if (topTopic != null)
            '${topTopic.displayName}：近5日ETF份额${_topicShareFlowDigestText(topTopic)}，盘中主力${(topTopic.mainNetFlowYuan / 100000000).toStringAsFixed(1)}亿，位于${etfTopicFlowRowLabel(topTopic.rowBucket)} / ${etfTopicStyleColumnLabel(topTopic.styleColumn)}。',
          if (inflowTopics.length > 1)
            '其他流入题材：${inflowTopics.skip(1).take(3).map((signal) => signal.displayName).join('、')}。',
          if (outflowTopics.isNotEmpty)
            '流出题材：${outflowTopics.take(3).map((signal) => signal.displayName).join('、')}。',
        ],
        opportunities: inflowTopics
            .take(3)
            .map(
              (signal) =>
                  '${signal.displayName}：${etfTopicStyleColumnLabel(signal.styleColumn)}，近5日ETF份额${_topicShareFlowDigestText(signal)}。',
            )
            .toList(),
        risks: <String>[
          ...outflowTopics
              .take(3)
              .map(
                (signal) =>
                    '${signal.displayName}：近5日ETF份额${_topicShareFlowDigestText(signal)}。',
              ),
          'ETF实时列表不可用时，代表ETF会暂时缺失，题材流向只保留观察。',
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
          '全市场ETF成交$turnoverYi亿，ETF盘中主力$direction$flowYi亿。题材矩阵先按ETF近5日份额净申赎和成交强度排序，再映射行业/概念作解释。',
      bullets: <String>[
        if (topTopic != null)
          '${topTopic.displayName}：近5日ETF份额${_topicShareFlowDigestText(topTopic)}，盘中主力${(topTopic.mainNetFlowYuan / 100000000).toStringAsFixed(1)}亿，位于${etfTopicFlowRowLabel(topTopic.rowBucket)} / ${etfTopicStyleColumnLabel(topTopic.styleColumn)}。',
        if (inflowTopics.length > 1)
          '其他流入题材：${inflowTopics.skip(1).take(3).map((signal) => signal.displayName).join('、')}。',
        if (outflowTopics.isNotEmpty)
          '流出题材：${outflowTopics.take(3).map((signal) => signal.displayName).join('、')}。',
      ],
      opportunities: inflowTopics
          .take(3)
          .map(
            (signal) =>
                '${signal.displayName}：${etfTopicStyleColumnLabel(signal.styleColumn)}，近5日ETF份额${_topicShareFlowDigestText(signal)}。',
          )
          .toList(),
      risks: <String>[
        ...outflowTopics
            .take(3)
            .map(
              (signal) =>
                  '${signal.displayName}：近5日ETF份额${_topicShareFlowDigestText(signal)}。',
            ),
        '题材板块和ETF产品不是一回事，代表ETF用于确认可交易载体的份额净申赎。',
      ],
      suggestedAction: '先看矩阵确认资金流向，再看气泡图判断它是强势延续还是低位刚启动。',
    );
  }

  String _topicShareFlowDigestText(EtfTopicSignal signal) {
    if (signal.shareChangePct5d == null &&
        signal.shareChangeValueYuan5d == null) {
      return etfTopicCoverageStatusLabel(signal.coverageStatus);
    }
    final pct = signal.shareChangePct5d;
    final valueYi = (signal.shareChangeValueYuan5d ?? 0) / 100000000;
    final pctText = pct == null
        ? '--'
        : '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(2)}%';
    return '$pctText / ${valueYi >= 0 ? '+' : ''}${valueYi.toStringAsFixed(1)}亿';
  }

  int _compareTopicDigestOpportunity(
    EtfTopicSignal left,
    EtfTopicSignal right,
  ) {
    final scoreCompare = _topicDigestSortValue(
      right,
    ).compareTo(_topicDigestSortValue(left));
    if (scoreCompare != 0) {
      return scoreCompare;
    }
    return right.turnoverAmountYuan.compareTo(left.turnoverAmountYuan);
  }

  int _compareTopicDigestRisk(EtfTopicSignal left, EtfTopicSignal right) {
    final scoreCompare = _topicDigestSortValue(
      right,
    ).compareTo(_topicDigestSortValue(left));
    if (scoreCompare != 0) {
      return scoreCompare;
    }
    return right.turnoverAmountYuan.compareTo(left.turnoverAmountYuan);
  }

  double _topicDigestSortValue(EtfTopicSignal signal) {
    final shareValue = signal.shareChangeValueYuan5d;
    if (shareValue != null && shareValue != 0) {
      return shareValue.abs();
    }
    final sharePct = signal.shareChangePct5d;
    if (sharePct != null && sharePct != 0) {
      return sharePct.abs() * math.max(signal.turnoverAmountYuan, 1);
    }
    return signal.turnoverAmountYuan + signal.mainNetFlowYuan.abs() * 0.25;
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
      r'content\s*:\s*"([\s\S]*?)"\s*,\s*(?:records|arryear)',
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

class _ShareHistoryResult {
  const _ShareHistoryResult({required this.values, required this.status});

  final Map<String, EtfShareHistoryFlow> values;
  final SourceStatus status;
}

class _TopicSignalResult {
  const _TopicSignalResult({required this.signals, required this.status});

  final List<EtfTopicSignal> signals;
  final SourceStatus status;
}

class _EtfLedTopicSeed {
  const _EtfLedTopicSeed({
    required this.key,
    required this.name,
    required this.boardCode,
    required this.themeKey,
    required this.themeName,
    required this.aliases,
    required this.representatives,
    required this.mainNetFlowYuan,
    required this.turnoverAmountYuan,
    required this.score,
    this.changePct,
    this.shareFlow,
    this.subjectTag,
  });

  final String key;
  final String name;
  final String boardCode;
  final String themeKey;
  final String themeName;
  final Set<String> aliases;
  final List<EtfFlowItem> representatives;
  final double mainNetFlowYuan;
  final double turnoverAmountYuan;
  final double? changePct;
  final _TopicShareFlow? shareFlow;
  final _EtfSubjectTag? subjectTag;
  final double score;
}

class _EtfSubjectTag {
  const _EtfSubjectTag({required this.code, required this.name});

  final String code;
  final String name;
}

class _EtfSubjectTagFetchResult {
  const _EtfSubjectTagFetchResult({
    required this.tagsByEtfCode,
    required this.requestedCount,
    required this.failedCount,
    this.firstError,
  });

  final Map<String, List<_EtfSubjectTag>> tagsByEtfCode;
  final int requestedCount;
  final int failedCount;
  final String? firstError;

  String get statusDetail {
    if (requestedCount == 0) {
      return '基金主题标签未请求：ETF实时列表为空';
    }
    if (tagsByEtfCode.isEmpty) {
      final suffix = firstError == null ? '' : '，首个错误：$firstError';
      return '基金主题标签未命中：请求$requestedCount只ETF，失败$failedCount只$suffix';
    }
    final tagCount = tagsByEtfCode.values.fold<int>(
      0,
      (sum, tags) => sum + tags.length,
    );
    final failureSuffix = failedCount == 0 ? '' : '，失败$failedCount只';
    return '基金主题标签覆盖${tagsByEtfCode.length}/$requestedCount只ETF，标签$tagCount个$failureSuffix';
  }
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

class _TopicComponent {
  const _TopicComponent({required this.code, required this.name});

  final String code;
  final String name;
}

class _EtfHoldingSnapshot {
  const _EtfHoldingSnapshot({required this.holdings});

  final List<_EtfHolding> holdings;
}

class _EtfHolding {
  const _EtfHolding({
    required this.stockCode,
    required this.stockName,
    this.weightPct,
  });

  final String stockCode;
  final String stockName;
  final double? weightPct;
}

class _TopicEtfComponentMatch {
  const _TopicEtfComponentMatch({
    required this.overlapCount,
    required this.overlapWeightPct,
    required this.strongMatch,
    required this.overlapNames,
  });

  final int overlapCount;
  final double overlapWeightPct;
  final bool strongMatch;
  final List<String> overlapNames;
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
    this.shareChangeShares,
  });

  final double shareChangePct5d;
  final double shareChangeValueYuan5d;
  final double turnoverAmountYuan;
  final double? shareChangeShares;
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

const Map<String, Set<String>> _topicSeedEtfCodes = <String, Set<String>>{
  'communication_equipment': <String>{'515880', '515050', '159994'},
  'artificial_intelligence': <String>{'515880', '515050', '159994', '159381'},
};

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

class _CachedEtfSubjects {
  const _CachedEtfSubjects({required this.tags, required this.fetchedAt});

  final List<_EtfSubjectTag> tags;
  final DateTime fetchedAt;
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
    etfAliases: <String>['通信', '5G', 'CPO', '光模块', '光通信', '算力', '数据中心'],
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
    aliases: <String>['通信', '5G', '通讯', '电信', 'CPO', '光模块', '光通信', '数据中心'],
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
    aliases: <String>[
      '人工智能',
      'AI',
      '云计算',
      '软件',
      '算力',
      '数据',
      '数据中心',
      '互联网',
      '科技',
      'CPO',
      '光模块',
    ],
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
