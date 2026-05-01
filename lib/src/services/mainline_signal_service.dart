part of '../services.dart';

class MainlineSignalService {
  MainlineFundSignalSnapshot buildSnapshot(FundSnapshot snapshot) {
    return buildSnapshotFromHistory(snapshot);
  }

  @visibleForTesting
  MainlineFundSignalSnapshot buildSnapshotFromHistory(FundSnapshot snapshot) {
    final history = _sortedHistory(snapshot.navHistory);
    final latestPoint = history.isEmpty ? null : history.last;
    final latestNav = snapshot.latestNav ?? latestPoint?.unitNav;
    final latestNavDate = snapshot.latestNavDate ?? latestPoint?.date;
    final latestChangePct =
        snapshot.estimatedChangePct ?? snapshot.dailyReturn ?? _latestPointChangePct(history);
    final capability = _capabilityForCount(history.length);

    if (history.length < 2 || latestNav == null || latestNav <= 0) {
      return MainlineFundSignalSnapshot(
        code: snapshot.code,
        name: snapshot.name,
        fundType: snapshot.type,
        capability: MainlineDataCapability.basicOnly,
        status: MainlineSignalStatus.insufficient,
        conclusion: '数据不足，先仅展示基础净值。',
        rationale: '当前净值历史不足，无法计算完整的分位、动量和回测。',
        navPointCount: history.length,
        latestNav: latestNav,
        latestNavDate: latestNavDate,
        latestChangePct: latestChangePct,
        riskLabel: '数据不足',
        signalCards: const <MainlineSignalCard>[],
        backtests: const <MainlineBacktestSummary>[],
        trades: const <MainlineTradeRecord>[],
        chartPoints: _chartPoints(history),
      );
    }

    final metrics = _buildMetrics(history, latestNav);
    final status = _resolveStatus(metrics: metrics, capability: capability);
    final signalCards = _buildSignalCards(
      metrics,
      status,
      latestChangePct,
      capability,
    );
    final fullSignal = capability == MainlineDataCapability.full;
    final backtests = fullSignal ? _buildBacktests(history) : const <MainlineBacktestSummary>[];
    final trades = fullSignal
        ? backtests.expand((summary) => summary.records).toList()
        : const <MainlineTradeRecord>[];

    return MainlineFundSignalSnapshot(
      code: snapshot.code,
      name: snapshot.name,
      fundType: snapshot.type,
      capability: capability,
      status: status,
      conclusion: _conclusionForStatus(status, capability),
      rationale: _rationaleForStatus(metrics, status),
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
      riskLabel: _riskLabel(metrics, status),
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
    return _buildBacktests(history);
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

  _MainlineMetrics _buildMetrics(List<FundNavPoint> history, double latestNav) {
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

    final oversoldSignal = (drawdown120 ?? 0) > 18 && (fiveDayReturn ?? 0) < -4;
    final overheatedSignal = (percentile250 ?? 0) > 82 || (momentum20 ?? 0) > 12;
    final startingSignal = goldenCross || ((momentum20 ?? 0) > 5 && (momentum60 ?? 0) > 0);
    final safeSignal = (percentile250 ?? 100) < 35 && (drawdown120 ?? 0) < 18;
    final holdingSignal = _hasRecentStart(history) &&
        !overheatedSignal &&
        !oversoldSignal &&
        !(ma20 != null && ma60 != null && ma20 < ma60);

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
  }) {
    if (capability == MainlineDataCapability.basicOnly) {
      return MainlineSignalStatus.insufficient;
    }
    if (metrics.oversoldSignal) {
      return MainlineSignalStatus.oversold;
    }
    if (metrics.overheatedSignal) {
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

  List<MainlineSignalCard> _buildSignalCards(
    _MainlineMetrics metrics,
    MainlineSignalStatus status,
    double? latestChangePct,
    MainlineDataCapability capability,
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
        title: mainlineSignalStatusLabel(status),
        caption: _statusCaption(status),
        tone: _toneForStatus(status),
        score: metrics.percentile250,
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
        tone: latestChangePct == null || latestChangePct >= 0 ? 'positive' : 'warning',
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
            ? '过热'
            : metrics.safeSignal
            ? '低位/安全'
            : '观察',
        caption: metrics.drawdown120 == null
            ? '缺少回撤样本'
            : '120日回撤 ${_signedNumber(metrics.drawdown120)}%',
        tone: metrics.oversoldSignal
            ? 'danger'
            : metrics.overheatedSignal
            ? 'warning'
            : metrics.safeSignal
            ? 'positive'
            : 'calm',
        score: metrics.drawdown120,
      ),
    ];
  }

  String _statusCaption(MainlineSignalStatus status) {
    switch (status) {
      case MainlineSignalStatus.oversold:
        return '回撤和短线跌幅都进入防守区';
      case MainlineSignalStatus.overheated:
        return '分位或短线涨幅已偏高';
      case MainlineSignalStatus.holding:
        return '已进入启动后的持有区';
      case MainlineSignalStatus.starting:
        return '均线或动量重新转强';
      case MainlineSignalStatus.safe:
        return '分位低且回撤温和';
      case MainlineSignalStatus.watch:
        return '暂未形成明确方向';
      case MainlineSignalStatus.insufficient:
        return '样本不足，先看基础净值';
    }
  }

  String _conclusionForStatus(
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
    switch (status) {
      case MainlineSignalStatus.oversold:
        return '当前处于超跌区，适合防守观察，左侧策略可等待确认。';
      case MainlineSignalStatus.overheated:
        return '当前已偏热，右侧策略宜减仓，避免追高。';
      case MainlineSignalStatus.holding:
        return '当前仍处于持有区，趋势未破坏，可继续跟踪。';
      case MainlineSignalStatus.starting:
        return '当前出现启动迹象，可小仓验证趋势。';
      case MainlineSignalStatus.safe:
        return '当前位于低位安全区，适合等待或分批观察。';
      case MainlineSignalStatus.watch:
        return '当前信号中性，暂以观察为主。';
      case MainlineSignalStatus.insufficient:
        return '数据不足，先仅展示基础净值。';
    }
  }

  String _rationaleForStatus(_MainlineMetrics metrics, MainlineSignalStatus status) {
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
      parts.add('MA20 ${_signedNumber(metrics.ma20)} / MA60 ${_signedNumber(metrics.ma60)}');
    }
    final suffix = parts.isEmpty ? '' : '，${parts.join('，')}';
    return '${mainlineSignalStatusLabel(status)}信号已按预设优先级裁决$suffix。';
  }

  String _riskLabel(_MainlineMetrics metrics, MainlineSignalStatus status) {
    if (status == MainlineSignalStatus.oversold) {
      return '偏高';
    }
    if (status == MainlineSignalStatus.overheated) {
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

  String _candidateSignal(MainlineFundSignalSnapshot snapshot) {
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

  String _candidateTag(MainlineSignalStatus status) {
    switch (status) {
      case MainlineSignalStatus.oversold:
        return '超跌';
      case MainlineSignalStatus.overheated:
        return '过热';
      case MainlineSignalStatus.holding:
      case MainlineSignalStatus.starting:
        return '启动';
      case MainlineSignalStatus.safe:
        return '安全';
      case MainlineSignalStatus.watch:
        return '观察';
      case MainlineSignalStatus.insufficient:
        return '不足';
    }
  }

  String _toneForStatus(MainlineSignalStatus status) {
    switch (status) {
      case MainlineSignalStatus.oversold:
        return 'danger';
      case MainlineSignalStatus.overheated:
        return 'warning';
      case MainlineSignalStatus.holding:
      case MainlineSignalStatus.starting:
      case MainlineSignalStatus.safe:
        return 'positive';
      case MainlineSignalStatus.watch:
      case MainlineSignalStatus.insufficient:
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

  MainlineCandidateFund? _candidateFromSnapshot(MainlineFundSignalSnapshot snapshot) {
    if (snapshot.capability == MainlineDataCapability.basicOnly) {
      return null;
    }
    final score = _candidateScore(snapshot);
    return MainlineCandidateFund(
      code: snapshot.code,
      name: snapshot.name,
      tag: _candidateTag(snapshot.status),
      signal: _candidateSignal(snapshot),
      score: score,
      changePct: snapshot.latestChangePct,
      tone: _toneForStatus(snapshot.status),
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

  List<MainlineBacktestSummary> _buildBacktests(List<FundNavPoint> history) {
    final rightSide = _runBacktest(
      history,
      strategyName: '右侧 · 乘胜追击',
      stance: '趋势确认后跟随',
      entryCondition: (state) => state.startingSignal,
      exitCondition: (state) =>
          state.overheatedSignal || (state.ma20 != null && state.ma60 != null && state.ma20! < state.ma60!),
    );
    final leftSide = _runBacktest(
      history,
      strategyName: '左侧 · 低估埋伏',
      stance: '超跌区间分批试水',
      entryCondition: (state) => state.oversoldSignal && (state.percentile250 ?? 100) < 35,
      exitCondition: (state) {
        if (state.percentile250 != null && state.percentile250! >= 60) {
          return true;
        }
        if (state.entryNav == null || state.entryNav! <= 0) {
          return false;
        }
        final gainPct = (state.nav / state.entryNav! - 1) * 100;
        return gainPct >= 12;
      },
    );
    return <MainlineBacktestSummary>[rightSide, leftSide];
  }

  MainlineBacktestSummary _runBacktest(
    List<FundNavPoint> history, {
    required String strategyName,
    required String stance,
    required bool Function(_MainlineStepState state) entryCondition,
    required bool Function(_MainlineStepState state) exitCondition,
  }) {
    final states = _buildStates(history);
    final records = <MainlineTradeRecord>[];
    _MainlineStepState? openTrade;

    for (var i = 0; i < states.length; i += 1) {
      final state = states[i];
      if (openTrade == null) {
        if (entryCondition(state) && i + 1 < states.length) {
          final next = states[i + 1];
          openTrade = next.copyWith(
            entryDate: next.date,
            entryNav: next.nav,
          );
        }
        continue;
      }

      final activeState = openTrade.copyWith(
        latestNav: state.nav,
        percentile250: state.percentile250,
        momentum20: state.momentum20,
        momentum60: state.momentum60,
        ma20: state.ma20,
        ma60: state.ma60,
        oversoldSignal: state.oversoldSignal,
        overheatedSignal: state.overheatedSignal,
        startingSignal: state.startingSignal,
        safeSignal: state.safeSignal,
      );
      if (exitCondition(activeState) && i + 1 < states.length) {
        final exit = states[i + 1];
        records.add(
          _tradeFromState(
            strategyName: strategyName,
            entry: openTrade,
            exit: exit,
            open: false,
          ),
        );
        openTrade = null;
      }
    }

    if (openTrade != null) {
      records.add(
        _tradeFromState(
          strategyName: strategyName,
          entry: openTrade,
          exit: states.last,
          open: true,
        ),
      );
    }

    final completed = records.where((record) => !record.open).toList();
    final wins = completed.where((record) => record.returnPct > 0).length;
    final avgReturn = completed.isEmpty
        ? 0.0
        : completed.map((record) => record.returnPct).reduce((a, b) => a + b) /
            completed.length;
    final avgHoldingDays = completed.isEmpty
        ? 0
        : (completed.map((record) => record.holdingDays).reduce((a, b) => a + b) /
                completed.length)
            .round();
    var maxDrawdown = 0.0;
    for (final record in completed) {
      if (record.returnPct < maxDrawdown) {
        maxDrawdown = record.returnPct;
      }
    }
    return MainlineBacktestSummary(
      name: strategyName,
      stance: stance,
      trades: records.length,
      wins: wins,
      winRate: records.isEmpty ? 0 : wins * 100 / records.length,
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

  MainlineTradeRecord _tradeFromState({
    required String strategyName,
    required _MainlineStepState entry,
    required _MainlineStepState exit,
    required bool open,
  }) {
    final returnPct = entry.entryNav == null || entry.entryNav! <= 0
        ? 0.0
        : (exit.nav / entry.entryNav! - 1) * 100;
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

  List<_MainlineStepState> _buildStates(List<FundNavPoint> history) {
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
      final drawdown120 = _drawdownPct(window120);
      final oversoldSignal = (drawdown120 ?? 0) > 18 && (_returnPct(window5) ?? 0) < -4;
      final overheatedSignal = (percentile250 ?? 0) > 82 || (momentum20 ?? 0) > 12;
      final startingSignal = _isGoldenCross(subHistory) ||
          ((momentum20 ?? 0) > 5 && (momentum60 ?? 0) > 0);
      final safeSignal = (percentile250 ?? 100) < 35 && (drawdown120 ?? 0) < 18;
      states.add(
        _MainlineStepState(
          date: history[i].date,
          nav: latestNav,
          percentile250: percentile250,
          momentum20: momentum20,
          momentum60: momentum60,
          oversoldSignal: oversoldSignal,
          overheatedSignal: overheatedSignal,
          startingSignal: startingSignal,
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

  double? _average(List<FundNavPoint> points) {
    if (points.isEmpty) {
      return null;
    }
    return points.map((point) => point.unitNav).reduce((a, b) => a + b) / points.length;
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
    final variance = returns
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
    final previous20 = _average(history.sublist(history.length - 21, history.length - 1));
    final previous60 = _average(history.sublist(history.length - 61, history.length - 1));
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

  bool _hasRecentStart(List<FundNavPoint> history) {
    final recent = history.length <= 60 ? history : history.sublist(history.length - 60);
    return _isGoldenCross(recent) ||
        ((_returnPct(_lastPoints(recent, 20)) ?? 0) > 5 &&
            (_returnPct(_lastPoints(recent, 60)) ?? 0) > 0);
  }

  List<MainlineChartPoint> _chartPoints(List<FundNavPoint> history) {
    final points = <MainlineChartPoint>[];
    for (var i = 0; i < history.length; i += 1) {
      final nav = history[i].unitNav;
      final window = _lastPoints(history.sublist(0, i + 1), 20);
      final baseline = _average(window) ?? nav;
      final factor = baseline <= 0 ? nav : nav / baseline;
      points.add(
        MainlineChartPoint(
          date: history[i].date,
          nav: nav,
          factor: factor,
        ),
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
    required this.oversoldSignal,
    required this.overheatedSignal,
    required this.startingSignal,
    required this.safeSignal,
    required this.ma20,
    required this.ma60,
    this.entryDate,
    this.entryNav,
    this.latestNav,
  });

  final String date;
  final double nav;
  final double? percentile250;
  final double? momentum20;
  final double? momentum60;
  final bool oversoldSignal;
  final bool overheatedSignal;
  final bool startingSignal;
  final bool safeSignal;
  final double? ma20;
  final double? ma60;
  final String? entryDate;
  final double? entryNav;
  final double? latestNav;

  _MainlineStepState copyWith({
    String? entryDate,
    double? entryNav,
    double? latestNav,
    double? percentile250,
    double? momentum20,
    double? momentum60,
    bool? oversoldSignal,
    bool? overheatedSignal,
    bool? startingSignal,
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
      oversoldSignal: oversoldSignal ?? this.oversoldSignal,
      overheatedSignal: overheatedSignal ?? this.overheatedSignal,
      startingSignal: startingSignal ?? this.startingSignal,
      safeSignal: safeSignal ?? this.safeSignal,
      ma20: ma20 ?? this.ma20,
      ma60: ma60 ?? this.ma60,
      entryDate: entryDate ?? this.entryDate,
      entryNav: entryNav ?? this.entryNav,
      latestNav: latestNav ?? this.latestNav,
    );
  }
}
