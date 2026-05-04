part of '../services.dart';

class MainlineSignalService {
  MainlineFundSignalSnapshot buildSnapshot(
    FundSnapshot snapshot, {
    MainlineMarketInput? market,
  }) {
    return buildSnapshotFromHistory(snapshot, market: market);
  }

  @visibleForTesting
  MainlineFundSignalSnapshot buildSnapshotFromHistory(
    FundSnapshot snapshot, {
    MainlineMarketInput? market,
  }) {
    final history = _sortedHistory(snapshot.navHistory);
    final latestPoint = history.isEmpty ? null : history.last;
    final latestNav = snapshot.latestNav ?? latestPoint?.unitNav;
    final latestNavDate = snapshot.latestNavDate ?? latestPoint?.date;
    final latestChangePct =
        snapshot.estimatedChangePct ??
        snapshot.dailyReturn ??
        _latestPointChangePct(history);
    final capability = _capabilityForCount(history.length);
    final thresholds = _thresholdsFor(history, snapshot.type);

    if (history.length < 2 || latestNav == null || latestNav <= 0) {
      return MainlineFundSignalSnapshot(
        code: snapshot.code,
        name: snapshot.name,
        fundType: snapshot.type,
        capability: MainlineDataCapability.basicOnly,
        status: MainlineSignalStatus.insufficient,
        marketState: MainlineMarketState.insufficient,
        conclusion: '数据不足，先仅展示基础净值。',
        rationale: '当前净值历史不足，无法计算完整的分位、动量和回测。',
        navPointCount: history.length,
        latestNav: latestNav,
        latestNavDate: latestNavDate,
        latestChangePct: latestChangePct,
        riskLabel: '数据不足',
        marketContext: _buildMarketContext(
          metrics: null,
          marketState: MainlineMarketState.insufficient,
          latestNavDate: latestNavDate,
          market: market,
        ),
        signalCards: const <MainlineSignalCard>[],
        backtests: const <MainlineBacktestSummary>[],
        trades: const <MainlineTradeRecord>[],
        chartPoints: _chartPoints(history),
      );
    }

    final metrics = _buildMetrics(history, latestNav, thresholds);
    final marketState = _resolveMarketState(
      metrics: metrics,
      capability: capability,
      market: market,
    );
    final status = _resolveStatus(
      metrics: metrics,
      capability: capability,
      marketState: marketState,
    );
    final marketContext = _buildMarketContext(
      metrics: metrics,
      marketState: marketState,
      latestNavDate: latestNavDate,
      market: market,
    );
    final signalCards = _buildSignalCards(
      metrics,
      status,
      marketState,
      latestChangePct,
      capability,
      marketContext,
    );
    final fullSignal = capability == MainlineDataCapability.full;
    final backtests = fullSignal
        ? _buildBacktests(history, thresholds)
        : const <MainlineBacktestSummary>[];
    final trades = fullSignal
        ? backtests.expand((summary) => summary.records).toList()
        : const <MainlineTradeRecord>[];

    return MainlineFundSignalSnapshot(
      code: snapshot.code,
      name: snapshot.name,
      fundType: snapshot.type,
      capability: capability,
      status: status,
      marketState: marketState,
      conclusion: _conclusionForState(marketState, status, capability),
      rationale: _rationaleForStatus(
        metrics,
        status,
        marketState,
        marketContext,
      ),
      navPointCount: history.length,
      latestNav: latestNav,
      latestNavDate: latestNavDate,
      latestChangePct: latestChangePct,
      percentile250: metrics.percentile250,
      momentum20: metrics.momentum20,
      momentum60: metrics.momentum60,
      volatility20: metrics.volatility20,
      drawdown120: metrics.drawdown120,
      ma20: metrics.ma20,
      ma60: metrics.ma60,
      riskLabel: _riskLabel(metrics, status, marketState),
      marketContext: marketContext,
      signalCards: signalCards,
      backtests: backtests,
      trades: trades,
      chartPoints: _chartPoints(history),
    );
  }

  List<MainlineCandidateFund> buildCandidates(
    Iterable<MainlineFundSignalSnapshot> snapshots,
  ) {
    final candidates = snapshots
        .where((snapshot) => snapshot.capability == MainlineDataCapability.full)
        .map((snapshot) => _candidateFromSnapshot(snapshot))
        .whereType<MainlineCandidateFund>()
        .toList();
    candidates.sort((left, right) {
      final scoreCompare = right.score.compareTo(left.score);
      if (scoreCompare != 0) {
        return scoreCompare;
      }
      return left.code.compareTo(right.code);
    });
    return candidates.take(6).toList();
  }

  @visibleForTesting
  List<MainlineBacktestSummary> buildBacktests(FundSnapshot snapshot) {
    final history = _sortedHistory(snapshot.navHistory);
    if (history.length < 2) {
      return const <MainlineBacktestSummary>[];
    }
    return _buildBacktests(history, _thresholdsFor(history, snapshot.type));
  }

  MainlineDataCapability _capabilityForCount(int count) {
    if (count >= 250) {
      return MainlineDataCapability.full;
    }
    if (count >= 120) {
      return MainlineDataCapability.partialSignal;
    }
    if (count >= 80) {
      return MainlineDataCapability.shortSignal;
    }
    return MainlineDataCapability.basicOnly;
  }

  _MainlineMetrics _buildMetrics(
    List<FundNavPoint> history,
    double latestNav,
    _MainlineThresholds thresholds,
  ) {
    final window250 = _lastPoints(history, 250);
    final window120 = _lastPoints(history, 120);
    final window60 = _lastPoints(history, 60);
    final window20 = _lastPoints(history, 20);
    final window5 = _lastPoints(history, 5);

    final ma20 = _average(window20);
    final ma60 = _average(window60);
    final momentum20 = _returnPct(window20);
    final momentum60 = _returnPct(window60);
    final volatility20 = _volatilityPct(window20);
    final drawdown120 = _drawdownPct(window120);
    final percentile250 = _percentileRank(window250, latestNav);
    final fiveDayReturn = _returnPct(window5);
    final goldenCross = _isGoldenCross(history);

    final oversoldSignal =
        (drawdown120 ?? 0) > thresholds.oversoldDrawdownPct &&
        (fiveDayReturn ?? 0) < -thresholds.oversoldFiveDayDropPct;
    final overheatedSignal =
        (percentile250 ?? 0) > thresholds.overheatedPercentile ||
        (momentum20 ?? 0) > thresholds.overheatedMomentum20Pct;
    final startingSignal =
        goldenCross ||
        ((momentum20 ?? 0) > thresholds.startMomentum20Pct &&
            (momentum60 ?? 0) > thresholds.startMomentum60Pct);
    final safeSignal =
        (percentile250 ?? 100) < thresholds.safePercentile &&
        (drawdown120 ?? 0) < thresholds.oversoldDrawdownPct;
    final trendBroken = ma20 != null && ma60 != null && ma20 < ma60;
    final holdingSignal =
        _hasRecentStart(history, thresholds) && !oversoldSignal && !trendBroken;

    return _MainlineMetrics(
      latestNav: latestNav,
      percentile250: percentile250,
      momentum20: momentum20,
      momentum60: momentum60,
      volatility20: volatility20,
      drawdown120: drawdown120,
      ma20: ma20,
      ma60: ma60,
      fiveDayReturn: fiveDayReturn,
      oversoldSignal: oversoldSignal,
      overheatedSignal: overheatedSignal,
      startingSignal: startingSignal,
      safeSignal: safeSignal,
      holdingSignal: holdingSignal,
    );
  }

  MainlineSignalStatus _resolveStatus({
    required _MainlineMetrics metrics,
    required MainlineDataCapability capability,
    required MainlineMarketState marketState,
  }) {
    if (capability == MainlineDataCapability.basicOnly) {
      return MainlineSignalStatus.insufficient;
    }
    if (metrics.oversoldSignal) {
      return MainlineSignalStatus.oversold;
    }
    if (marketState == MainlineMarketState.trueOverheated) {
      return MainlineSignalStatus.overheated;
    }
    if (metrics.holdingSignal) {
      return MainlineSignalStatus.holding;
    }
    if (metrics.startingSignal) {
      return MainlineSignalStatus.starting;
    }
    if (metrics.safeSignal) {
      return MainlineSignalStatus.safe;
    }
    return MainlineSignalStatus.watch;
  }

  MainlineMarketState _resolveMarketState({
    required _MainlineMetrics metrics,
    required MainlineDataCapability capability,
    MainlineMarketInput? market,
  }) {
    if (capability == MainlineDataCapability.basicOnly) {
      return MainlineMarketState.insufficient;
    }
    if (capability != MainlineDataCapability.full) {
      if (metrics.startingSignal) {
        return MainlineMarketState.trendStarting;
      }
      if (metrics.safeSignal || metrics.oversoldSignal) {
        return MainlineMarketState.lowRepair;
      }
      return MainlineMarketState.watch;
    }

    final trendUp = _isTrendUp(metrics);
    final trendBroken = _isTrendBroken(metrics);
    final marketStrong = _isMarketContextStrong(market);
    final holdingSyncStrong = _holdingSyncScore(market) >= 55;
    final strongContext = marketStrong || holdingSyncStrong;
    if (metrics.oversoldSignal) {
      return MainlineMarketState.lowRepair;
    }
    if (metrics.overheatedSignal) {
      if (trendBroken || (!trendUp && !strongContext)) {
        return MainlineMarketState.trueOverheated;
      }
      return MainlineMarketState.highPositionStrong;
    }
    if (metrics.holdingSignal) {
      return MainlineMarketState.trendHolding;
    }
    if (metrics.startingSignal) {
      return MainlineMarketState.trendStarting;
    }
    if (metrics.safeSignal) {
      return MainlineMarketState.lowRepair;
    }
    return MainlineMarketState.watch;
  }

  List<MainlineSignalCard> _buildSignalCards(
    _MainlineMetrics metrics,
    MainlineSignalStatus status,
    MainlineMarketState marketState,
    double? latestChangePct,
    MainlineDataCapability capability,
    MainlineMarketContext marketContext,
  ) {
    if (capability == MainlineDataCapability.basicOnly) {
      return const <MainlineSignalCard>[];
    }
    if (capability == MainlineDataCapability.shortSignal) {
      return <MainlineSignalCard>[
        MainlineSignalCard(
          label: '价格信号',
          title: latestChangePct == null
              ? '未知'
              : latestChangePct >= 0
              ? '正常'
              : '承压',
          caption: latestChangePct == null
              ? '未获取最新涨跌'
              : '最新涨跌 ${_signedNumber(latestChangePct)}%',
          tone: latestChangePct == null || latestChangePct >= 0
              ? 'positive'
              : 'warning',
          score: latestChangePct,
        ),
        MainlineSignalCard(
          label: '波动信号',
          title: _volatilityTitle(metrics.volatility20),
          caption: metrics.volatility20 == null
              ? '样本不足，无法计算波动'
              : '20日波动 ${_signedNumber(metrics.volatility20)}%',
          tone: _toneForVolatility(metrics.volatility20),
          score: metrics.volatility20,
        ),
        MainlineSignalCard(
          label: '动量信号',
          title: metrics.startingSignal ? '启动' : '观察',
          caption: metrics.ma20 == null || metrics.ma60 == null
              ? '均线样本不足'
              : 'MA20 ${_signedNumber(metrics.ma20)} / MA60 ${_signedNumber(metrics.ma60)}',
          tone: metrics.startingSignal ? 'positive' : 'calm',
          score: metrics.momentum20,
        ),
      ];
    }
    return <MainlineSignalCard>[
      MainlineSignalCard(
        label: '主线基因',
        title: mainlineMarketStateLabel(marketState),
        caption: _marketStateCaption(marketState),
        tone: _toneForMarketState(marketState),
        score: _mainlineGeneScore(metrics, marketContext),
      ),
      MainlineSignalCard(
        label: '价格信号',
        title: latestChangePct == null
            ? '未知'
            : latestChangePct >= 0
            ? '正常'
            : '承压',
        caption: latestChangePct == null
            ? '未获取最新涨跌'
            : '最新涨跌 ${_signedNumber(latestChangePct)}%',
        tone: latestChangePct == null || latestChangePct >= 0
            ? 'positive'
            : 'warning',
        score: latestChangePct,
      ),
      MainlineSignalCard(
        label: '波动信号',
        title: _volatilityTitle(metrics.volatility20),
        caption: metrics.volatility20 == null
            ? '样本不足，无法计算波动'
            : '20日波动 ${_signedNumber(metrics.volatility20)}%',
        tone: _toneForVolatility(metrics.volatility20),
        score: metrics.volatility20,
      ),
      MainlineSignalCard(
        label: '动量信号',
        title: metrics.startingSignal ? '启动' : '观察',
        caption: metrics.ma20 == null || metrics.ma60 == null
            ? '均线样本不足'
            : 'MA20 ${_signedNumber(metrics.ma20)} / MA60 ${_signedNumber(metrics.ma60)}',
        tone: metrics.startingSignal ? 'positive' : 'calm',
        score: metrics.momentum20,
      ),
      MainlineSignalCard(
        label: '技术信号',
        title: metrics.oversoldSignal
            ? '超跌'
            : metrics.overheatedSignal
            ? marketState == MainlineMarketState.trueOverheated
                  ? '真过热'
                  : '高位'
            : metrics.safeSignal
            ? '低位/安全'
            : '观察',
        caption: metrics.drawdown120 == null
            ? '缺少回撤样本'
            : '120日回撤 ${_signedNumber(metrics.drawdown120)}%',
        tone: metrics.oversoldSignal
            ? 'danger'
            : metrics.overheatedSignal
            ? marketState == MainlineMarketState.trueOverheated
                  ? 'danger'
                  : 'warning'
            : metrics.safeSignal
            ? 'positive'
            : 'calm',
        score: metrics.drawdown120,
      ),
    ];
  }

  String _marketStateCaption(MainlineMarketState state) {
    switch (state) {
      case MainlineMarketState.highPositionStrong:
        return '位置很高但趋势/板块仍有共振';
      case MainlineMarketState.trueOverheated:
        return '位置高且趋势开始降温';
      case MainlineMarketState.trendStarting:
        return '趋势刚刚重新转强，等待共振确认';
      case MainlineMarketState.trendHolding:
        return '启动后仍在持有观察区';
      case MainlineMarketState.lowRepair:
        return '回撤后进入修复观察区';
      case MainlineMarketState.watch:
        return '暂未形成明确方向';
      case MainlineMarketState.insufficient:
        return '样本不足，先看基础净值';
    }
  }

  String _conclusionForState(
    MainlineMarketState marketState,
    MainlineSignalStatus status,
    MainlineDataCapability capability,
  ) {
    if (capability == MainlineDataCapability.basicOnly) {
      return '数据不足，先仅展示基础净值。';
    }
    if (capability == MainlineDataCapability.shortSignal) {
      return '样本不足，先看短线动量和波动。';
    }
    if (capability == MainlineDataCapability.partialSignal) {
      return '样本不足，已可参考回撤和部分信号。';
    }
    switch (marketState) {
      case MainlineMarketState.highPositionStrong:
        return '高位强势，右侧不追。';
      case MainlineMarketState.trueOverheated:
        return '真过热，先收缩风险。';
      case MainlineMarketState.trendStarting:
        return '趋势启动，可小仓验证趋势。';
      case MainlineMarketState.trendHolding:
        return '趋势持有，跟踪风控不追高。';
      case MainlineMarketState.lowRepair:
        return '低位修复，等待确认。';
      case MainlineMarketState.watch:
        return '当前信号中性，暂以观察为主。';
      case MainlineMarketState.insufficient:
        return '数据不足，先仅展示基础净值。';
    }
  }

  String _rationaleForStatus(
    _MainlineMetrics metrics,
    MainlineSignalStatus status,
    MainlineMarketState marketState,
    MainlineMarketContext marketContext,
  ) {
    final parts = <String>[];
    if (metrics.percentile250 != null) {
      parts.add('250日分位 ${_signedNumber(metrics.percentile250)}');
    }
    if (metrics.momentum20 != null) {
      parts.add('20日动量 ${_signedNumber(metrics.momentum20)}%');
    }
    if (metrics.momentum60 != null) {
      parts.add('60日动量 ${_signedNumber(metrics.momentum60)}%');
    }
    if (metrics.drawdown120 != null) {
      parts.add('120日回撤 ${_signedNumber(metrics.drawdown120)}%');
    }
    if (metrics.ma20 != null && metrics.ma60 != null) {
      parts.add(
        'MA20 ${_signedNumber(metrics.ma20)} / MA60 ${_signedNumber(metrics.ma60)}',
      );
    }
    if (marketContext.summary.trim().isNotEmpty) {
      parts.add(marketContext.summary);
    }
    final suffix = parts.isEmpty ? '' : '，${parts.join('，')}';
    return '${mainlineMarketStateLabel(marketState)}已按趋势状态与交易动作分层裁决，规则信号为${mainlineSignalStatusLabel(status)}$suffix。';
  }

  String _riskLabel(
    _MainlineMetrics metrics,
    MainlineSignalStatus status,
    MainlineMarketState marketState,
  ) {
    if (status == MainlineSignalStatus.oversold) {
      return '偏高';
    }
    if (marketState == MainlineMarketState.trueOverheated) {
      return '过热';
    }
    if (marketState == MainlineMarketState.highPositionStrong ||
        metrics.overheatedSignal) {
      return '偏热';
    }
    if (metrics.drawdown120 != null && metrics.drawdown120! > 18) {
      return '偏高';
    }
    if (metrics.volatility20 != null && metrics.volatility20! > 6) {
      return '中高';
    }
    return '中等';
  }

  double _mainlineGeneScore(
    _MainlineMetrics metrics,
    MainlineMarketContext marketContext,
  ) {
    var score = 50.0;
    score += ((metrics.momentum20 ?? 0) * 1.5).clamp(-18, 24);
    score += ((metrics.momentum60 ?? 0) * 0.6).clamp(-16, 22);
    if (metrics.ma20 != null && metrics.ma60 != null && metrics.ma60! > 0) {
      score += ((metrics.ma20! / metrics.ma60! - 1) * 100 * 2.0).clamp(-12, 16);
    }
    final percentile = metrics.percentile250;
    if (percentile != null) {
      if (percentile > 88) {
        score -= (percentile - 88) * 0.9;
      } else if (percentile < 35) {
        score += (35 - percentile) * 0.18;
      }
    }
    score -= ((metrics.volatility20 ?? 0) * 0.7).clamp(0, 8);
    score -= ((metrics.drawdown120 ?? 0) * 0.25).clamp(0, 12);
    score += ((marketContext.holdingSyncScore ?? 0) * 0.18).clamp(0, 18);
    final sectorChange = marketContext.sectorChangePct;
    if (sectorChange != null) {
      score += (sectorChange * 1.8).clamp(-10, 10);
    }
    final leaderChange = marketContext.sectorLeaderChangePct;
    if (leaderChange != null) {
      score += (leaderChange * 0.8).clamp(-8, 8);
    }
    return score.clamp(0, 100);
  }

  MainlineMarketContext _buildMarketContext({
    required _MainlineMetrics? metrics,
    required MainlineMarketState marketState,
    required String? latestNavDate,
    MainlineMarketInput? market,
  }) {
    final sector = market?.sectorSnapshot;
    final holdingScore = _holdingSyncScore(market);
    final overlapCount = _overlapCount(market);
    final holdingCount = market?.holdingFocusStocks.length ?? 0;
    final leaderCount = market?.sectorLeaderStocks.length ?? 0;
    final marketDate = _marketDateLabel(market);
    final fundDate = latestNavDate?.trim().isNotEmpty == true
        ? latestNavDate!.trim()
        : '未知';
    final stale = _isMarketDateStale(
      fundDate: latestNavDate,
      marketDate: marketDate,
      marketUpdatedAt: market?.marketUpdatedAt,
    );
    final holdingSyncLabel = holdingScore >= 70
        ? '高同步'
        : holdingScore >= 45
        ? '有同步'
        : holdingScore > 0
        ? '弱同步'
        : '未确认';
    final holdingSyncSummary = overlapCount > 0
        ? '持仓代表股与今日板块龙头重合 $overlapCount 只，$holdingSyncLabel。'
        : holdingCount > 0 && leaderCount > 0
        ? '持仓代表股与今日板块龙头暂未明显重合。'
        : '持仓代表股或今日板块龙头数据不足。';
    final sectorLine = sector == null
        ? '板块行情暂未刷新'
        : '${sector.name}${_signedNumber(sector.changePct)}%，今日板块龙头${sector.leadingStockName?.trim().isNotEmpty == true ? sector.leadingStockName!.trim() : '未确认'}${_signedNumber(sector.leadingStockChangePct)}%。';
    final trendLine = switch (marketState) {
      MainlineMarketState.highPositionStrong => '净值处在高位，趋势和市场语境仍偏强。',
      MainlineMarketState.trueOverheated => '净值处在高位，趋势或市场语境已经降温。',
      MainlineMarketState.trendStarting => '趋势开始转强，仍需市场继续确认。',
      MainlineMarketState.trendHolding => '趋势仍在，短线热度只影响交易动作。',
      MainlineMarketState.lowRepair => '处在修复观察区，先看企稳强度。',
      MainlineMarketState.watch => '暂无足够共振，先观察。',
      MainlineMarketState.insufficient => '净值样本不足，市场语境只作参考。',
    };
    final overheatHint =
        metrics?.overheatedSignal == true &&
            marketState == MainlineMarketState.highPositionStrong
        ? '短线偏热不等于趋势坏掉。'
        : '';
    final summary = <String>[
      trendLine,
      sectorLine,
      holdingSyncSummary,
      if (stale) '净值日期和市场日期不同步，请注意数据滞后。',
      if (overheatHint.isNotEmpty) overheatHint,
    ].join(' ');
    return MainlineMarketContext(
      summary: summary,
      fundSnapshotDateLabel: fundDate,
      marketSnapshotDateLabel: marketDate,
      sectorName: sector?.name ?? '',
      sectorChangePct: sector?.changePct,
      sectorLeaderName: sector?.leadingStockName ?? '',
      sectorLeaderChangePct: sector?.leadingStockChangePct,
      holdingSyncLabel: holdingSyncLabel,
      holdingSyncSummary: holdingSyncSummary,
      holdingSyncScore: holdingScore,
      overlapCount: overlapCount,
      holdingFocusCount: holdingCount,
      sectorLeaderCount: leaderCount,
      marketStale: stale,
    );
  }

  bool _isTrendUp(_MainlineMetrics metrics) {
    final maUp =
        metrics.ma20 != null &&
        metrics.ma60 != null &&
        metrics.ma20! >= metrics.ma60!;
    final momentumUp =
        (metrics.momentum20 ?? 0) > 0 || (metrics.momentum60 ?? 0) > 0;
    return maUp && momentumUp;
  }

  bool _isTrendBroken(_MainlineMetrics metrics) {
    final maBroken =
        metrics.ma20 != null &&
        metrics.ma60 != null &&
        metrics.ma20! < metrics.ma60!;
    final shortCooling = (metrics.fiveDayReturn ?? 0) < -4;
    final mediumCooling = (metrics.momentum20 ?? 0) < -3;
    return maBroken || shortCooling || mediumCooling;
  }

  bool _isMarketContextStrong(MainlineMarketInput? market) {
    final sector = market?.sectorSnapshot;
    if (sector == null) {
      return false;
    }
    final sectorStrong = (sector.changePct ?? 0) > 0;
    final leaderStrong = (sector.leadingStockChangePct ?? 0) > 0;
    final breadthOk = (sector.upCount ?? 0) >= (sector.downCount ?? 0);
    return sectorStrong || leaderStrong || breadthOk;
  }

  double _holdingSyncScore(MainlineMarketInput? market) {
    if (market == null) {
      return 0;
    }
    final holdingCodes = market.holdingFocusStocks
        .map((stock) => stock.code.trim())
        .where((code) => code.isNotEmpty)
        .toSet();
    final leaderCodes = market.sectorLeaderStocks
        .map((stock) => stock.code.trim())
        .where((code) => code.isNotEmpty)
        .toSet();
    final overlap = holdingCodes.intersection(leaderCodes).length;
    var score = 0.0;
    if (holdingCodes.isNotEmpty) {
      score += (overlap / holdingCodes.length).clamp(0, 1) * 60;
    }
    final quoteCodes = market.holdingQuotes
        .where((quote) => (quote.changePct ?? 0) > 0)
        .map((quote) => quote.code.trim())
        .where((code) => code.isNotEmpty)
        .toSet();
    if (holdingCodes.isNotEmpty) {
      score +=
          (quoteCodes.intersection(holdingCodes).length / holdingCodes.length)
              .clamp(0, 1) *
          30;
    }
    if (_isMarketContextStrong(market)) {
      score += 10;
    }
    return score.clamp(0, 100);
  }

  int _overlapCount(MainlineMarketInput? market) {
    if (market == null) {
      return 0;
    }
    final holdingCodes = market.holdingFocusStocks
        .map((stock) => stock.code.trim())
        .where((code) => code.isNotEmpty)
        .toSet();
    final leaderCodes = market.sectorLeaderStocks
        .map((stock) => stock.code.trim())
        .where((code) => code.isNotEmpty)
        .toSet();
    return holdingCodes.intersection(leaderCodes).length;
  }

  String _marketDateLabel(MainlineMarketInput? market) {
    final sectorQuoteTime = market?.sectorSnapshot?.quoteTime?.trim() ?? '';
    if (sectorQuoteTime.isNotEmpty) {
      return _quoteTimeLabel(sectorQuoteTime);
    }
    final quoteTime =
        market?.holdingQuotes
            .map((quote) => quote.quoteTime?.trim() ?? '')
            .firstWhere((value) => value.isNotEmpty, orElse: () => '') ??
        '';
    if (quoteTime.isNotEmpty) {
      return _quoteTimeLabel(quoteTime);
    }
    final updatedAt = market?.marketUpdatedAt;
    if (updatedAt != null) {
      return formatCnDate(updatedAt.toLocal());
    }
    return '未刷新';
  }

  String _quoteTimeLabel(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return '未刷新';
    }
    if (trimmed.length >= 8 && RegExp(r'^\d{8}').hasMatch(trimmed)) {
      return '${trimmed.substring(0, 4)}-${trimmed.substring(4, 6)}-${trimmed.substring(6, 8)}';
    }
    final epoch = int.tryParse(trimmed);
    if (epoch != null && trimmed.length >= 10) {
      return formatCnDate(
        DateTime.fromMillisecondsSinceEpoch(epoch * 1000).toLocal(),
      );
    }
    if (trimmed.length >= 10 &&
        RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(trimmed)) {
      return trimmed.substring(0, 10);
    }
    return trimmed;
  }

  bool _isMarketDateStale({
    required String? fundDate,
    required String marketDate,
    required DateTime? marketUpdatedAt,
  }) {
    final fund = DateTime.tryParse(fundDate ?? '');
    final market = DateTime.tryParse(marketDate);
    if (fund == null) {
      return false;
    }
    if (market != null) {
      return fund.difference(market).inDays.abs() >= 1;
    }
    if (marketUpdatedAt != null) {
      final local = DateTime(
        marketUpdatedAt.toLocal().year,
        marketUpdatedAt.toLocal().month,
        marketUpdatedAt.toLocal().day,
      );
      return fund.difference(local).inDays.abs() >= 1;
    }
    return false;
  }

  String _candidateSignal(MainlineFundSignalSnapshot snapshot) {
    switch (snapshot.marketState) {
      case MainlineMarketState.highPositionStrong:
        return '高位强势，不追高';
      case MainlineMarketState.trueOverheated:
        return '真过热，先防守';
      case MainlineMarketState.trendHolding:
        return '趋势仍在持有区';
      case MainlineMarketState.trendStarting:
        return '趋势重新启动';
      case MainlineMarketState.lowRepair:
        return '低位修复观察';
      case MainlineMarketState.watch:
      case MainlineMarketState.insufficient:
        break;
    }
    switch (snapshot.status) {
      case MainlineSignalStatus.oversold:
        return '超跌等待确认';
      case MainlineSignalStatus.overheated:
        return '短线拥挤';
      case MainlineSignalStatus.holding:
      case MainlineSignalStatus.starting:
        return '主线因子走强';
      case MainlineSignalStatus.safe:
        return '左侧区间回踩';
      case MainlineSignalStatus.watch:
        return '中性观察';
      case MainlineSignalStatus.insufficient:
        return '样本不足';
    }
  }

  String _candidateTagForSnapshot(MainlineFundSignalSnapshot snapshot) {
    switch (snapshot.marketState) {
      case MainlineMarketState.highPositionStrong:
        return '高位强势';
      case MainlineMarketState.trueOverheated:
        return '真过热';
      case MainlineMarketState.trendStarting:
        return '启动';
      case MainlineMarketState.trendHolding:
        return '持有';
      case MainlineMarketState.lowRepair:
        return '修复';
      case MainlineMarketState.watch:
        return '观察';
      case MainlineMarketState.insufficient:
        return '不足';
    }
  }

  String _toneForMarketState(MainlineMarketState state) {
    switch (state) {
      case MainlineMarketState.highPositionStrong:
        return 'warning';
      case MainlineMarketState.trueOverheated:
        return 'danger';
      case MainlineMarketState.trendStarting:
      case MainlineMarketState.trendHolding:
      case MainlineMarketState.lowRepair:
        return 'positive';
      case MainlineMarketState.watch:
      case MainlineMarketState.insufficient:
        return 'calm';
    }
  }

  String _toneForVolatility(double? volatility20) {
    if (volatility20 == null) {
      return 'calm';
    }
    if (volatility20 >= 6) {
      return 'warning';
    }
    return 'positive';
  }

  String _volatilityTitle(double? volatility20) {
    if (volatility20 == null) {
      return '波动不足';
    }
    if (volatility20 >= 6) {
      return '触发';
    }
    if (volatility20 >= 3) {
      return '正常';
    }
    return '平稳';
  }

  MainlineCandidateFund? _candidateFromSnapshot(
    MainlineFundSignalSnapshot snapshot,
  ) {
    if (snapshot.capability == MainlineDataCapability.basicOnly) {
      return null;
    }
    final score = _candidateScore(snapshot);
    return MainlineCandidateFund(
      code: snapshot.code,
      name: snapshot.name,
      tag: _candidateTagForSnapshot(snapshot),
      signal: _candidateSignal(snapshot),
      score: score,
      changePct: snapshot.latestChangePct,
      tone: _toneForMarketState(snapshot.marketState),
    );
  }

  int _candidateScore(MainlineFundSignalSnapshot snapshot) {
    var score = 50.0;
    final percentile = snapshot.percentile250;
    if (percentile != null) {
      score += (100 - percentile) * 0.32;
    }
    final momentum20 = snapshot.momentum20;
    if (momentum20 != null) {
      score += momentum20 * 0.8;
    }
    final momentum60 = snapshot.momentum60;
    if (momentum60 != null) {
      score += momentum60 * 0.35;
    }
    final volatility20 = snapshot.volatility20;
    if (volatility20 != null) {
      score -= volatility20 * 0.6;
    }
    final drawdown120 = snapshot.drawdown120;
    if (drawdown120 != null) {
      score -= drawdown120 * 0.45;
    }
    score += (snapshot.marketContext.holdingSyncScore ?? 0) * 0.18;
    final sectorChange = snapshot.marketContext.sectorChangePct;
    if (sectorChange != null) {
      score += (sectorChange * 1.6).clamp(-8, 8);
    }
    final leaderChange = snapshot.marketContext.sectorLeaderChangePct;
    if (leaderChange != null) {
      score += (leaderChange * 0.7).clamp(-6, 6);
    }
    switch (snapshot.status) {
      case MainlineSignalStatus.oversold:
        score += 5;
        break;
      case MainlineSignalStatus.overheated:
        score -= 12;
        break;
      case MainlineSignalStatus.holding:
        score += 10;
        break;
      case MainlineSignalStatus.starting:
        score += 8;
        break;
      case MainlineSignalStatus.safe:
        score += 6;
        break;
      case MainlineSignalStatus.watch:
        break;
      case MainlineSignalStatus.insufficient:
        score = 0;
        break;
    }
    return score.round().clamp(0, 100);
  }

  List<MainlineBacktestSummary> _buildBacktests(
    List<FundNavPoint> history,
    _MainlineThresholds thresholds,
  ) {
    final rightSide = _runBacktest(
      history,
      thresholds: thresholds,
      strategyName: '右侧 · 乘胜追击',
      stance: '趋势转强事件跟随',
      entryCondition: (state) => state.trendStartEvent,
      exitCondition: (state) {
        final maBroken =
            state.ma20 != null &&
            state.ma60 != null &&
            state.ma20! < state.ma60!;
        final momentumBroken =
            (state.momentum20 ?? 0) < thresholds.exitMomentum20Pct;
        final overheatCooling =
            state.overheatedSignal &&
            (state.fiveDayReturn ?? 0) <
                -thresholds.overheatCoolingFiveDayDropPct &&
            (state.momentum20 ?? 0) < 0;
        final trailingBroken =
            (state.drawdownFromEntryPeakPct ?? 0) > thresholds.trailingStopPct;
        return maBroken || momentumBroken || overheatCooling || trailingBroken;
      },
      minHoldingDays: thresholds.rightMinHoldingDays,
      cooldownDays: thresholds.rightCooldownDays,
    );
    final leftSide = _runBacktest(
      history,
      thresholds: thresholds,
      strategyName: '左侧 · 超跌修复',
      stance: '低位急跌后的修复试错',
      entryCondition: (state) =>
          state.oversoldSignal &&
          (state.percentile250 ?? 100) < thresholds.safePercentile,
      exitCondition: (state) {
        if (state.percentile250 != null && state.percentile250! >= 60) {
          return true;
        }
        if (state.entryNav == null || state.entryNav! <= 0) {
          return false;
        }
        final gainPct = (state.nav / state.entryNav! - 1) * 100;
        final panicFailed =
            (state.drawdownFromEntryPeakPct ?? 0) >
                thresholds.leftFailureStopPct &&
            (state.momentum20 ?? 0) < 0;
        return gainPct >= thresholds.leftProfitTakePct || panicFailed;
      },
      minHoldingDays: thresholds.leftMinHoldingDays,
      cooldownDays: thresholds.leftCooldownDays,
    );
    return <MainlineBacktestSummary>[rightSide, leftSide];
  }

  MainlineBacktestSummary _runBacktest(
    List<FundNavPoint> history, {
    required _MainlineThresholds thresholds,
    required String strategyName,
    required String stance,
    required bool Function(_MainlineStepState state) entryCondition,
    required bool Function(_MainlineStepState state) exitCondition,
    required int minHoldingDays,
    required int cooldownDays,
  }) {
    final states = _buildStates(history, thresholds);
    final records = <MainlineTradeRecord>[];
    _MainlineStepState? openTrade;
    int? lastExitIndex;

    for (var i = 0; i < states.length; i += 1) {
      final state = states[i];
      if (openTrade == null) {
        final cooledDown =
            lastExitIndex == null || i - lastExitIndex >= cooldownDays;
        if (cooledDown && entryCondition(state) && i + 1 < states.length) {
          final next = states[i + 1];
          openTrade = next.copyWith(
            entryDate: next.date,
            entryNav: next.nav,
            entryIndex: i + 1,
            entryPeakNav: next.nav,
          );
        }
        continue;
      }

      final entryPeak = math.max(
        openTrade.entryPeakNav ?? openTrade.nav,
        state.nav,
      );
      openTrade = openTrade.copyWith(entryPeakNav: entryPeak);
      final activeState = state.copyWith(
        entryDate: openTrade.entryDate,
        entryNav: openTrade.entryNav,
        entryIndex: openTrade.entryIndex,
        entryPeakNav: entryPeak,
      );
      final holdingDays = _daysBetween(
        openTrade.entryDate ?? openTrade.date,
        state.date,
      );
      if (holdingDays >= minHoldingDays &&
          exitCondition(activeState) &&
          i + 1 < states.length) {
        final exit = states[i + 1];
        records.add(
          _tradeFromState(
            strategyName: strategyName,
            entry: openTrade,
            exit: exit,
            open: false,
            costPct: thresholds.roundTripCostPct,
          ),
        );
        openTrade = null;
        lastExitIndex = i + 1;
      }
    }

    if (openTrade != null) {
      records.add(
        _tradeFromState(
          strategyName: strategyName,
          entry: openTrade,
          exit: states.last,
          open: true,
          costPct: thresholds.roundTripCostPct,
        ),
      );
    }

    final completed = records.where((record) => !record.open).toList();
    final openTrades = records.where((record) => record.open).length;
    final wins = completed.where((record) => record.returnPct > 0).length;
    final avgReturn = completed.isEmpty
        ? 0.0
        : completed.map((record) => record.returnPct).reduce((a, b) => a + b) /
              completed.length;
    final avgHoldingDays = completed.isEmpty
        ? 0
        : (completed
                      .map((record) => record.holdingDays)
                      .reduce((a, b) => a + b) /
                  completed.length)
              .round();
    final maxDrawdown = _equityCurveMaxDrawdown(records);
    return MainlineBacktestSummary(
      name: strategyName,
      stance: stance,
      trades: records.length,
      openTrades: openTrades,
      wins: wins,
      winRate: completed.isEmpty ? 0 : wins * 100 / completed.length,
      avgReturn: avgReturn,
      maxDrawdown: maxDrawdown,
      avgHoldingDays: avgHoldingDays,
      tone: records.isEmpty
          ? 'calm'
          : avgReturn >= 0
          ? 'positive'
          : 'warning',
      records: records,
    );
  }

  double _equityCurveMaxDrawdown(List<MainlineTradeRecord> records) {
    if (records.isEmpty) {
      return 0;
    }
    var equity = 1.0;
    var peak = 1.0;
    var worst = 0.0;
    for (final record in records) {
      equity *= 1 + record.returnPct / 100;
      if (equity > peak) {
        peak = equity;
      }
      if (peak <= 0) {
        continue;
      }
      final drawdown = (equity / peak - 1) * 100;
      if (drawdown < worst) {
        worst = drawdown;
      }
    }
    return worst;
  }

  MainlineTradeRecord _tradeFromState({
    required String strategyName,
    required _MainlineStepState entry,
    required _MainlineStepState exit,
    required bool open,
    required double costPct,
  }) {
    final returnPct = entry.entryNav == null || entry.entryNav! <= 0
        ? 0.0
        : (exit.nav / entry.entryNav! - 1) * 100 - costPct;
    return MainlineTradeRecord(
      strategyName: strategyName,
      status: open ? '持仓中' : '已完成',
      startDate: entry.entryDate ?? entry.date,
      endDate: open ? '至今' : exit.date,
      holdingDays: _daysBetween(entry.entryDate ?? entry.date, exit.date),
      returnPct: returnPct,
      open: open,
    );
  }

  List<_MainlineStepState> _buildStates(
    List<FundNavPoint> history,
    _MainlineThresholds thresholds,
  ) {
    final states = <_MainlineStepState>[];
    for (var i = 0; i < history.length; i += 1) {
      final subHistory = history.sublist(0, i + 1);
      final latestNav = history[i].unitNav;
      final window250 = _lastPoints(subHistory, 250);
      final window120 = _lastPoints(subHistory, 120);
      final window60 = _lastPoints(subHistory, 60);
      final window20 = _lastPoints(subHistory, 20);
      final window5 = _lastPoints(subHistory, 5);
      final percentile250 = _percentileRank(window250, latestNav);
      final ma20 = _average(window20);
      final ma60 = _average(window60);
      final momentum20 = _returnPct(window20);
      final momentum60 = _returnPct(window60);
      final fiveDayReturn = _returnPct(window5);
      final drawdown120 = _drawdownPct(window120);
      final oversoldSignal =
          (drawdown120 ?? 0) > thresholds.oversoldDrawdownPct &&
          (fiveDayReturn ?? 0) < -thresholds.oversoldFiveDayDropPct;
      final overheatedSignal =
          (percentile250 ?? 0) > thresholds.overheatedPercentile ||
          (momentum20 ?? 0) > thresholds.overheatedMomentum20Pct;
      final startingSignal =
          _isGoldenCross(subHistory) ||
          ((momentum20 ?? 0) > thresholds.startMomentum20Pct &&
              (momentum60 ?? 0) > thresholds.startMomentum60Pct);
      final previousStartingSignal = i == 0
          ? false
          : states[i - 1].startingSignal;
      final trendStartEvent = startingSignal && !previousStartingSignal;
      final safeSignal =
          (percentile250 ?? 100) < thresholds.safePercentile &&
          (drawdown120 ?? 0) < thresholds.oversoldDrawdownPct;
      states.add(
        _MainlineStepState(
          date: history[i].date,
          nav: latestNav,
          percentile250: percentile250,
          momentum20: momentum20,
          momentum60: momentum60,
          fiveDayReturn: fiveDayReturn,
          drawdown120: drawdown120,
          oversoldSignal: oversoldSignal,
          overheatedSignal: overheatedSignal,
          startingSignal: startingSignal,
          trendStartEvent: trendStartEvent,
          safeSignal: safeSignal,
          ma20: ma20,
          ma60: ma60,
        ),
      );
    }
    return states;
  }

  List<FundNavPoint> _sortedHistory(List<FundNavPoint> history) {
    final sorted = List<FundNavPoint>.from(history);
    sorted.sort((left, right) => left.date.compareTo(right.date));
    return sorted
        .where((point) => point.date.trim().isNotEmpty && point.unitNav > 0)
        .toList();
  }

  List<FundNavPoint> _lastPoints(List<FundNavPoint> points, int count) {
    if (points.length <= count) {
      return points;
    }
    return points.sublist(points.length - count);
  }

  _MainlineThresholds _thresholdsFor(
    List<FundNavPoint> history,
    String fundType,
  ) {
    final volatility20 = _volatilityPct(_lastPoints(history, 20)) ?? 1.2;
    final volatilityScale = (volatility20 / 1.2).clamp(0.75, 2.4);
    final type = fundType.toLowerCase();
    final conservative =
        type.contains('债') ||
        type.contains('货币') ||
        type.contains('短债') ||
        type.contains('同业存单');
    final highBeta =
        type.contains('qdii') ||
        type.contains('指数') ||
        type.contains('股票') ||
        type.contains('科技') ||
        type.contains('主题') ||
        type.contains('行业');
    final betaScale = conservative
        ? 0.55
        : highBeta
        ? 1.2
        : 1.0;
    final scale = (volatilityScale * betaScale).clamp(0.55, 2.8);
    final startMomentum20 = (3.8 * scale).clamp(2.0, 9.0).toDouble();
    final overheatedMomentum20 = (9.0 * scale).clamp(6.0, 18.0).toDouble();
    final oversoldDrawdown = (14.0 * scale).clamp(7.0, 30.0).toDouble();
    final oversoldFiveDayDrop = (3.2 * scale).clamp(1.4, 7.5).toDouble();
    final trailingStop = (8.0 * scale).clamp(4.0, 18.0).toDouble();
    return _MainlineThresholds(
      startMomentum20Pct: startMomentum20,
      startMomentum60Pct: conservative ? -0.4 : 0.0,
      overheatedMomentum20Pct: overheatedMomentum20,
      overheatedPercentile: conservative ? 78 : 86,
      oversoldDrawdownPct: oversoldDrawdown,
      oversoldFiveDayDropPct: oversoldFiveDayDrop,
      safePercentile: conservative ? 40 : 35,
      exitMomentum20Pct: conservative ? -1.2 : -2.5,
      overheatCoolingFiveDayDropPct: (2.5 * scale).clamp(1.2, 6.0).toDouble(),
      trailingStopPct: trailingStop,
      leftProfitTakePct: (9.0 * scale).clamp(5.0, 16.0).toDouble(),
      leftFailureStopPct: (7.0 * scale).clamp(3.5, 14.0).toDouble(),
      rightMinHoldingDays: conservative ? 14 : 20,
      leftMinHoldingDays: conservative ? 10 : 15,
      rightCooldownDays: conservative ? 12 : 20,
      leftCooldownDays: conservative ? 8 : 15,
      roundTripCostPct: conservative ? 0.15 : 0.8,
    );
  }

  double? _average(List<FundNavPoint> points) {
    if (points.isEmpty) {
      return null;
    }
    return points.map((point) => point.unitNav).reduce((a, b) => a + b) /
        points.length;
  }

  double? _returnPct(List<FundNavPoint> points) {
    if (points.length < 2 || points.first.unitNav <= 0) {
      return null;
    }
    return (points.last.unitNav / points.first.unitNav - 1) * 100;
  }

  double? _latestPointChangePct(List<FundNavPoint> points) {
    if (points.length < 2 || points[points.length - 2].unitNav <= 0) {
      return null;
    }
    final previous = points[points.length - 2].unitNav;
    final current = points.last.unitNav;
    return (current / previous - 1) * 100;
  }

  double? _volatilityPct(List<FundNavPoint> points) {
    if (points.length < 3) {
      return null;
    }
    final returns = <double>[];
    for (var i = 1; i < points.length; i += 1) {
      final previous = points[i - 1].unitNav;
      final current = points[i].unitNav;
      if (previous <= 0) {
        continue;
      }
      returns.add((current / previous - 1) * 100);
    }
    if (returns.isEmpty) {
      return null;
    }
    final mean = returns.reduce((a, b) => a + b) / returns.length;
    final variance =
        returns
            .map((value) => math.pow(value - mean, 2).toDouble())
            .reduce((a, b) => a + b) /
        returns.length;
    return math.sqrt(variance);
  }

  double? _drawdownPct(List<FundNavPoint> points) {
    if (points.isEmpty) {
      return null;
    }
    var peak = points.first.unitNav;
    var worst = 0.0;
    for (final point in points) {
      if (point.unitNav > peak) {
        peak = point.unitNav;
      }
      if (peak <= 0) {
        continue;
      }
      final drawdown = (peak - point.unitNav) / peak * 100;
      if (drawdown > worst) {
        worst = drawdown;
      }
    }
    return worst;
  }

  double? _percentileRank(List<FundNavPoint> points, double latestNav) {
    if (points.isEmpty) {
      return null;
    }
    final lower = points.where((point) => point.unitNav < latestNav).length;
    final equal = points.where((point) => point.unitNav == latestNav).length;
    return (lower + equal * 0.5) * 100 / points.length;
  }

  bool _isGoldenCross(List<FundNavPoint> history) {
    if (history.length < 61) {
      return false;
    }
    final previous20 = _average(
      history.sublist(history.length - 21, history.length - 1),
    );
    final previous60 = _average(
      history.sublist(history.length - 61, history.length - 1),
    );
    final current20 = _average(_lastPoints(history, 20));
    final current60 = _average(_lastPoints(history, 60));
    if (previous20 == null ||
        previous60 == null ||
        current20 == null ||
        current60 == null) {
      return false;
    }
    return previous20 <= previous60 && current20 > current60;
  }

  bool _hasRecentStart(
    List<FundNavPoint> history,
    _MainlineThresholds thresholds,
  ) {
    final recent = history.length <= 60
        ? history
        : history.sublist(history.length - 60);
    return _isGoldenCross(recent) ||
        ((_returnPct(_lastPoints(recent, 20)) ?? 0) >
                thresholds.startMomentum20Pct &&
            (_returnPct(_lastPoints(recent, 60)) ?? 0) >
                thresholds.startMomentum60Pct);
  }

  List<MainlineChartPoint> _chartPoints(List<FundNavPoint> history) {
    final points = <MainlineChartPoint>[];
    for (var i = 0; i < history.length; i += 1) {
      final nav = history[i].unitNav;
      final window = _lastPoints(history.sublist(0, i + 1), 20);
      final baseline = _average(window) ?? nav;
      final factor = baseline <= 0 ? nav : nav / baseline;
      points.add(
        MainlineChartPoint(date: history[i].date, nav: nav, factor: factor),
      );
    }
    return points;
  }

  int _daysBetween(String startDate, String endDate) {
    final start = DateTime.tryParse(startDate);
    final end = DateTime.tryParse(endDate);
    if (start == null || end == null) {
      return 0;
    }
    return end.difference(start).inDays.abs();
  }

  String _signedNumber(double? value, [int digits = 2]) {
    if (value == null) {
      return '--';
    }
    final text = value.toStringAsFixed(digits);
    return value >= 0 ? '+$text' : text;
  }
}

class _MainlineMetrics {
  const _MainlineMetrics({
    required this.latestNav,
    required this.percentile250,
    required this.momentum20,
    required this.momentum60,
    required this.volatility20,
    required this.drawdown120,
    required this.ma20,
    required this.ma60,
    required this.fiveDayReturn,
    required this.oversoldSignal,
    required this.overheatedSignal,
    required this.startingSignal,
    required this.safeSignal,
    required this.holdingSignal,
  });

  final double latestNav;
  final double? percentile250;
  final double? momentum20;
  final double? momentum60;
  final double? volatility20;
  final double? drawdown120;
  final double? ma20;
  final double? ma60;
  final double? fiveDayReturn;
  final bool oversoldSignal;
  final bool overheatedSignal;
  final bool startingSignal;
  final bool safeSignal;
  final bool holdingSignal;
}

class _MainlineStepState {
  const _MainlineStepState({
    required this.date,
    required this.nav,
    required this.percentile250,
    required this.momentum20,
    required this.momentum60,
    required this.fiveDayReturn,
    required this.drawdown120,
    required this.oversoldSignal,
    required this.overheatedSignal,
    required this.startingSignal,
    required this.trendStartEvent,
    required this.safeSignal,
    required this.ma20,
    required this.ma60,
    this.entryDate,
    this.entryNav,
    this.entryIndex,
    this.entryPeakNav,
  });

  final String date;
  final double nav;
  final double? percentile250;
  final double? momentum20;
  final double? momentum60;
  final double? fiveDayReturn;
  final double? drawdown120;
  final bool oversoldSignal;
  final bool overheatedSignal;
  final bool startingSignal;
  final bool trendStartEvent;
  final bool safeSignal;
  final double? ma20;
  final double? ma60;
  final String? entryDate;
  final double? entryNav;
  final int? entryIndex;
  final double? entryPeakNav;

  double? get drawdownFromEntryPeakPct {
    final peak = entryPeakNav;
    if (peak == null || peak <= 0) {
      return null;
    }
    return (peak - nav) / peak * 100;
  }

  _MainlineStepState copyWith({
    String? entryDate,
    double? entryNav,
    int? entryIndex,
    double? entryPeakNav,
    double? percentile250,
    double? momentum20,
    double? momentum60,
    double? fiveDayReturn,
    double? drawdown120,
    bool? oversoldSignal,
    bool? overheatedSignal,
    bool? startingSignal,
    bool? trendStartEvent,
    bool? safeSignal,
    double? ma20,
    double? ma60,
  }) {
    return _MainlineStepState(
      date: date,
      nav: nav,
      percentile250: percentile250 ?? this.percentile250,
      momentum20: momentum20 ?? this.momentum20,
      momentum60: momentum60 ?? this.momentum60,
      fiveDayReturn: fiveDayReturn ?? this.fiveDayReturn,
      drawdown120: drawdown120 ?? this.drawdown120,
      oversoldSignal: oversoldSignal ?? this.oversoldSignal,
      overheatedSignal: overheatedSignal ?? this.overheatedSignal,
      startingSignal: startingSignal ?? this.startingSignal,
      trendStartEvent: trendStartEvent ?? this.trendStartEvent,
      safeSignal: safeSignal ?? this.safeSignal,
      ma20: ma20 ?? this.ma20,
      ma60: ma60 ?? this.ma60,
      entryDate: entryDate ?? this.entryDate,
      entryNav: entryNav ?? this.entryNav,
      entryIndex: entryIndex ?? this.entryIndex,
      entryPeakNav: entryPeakNav ?? this.entryPeakNav,
    );
  }
}

class _MainlineThresholds {
  const _MainlineThresholds({
    required this.startMomentum20Pct,
    required this.startMomentum60Pct,
    required this.overheatedMomentum20Pct,
    required this.overheatedPercentile,
    required this.oversoldDrawdownPct,
    required this.oversoldFiveDayDropPct,
    required this.safePercentile,
    required this.exitMomentum20Pct,
    required this.overheatCoolingFiveDayDropPct,
    required this.trailingStopPct,
    required this.leftProfitTakePct,
    required this.leftFailureStopPct,
    required this.rightMinHoldingDays,
    required this.leftMinHoldingDays,
    required this.rightCooldownDays,
    required this.leftCooldownDays,
    required this.roundTripCostPct,
  });

  final double startMomentum20Pct;
  final double startMomentum60Pct;
  final double overheatedMomentum20Pct;
  final double overheatedPercentile;
  final double oversoldDrawdownPct;
  final double oversoldFiveDayDropPct;
  final double safePercentile;
  final double exitMomentum20Pct;
  final double overheatCoolingFiveDayDropPct;
  final double trailingStopPct;
  final double leftProfitTakePct;
  final double leftFailureStopPct;
  final int rightMinHoldingDays;
  final int leftMinHoldingDays;
  final int rightCooldownDays;
  final int leftCooldownDays;
  final double roundTripCostPct;
}
