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
  static const String _eastMoneyUt = 'b2884a393a59ad64002292a3e90d46a5';
  static const String _etfFs = 'b:MK0021,b:MK0022';
  static const String _fields = 'f12,f13,f14,f3,f6,f20,f21,f62';

  @override
  Future<EtfFlowSnapshot> fetchSnapshot() async {
    final rows = await _fetchEtfRows();
    final now = DateTime.now();
    final baseItems = rows
        .map(_parseItem)
        .whereType<EtfFlowItem>()
        .where(_isListedEtf)
        .toList();
    if (baseItems.isEmpty) {
      throw Exception('ETF资金列表为空');
    }
    final rankedItems = _rankAndClassify(baseItems);
    final buckets = _bucketItems(rankedItems);
    final themes = _buildThemes(rankedItems);
    final status = SourceStatus(
      id: 'eastmoney_etf_flow',
      label: '东方财富ETF资金',
      quality: DataQuality.complete,
      message: '已获取${rankedItems.length}只场内ETF实时资金流。',
      updatedAtIso: now.toIso8601String(),
      details: const <String>['push2 clist', '主力净流/成交额/涨跌幅'],
    );
    final snapshot = EtfFlowSnapshot(
      updatedAt: now,
      items: rankedItems,
      themes: themes,
      buckets: buckets,
      digest: _buildRuleDigest(
        updatedAt: now,
        items: rankedItems,
        themes: themes,
        buckets: buckets,
      ),
      sourceStatuses: <SourceStatus>[status],
    );
    return snapshot;
  }

  @visibleForTesting
  EtfFlowSnapshot buildSnapshotFromRows(
    List<Map<String, dynamic>> rows, {
    DateTime? updatedAt,
  }) {
    final now = updatedAt ?? DateTime.now();
    final baseItems = rows
        .map(_parseItem)
        .whereType<EtfFlowItem>()
        .where(_isListedEtf)
        .toList();
    final rankedItems = _rankAndClassify(baseItems);
    final buckets = _bucketItems(rankedItems);
    final themes = _buildThemes(rankedItems);
    return EtfFlowSnapshot(
      updatedAt: now,
      items: rankedItems,
      themes: themes,
      buckets: buckets,
      digest: _buildRuleDigest(
        updatedAt: now,
        items: rankedItems,
        themes: themes,
        buckets: buckets,
      ),
      sourceStatuses: <SourceStatus>[
        SourceStatus(
          id: 'eastmoney_etf_flow',
          label: '东方财富ETF资金',
          updatedAtIso: now.toIso8601String(),
        ),
      ],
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
      Uri.https('push2.eastmoney.com', '/api/qt/clist/get', query),
      Uri.https('76.push2.eastmoney.com', '/api/qt/clist/get', query),
    ];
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

  Future<Map<String, dynamic>> _getPayload(
    Uri uri, {
    required String callbackPrefix,
  }) async {
    final callbackName = _eastMoneyCallbackName(callbackPrefix);
    final callbackUri = uri.replace(
      queryParameters: <String, String>{
        ...uri.queryParameters,
        'cb': callbackName,
        '_': DateTime.now().millisecondsSinceEpoch.toString(),
      },
    );
    if (kIsWeb) {
      return eastMoneyLoadJsonp(callbackUri, callbackName: callbackName);
    }
    final response = await _client
        .get(callbackUri, headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('ETF资金接口异常：HTTP ${response.statusCode}');
    }
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    return _decodeEastMoneyPayload(body, callbackName: callbackName);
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

  EtfFlowItem? _parseItem(Map<String, dynamic> row) {
    final code = row['f12']?.toString().trim() ?? '';
    final name = _normalizeEtfName(row['f14']?.toString() ?? '');
    final market = intFromJson(row['f13'], -1);
    if (code.isEmpty || name.isEmpty || market < 0) {
      return null;
    }
    final turnover = tryParseNum(row['f6']);
    final flow = tryParseNum(row['f62']);
    return EtfFlowItem(
      code: code,
      market: market,
      name: name,
      quoteUrl: 'https://quote.eastmoney.com/unify/r/$market.$code',
      changePct: tryParseNum(row['f3']),
      turnoverAmount: turnover,
      totalMarketValue: tryParseNum(row['f20']),
      freeFloatMarketValue: tryParseNum(row['f21']),
      intradayMainNetFlow: flow,
      netFlowTurnoverRatio:
          turnover == null || turnover.abs() <= 0 || flow == null
          ? null
          : flow / turnover,
      theme: classifyEtfTheme(name),
    );
  }

  @visibleForTesting
  static String classifyEtfTheme(String name) {
    final normalized = name.toUpperCase();
    if (_containsAny(normalized, const <String>[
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
    ])) {
      return '跨境';
    }
    if (_containsAny(normalized, const <String>[
      '债',
      '国开',
      '国债',
      '信用',
      '可转债',
      '转债',
      '城投',
      '政金',
      '利率',
    ])) {
      return '债券';
    }
    if (_containsAny(normalized, const <String>[
      '黄金',
      '有色',
      '能源',
      '煤炭',
      '豆粕',
      '商品',
      '原油',
      '油气',
      '矿业',
      '稀土',
      '钢铁',
    ])) {
      return '商品';
    }
    if (_containsAny(normalized, const <String>[
      '红利',
      '股息',
      '价值',
      '低波',
      '央企',
    ])) {
      return '红利';
    }
    if (_containsAny(normalized, const <String>[
      '军工',
      '国防',
      '航天',
      '航空',
      '卫星',
    ])) {
      return '军工';
    }
    if (_containsAny(normalized, const <String>['半导体', '芯片', '集成电路', '科创芯片'])) {
      return '半导体';
    }
    if (_containsAny(normalized, const <String>[
      '人工智能',
      'AI',
      '机器人',
      '软件',
      '云计算',
      '互联网',
      '通信',
      '算力',
      '数据',
      '传媒',
      '游戏',
      '信息技术',
      '科技',
      '科创',
      '创业板人工智能',
    ])) {
      return '科技/AI';
    }
    if (_containsAny(normalized, const <String>[
      '医药',
      '医疗',
      '创新药',
      '生物',
      '疫苗',
      '中药',
      '港股通医药',
    ])) {
      return '医药';
    }
    if (_containsAny(normalized, const <String>[
      '消费',
      '食品',
      '酒',
      '家电',
      '农业',
      '养殖',
      '旅游',
      '餐饮',
    ])) {
      return '消费';
    }
    if (_containsAny(normalized, const <String>[
      '银行',
      '证券',
      '保险',
      '金融',
      '地产',
      '房地产',
      '非银',
    ])) {
      return '金融地产';
    }
    if (_containsAny(normalized, const <String>[
      '沪深300',
      '中证500',
      '中证1000',
      '中证2000',
      '上证',
      '深证',
      '创业板',
      '科创50',
      '科创100',
      'A500',
      'A100',
      'A股',
      '宽基',
      '50ETF',
      '100ETF',
      '300ETF',
      '500ETF',
      '1000ETF',
      '2000ETF',
      '综指',
    ])) {
      return '宽基';
    }
    return '其他';
  }

  static bool _containsAny(String value, List<String> keywords) {
    return keywords.any((keyword) => value.contains(keyword));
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
      byTheme.putIfAbsent(item.theme, () => <EtfFlowItem>[]).add(item);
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
    switch (bucket) {
      case EtfFlowBucket.inflow:
        return '主力净流$flowYi亿，占成交$ratioPct%，成交额$turnoverYi亿，涨幅$change%。';
      case EtfFlowBucket.mildVolume:
        return '净流和成交同步放大，但涨幅$change%，暂未进入强过热区。';
      case EtfFlowBucket.overheated:
        return '涨幅$change%、成交额和净流强度同处前排，短线拥挤度偏高。';
      case EtfFlowBucket.outflow:
        return '主力净流$flowYi亿，占成交$ratioPct%，价格/成交配合偏退潮。';
      case EtfFlowBucket.watch:
        return '资金、成交和涨跌幅信号不够一致，先纳入观察。';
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

  List<EtfThemeFlow> _buildThemes(List<EtfFlowItem> items) {
    final grouped = <String, List<EtfFlowItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.theme, () => <EtfFlowItem>[]).add(item);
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
        themeName: entry.key,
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

  EtfFlowDigest _buildRuleDigest({
    required DateTime updatedAt,
    required List<EtfFlowItem> items,
    required List<EtfThemeFlow> themes,
    required Map<EtfFlowBucket, List<EtfFlowItem>> buckets,
  }) {
    if (items.isEmpty) {
      return EtfFlowDigest(
        generatedAtIso: updatedAt.toIso8601String(),
        headline: 'ETF资金矩阵暂无数据',
        summary: '本次未获取到可用场内ETF资金数据。',
        risks: const <String>['数据源为空时不做方向判断。'],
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
    final topTheme = themes.isNotEmpty ? themes.first : null;
    final inflowNames = (buckets[EtfFlowBucket.inflow] ?? const <EtfFlowItem>[])
        .take(3)
        .map((item) => item.name)
        .toList();
    final outflowNames =
        (buckets[EtfFlowBucket.outflow] ?? const <EtfFlowItem>[])
            .take(3)
            .map((item) => item.name)
            .toList();
    final overheatedNames =
        (buckets[EtfFlowBucket.overheated] ?? const <EtfFlowItem>[])
            .take(3)
            .map((item) => item.name)
            .toList();
    final flowYi = (totalFlow / 100000000).toStringAsFixed(1);
    final turnoverYi = (totalTurnover / 100000000).toStringAsFixed(1);
    final direction = totalFlow >= 0 ? '净流入' : '净流出';
    return EtfFlowDigest(
      generatedAtIso: updatedAt.toIso8601String(),
      headline: '全市场ETF合计$direction$flowYi亿',
      summary:
          '本次覆盖${items.length}只场内ETF，成交额约$turnoverYi亿；规则按净流/成交占比、成交额排名、涨跌幅排名和方向内排名分桶。',
      bullets: <String>[
        if (topTheme != null)
          '方向强度居前：${topTheme.themeName}，净流${(topTheme.netFlow / 100000000).toStringAsFixed(1)}亿，上涨占比${(topTheme.risingRatio * 100).toStringAsFixed(0)}%。',
        if (inflowNames.isNotEmpty) '资金正在进：${inflowNames.join('、')}。',
        if (outflowNames.isNotEmpty) '流出退潮：${outflowNames.join('、')}。',
      ],
      opportunities: <String>[
        if (inflowNames.isNotEmpty) '优先观察“资金正在进”和“温和放量”中成交额靠前、涨幅未明显扩张的ETF。',
        if (topTheme != null) '${topTheme.themeName}方向有相对资金优势，可继续看代表ETF是否维持前排。',
      ],
      risks: <String>[
        if (overheatedNames.isNotEmpty)
          '过热拥挤：${overheatedNames.join('、')}，涨幅和成交同步靠前，追高性价比下降。',
        'MVP不使用估值低位做硬判断，所有结论只代表盘中资金矩阵信号。',
      ],
      suggestedAction: '用分桶做观察顺序：先看流入和温和放量，再对过热与流出做风险过滤。',
    );
  }
}
