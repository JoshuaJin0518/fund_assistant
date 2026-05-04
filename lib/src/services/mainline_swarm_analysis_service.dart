part of '../services.dart';

class MainlineSwarmAnalysisService {
  MainlineSwarmAnalysis buildAnalysis({
    required MainlineFundSignalSnapshot snapshot,
    required FundSnapshot fundSnapshot,
    required MainlineSwarmMode mode,
    EtfFlowSnapshotSummary? etfFlowSummary,
  }) {
    final baseScores = _buildFactorScores(
      snapshot: snapshot,
      etfFlowSummary: etfFlowSummary,
    );
    final optimizedWeights = _optimizedWeightsFor(
      fundSnapshot: fundSnapshot,
      snapshot: snapshot,
    );
    final votes = _buildVotes(baseScores, snapshot);
    final weightedScore = _weightedScore(baseScores, optimizedWeights);
    final voteScore = _average(votes.map((vote) => vote.score));

    final totalScore = switch (mode) {
      MainlineSwarmMode.weightOptimization => weightedScore,
      MainlineSwarmMode.agentVoting => voteScore,
      MainlineSwarmMode.hybrid => weightedScore * 0.62 + voteScore * 0.38,
    };
    final disagreement = (weightedScore - voteScore).abs();
    final factors = baseScores.map((factor) {
      return factor.copyWith(
        weight: mode == MainlineSwarmMode.agentVoting
            ? 1 / mainlineFactorAxisOrder.length
            : optimizedWeights[factor.axis] ?? factor.weight,
      );
    }).toList();
    final conclusion = _conclusionFor(
      totalScore,
      snapshot: snapshot,
      votes: votes,
      disagreement: disagreement,
      mode: mode,
    );
    final confidence = _confidenceFor(
      snapshot: snapshot,
      baseScores: baseScores,
      etfFlowSummary: etfFlowSummary,
      disagreement: disagreement,
      mode: mode,
    );
    return MainlineSwarmAnalysis(
      mode: mode,
      generatedAtIso: DateTime.now().toIso8601String(),
      totalScore: totalScore.clamp(0, 100).toDouble(),
      conclusion: conclusion,
      actionBias: _actionBiasFor(conclusion, totalScore, snapshot),
      positionBias: _positionBiasFor(conclusion, snapshot),
      triggerCondition: _triggerConditionFor(conclusion, snapshot),
      maxRisk: _maxRiskFor(snapshot, baseScores),
      evidenceChain: _evidenceChainFor(snapshot, baseScores, etfFlowSummary),
      confidence: confidence,
      factors: factors,
      votes: votes,
      sourceStatuses: _sourceStatusesFor(
        snapshot,
        fundSnapshot,
        etfFlowSummary,
      ),
    );
  }

  MainlineSwarmAnalysis mergeAiExplanation({
    required MainlineSwarmAnalysis base,
    required MainlineSwarmAnalysis ai,
  }) {
    return base.copyWith(
      engine: 'AI增强蜂群',
      conclusion: _validConclusion(ai.conclusion) ? ai.conclusion : null,
      actionBias: _nonEmpty(ai.actionBias) ? ai.actionBias : null,
      positionBias: _nonEmpty(ai.positionBias) ? ai.positionBias : null,
      triggerCondition: _nonEmpty(ai.triggerCondition)
          ? ai.triggerCondition
          : null,
      maxRisk: _nonEmpty(ai.maxRisk) ? ai.maxRisk : null,
      evidenceChain: _nonEmpty(ai.evidenceChain) ? ai.evidenceChain : null,
      confidence: ai.confidence.clamp(0, 1).toDouble(),
      deepAnalysis: _nonEmpty(ai.deepAnalysis) ? ai.deepAnalysis : null,
      factorInteraction: _nonEmpty(ai.factorInteraction)
          ? ai.factorInteraction
          : null,
      trendJudgment: _nonEmpty(ai.trendJudgment) ? ai.trendJudgment : null,
      votes: ai.votes.isEmpty ? null : ai.votes,
      sourceStatuses: _mergeModelSourceStatus(base.sourceStatuses),
    );
  }

  List<MainlineFactorScore> _buildFactorScores({
    required MainlineFundSignalSnapshot snapshot,
    required EtfFlowSnapshotSummary? etfFlowSummary,
  }) {
    final trend = _trendScore(snapshot);
    final momentum = _momentumScore(snapshot);
    final price = _pricePositionScore(snapshot);
    final risk = _riskDefenseScore(snapshot);
    final holding = _holdingResonanceScore(snapshot);
    final capital = _capitalHeatScore(snapshot, etfFlowSummary);
    final baseWeight = 1 / mainlineFactorAxisOrder.length;
    return <MainlineFactorScore>[
      MainlineFactorScore(
        axis: MainlineFactorAxis.trend,
        score: trend,
        weight: baseWeight,
        evidence: snapshot.conclusion,
      ),
      MainlineFactorScore(
        axis: MainlineFactorAxis.momentum,
        score: momentum,
        weight: baseWeight,
        evidence:
            '20日动量 ${_signedNumber(snapshot.momentum20)}%，60日动量 ${_signedNumber(snapshot.momentum60)}%。',
      ),
      MainlineFactorScore(
        axis: MainlineFactorAxis.pricePosition,
        score: price,
        weight: baseWeight,
        evidence:
            '250日分位 ${_numberText(snapshot.percentile250)}，回撤 ${_signedNumber(snapshot.drawdown120)}%。',
      ),
      MainlineFactorScore(
        axis: MainlineFactorAxis.riskDefense,
        score: risk,
        weight: baseWeight,
        evidence:
            '风险状态 ${snapshot.riskLabel}，波动 ${_signedNumber(snapshot.volatility20)}%。',
      ),
      MainlineFactorScore(
        axis: MainlineFactorAxis.holdingResonance,
        score: holding,
        weight: baseWeight,
        evidence: _holdingEvidence(snapshot),
      ),
      MainlineFactorScore(
        axis: MainlineFactorAxis.capitalHeat,
        score: capital,
        weight: baseWeight,
        evidence: _capitalEvidence(snapshot, etfFlowSummary),
      ),
    ];
  }

  Map<MainlineFactorAxis, double> _optimizedWeightsFor({
    required FundSnapshot fundSnapshot,
    required MainlineFundSignalSnapshot snapshot,
  }) {
    final defaults = _defaultWeightsFor(fundSnapshot.type);
    final history = _sortedHistory(fundSnapshot.navHistory);
    if (history.length < 120) {
      return defaults;
    }
    final recentReturn = _returnPct(_lastPoints(history, 60)) ?? 0;
    final recentVol = _volatilityPct(_lastPoints(history, 60)) ?? 1.2;
    final drawdown =
        snapshot.drawdown120 ?? _drawdownPct(_lastPoints(history, 120)) ?? 0;
    final trendFriendly = recentReturn > 6 && drawdown < 18;
    final riskHeavy = drawdown > 20 || recentVol > 3.2;
    final candidates = <Map<MainlineFactorAxis, double>>[
      defaults,
      const <MainlineFactorAxis, double>{
        MainlineFactorAxis.trend: 0.25,
        MainlineFactorAxis.momentum: 0.22,
        MainlineFactorAxis.pricePosition: 0.14,
        MainlineFactorAxis.riskDefense: 0.16,
        MainlineFactorAxis.holdingResonance: 0.13,
        MainlineFactorAxis.capitalHeat: 0.10,
      },
      const <MainlineFactorAxis, double>{
        MainlineFactorAxis.trend: 0.16,
        MainlineFactorAxis.momentum: 0.14,
        MainlineFactorAxis.pricePosition: 0.20,
        MainlineFactorAxis.riskDefense: 0.26,
        MainlineFactorAxis.holdingResonance: 0.12,
        MainlineFactorAxis.capitalHeat: 0.12,
      },
      const <MainlineFactorAxis, double>{
        MainlineFactorAxis.trend: 0.18,
        MainlineFactorAxis.momentum: 0.16,
        MainlineFactorAxis.pricePosition: 0.14,
        MainlineFactorAxis.riskDefense: 0.16,
        MainlineFactorAxis.holdingResonance: 0.18,
        MainlineFactorAxis.capitalHeat: 0.18,
      },
    ];
    double utility(Map<MainlineFactorAxis, double> weights) {
      var score = 0.0;
      score += (trendFriendly ? weights[MainlineFactorAxis.trend]! : 0) * 28;
      score += (trendFriendly ? weights[MainlineFactorAxis.momentum]! : 0) * 22;
      score += (riskHeavy ? weights[MainlineFactorAxis.riskDefense]! : 0) * 34;
      score +=
          (riskHeavy ? weights[MainlineFactorAxis.pricePosition]! : 0) * 18;
      score +=
          ((snapshot.marketContext.holdingSyncScore ?? 0) / 100) *
          weights[MainlineFactorAxis.holdingResonance]! *
          18;
      score +=
          ((snapshot.marketContext.sectorChangePct ?? 0).clamp(-6, 6) + 6) /
          12 *
          weights[MainlineFactorAxis.capitalHeat]! *
          16;
      score += (recentReturn / math.max(recentVol, 0.8)).clamp(-8, 12);
      score -=
          math.max(0, drawdown - 24) * weights[MainlineFactorAxis.momentum]!;
      return score;
    }

    candidates.sort((left, right) => utility(right).compareTo(utility(left)));
    return _normalizeWeights(candidates.first);
  }

  Map<MainlineFactorAxis, double> _defaultWeightsFor(String fundType) {
    final type = fundType.toLowerCase();
    if (type.contains('债') || type.contains('货币') || type.contains('短债')) {
      return const <MainlineFactorAxis, double>{
        MainlineFactorAxis.trend: 0.14,
        MainlineFactorAxis.momentum: 0.10,
        MainlineFactorAxis.pricePosition: 0.18,
        MainlineFactorAxis.riskDefense: 0.34,
        MainlineFactorAxis.holdingResonance: 0.12,
        MainlineFactorAxis.capitalHeat: 0.12,
      };
    }
    if (type.contains('qdii') || type.contains('指数') || type.contains('股票')) {
      return const <MainlineFactorAxis, double>{
        MainlineFactorAxis.trend: 0.24,
        MainlineFactorAxis.momentum: 0.20,
        MainlineFactorAxis.pricePosition: 0.14,
        MainlineFactorAxis.riskDefense: 0.16,
        MainlineFactorAxis.holdingResonance: 0.12,
        MainlineFactorAxis.capitalHeat: 0.14,
      };
    }
    return const <MainlineFactorAxis, double>{
      MainlineFactorAxis.trend: 0.22,
      MainlineFactorAxis.momentum: 0.18,
      MainlineFactorAxis.pricePosition: 0.16,
      MainlineFactorAxis.riskDefense: 0.18,
      MainlineFactorAxis.holdingResonance: 0.13,
      MainlineFactorAxis.capitalHeat: 0.13,
    };
  }

  Map<MainlineFactorAxis, double> _normalizeWeights(
    Map<MainlineFactorAxis, double> weights,
  ) {
    final total = weights.values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0) {
      return _defaultWeightsFor('');
    }
    return <MainlineFactorAxis, double>{
      for (final axis in mainlineFactorAxisOrder)
        axis: (weights[axis] ?? 0) / total,
    };
  }

  List<MainlineAgentVote> _buildVotes(
    List<MainlineFactorScore> factors,
    MainlineFundSignalSnapshot snapshot,
  ) {
    MainlineFactorScore factor(MainlineFactorAxis axis) {
      return factors.firstWhere((item) => item.axis == axis);
    }

    final trend = factor(MainlineFactorAxis.trend);
    final momentum = factor(MainlineFactorAxis.momentum);
    final price = factor(MainlineFactorAxis.pricePosition);
    final risk = factor(MainlineFactorAxis.riskDefense);
    final holding = factor(MainlineFactorAxis.holdingResonance);
    final capital = factor(MainlineFactorAxis.capitalHeat);
    final actionScore = _average(<double>[
      trend.score,
      momentum.score,
      price.score,
      risk.score,
      holding.score,
      capital.score,
    ]);
    return <MainlineAgentVote>[
      MainlineAgentVote(
        role: '趋势观察员',
        stance: _stanceForScore(trend.score),
        score: trend.score,
        reason: trend.evidence,
      ),
      MainlineAgentVote(
        role: '动量观察员',
        stance: _stanceForScore(momentum.score),
        score: momentum.score,
        reason: momentum.evidence,
      ),
      MainlineAgentVote(
        role: '位置观察员',
        stance: _stanceForScore(price.score),
        score: price.score,
        reason: price.evidence,
      ),
      MainlineAgentVote(
        role: '风险观察员',
        stance: _stanceForScore(risk.score),
        score: risk.score,
        reason: risk.evidence,
      ),
      MainlineAgentVote(
        role: '持仓观察员',
        stance: _stanceForScore(holding.score),
        score: holding.score,
        reason: holding.evidence,
      ),
      MainlineAgentVote(
        role: '资金观察员',
        stance: _stanceForScore(capital.score),
        score: capital.score,
        reason: capital.evidence,
      ),
      MainlineAgentVote(
        role: '行动裁决员',
        stance: snapshot.marketState == MainlineMarketState.trueOverheated
            ? '偏谨慎'
            : _stanceForScore(actionScore),
        score: snapshot.marketState == MainlineMarketState.trueOverheated
            ? math.min(actionScore, 48)
            : actionScore,
        reason: '综合六维因子后裁决行动级别。${snapshot.rationale}',
      ),
    ];
  }

  double _weightedScore(
    List<MainlineFactorScore> scores,
    Map<MainlineFactorAxis, double> weights,
  ) {
    return scores.fold<double>(0, (sum, factor) {
      return sum + factor.score * (weights[factor.axis] ?? factor.weight);
    });
  }

  double _trendScore(MainlineFundSignalSnapshot snapshot) {
    final stateScore = switch (snapshot.marketState) {
      MainlineMarketState.highPositionStrong => 78.0,
      MainlineMarketState.trendHolding => 74.0,
      MainlineMarketState.trendStarting => 70.0,
      MainlineMarketState.lowRepair => 56.0,
      MainlineMarketState.watch => 48.0,
      MainlineMarketState.trueOverheated => 38.0,
      MainlineMarketState.insufficient => 35.0,
    };
    final cardScore = snapshot.signalCards
        .where((card) => card.label == '主线基因')
        .map((card) => card.score)
        .whereType<double>()
        .fold<double?>(null, (_, score) => score);
    return ((cardScore ?? stateScore) * 0.65 + stateScore * 0.35)
        .clamp(0, 100)
        .toDouble();
  }

  double _momentumScore(MainlineFundSignalSnapshot snapshot) {
    final momentum20 = snapshot.momentum20 ?? snapshot.latestChangePct ?? 0;
    final momentum60 = snapshot.momentum60 ?? momentum20;
    final maBoost =
        snapshot.ma20 != null && snapshot.ma60 != null && snapshot.ma60! > 0
        ? ((snapshot.ma20! / snapshot.ma60! - 1) * 100 * 3).clamp(-15, 18)
        : 0.0;
    return (50 + momentum20 * 2.2 + momentum60 * 0.7 + maBoost)
        .clamp(0, 100)
        .toDouble();
  }

  double _pricePositionScore(MainlineFundSignalSnapshot snapshot) {
    final percentile = snapshot.percentile250;
    if (percentile == null) {
      return snapshot.capability == MainlineDataCapability.basicOnly ? 40 : 52;
    }
    final score = percentile <= 45
        ? 62 + (45 - percentile) * 0.28
        : percentile <= 78
        ? 62 - (percentile - 45) * 0.22
        : 54 - (percentile - 78) * 1.25;
    final highPositionTrendBonus =
        snapshot.marketState == MainlineMarketState.highPositionStrong ? 10 : 0;
    return (score + highPositionTrendBonus).clamp(0, 100).toDouble();
  }

  double _riskDefenseScore(MainlineFundSignalSnapshot snapshot) {
    var score = 50.0;
    score -= ((snapshot.volatility20 ?? 1.2) * 3.5).clamp(0, 24);
    score -= ((snapshot.drawdown120 ?? 8) * 1.0).clamp(0, 32);
    if (snapshot.marketState == MainlineMarketState.trueOverheated) {
      score -= 22;
    }
    if (snapshot.status == MainlineSignalStatus.oversold) {
      score -= 10;
    }
    if (snapshot.marketState == MainlineMarketState.trendHolding ||
        snapshot.marketState == MainlineMarketState.lowRepair) {
      score += 8;
    }
    return score.clamp(0, 100).toDouble();
  }

  double _holdingResonanceScore(MainlineFundSignalSnapshot snapshot) {
    final context = snapshot.marketContext;
    final sync = context.holdingSyncScore;
    if (sync != null) {
      return sync.clamp(0, 100).toDouble();
    }
    if (context.overlapCount > 0) {
      return (58 + context.overlapCount * 10).clamp(0, 82).toDouble();
    }
    if (context.holdingFocusCount > 0 && context.sectorLeaderCount > 0) {
      return 52;
    }
    return 45;
  }

  double _capitalHeatScore(
    MainlineFundSignalSnapshot snapshot,
    EtfFlowSnapshotSummary? etfFlowSummary,
  ) {
    final context = snapshot.marketContext;
    var score = 50.0;
    final sectorChange = context.sectorChangePct;
    if (sectorChange != null) {
      score += (sectorChange * 4.2).clamp(-24, 26);
    }
    final leaderChange = context.sectorLeaderChangePct;
    if (leaderChange != null) {
      score += (leaderChange * 1.6).clamp(-18, 18);
    }
    final etfSignal = _matchedEtfSignal(context, etfFlowSummary);
    if (etfSignal != null) {
      final share = etfSignal.shareChangePct5d;
      final flow = etfSignal.mainNetFlowYuan;
      if (share != null) {
        score += (share * 10).clamp(-18, 18);
      }
      score += (flow / 1000000000).clamp(-15, 15);
      score += (etfSignal.score - 50) * 0.16;
    }
    if (context.marketStale) {
      score -= 8;
    }
    return score.clamp(0, 100).toDouble();
  }

  EtfTopicSignal? _matchedEtfSignal(
    MainlineMarketContext context,
    EtfFlowSnapshotSummary? summary,
  ) {
    if (summary == null) {
      return null;
    }
    final sectorName = context.sectorName.trim();
    if (sectorName.isEmpty) {
      return null;
    }
    final sectorKey = _topicKey(sectorName);
    final signals = summary.matrixTopicSignals();
    for (final signal in signals) {
      final displayKey = _topicKey(signal.displayName);
      if (displayKey.isEmpty) {
        continue;
      }
      if (sectorKey.contains(displayKey) || displayKey.contains(sectorKey)) {
        return signal;
      }
    }
    return null;
  }

  String _topicKey(String value) {
    return value
        .toUpperCase()
        .replaceAll(RegExp(r'ETF|Ⅱ|II|概念|板块|指数|中证|国证|上证|深证'), '')
        .replaceAll(RegExp(r'[^0-9A-Z\u4e00-\u9fa5]+'), '')
        .trim();
  }

  String _conclusionFor(
    double score, {
    required MainlineFundSignalSnapshot snapshot,
    required List<MainlineAgentVote> votes,
    required double disagreement,
    required MainlineSwarmMode mode,
  }) {
    final cautiousVotes = votes.where((vote) => vote.stance == '偏谨慎').length;
    if (snapshot.marketState == MainlineMarketState.trueOverheated ||
        snapshot.status == MainlineSignalStatus.overheated ||
        cautiousVotes >= 4) {
      return '偏谨慎';
    }
    if (mode == MainlineSwarmMode.hybrid && disagreement > 22) {
      return score >= 68 ? '中性' : _stanceForScore(score);
    }
    return _stanceForScore(score);
  }

  String _stanceForScore(double score) {
    if (score >= 70) {
      return '偏多';
    }
    if (score <= 48) {
      return '偏谨慎';
    }
    return '中性';
  }

  String _actionBiasFor(
    String conclusion,
    double score,
    MainlineFundSignalSnapshot snapshot,
  ) {
    switch (conclusion) {
      case '偏多':
        return snapshot.marketState == MainlineMarketState.highPositionStrong
            ? '保持进攻但不追高，优先等待回踩后的确认。'
            : '可以小幅提高观察级别，用代表股和净值趋势继续确认。';
      case '偏谨慎':
        return '先降低进攻性，等待风险信号或资金退潮缓和。';
      default:
        return score >= 62 ? '维持观察，等共振增强再提高动作。' : '保持中性观察，不因单项信号贸然提高动作。';
    }
  }

  String _positionBiasFor(
    String conclusion,
    MainlineFundSignalSnapshot snapshot,
  ) {
    switch (conclusion) {
      case '偏多':
        return snapshot.marketState == MainlineMarketState.highPositionStrong
            ? '轻度偏进攻，仓位边界不继续放大。'
            : '轻度偏进攻，以验证仓为主。';
      case '偏谨慎':
        return '偏防守，先控制回撤和拥挤交易。';
      default:
        return '维持当前节奏，等待趋势和资金同步。';
    }
  }

  String _triggerConditionFor(
    String conclusion,
    MainlineFundSignalSnapshot snapshot,
  ) {
    switch (conclusion) {
      case '偏多':
        return '若净值趋势、持仓代表股和板块资金继续共振，再提高动作级别。';
      case '偏谨慎':
        return '若动量修复、回撤收敛且资金热度回升，再解除防守。';
      default:
        return '若六维总分升破 70 或跌破 48，再调整行动级别。';
    }
  }

  String _maxRiskFor(
    MainlineFundSignalSnapshot snapshot,
    List<MainlineFactorScore> scores,
  ) {
    final weakest = List<MainlineFactorScore>.from(scores)
      ..sort((left, right) => left.score.compareTo(right.score));
    final first = weakest.isEmpty ? null : weakest.first;
    if (snapshot.marketState == MainlineMarketState.trueOverheated) {
      return '位置偏热叠加趋势降温，容易出现回撤扩大。';
    }
    if (first == null) {
      return '样本不足导致判断置信度有限。';
    }
    return '${first.label}偏弱，可能拖累当前行动结论。';
  }

  String _evidenceChainFor(
    MainlineFundSignalSnapshot snapshot,
    List<MainlineFactorScore> scores,
    EtfFlowSnapshotSummary? etfFlowSummary,
  ) {
    final topFactors = List<MainlineFactorScore>.from(scores)
      ..sort((left, right) => right.score.compareTo(left.score));
    final factorText = topFactors
        .take(2)
        .map((factor) => factor.label)
        .join('、');
    final etfText = _matchedEtfSignal(snapshot.marketContext, etfFlowSummary);
    final etfPart = etfText == null
        ? 'ETF资金未匹配到当前板块'
        : '${etfText.displayName}ETF映射资金';
    return '$factorText支撑当前判断，结合${snapshot.marketContext.holdingSyncLabel.isEmpty ? '持仓同步证据' : snapshot.marketContext.holdingSyncLabel}和$etfPart。';
  }

  double _confidenceFor({
    required MainlineFundSignalSnapshot snapshot,
    required List<MainlineFactorScore> baseScores,
    required EtfFlowSnapshotSummary? etfFlowSummary,
    required double disagreement,
    required MainlineSwarmMode mode,
  }) {
    var confidence = switch (snapshot.capability) {
      MainlineDataCapability.full => 0.78,
      MainlineDataCapability.partialSignal => 0.62,
      MainlineDataCapability.shortSignal => 0.48,
      MainlineDataCapability.basicOnly => 0.32,
    };
    if (snapshot.marketContext.marketStale) {
      confidence -= 0.08;
    }
    if (etfFlowSummary == null) {
      confidence -= 0.06;
    }
    if (mode == MainlineSwarmMode.hybrid && disagreement > 20) {
      confidence -= 0.12;
    }
    final spread = _scoreSpread(baseScores.map((factor) => factor.score));
    if (spread > 45) {
      confidence -= 0.08;
    }
    return confidence.clamp(0.18, 0.92).toDouble();
  }

  double _scoreSpread(Iterable<double> scores) {
    final values = scores.toList();
    if (values.isEmpty) {
      return 0;
    }
    values.sort();
    return values.last - values.first;
  }

  List<SourceStatus> _sourceStatusesFor(
    MainlineFundSignalSnapshot snapshot,
    FundSnapshot fundSnapshot,
    EtfFlowSnapshotSummary? etfFlowSummary,
  ) {
    return <SourceStatus>[
      SourceStatus(
        id: 'nav',
        label: '基金净值',
        quality: fundSnapshot.navHistory.length >= 120
            ? DataQuality.complete
            : DataQuality.partial,
        message: '净值样本 ${fundSnapshot.navHistory.length} 个点。',
        updatedAtIso: DateTime.now().toIso8601String(),
      ),
      SourceStatus(
        id: 'mainline_rule',
        label: '主线规则',
        quality: snapshot.capability == MainlineDataCapability.basicOnly
            ? DataQuality.partial
            : DataQuality.complete,
        message: mainlineDataCapabilityLabel(snapshot.capability),
        updatedAtIso: DateTime.now().toIso8601String(),
      ),
      SourceStatus(
        id: 'market_resonance',
        label: '持仓与板块',
        quality: snapshot.marketContext.marketStale
            ? DataQuality.partial
            : DataQuality.complete,
        message: snapshot.marketContext.holdingSyncLabel.isEmpty
            ? '持仓共振证据有限。'
            : '持仓同步 ${snapshot.marketContext.holdingSyncLabel}。',
        updatedAtIso: DateTime.now().toIso8601String(),
      ),
      SourceStatus(
        id: 'etf_flow',
        label: 'ETF资金矩阵',
        quality: etfFlowSummary == null
            ? DataQuality.partial
            : etfFlowSummary.dataQuality,
        message: etfFlowSummary == null
            ? '未刷新ETF资金矩阵，资金热度使用板块行情兜底。'
            : 'ETF资金矩阵已纳入资金热度。',
        updatedAtIso:
            etfFlowSummary?.updatedAtIso ?? DateTime.now().toIso8601String(),
      ),
    ];
  }

  List<SourceStatus> _mergeModelSourceStatus(List<SourceStatus> statuses) {
    final existing = statuses.where((status) => status.id != 'model').toList();
    return <SourceStatus>[
      ...existing,
      SourceStatus(
        id: 'model',
        label: '模型解释',
        quality: DataQuality.complete,
        message: 'AI 已基于规则蜂群结果生成可读解释。',
        updatedAtIso: DateTime.now().toIso8601String(),
      ),
    ];
  }

  String _holdingEvidence(MainlineFundSignalSnapshot snapshot) {
    final context = snapshot.marketContext;
    if (context.holdingSyncSummary.trim().isNotEmpty) {
      return context.holdingSyncSummary;
    }
    if (context.holdingSyncLabel.trim().isNotEmpty) {
      return '持仓同步 ${context.holdingSyncLabel}，重合 ${context.overlapCount} 个。';
    }
    return '持仓代表股与今日板块龙头重合证据有限。';
  }

  String _capitalEvidence(
    MainlineFundSignalSnapshot snapshot,
    EtfFlowSnapshotSummary? etfFlowSummary,
  ) {
    final context = snapshot.marketContext;
    final parts = <String>[];
    if (context.sectorName.trim().isNotEmpty) {
      parts.add(
        '${context.sectorName}涨跌 ${_signedNumber(context.sectorChangePct)}%',
      );
    }
    if (context.sectorLeaderName.trim().isNotEmpty) {
      parts.add(
        '${context.sectorLeaderName} ${_signedNumber(context.sectorLeaderChangePct)}%',
      );
    }
    final etfSignal = _matchedEtfSignal(context, etfFlowSummary);
    if (etfSignal != null) {
      parts.add(
        '${etfSignal.displayName}近5日份额 ${_signedNumber(etfSignal.shareChangePct5d)}%',
      );
    }
    return parts.isEmpty ? '资金热度材料不足，按中性处理。' : parts.join('，');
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

  double? _returnPct(List<FundNavPoint> points) {
    if (points.length < 2 || points.first.unitNav <= 0) {
      return null;
    }
    return (points.last.unitNav / points.first.unitNav - 1) * 100;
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

  double _average(Iterable<double> values) {
    final list = values.toList();
    if (list.isEmpty) {
      return 50;
    }
    return list.reduce((a, b) => a + b) / list.length;
  }

  bool _nonEmpty(String value) => value.trim().isNotEmpty;

  bool _validConclusion(String value) {
    return value == '偏多' || value == '中性' || value == '偏谨慎';
  }

  String _numberText(double? value) {
    return value == null ? '--' : value.toStringAsFixed(1);
  }

  String _signedNumber(double? value) {
    if (value == null) {
      return '--';
    }
    final text = value.toStringAsFixed(2);
    return value >= 0 ? '+$text' : text;
  }
}
