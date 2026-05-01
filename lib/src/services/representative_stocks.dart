part of '../services.dart';

const int _representativeHoldingScanLimit = 10;

List<RepresentativeStock> selectRepresentativeCpoStocks(
  List<FundSnapshot> priorityFunds,
  List<FundSnapshot> regularFunds, {
  int limit = 5,
}) {
  return selectRepresentativeStocks(
    priorityFunds,
    regularFunds,
    kCpoSectorConfig,
    limit: limit,
  );
}

List<RepresentativeStock> selectRepresentativeStocks(
  List<FundSnapshot> priorityFunds,
  List<FundSnapshot> regularFunds,
  SectorConfig sectorConfig, {
  List<StockTarget> sectorTargets = const <StockTarget>[],
  int limit = 5,
}) {
  final candidateByCode = <String, StockTarget>{
    for (final target in sectorConfig.candidateTargets) target.code: target,
    for (final target in sectorTargets) target.code: target,
  };
  final candidateByName = <String, StockTarget>{
    for (final target in sectorConfig.candidateTargets) target.name: target,
    for (final target in sectorTargets) target.name: target,
  };
  final accumulators = <String, _RepresentativeStockAccumulator>{};

  void scanFund(FundSnapshot fund, {required bool isPriority}) {
    final holdings = fund.holdings.take(_representativeHoldingScanLimit);
    var rank = 0;
    for (final holding in holdings) {
      rank += 1;
      final code = holding.stockCode.trim();
      final name = holding.stockName.trim();
      if (code.isEmpty || name.isEmpty) {
        continue;
      }
      final relevance = _sectorRelevanceScore(
        holding,
        sectorConfig,
        candidateByCode: candidateByCode,
        candidateByName: candidateByName,
      );
      if (relevance <= 0) {
        continue;
      }
      final matchedTarget = candidateByCode[code] ?? candidateByName[name];
      final accumulator = accumulators.putIfAbsent(
        code,
        () => _RepresentativeStockAccumulator(
          code: code,
          name: matchedTarget?.name ?? name,
          marketSymbol:
              matchedTarget?.marketSymbol ?? stockMarketSymbolForCode(code),
          secId: matchedTarget?.secId ?? holding.quoteSecId,
          sectorName: sectorConfig.name,
        ),
      );
      accumulator.add(
        fund: fund,
        holding: holding,
        rank: rank,
        relevance: relevance,
        isPriority: isPriority,
      );
    }
  }

  for (final fund in priorityFunds) {
    scanFund(fund, isPriority: true);
  }
  for (final fund in regularFunds) {
    scanFund(fund, isPriority: false);
  }

  final stocks =
      accumulators.values
          .map((accumulator) => accumulator.toRepresentativeStock())
          .toList()
        ..sort((left, right) {
          final scoreOrder = right.weightedScore.compareTo(left.weightedScore);
          if (scoreOrder != 0) {
            return scoreOrder;
          }
          final weightOrder = right.aggregateWeightPct.compareTo(
            left.aggregateWeightPct,
          );
          if (weightOrder != 0) {
            return weightOrder;
          }
          return left.code.compareTo(right.code);
        });
  return stocks.take(limit).toList();
}

StockSelectionResult selectDynamicRepresentativeStocks({
  required List<FundSnapshot> priorityFunds,
  required List<FundSnapshot> regularFunds,
  required SectorConfig sectorConfig,
  required List<StockQuote> quotes,
  required List<NewsSignal> signals,
  List<StockTarget> sectorTargets = const <StockTarget>[],
  int limit = 5,
}) {
  final holdingFocusBase = selectRepresentativeStocks(
    priorityFunds,
    regularFunds,
    sectorConfig,
    sectorTargets: sectorTargets,
    limit: limit * 2,
  );
  final holdingByCode = <String, RepresentativeStock>{
    for (final stock in holdingFocusBase) stock.code: stock,
  };
  final candidateTargets = <StockTarget>[
    ...sectorConfig.candidateTargets,
    ...sectorConfig.coreTargets,
    ...sectorTargets,
    if (sectorConfig.indexTarget != null) sectorConfig.indexTarget!,
    ...holdingFocusBase.map((stock) => stock.toStockTarget()),
  ];
  final targetByCode = <String, StockTarget>{
    for (final target in candidateTargets) target.code: target,
  };
  final targetByName = <String, StockTarget>{
    for (final target in candidateTargets) target.name: target,
  };
  final quoteByCode = <String, StockQuote>{
    for (final quote in quotes) quote.code: quote,
  };
  final newsByCode = <String, List<NewsSignal>>{};
  for (final signal in signals) {
    final code = signal.targetCode.trim();
    if (code.isEmpty) {
      continue;
    }
    newsByCode.putIfAbsent(code, () => <NewsSignal>[]).add(signal);
  }

  final allCodes = <String>{
    ...holdingByCode.keys,
    ...quotes.map((quote) => quote.code),
    ...newsByCode.keys,
  };
  if (allCodes.isEmpty) {
    return const StockSelectionResult(summary: '暂无可评分的代表股材料。');
  }

  final maxHoldingScore = holdingFocusBase.fold<double>(
    0,
    (max, stock) => stock.weightedScore > max ? stock.weightedScore : max,
  );
  final maxAbsChange = quotes.fold<double>(0, (max, quote) {
    final value = (quote.changePct ?? 0).abs();
    return value > max ? value : max;
  });
  final maxTradeAmount = quotes.fold<double>(0, (max, quote) {
    final value = quote.tradeAmountYuan ?? 0;
    return value > max ? value : max;
  });

  final scored = <RepresentativeStock>[];
  for (final code in allCodes) {
    final holding = holdingByCode[code];
    final quote = quoteByCode[code];
    final target = targetByCode[code] ?? targetByName[quote?.name ?? ''];
    final relatedSignals = newsByCode[code] ?? const <NewsSignal>[];

    final holdingScore = maxHoldingScore <= 0 || holding == null
        ? 0.0
        : (holding.weightedScore / maxHoldingScore) * 50;
    final changeStrength = maxAbsChange <= 0 || quote?.changePct == null
        ? 0.0
        : (quote!.changePct!.abs() / maxAbsChange).clamp(0, 1).toDouble();
    final liquidityStrength =
        maxTradeAmount <= 0 || quote?.tradeAmountYuan == null
        ? 0.0
        : (quote!.tradeAmountYuan! / maxTradeAmount).clamp(0, 1).toDouble();
    final marketScore = (changeStrength * 0.6 + liquidityStrength * 0.4) * 30;
    final newsScore = _newsScore(relatedSignals);
    final totalScore = holdingScore + marketScore + newsScore;
    final name = holding?.name ?? quote?.name ?? target?.name ?? code;
    final sourceFunds = holding?.sourceFunds ?? const <String>[];
    final reasonParts = <String>[
      if (holding != null) holding.reason,
      if (quote != null)
        '行情贡献${marketScore.toStringAsFixed(1)}分，涨跌幅${_selectionSignedPct(quote.changePct)}，成交额${_selectionTradeAmountLabel(quote.tradeAmountYuan)}。',
      if (relatedSignals.isNotEmpty)
        '近期开启${relatedSignals.length}条公告/媒体信号，新闻贡献${newsScore.toStringAsFixed(1)}分。',
    ];
    scored.add(
      RepresentativeStock(
        code: code,
        name: stockDisplayNameForCode(code, fallbackName: name),
        marketSymbol:
            holding?.marketSymbol ??
            target?.marketSymbol ??
            stockMarketSymbolForCode(code),
        secId: holding?.secId ?? target?.secId ?? '',
        aggregateWeightPct: holding?.aggregateWeightPct ?? 0,
        weightedScore: holding?.weightedScore ?? 0,
        fundCount: holding?.fundCount ?? 0,
        priorityFundCount: holding?.priorityFundCount ?? 0,
        reason: reasonParts.isEmpty
            ? '来自板块候选标的行情与新闻信号。'
            : reasonParts.join(' '),
        sourceFunds: sourceFunds,
        holdingScore: holdingScore,
        marketScore: marketScore,
        newsScore: newsScore,
        totalScore: totalScore,
        isHoldingFocus: holding != null,
        relatedNewsTitles: relatedSignals
            .take(3)
            .map((signal) => signal.title)
            .where((title) => title.trim().isNotEmpty)
            .toList(),
      ),
    );
  }

  scored.sort(_compareRepresentativeScore);
  final sectorLeaderCandidates =
      scored
          .where((stock) => stock.marketScore >= 6 || stock.newsScore > 0)
          .toList()
        ..sort((left, right) {
          final rightLeaderScore =
              right.marketScore + right.newsScore + right.holdingScore * 0.15;
          final leftLeaderScore =
              left.marketScore + left.newsScore + left.holdingScore * 0.15;
          final scoreOrder = rightLeaderScore.compareTo(leftLeaderScore);
          if (scoreOrder != 0) {
            return scoreOrder;
          }
          return left.code.compareTo(right.code);
        });
  final sectorLeaderCodes = sectorLeaderCandidates
      .take(limit)
      .map((stock) => stock.code)
      .toSet();
  final holdingFocusCodes = holdingFocusBase
      .take(limit)
      .map((stock) => stock.code)
      .toSet();

  RepresentativeStock mark(RepresentativeStock stock) {
    return stock.copyWith(
      isHoldingFocus:
          stock.isHoldingFocus || holdingFocusCodes.contains(stock.code),
      isSectorLeader: sectorLeaderCodes.contains(stock.code),
    );
  }

  final holdingFocusStocks =
      scored.where((stock) => stock.isHoldingFocus).map(mark).toList()
        ..sort(_compareRepresentativeScore);
  final sectorLeaderStocks =
      scored
          .where((stock) => sectorLeaderCodes.contains(stock.code))
          .map(mark)
          .toList()
        ..sort(_compareRepresentativeScore);

  final overlapCount = holdingFocusStocks
      .where((stock) => sectorLeaderCodes.contains(stock.code))
      .length;
  final summary = _buildSelectionSummary(
    sectorConfig: sectorConfig,
    holdingCount: holdingFocusStocks.length,
    leaderCount: sectorLeaderStocks.length,
    overlapCount: overlapCount,
  );
  return StockSelectionResult(
    holdingFocusStocks: holdingFocusStocks.take(limit).toList(),
    sectorLeaderStocks: sectorLeaderStocks.take(limit).toList(),
    summary: summary,
  );
}

int _compareRepresentativeScore(
  RepresentativeStock left,
  RepresentativeStock right,
) {
  final scoreOrder = right.totalScore.compareTo(left.totalScore);
  if (scoreOrder != 0) {
    return scoreOrder;
  }
  final holdingOrder = right.holdingScore.compareTo(left.holdingScore);
  if (holdingOrder != 0) {
    return holdingOrder;
  }
  return left.code.compareTo(right.code);
}

double _newsScore(List<NewsSignal> signals) {
  if (signals.isEmpty) {
    return 0;
  }
  final raw = signals.take(4).fold<double>(0, (score, signal) {
    if (signal.credibility == '【已公告】') {
      return score + 1.0;
    }
    if (signal.credibility.contains('媒体报道')) {
      return score + 0.65;
    }
    return score + 0.35;
  });
  return (raw / 3).clamp(0, 1).toDouble() * 20;
}

String _buildSelectionSummary({
  required SectorConfig sectorConfig,
  required int holdingCount,
  required int leaderCount,
  required int overlapCount,
}) {
  if (holdingCount == 0 && leaderCount == 0) {
    return '当前暂无足够材料识别${sectorConfig.name}代表股。';
  }
  if (overlapCount > 0) {
    return '已识别$holdingCount只基金持仓代表股、$leaderCount只板块龙头，其中$overlapCount只同时命中，说明基金暴露与板块热点存在交集。';
  }
  if (holdingCount > 0 && leaderCount > 0) {
    return '已识别$holdingCount只基金持仓代表股、$leaderCount只板块龙头，但两组暂未重合，需要区分基金暴露和板块热点。';
  }
  if (holdingCount > 0) {
    return '已识别$holdingCount只基金持仓代表股，但板块龙头材料不足。';
  }
  return '已识别$leaderCount只板块龙头，但用户基金持仓映射有限。';
}

String _selectionSignedPct(double? value) {
  if (value == null) {
    return '--';
  }
  final prefix = value >= 0 ? '+' : '';
  return '$prefix${value.toStringAsFixed(2)}%';
}

String _selectionTradeAmountLabel(double? value) {
  if (value == null || value <= 0) {
    return '--';
  }
  if (value >= 100000000) {
    return '${(value / 100000000).toStringAsFixed(1)}亿元';
  }
  if (value >= 10000) {
    return '${(value / 10000).toStringAsFixed(1)}万元';
  }
  return value.toStringAsFixed(0);
}

String stockMarketSymbolForCode(String code) {
  if (RegExp(r'^[A-Z.]+$').hasMatch(code)) {
    return 'us$code';
  }
  if (code.startsWith('6')) {
    return 'sh$code';
  }
  if (code.startsWith('9') || code.startsWith('8') || code.startsWith('4')) {
    return 'bj$code';
  }
  return 'sz$code';
}

double _sectorRelevanceScore(
  FundHolding holding,
  SectorConfig sectorConfig, {
  required Map<String, StockTarget> candidateByCode,
  required Map<String, StockTarget> candidateByName,
}) {
  final code = holding.stockCode.trim();
  final name = holding.stockName.trim();
  if (candidateByCode.containsKey(code) || candidateByName.containsKey(name)) {
    return 1;
  }
  final haystack = '$code $name'.toUpperCase();
  if (sectorConfig.highRelevanceKeywords.any(
    (keyword) => haystack.contains(keyword.toUpperCase()),
  )) {
    return 0.9;
  }
  if (sectorConfig.mediumRelevanceKeywords.any(
    (keyword) => haystack.contains(keyword.toUpperCase()),
  )) {
    return 0.55;
  }
  return 0;
}

class _RepresentativeStockAccumulator {
  _RepresentativeStockAccumulator({
    required this.code,
    required this.name,
    required this.marketSymbol,
    required this.sectorName,
    this.secId = '',
  });

  final String code;
  final String name;
  final String marketSymbol;
  final String secId;
  final String sectorName;
  final Set<String> _fundKeys = <String>{};
  final Set<String> _priorityFundKeys = <String>{};
  final Set<String> _sourceFunds = <String>{};
  double aggregateWeightPct = 0;
  double weightedScore = 0;

  void add({
    required FundSnapshot fund,
    required FundHolding holding,
    required int rank,
    required double relevance,
    required bool isPriority,
  }) {
    final fundKey = fund.code.trim().isEmpty ? fund.name : fund.code;
    final weight = holding.weightPct ?? 0;
    final rankBoost = (_representativeHoldingScanLimit + 1 - rank)
        .clamp(1, _representativeHoldingScanLimit)
        .toDouble();
    final priorityMultiplier = isPriority ? 1.45 : 1.0;
    aggregateWeightPct += weight;
    weightedScore +=
        (weight + rankBoost * 0.45) * relevance * priorityMultiplier;
    _fundKeys.add(fundKey);
    if (isPriority) {
      _priorityFundKeys.add(fundKey);
    }
    final weightLabel = weight <= 0 ? '' : ' ${weight.toStringAsFixed(2)}%';
    _sourceFunds.add('${fund.code} ${fund.name}$weightLabel');
  }

  RepresentativeStock toRepresentativeStock() {
    final priorityText = _priorityFundKeys.isNotEmpty ? '重点基金持有' : '关注基金持有';
    final coverageText = _fundKeys.length > 1
        ? '覆盖${_fundKeys.length}只基金'
        : '单只基金重仓';
    final weightText = aggregateWeightPct <= 0
        ? '合计占比未披露'
        : '合计重仓占比${aggregateWeightPct.toStringAsFixed(2)}%';
    return RepresentativeStock(
      code: code,
      name: name,
      marketSymbol: marketSymbol,
      secId: secId,
      aggregateWeightPct: aggregateWeightPct,
      weightedScore: weightedScore,
      fundCount: _fundKeys.length,
      priorityFundCount: _priorityFundKeys.length,
      reason: '$priorityText，$coverageText，$weightText，且属于$sectorName相关持仓。',
      sourceFunds: _sourceFunds.toList(),
    );
  }
}
