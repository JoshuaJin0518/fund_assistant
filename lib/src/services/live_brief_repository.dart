part of '../services.dart';

class LiveBriefRepository implements BriefRepository {
  LiveBriefRepository({
    required FundRepository fundRepository,
    CpoMarketService? marketService,
    FundCommunityRepository? communityRepository,
    OpenAiCompatibleLlmService? llmService,
  }) : _fundRepository = fundRepository,
       _marketService = marketService ?? CpoMarketService(),
       _communityRepository =
           communityRepository ?? EastMoneyFundForumRepository(),
       _llmService = llmService;

  final FundRepository _fundRepository;
  final CpoMarketService _marketService;
  final FundCommunityRepository _communityRepository;
  final OpenAiCompatibleLlmService? _llmService;
  final FallbackBriefGenerator _fallbackGenerator = FallbackBriefGenerator();

  @override
  Future<BriefBundle> buildBrief(
    ApiSettings settings,
    List<TrackedFund> trackedFunds,
    SectorConfig sectorConfig, {
    void Function(AiAnalysisProgress progress)? onProgress,
  }) async {
    final warnings = <String>[];
    SectorSnapshot? sectorSnapshot;
    try {
      onProgress?.call(
        AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.08,
          title: '采集${sectorConfig.marketSectionLabel}',
          detail: '正在读取${sectorConfig.name}板块资金、涨跌和领涨标的。',
        ),
      );
      sectorSnapshot = await _marketService.fetchSectorSnapshotForConfig(
        sectorConfig,
      );
    } catch (error) {
      warnings.add(
        '${sectorConfig.marketSectionLabel}接口失败（${describeError(error)}），已回退为成分股近似概览。',
      );
    }
    final snapshotsByCode = <String, FundSnapshot>{};
    final priorityFunds = <FundSnapshot>[];
    final regularFunds = <FundSnapshot>[];
    final trackedFundCount = trackedFunds.isEmpty ? 1 : trackedFunds.length;
    for (var index = 0; index < trackedFunds.length; index += 1) {
      final fund = trackedFunds[index];
      try {
        onProgress?.call(
          AiAnalysisProgress(
            phase: AiAnalysisPhase.collectingData,
            progress: 0.12 + 0.16 * (index / trackedFundCount),
            title: '采集基金快照',
            detail: '正在读取 ${fund.code} ${fund.name} 的净值、估值、持仓和历史表现。',
          ),
        );
        final snapshot = await _fundRepository.fetchSnapshot(
          fund.code,
          fallbackName: fund.name,
        );
        snapshotsByCode[fund.code] = snapshot;
        if (fund.isPriority) {
          priorityFunds.add(snapshot);
        } else {
          regularFunds.add(snapshot);
        }
      } catch (error) {
        warnings.add(
          '${fund.code} 基金数据刷新失败（${describeError(error)}），已跳过该基金的实时字段。',
        );
      }
    }
    onProgress?.call(
      AiAnalysisProgress(
        phase: AiAnalysisPhase.collectingData,
        progress: 0.30,
        title: '采集社区情绪',
        detail: '正在读取重点基金的基金吧讨论、回复、热评和情绪样本。',
      ),
    );
    final communityResult = await _buildCommunityInsights(
      settings,
      trackedFunds,
      snapshotsByCode,
      warnings,
      onProgress,
    );
    final communityInsights = communityResult.insights;

    var sectorTargets = const <StockTarget>[];
    if (sectorConfig.hasBoard) {
      try {
        sectorTargets = await _marketService.fetchSectorComponentTargets(
          sectorConfig,
        );
      } catch (error) {
        warnings.add(
          '${sectorConfig.marketSectionLabel}成分股接口失败（${describeError(error)}），已使用核心种子标的兜底。',
        );
      }
    }

    final initialRepresentativeStocks = selectRepresentativeStocks(
      priorityFunds,
      regularFunds,
      sectorConfig,
      sectorTargets: sectorTargets,
    );
    final quoteTargets = _buildDynamicQuoteTargets(
      sectorConfig: sectorConfig,
      holdingStocks: initialRepresentativeStocks,
      sectorTargets: sectorTargets,
      hasTrackedFunds: trackedFunds.isNotEmpty,
    );
    if (trackedFunds.isNotEmpty &&
        snapshotsByCode.isNotEmpty &&
        initialRepresentativeStocks.isEmpty) {
      warnings.add('未在关注基金前十大持仓中识别到${sectorConfig.name}代表股，本次重点个股将显示为暂无。');
    }

    List<StockQuote> quotes = const <StockQuote>[];
    if (quoteTargets.isNotEmpty) {
      try {
        onProgress?.call(
          AiAnalysisProgress(
            phase: AiAnalysisPhase.collectingData,
            progress: 0.58,
            title: '采集代表股行情',
            detail:
                '正在读取 ${quoteTargets.take(5).map((target) => target.name).join('、')} 等代表股实时行情。',
          ),
        );
        quotes = await _marketService.fetchQuotesByTargets(quoteTargets);
      } catch (error) {
        warnings.add('行情接口失败（${describeError(error)}），已跳过实时股价。');
      }
    }
    if (sectorSnapshot == null && quotes.isNotEmpty) {
      sectorSnapshot = _fallbackGenerator.estimateSectorSnapshot(
        quotes,
        sectorConfig,
      );
    }

    var stockSelection = selectDynamicRepresentativeStocks(
      priorityFunds: priorityFunds,
      regularFunds: regularFunds,
      sectorConfig: sectorConfig,
      quotes: quotes,
      signals: const <NewsSignal>[],
      sectorTargets: sectorTargets,
    );
    List<NewsSignal> signals = const <NewsSignal>[];
    final signalTargets = _signalTargetsForSelection(
      stockSelection,
      fallbackTargets: quoteTargets,
    );
    if (signalTargets.isNotEmpty) {
      try {
        onProgress?.call(
          AiAnalysisProgress(
            phase: AiAnalysisPhase.collectingData,
            progress: 0.72,
            title: '采集新闻公告',
            detail:
                '正在读取 ${signalTargets.take(5).map((target) => target.name).join('、')} 的公告、新闻和催化信号。',
          ),
        );
        signals = await _marketService.fetchSignals(signalTargets);
      } catch (error) {
        warnings.add('新闻与公告采集失败（${describeError(error)}），已按存量数据生成简报。');
      }
    }
    stockSelection = selectDynamicRepresentativeStocks(
      priorityFunds: priorityFunds,
      regularFunds: regularFunds,
      sectorConfig: sectorConfig,
      quotes: quotes,
      signals: signals,
      sectorTargets: sectorTargets,
    );
    final selectedCodes = stockSelection.mergedStocks
        .map((stock) => stock.code)
        .toSet();
    final selectedQuotes = selectedCodes.isEmpty
        ? quotes
        : quotes.where((quote) => selectedCodes.contains(quote.code)).toList();
    final generatedAt = DateTime.now();
    final dataWarnings = warnings
        .map((warning) => DataWarning.fromMessage(warning))
        .toList();
    final sourceStatuses = _buildBriefSourceStatuses(
      generatedAt: generatedAt,
      sectorConfig: sectorConfig,
      trackedFundCount: trackedFunds.length,
      refreshedFundCount: snapshotsByCode.length,
      sectorSnapshotAvailable: sectorSnapshot != null,
      quoteTargetCount: quoteTargets.length,
      quoteCount: quotes.length,
      signalTargetCount: signalTargets.length,
      signalCount: signals.length,
      communityStatus: communityResult.status,
      warnings: dataWarnings,
    );
    final dataQuality = briefDataQualityFromSourceStatuses(sourceStatuses);

    final context = BriefContext(
      generatedAt: generatedAt,
      sectorConfig: sectorConfig,
      sectorSnapshot: sectorSnapshot,
      priorityFunds: priorityFunds,
      regularFunds: regularFunds,
      quotes: selectedQuotes,
      signals: signals,
      representativeStocks: stockSelection.holdingFocusStocks,
      holdingFocusStocks: stockSelection.holdingFocusStocks,
      sectorLeaderStocks: stockSelection.sectorLeaderStocks,
      stockSelectionSummary: stockSelection.summary,
      communityInsights: communityInsights,
      communityStatus: communityResult.status,
      dataQuality: dataQuality,
      sourceStatuses: sourceStatuses,
      dataWarnings: dataWarnings,
    );
    onProgress?.call(
      const AiAnalysisProgress(
        phase: AiAnalysisPhase.collectingData,
        progress: 0.86,
        title: '整理规则引擎简报',
        detail: '公开材料采集完成，正在生成规则引擎基线和 AI 输入材料。',
      ),
    );
    final fallback = _fallbackGenerator
        .generate(context)
        .copyWith(
          engine: settings.isReady ? '规则引擎 + ${settings.model} 流式分析' : '规则引擎',
          communityStatus: communityResult.status,
          dataQuality: dataQuality,
          sourceStatuses: sourceStatuses,
          dataWarnings: dataWarnings,
        );

    return BriefBundle(
      brief: fallback,
      quotes: selectedQuotes,
      signals: signals,
      fundSnapshots: snapshotsByCode,
      sectorSnapshot: sectorSnapshot,
      holdingFocusStocks: stockSelection.holdingFocusStocks,
      sectorLeaderStocks: stockSelection.sectorLeaderStocks,
      stockSelectionSummary: stockSelection.summary,
      communityInsights: communityInsights,
      communityStatus: communityResult.status,
      warnings: warnings,
      dataQuality: dataQuality,
      sourceStatuses: sourceStatuses,
      dataWarnings: dataWarnings,
    );
  }

  Future<_CommunityAnalysisResult> _buildCommunityInsights(
    ApiSettings settings,
    List<TrackedFund> trackedFunds,
    Map<String, FundSnapshot> snapshotsByCode,
    List<String> warnings,
    void Function(AiAnalysisProgress progress)? onProgress,
  ) async {
    if (trackedFunds.isEmpty) {
      onProgress?.call(
        const AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.32,
          title: '跳过社区情绪',
          detail: '未配置跟踪基金，本次不会触发社区情绪采集。',
        ),
      );
      return const _CommunityAnalysisResult(
        insights: <FundCommunityInsight>[],
        status: CommunityAnalysisStatus(
          kind: CommunityAnalysisStatusKind.skipped,
          message: '未配置跟踪基金，社区情绪未触发。',
        ),
      );
    }
    if (snapshotsByCode.isEmpty) {
      onProgress?.call(
        AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.32,
          title: '跳过社区情绪',
          detail: '基金快照未刷新成功，本次不会触发社区情绪采集；下次更新会重新尝试。',
        ),
      );
      return _CommunityAnalysisResult(
        insights: const <FundCommunityInsight>[],
        status: CommunityAnalysisStatus(
          kind: CommunityAnalysisStatusKind.skipped,
          message: '基金快照未刷新成功，社区情绪未触发。',
          fundCount: trackedFunds.length,
        ),
      );
    }
    if (kIsWeb) {
      warnings.add('浏览器 Web 端暂不直接抓取基金吧 HTML，社区情绪本次暂不可用。');
      onProgress?.call(
        AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.32,
          title: '社区情绪不可用',
          detail: '当前浏览器 Web 端不能直接抓取基金吧 HTML，本次跳过社区采集。',
        ),
      );
      return _CommunityAnalysisResult(
        insights: const <FundCommunityInsight>[],
        status: CommunityAnalysisStatus(
          kind: CommunityAnalysisStatusKind.unavailable,
          message: '浏览器 Web 端暂不直接抓取基金吧 HTML，社区情绪本次暂不可用。',
          fundCount: trackedFunds.length,
        ),
      );
    }
    final prioritized = <TrackedFund>[
      ...trackedFunds.where((fund) => fund.isPriority),
      ...trackedFunds.where((fund) => !fund.isPriority),
    ];
    final targets = <FundSnapshot>[];
    final seenCodes = <String>{};
    for (final fund in prioritized) {
      final snapshot = snapshotsByCode[fund.code];
      if (snapshot == null || !seenCodes.add(fund.code)) {
        continue;
      }
      targets.add(snapshot);
      if (targets.length >= 5) {
        break;
      }
    }
    if (targets.isEmpty) {
      onProgress?.call(
        AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.34,
          title: '社区情绪无样本',
          detail: '本轮没有匹配到可采集的基金快照，社区情绪暂无可用样本。',
        ),
      );
      return _CommunityAnalysisResult(
        insights: const <FundCommunityInsight>[],
        status: CommunityAnalysisStatus(
          kind: CommunityAnalysisStatusKind.noSamples,
          message: '本次没有可用于社区分析的基金快照。',
          fundCount: trackedFunds.length,
        ),
      );
    }

    final postsByFund = <String, List<FundForumPost>>{};
    var communityFailureCount = 0;
    for (var index = 0; index < targets.length; index += 1) {
      final snapshot = targets[index];
      try {
        onProgress?.call(
          AiAnalysisProgress(
            phase: AiAnalysisPhase.collectingData,
            progress: 0.34 + 0.16 * (index / targets.length),
            title: '采集社区情绪',
            detail: '正在读取 ${snapshot.code} ${snapshot.name} 的基金吧帖子、回复和热评。',
          ),
        );
        final posts = await _communityRepository.fetchRecentPosts(
          snapshot.code,
          fundName: snapshot.name,
          pageLimit: 3,
          postLimit: 30,
          replyLimit: 50,
        );
        if (posts.isNotEmpty) {
          postsByFund[snapshot.code] = posts;
        }
      } catch (error) {
        communityFailureCount += 1;
        warnings.add(
          '${snapshot.code} 基金吧社区采集失败（${describeError(error)}），已跳过该基金的社区情绪。',
        );
      }
    }
    if (postsByFund.isEmpty) {
      final allFailed = communityFailureCount >= targets.length;
      onProgress?.call(
        AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.50,
          title: allFailed ? '社区采集失败' : '社区情绪无样本',
          detail: allFailed
              ? '基金吧社区采集失败，本次没有可用结论；下次更新会重新采集。'
              : '基金吧本次没有采集到有效讨论样本，社区情绪暂无可用结论。',
        ),
      );
      return _CommunityAnalysisResult(
        insights: const <FundCommunityInsight>[],
        status: CommunityAnalysisStatus(
          kind: allFailed
              ? CommunityAnalysisStatusKind.failed
              : CommunityAnalysisStatusKind.noSamples,
          message: allFailed
              ? '基金吧社区采集失败，社区情绪暂无可用结论。'
              : '基金吧本次没有采集到有效讨论样本，社区情绪暂无可用结论。',
          fundCount: targets.length,
        ),
      );
    }

    final baseResult = buildRuleBasedCommunityLabelingResult(
      targets,
      postsByFund,
    );
    final baseInsights = baseResult.insights
        .where((insight) => insight.hasData)
        .toList();
    if (baseInsights.isEmpty) {
      onProgress?.call(
        const AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.50,
          title: '社区情绪无样本',
          detail: '已采集基金吧内容，但未形成有效社区情绪样本。',
        ),
      );
      return _CommunityAnalysisResult(
        insights: const <FundCommunityInsight>[],
        status: CommunityAnalysisStatus(
          kind: CommunityAnalysisStatusKind.noSamples,
          message: '已采集基金吧内容，但未形成有效社区情绪样本。',
          fundCount: targets.length,
        ),
      );
    }
    final llmService = _llmService;
    if (!settings.isReady || llmService == null || baseInsights.isEmpty) {
      onProgress?.call(
        AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.54,
          title: '社区规则分析完成',
          detail: '社区情绪已用关键词规则完成，本次未触发模型打标。',
        ),
      );
      return _CommunityAnalysisResult(
        insights: baseInsights,
        status: _communityStatusFromInsights(
          CommunityAnalysisStatusKind.ruleBased,
          '社区情绪已使用关键词规则分析完成。',
          baseInsights,
        ),
      );
    }
    try {
      onProgress?.call(
        AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.52,
          title: '分析社区情绪',
          detail: '正在让模型对基金吧样本做情绪、焦虑和赎回倾向打标。',
        ),
      );
      final result = await llmService.generateCommunityInsights(
        baseInsights: baseInsights,
        postsByFund: postsByFund,
        settings: settings,
      );
      final modelInsights = result.insights
          .where((insight) => insight.hasData)
          .toList();
      if (modelInsights.isEmpty) {
        const message = '社区情绪模型未返回有效打标结果，已使用关键词规则兜底；下次更新仍会重新尝试 AI 打标。';
        warnings.add(message);
        onProgress?.call(
          const AiAnalysisProgress(
            phase: AiAnalysisPhase.collectingData,
            progress: 0.56,
            title: '社区规则兜底',
            detail: message,
          ),
        );
        return _CommunityAnalysisResult(
          insights: baseInsights,
          status: _communityStatusFromInsights(
            CommunityAnalysisStatusKind.fallback,
            message,
            baseInsights,
          ),
        );
      }
      onProgress?.call(
        AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.56,
          title: '社区 AI 打标完成',
          detail: '社区情绪已完成 AI 打标，本轮结果会进入 Prompt 和简报。',
        ),
      );
      return _CommunityAnalysisResult(
        insights: modelInsights,
        status: _communityStatusFromInsights(
          CommunityAnalysisStatusKind.aiEnhanced,
          '社区情绪已完成 AI 打标分析。',
          modelInsights,
        ),
      );
    } catch (error) {
      final message =
          '社区情绪模型打标失败（${describeError(error)}），已使用关键词规则兜底；下次更新仍会重新尝试 AI 打标。';
      warnings.add(message);
      onProgress?.call(
        AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.56,
          title: '社区规则兜底',
          detail: message,
        ),
      );
      return _CommunityAnalysisResult(
        insights: baseInsights,
        status: _communityStatusFromInsights(
          CommunityAnalysisStatusKind.fallback,
          message,
          baseInsights,
        ),
      );
    }
  }

  List<StockTarget> _buildDynamicQuoteTargets({
    required SectorConfig sectorConfig,
    required List<RepresentativeStock> holdingStocks,
    required List<StockTarget> sectorTargets,
    required bool hasTrackedFunds,
  }) {
    final targets = <StockTarget>[
      if (hasTrackedFunds)
        ...holdingStocks.map((stock) => stock.toStockTarget()),
      ...sectorTargets,
      ...sectorConfig.coreTargets,
      ...sectorConfig.candidateTargets,
      if (sectorConfig.indexTarget != null) sectorConfig.indexTarget!,
    ];
    final deduped = <String, StockTarget>{};
    for (final target in targets) {
      final key = target.secId.trim().isEmpty ? target.code : target.secId;
      if (key.trim().isEmpty) {
        continue;
      }
      deduped.putIfAbsent(key, () => target);
    }
    return deduped.values.toList();
  }

  List<StockTarget> _signalTargetsForSelection(
    StockSelectionResult selection, {
    required List<StockTarget> fallbackTargets,
  }) {
    final targets = selection.mergedStocks
        .take(8)
        .map((stock) => stock.toStockTarget())
        .toList();
    if (targets.isNotEmpty) {
      return targets;
    }
    return fallbackTargets.take(8).toList();
  }
}

class FallbackBriefGenerator {
  SectorSnapshot? estimateSectorSnapshot(
    List<StockQuote> quotes, [
    SectorConfig sectorConfig = kCpoSectorConfig,
  ]) {
    if (quotes.isEmpty) {
      return null;
    }
    final sorted = List<StockQuote>.from(quotes)
      ..sort(
        (left, right) => (right.changePct ?? 0).compareTo(left.changePct ?? 0),
      );
    final averageChange =
        quotes.map((quote) => quote.changePct ?? 0).reduce((a, b) => a + b) /
        quotes.length;
    final totalTradeAmount = quotes.fold<double>(
      0,
      (sum, quote) => sum + (quote.tradeAmountYuan ?? 0),
    );
    final leader = sorted.first;
    return SectorSnapshot(
      code: sectorConfig.boardCode.isEmpty
          ? sectorConfig.id
          : sectorConfig.boardCode,
      name: '${sectorConfig.name}（近似）',
      changePct: averageChange,
      turnoverAmountYuan: totalTradeAmount > 0 ? totalTradeAmount : null,
      mainNetInflowYuan: null,
      upCount: quotes.where((quote) => (quote.changePct ?? 0) > 0).length,
      downCount: quotes.where((quote) => (quote.changePct ?? 0) < 0).length,
      leadingStockName: leader.name,
      leadingStockCode: leader.code,
      leadingStockMarket: leader.code.startsWith('6') ? 1 : 0,
      leadingStockChangePct: leader.changePct,
      amplitudePct: null,
    );
  }

  CpoBrief generate(BriefContext context) {
    final sectorConfig = context.sectorConfig;
    final quotes = List<StockQuote>.from(context.quotes)
      ..sort(
        (left, right) => (right.changePct ?? 0).compareTo(left.changePct ?? 0),
      );
    final movers = List<StockQuote>.from(context.quotes)
      ..sort(
        (left, right) =>
            (right.changePct?.abs() ?? 0).compareTo(left.changePct?.abs() ?? 0),
      );
    final signals = List<NewsSignal>.from(context.signals)
      ..sort((left, right) => right.publishedAt.compareTo(left.publishedAt));
    final officialSignals = signals
        .where((signal) => signal.credibility == '【已公告】')
        .toList();
    final averageChange = context.quotes.isEmpty
        ? 0.0
        : context.quotes
                  .map((quote) => quote.changePct ?? 0)
                  .reduce((left, right) => left + right) /
              context.quotes.length;
    final upCount = context.quotes
        .where((quote) => (quote.changePct ?? 0) > 0)
        .length;
    final downCount = context.quotes
        .where((quote) => (quote.changePct ?? 0) < 0)
        .length;
    final totalTradeAmount = context.quotes.fold<double>(
      0,
      (sum, quote) => sum + (quote.tradeAmountYuan ?? 0),
    );
    final sentiment = averageChange > 1
        ? BriefSentiment.bullish
        : averageChange < -1
        ? BriefSentiment.cautious
        : BriefSentiment.neutral;
    final communityByCode = <String, FundCommunityInsight>{
      for (final insight in context.communityInsights)
        insight.fundCode: insight,
    };

    return CpoBrief(
      engine: '规则引擎',
      generatedAtIso: context.generatedAt.toIso8601String(),
      majorUpdate: _buildMajorUpdate(
        averageChange: averageChange,
        officialSignals: officialSignals,
        sectorConfig: sectorConfig,
      ),
      corePoints: _buildCorePoints(
        quotes: quotes,
        signals: signals,
        averageChange: averageChange,
        sectorConfig: sectorConfig,
      ),
      marketOverview: _buildMarketOverview(
        sectorSnapshot: context.sectorSnapshot,
        totalTradeAmount: totalTradeAmount,
        averageChange: averageChange,
        upCount: upCount,
        downCount: downCount,
      ),
      stockMoves: _buildStockMoves(context, movers),
      companyProgress: _buildCompanyProgress(signals, sectorConfig),
      policyIndustry: _buildPolicyIndustry(signals, sectorConfig),
      fundObservations: context.priorityFunds.map((fund) {
        final communityInsight = communityByCode[fund.code];
        return _buildFundObservation(
          fund,
          context.quotes,
          context.representativeStocks,
          sectorConfig,
          communityInsight: communityInsight,
        );
      }).toList(),
      outlook: _buildOutlook(
        sentiment: sentiment,
        averageChange: averageChange,
        signals: signals,
        sectorConfig: sectorConfig,
      ),
      sentiment: sentiment,
      coreReason: _buildCoreReason(sentiment, quotes, sectorConfig),
      maxRisk: _buildMaxRisk(signals, averageChange, sectorConfig),
      communityInsights: context.communityInsights,
      actionDecision: _buildActionDecision(
        sentiment: sentiment,
        averageChange: averageChange,
        context: context,
      ),
    );
  }

  String _buildMajorUpdate({
    required double averageChange,
    required List<NewsSignal> officialSignals,
    required SectorConfig sectorConfig,
  }) {
    if (officialSignals.isEmpty) {
      return '本期无重大突发更新。';
    }
    final signal = officialSignals.first;
    final direction = averageChange >= 0 ? '偏正面' : '偏中性';
    return '${signal.targetName}出现公告级新增信息，对${sectorConfig.name}情绪形成$direction催化，因为${signal.title}提高了短期跟踪必要性。';
  }

  List<CorePoint> _buildCorePoints({
    required List<StockQuote> quotes,
    required List<NewsSignal> signals,
    required double averageChange,
    required SectorConfig sectorConfig,
  }) {
    final topGainer = quotes.isNotEmpty ? quotes.first : null;
    final topLoser = quotes.isNotEmpty ? quotes.last : null;
    NewsSignal? latestOfficial;
    for (final signal in signals) {
      if (signal.credibility == '【已公告】') {
        latestOfficial = signal;
        break;
      }
    }
    NewsSignal? latestMedia;
    for (final signal in signals) {
      if (signal.credibility != '【已公告】') {
        latestMedia = signal;
        break;
      }
    }

    final points = <CorePoint>[
      CorePoint(
        judgement: averageChange >= 0
            ? '龙头股仍是本轮${sectorConfig.name}景气度锚，资金没有明显离开主线。'
            : '板块高位震荡，龙头分化提醒交易开始从一致预期切回兑现检验。',
        event: topGainer == null
            ? '暂无'
            : '${topGainer.name}${_signedPct(topGainer.changePct ?? 0)}，成交额${_tradeAmountLabel(topGainer.tradeAmountYuan)}。',
        logic: averageChange >= 0
            ? '核心标的维持相对强势，说明资金更愿意为订单确定性买单。'
            : '强势股回撤意味着主题催化需要新的公告或订单来接力。',
        sourceLabel:
            latestOfficial?.credibility ?? '【推断·高置信度】因为核心标的实时行情仍可验证资金方向。',
        sourceUrl: latestOfficial?.url ?? '',
      ),
      CorePoint(
        judgement: latestOfficial == null
            ? '公告级新证据偏少，市场暂时更多依靠存量预期交易。'
            : '${latestOfficial.targetName}的公告级更新值得优先跟踪，它更接近未来 1-2 个季度业绩线索。',
        event: latestOfficial?.title ?? '暂无',
        logic: latestOfficial == null
            ? '没有新增公告时，板块更容易在估值和情绪之间来回拉扯。'
            : '正式披露的信息可信度最高，能帮助区分已落地催化和主题催化。',
        sourceLabel: latestOfficial?.credibility ?? '【已公告】',
        sourceUrl: latestOfficial?.url ?? '',
      ),
      CorePoint(
        judgement: latestMedia == null
            ? '主题线索仍在，但缺少高确信的新客户验证信号。'
            : '${latestMedia.targetName}的媒体信号更像预期催化，不能替代正式订单验证。',
        event: latestMedia?.title ?? '暂无',
        logic: topLoser == null
            ? '暂无'
            : '${topLoser.name}${_signedPct(topLoser.changePct ?? 0)}，说明高估值品种对消息真伪更敏感。',
        sourceLabel:
            latestMedia?.credibility ?? '【推断·低置信度】因为最近缺少可直接映射到客户验证的公开增量。',
        sourceUrl: latestMedia?.url ?? '',
      ),
    ];
    return points;
  }

  String _buildMarketOverview({
    required SectorSnapshot? sectorSnapshot,
    required double totalTradeAmount,
    required double averageChange,
    required int upCount,
    required int downCount,
  }) {
    if (sectorSnapshot == null) {
      return '跟踪股合计成交额${_tradeAmountLabel(totalTradeAmount)}，平均涨跌幅${_signedPct(averageChange)}，上涨$upCount家、下跌$downCount家，板块热度${averageChange >= 0 ? '仍偏强' : '有所降温'}。';
    }
    return '${sectorSnapshot.name}成交额${_tradeAmountLabel(sectorSnapshot.turnoverAmountYuan)}，主力净流入${_flowAmountLabel(sectorSnapshot.mainNetInflowYuan)}，上涨${sectorSnapshot.upCount ?? '--'}家、下跌${sectorSnapshot.downCount ?? '--'}家，热度变化${_signedPct(sectorSnapshot.changePct ?? 0)}。';
  }

  List<StockMove> _buildStockMoves(
    BriefContext context,
    List<StockQuote> movers,
  ) {
    final dynamicStocks = StockSelectionResult(
      holdingFocusStocks: context.holdingFocusStocks,
      sectorLeaderStocks: context.sectorLeaderStocks,
    ).mergedStocks;
    final representativeStocks = dynamicStocks.isEmpty
        ? context.representativeStocks
        : dynamicStocks;
    if (representativeStocks.isEmpty) {
      return movers
          .take(4)
          .map(
            (quote) => _toStockMove(quote, sectorConfig: context.sectorConfig),
          )
          .toList();
    }
    final quoteByCode = <String, StockQuote>{
      for (final quote in context.quotes) quote.code: quote,
    };
    final selected =
        <({RepresentativeStock representative, StockQuote quote})>[];
    for (final representative in representativeStocks) {
      final quote = quoteByCode[representative.code];
      if (quote != null) {
        selected.add((representative: representative, quote: quote));
      }
    }
    selected.sort((left, right) {
      final scoreOrder = right.representative.weightedScore.compareTo(
        left.representative.weightedScore,
      );
      if (scoreOrder != 0) {
        return scoreOrder;
      }
      return (right.quote.changePct?.abs() ?? 0).compareTo(
        left.quote.changePct?.abs() ?? 0,
      );
    });
    return selected
        .take(4)
        .map(
          (item) => _toStockMove(
            item.quote,
            representative: item.representative,
            sectorConfig: context.sectorConfig,
          ),
        )
        .toList();
  }

  StockMove _toStockMove(
    StockQuote quote, {
    RepresentativeStock? representative,
    SectorConfig sectorConfig = kCpoSectorConfig,
  }) {
    final isPositive = (quote.changePct ?? 0) >= 0;
    final judgement = representative == null
        ? isPositive
              ? '资金继续围绕核心股集中，短线仍偏强。'
              : '高位波动放大，说明兑现要求正在上升。'
        : representative.isOverlappedCore
        ? isPositive
              ? '它同时是基金持仓代表股和板块龙头，走强说明基金暴露与板块主线共振。'
              : '它同时是基金持仓代表股和板块龙头，走弱会同时压制板块情绪和相关基金弹性。'
        : representative.isHoldingFocus || !representative.isSectorLeader
        ? isPositive
              ? '这是用户关注基金中的重仓代表股，走强说明基金持仓端有资金承接。'
              : '这是用户关注基金中的重仓代表股，走弱会直接拖累相关基金的${sectorConfig.name}弹性判断。'
        : isPositive
        ? '这是板块今日龙头/热点股，但未必是用户基金重仓，需观察基金持仓是否跟随。'
        : '这是板块热点中的承压标的，更多反映板块风险，不应直接等同于基金净值变化。';
    return StockMove(
      code: quote.code,
      name: representative?.name ?? quote.name,
      summary:
          '${_signedPct(quote.changePct ?? 0)} / 成交额${_tradeAmountLabel(quote.tradeAmountYuan)}',
      judgement: judgement,
    );
  }

  CompanyProgress _buildCompanyProgress(
    List<NewsSignal> signals,
    SectorConfig sectorConfig,
  ) {
    final isCommercialSpace =
        sectorConfig.sector == InvestmentSector.commercialSpace;
    final delivery = _findSignalByKeywords(signals, <String>[
      '业绩',
      '分派',
      '快报',
      '说明会',
      if (isCommercialSpace) ...<String>['订单', '采购', '交付'],
    ]);
    final iteration = _findSignalByKeywords(signals, <String>[
      if (isCommercialSpace) ...<String>[
        '卫星',
        '火箭',
        '发射',
        '组网',
        '测控',
        '载荷',
        '北斗',
        '遥感',
      ] else ...<String>['1.6T', '3.2T', '硅光', 'CPO', 'LPO', 'NPO'],
    ]);
    final validation = _findSignalByKeywords(signals, <String>[
      if (isCommercialSpace) ...<String>[
        '星座',
        '卫星互联网',
        '频轨',
        '牌照',
        '军工',
        '客户',
      ] else ...<String>['英伟达', '谷歌', '微软', '亚马逊', 'Meta', '腾讯', '阿里', '字节'],
    ]);
    final massProduction = _findSignalByKeywords(signals, <String>[
      '量产',
      '交付',
      '订单',
      '出货',
      if (isCommercialSpace) ...<String>['发射', '组网', '列装'],
    ]);
    return CompanyProgress(
      performanceDelivery: delivery == null
          ? '暂无'
          : '${delivery.targetName}出现业绩或公告级新增信息，对未来 1-2 个季度预期偏正面，属于已落地催化。${delivery.credibility}',
      productIteration: iteration == null
          ? '暂无'
          : isCommercialSpace
          ? '${iteration.targetName}出现商业航天技术或任务节点相关增量，方向偏正面，但仍需观察订单和交付兑现。${iteration.credibility}'
          : '${iteration.targetName}出现产品迭代相关增量，方向偏正面，但目前仍更接近主题催化。${iteration.credibility}',
      customerValidation: validation == null
          ? '暂无'
          : isCommercialSpace
          ? '${validation.targetName}出现星座、牌照、军工或应用落地线索，若后续被公告或订单确认，将强化业绩外推。${validation.credibility}'
          : '${validation.targetName}出现客户验证线索，若后续被公告或订单确认，将强化业绩外推。${validation.credibility}',
      massProduction: massProduction == null
          ? '暂无'
          : isCommercialSpace
          ? '${massProduction.targetName}出现发射、组网或交付相关线索，对未来 1-2 个季度订单兑现预期偏正面。${massProduction.credibility}'
          : '${massProduction.targetName}出现量产/交付相关线索，对未来 1-2 个季度预期偏正面。${massProduction.credibility}',
    );
  }

  String _buildPolicyIndustry(
    List<NewsSignal> signals,
    SectorConfig sectorConfig,
  ) {
    final isCommercialSpace =
        sectorConfig.sector == InvestmentSector.commercialSpace;
    final signal = _findSignalByKeywords(signals, <String>[
      '政策',
      '工信',
      if (isCommercialSpace) ...<String>[
        '商业航天',
        '卫星互联网',
        '低轨',
        '牌照',
        '频轨',
        '北斗',
        '遥感',
        '军工',
      ] else ...<String>['算力', '数据中心', '资本开支'],
    ]);
    if (signal == null) {
      return '暂无';
    }
    return '${signal.title}，若后续出现更高等级信源确认，才会明显影响产业趋势或估值预期。${signal.credibility}';
  }

  FundObservation _buildFundObservation(
    FundSnapshot fund,
    List<StockQuote> quotes,
    List<RepresentativeStock> representativeStocks,
    SectorConfig sectorConfig, {
    FundCommunityInsight? communityInsight,
  }) {
    final codeSet = representativeStocks.isEmpty
        ? sectorConfig.coreTargets.map((target) => target.code).toSet()
        : representativeStocks.map((target) => target.code).toSet();
    final nameSet = representativeStocks.isEmpty
        ? sectorConfig.coreTargets.map((target) => target.name).toSet()
        : representativeStocks.map((target) => target.name).toSet();
    final overlaps = fund.holdings.where((holding) {
      return codeSet.contains(holding.stockCode) ||
          nameSet.contains(holding.stockName);
    }).toList();
    final overlapWeight = overlaps.fold<double>(
      0,
      (sum, item) => sum + (item.weightPct ?? 0),
    );
    final quoteMap = <String, StockQuote>{
      for (final quote in quotes) quote.code: quote,
    };
    var performanceScore = 0.0;
    var performanceWeight = 0.0;
    for (final holding in overlaps) {
      final quote = quoteMap[holding.stockCode];
      if (quote == null) {
        continue;
      }
      final weight = holding.weightPct ?? 0;
      performanceScore += (quote.changePct ?? 0) * (weight == 0 ? 1 : weight);
      performanceWeight += weight == 0 ? 1 : weight;
    }
    final weightedChange = performanceWeight == 0
        ? 0
        : performanceScore / performanceWeight;
    final impact = overlapWeight >= 10
        ? weightedChange >= 0.5
              ? '受益'
              : weightedChange <= -0.5
              ? '承压'
              : '中性'
        : '中性';
    final overlapSummary = overlaps.isEmpty
        ? '暂无高重合持仓'
        : overlaps
              .take(3)
              .map((holding) {
                final weight = holding.weightPct == null
                    ? ''
                    : ' ${holding.weightPct!.toStringAsFixed(2)}%';
                return '${holding.stockName}$weight';
              })
              .join('、');
    final disclosed = StringBuffer()
      ..write('最新净值 ${_decimalLabel(fund.latestNav)}')
      ..write(fund.latestNavDate == null ? '' : '（${fund.latestNavDate}）');
    if (fund.estimatedNav != null && fund.estimateTime != null) {
      disclosed.write(
        '；最新估值 ${_decimalLabel(fund.estimatedNav)}（${fund.estimateTime}）',
      );
    }
    if (fund.reportDate != null) {
      disclosed.write('；最近持仓披露 ${fund.reportDate}');
    }
    if (fund.manager.trim().isNotEmpty) {
      disclosed.write('；基金经理 ${fund.manager}');
    }
    if (fund.company.trim().isNotEmpty) {
      disclosed.write('；基金公司 ${fund.company}');
    }
    if (overlaps.isNotEmpty) {
      disclosed.write('；核心重合持仓 $overlapSummary');
    }
    if (communityInsight != null && communityInsight.hasData) {
      disclosed.write(
        '；基金吧样本 ${communityInsight.postCount}帖/${communityInsight.replyCount}评',
      );
    }
    final basis = overlaps.isEmpty
        ? '【推断·低置信度】因为最近披露持仓与${sectorConfig.name}核心标的重合度有限，只能做弱判断。'
        : '【推断·高置信度】因为最近披露持仓与${sectorConfig.name}核心标的重合度约${overlapWeight.toStringAsFixed(1)}%，且重仓股当日表现${weightedChange >= 0 ? '偏强' : '偏弱'}。';
    final rationale = overlaps.isEmpty
        ? '当前组合对${sectorConfig.name}主线的弹性不高，净值更多受其他持仓方向影响。'
        : '$impact 判断主要来自持仓重合：$overlapSummary。';
    final communityRationale =
        communityInsight == null || !communityInsight.hasData
        ? ''
        : ' 社区讨论显示${communityInsight.summary}';
    final communityBasis = communityInsight == null || !communityInsight.hasData
        ? ''
        : ' 社区评论仅作为散户情绪和认知偏差观察，不作为基金事实披露。';
    return FundObservation(
      code: fund.code,
      name: fund.name,
      disclosedInfo: disclosed.toString(),
      impact: impact,
      rationale: '$rationale$communityRationale',
      basis: '$basis$communityBasis',
    );
  }

  InvestmentOutlook _buildOutlook({
    required BriefSentiment sentiment,
    required double averageChange,
    required List<NewsSignal> signals,
    required SectorConfig sectorConfig,
  }) {
    final isCommercialSpace =
        sectorConfig.sector == InvestmentSector.commercialSpace;
    final shortTerm = sentiment == BriefSentiment.bullish
        ? isCommercialSpace
              ? '短期催化仍在，板块龙头、发射/组网线索和公告级更新共同支撑热度，但追高需要看新证据是否持续补充。'
              : '短期催化仍在，龙头表现和公告级更新共同支撑板块热度，但追高需要看新证据是否持续补充。'
        : sentiment == BriefSentiment.cautious
        ? isCommercialSpace
              ? '短期催化边际转弱，市场开始从星座组网预期转向验证发射节奏、订单和交付兑现。'
              : '短期催化边际转弱，市场开始从一致预期转向验证订单和业绩兑现。'
        : isCommercialSpace
        ? '短期催化仍在，但强度进入分化阶段，单靠低轨或卫星互联网主题演绎已不足以支撑所有个股。'
        : '短期催化仍在，但强度进入分化阶段，单靠主题演绎已不足以支撑所有个股。';
    final hasOfficial = signals.any((signal) => signal.credibility == '【已公告】');
    final midTerm = hasOfficial
        ? isCommercialSpace
              ? '中期逻辑尚未破坏，公告级信息说明商业航天仍有现实抓手，但能否继续强化要看后续发射、组网和订单交付。'
              : '中期逻辑尚未破坏，公告级信息说明产业景气仍有现实抓手，但能否继续强化要看后续订单与量产。'
        : isCommercialSpace
        ? '中期逻辑仍在，但目前新增证据更多停留在预期层，后续需要政策、牌照、发射和应用订单线索接力。'
        : '中期逻辑仍在，但目前新增证据更多停留在预期层，后续需要客户验证和量产线索接力。';
    final risks = averageChange.abs() > 2
        ? isCommercialSpace
              ? '当前主要风险集中在估值过高、板块拥挤交易，以及发射/组网进度延后。'
              : '当前主要风险集中在估值过高、板块拥挤交易，以及客户验证延后。'
        : isCommercialSpace
        ? '当前主要风险集中在订单兑现慢、政策或牌照不及预期，以及军工采购节奏波动。'
        : '当前主要风险集中在业绩不及预期、量产不达预期，以及客户验证延后。';
    return InvestmentOutlook(
      shortTerm: shortTerm,
      midTerm: midTerm,
      risks: risks,
    );
  }

  String _buildCoreReason(
    BriefSentiment sentiment,
    List<StockQuote> quotes,
    SectorConfig sectorConfig,
  ) {
    final leader = quotes.isEmpty ? '核心股' : quotes.first.name;
    switch (sentiment) {
      case BriefSentiment.bullish:
        return '$leader继续承担景气度锚，说明资金仍愿意为确定性更高的${sectorConfig.name}链条买单。';
      case BriefSentiment.cautious:
        return '$leader也开始承受高位波动，说明板块需要新的公告或订单来重新确认预期。';
      case BriefSentiment.neutral:
        return '龙头仍能稳住主线，但板块内部已经从普涨切换到更重基本面的筛选。';
    }
  }

  ActionDecision _buildActionDecision({
    required BriefSentiment sentiment,
    required double averageChange,
    required BriefContext context,
  }) {
    final base = ActionDecision.fromBrief(
      sentiment: sentiment,
      coreReason: _buildCoreReason(
        sentiment,
        context.quotes,
        context.sectorConfig,
      ),
      maxRisk: _buildMaxRisk(
        context.signals,
        averageChange,
        context.sectorConfig,
      ),
    );
    final overlapCount = context.holdingFocusStocks
        .where((stock) => stock.isOverlappedCore)
        .length;
    final hasHoldingFocus = context.holdingFocusStocks.isNotEmpty;
    final hasSectorLeaders = context.sectorLeaderStocks.isNotEmpty;
    final evidenceParts = <String>[
      if (context.stockSelectionSummary.trim().isNotEmpty)
        context.stockSelectionSummary,
      if (overlapCount > 0) '持仓代表股与板块龙头有$overlapCount只重合。',
      if (hasHoldingFocus && hasSectorLeaders && overlapCount == 0)
        '基金持仓代表股与板块热点暂未重合，说明本轮行情未必完全映射到你的基金。',
      if (!hasHoldingFocus && hasSectorLeaders) '板块有热点，但用户基金持仓映射不足。',
    ];
    final trigger = hasHoldingFocus && hasSectorLeaders && overlapCount == 0
        ? '若持仓代表股开始跟随板块龙头放量走强，再提高动作级别；否则先按板块热、基金未完全跟随处理。'
        : base.triggerCondition;
    return base.copyWith(
      triggerCondition: trigger,
      evidenceChain: evidenceParts.isEmpty
          ? base.evidenceChain
          : evidenceParts.join(' '),
    );
  }

  String _buildMaxRisk(
    List<NewsSignal> signals,
    double averageChange,
    SectorConfig sectorConfig,
  ) {
    final isCommercialSpace =
        sectorConfig.sector == InvestmentSector.commercialSpace;
    if (averageChange > 1.5) {
      return isCommercialSpace
          ? '最大风险是估值与拥挤交易同步抬升，任何低于预期的发射、组网或订单公告都会放大回撤。'
          : '最大风险是估值与拥挤交易同步抬升，任何低于预期的公告都会放大回撤。';
    }
    if (!signals.any((signal) => signal.credibility == '【已公告】')) {
      return isCommercialSpace
          ? '最大风险是发射、组网和订单兑现迟迟没有被正式披露，主题催化可能快速降温。'
          : '最大风险是客户验证和量产节奏迟迟没有被正式披露，主题催化可能快速降温。';
    }
    return isCommercialSpace
        ? '最大风险是后续发射、组网或订单交付进度不及预期，导致当前预期回落。'
        : '最大风险是后续订单或量产进度不及预期，导致当前预期回落。';
  }

  NewsSignal? _findSignalByKeywords(
    List<NewsSignal> signals,
    List<String> words,
  ) {
    for (final signal in signals) {
      final haystack = '${signal.title} ${signal.summary}';
      for (final word in words) {
        if (haystack.contains(word)) {
          return signal;
        }
      }
    }
    return null;
  }

  String _signedPct(double value) {
    final prefix = value >= 0 ? '+' : '';
    return '$prefix${value.toStringAsFixed(2)}%';
  }

  String _tradeAmountLabel(double? amountYuan) {
    if (amountYuan == null) {
      return '暂无';
    }
    return '${(amountYuan / 100000000).toStringAsFixed(1)}亿元';
  }

  String _flowAmountLabel(double? amountYuan) {
    if (amountYuan == null) {
      return '暂无';
    }
    final prefix = amountYuan >= 0 ? '+' : '';
    return '$prefix${(amountYuan / 100000000).toStringAsFixed(1)}亿元';
  }

  String _decimalLabel(double? value) {
    if (value == null) {
      return '--';
    }
    return value.toStringAsFixed(4);
  }
}

List<SourceStatus> _buildBriefSourceStatuses({
  required DateTime generatedAt,
  required SectorConfig sectorConfig,
  required int trackedFundCount,
  required int refreshedFundCount,
  required bool sectorSnapshotAvailable,
  required int quoteTargetCount,
  required int quoteCount,
  required int signalTargetCount,
  required int signalCount,
  required CommunityAnalysisStatus communityStatus,
  required List<DataWarning> warnings,
}) {
  final generatedAtIso = generatedAt.toIso8601String();
  final fundQuality = trackedFundCount == 0
      ? DataQuality.partial
      : refreshedFundCount == 0
      ? DataQuality.unavailable
      : refreshedFundCount < trackedFundCount
      ? DataQuality.degraded
      : DataQuality.complete;
  final quoteQuality = quoteTargetCount == 0
      ? DataQuality.partial
      : quoteCount == 0
      ? DataQuality.degraded
      : quoteCount < quoteTargetCount
      ? DataQuality.partial
      : DataQuality.complete;
  final signalQuality = signalTargetCount == 0
      ? DataQuality.partial
      : signalCount == 0
      ? DataQuality.partial
      : DataQuality.complete;
  return <SourceStatus>[
    SourceStatus(
      id: 'sector',
      label: sectorConfig.marketSectionLabel,
      quality: sectorSnapshotAvailable
          ? DataQuality.complete
          : DataQuality.degraded,
      message: sectorSnapshotAvailable
          ? '板块或指数快照已更新。'
          : '板块快照不可用，已使用持仓代表股近似判断。',
      updatedAtIso: generatedAtIso,
      details: _warningMessagesForSource(warnings, '板块'),
    ),
    SourceStatus(
      id: 'funds',
      label: '基金快照',
      quality: fundQuality,
      message: trackedFundCount == 0
          ? '尚未配置跟踪基金。'
          : '已刷新 $refreshedFundCount/$trackedFundCount 只跟踪基金。',
      updatedAtIso: generatedAtIso,
      details: _warningMessagesForSource(warnings, '基金'),
    ),
    SourceStatus(
      id: 'quotes',
      label: '代表股行情',
      quality: quoteQuality,
      message: quoteTargetCount == 0
          ? '暂无可映射的代表股行情目标。'
          : '已取得 $quoteCount/$quoteTargetCount 个代表股行情。',
      updatedAtIso: generatedAtIso,
      details: _warningMessagesForSource(warnings, '行情'),
    ),
    SourceStatus(
      id: 'news',
      label: '新闻公告',
      quality: signalQuality,
      message: signalTargetCount == 0
          ? '暂无可采集的新闻公告目标。'
          : '已筛选 $signalCount 条近期新闻/公告信号。',
      updatedAtIso: generatedAtIso,
      details: _warningMessagesForSource(warnings, '新闻公告'),
    ),
    SourceStatus(
      id: 'community',
      label: '社区情绪',
      quality: _qualityForCommunityStatus(communityStatus.kind),
      message: communityStatus.message,
      updatedAtIso: generatedAtIso,
      details: _warningMessagesForSource(warnings, '社区情绪'),
    ),
  ];
}

List<String> _warningMessagesForSource(
  List<DataWarning> warnings,
  String source,
) {
  return warnings
      .where((warning) => warning.source == source)
      .map((warning) => warning.message)
      .toList();
}

DataQuality _qualityForCommunityStatus(CommunityAnalysisStatusKind kind) {
  switch (kind) {
    case CommunityAnalysisStatusKind.aiEnhanced:
      return DataQuality.complete;
    case CommunityAnalysisStatusKind.ruleBased:
      return DataQuality.partial;
    case CommunityAnalysisStatusKind.fallback:
      return DataQuality.degraded;
    case CommunityAnalysisStatusKind.failed:
      return DataQuality.degraded;
    case CommunityAnalysisStatusKind.unavailable:
    case CommunityAnalysisStatusKind.noSamples:
    case CommunityAnalysisStatusKind.skipped:
      return DataQuality.partial;
  }
}

class _QuoteCacheEntry {
  const _QuoteCacheEntry({required this.quote, required this.expiresAt});

  final StockQuote quote;
  final DateTime expiresAt;
}

class _CommunityAnalysisResult {
  const _CommunityAnalysisResult({
    required this.insights,
    required this.status,
  });

  final List<FundCommunityInsight> insights;
  final CommunityAnalysisStatus status;
}

CommunityAnalysisStatus _communityStatusFromInsights(
  CommunityAnalysisStatusKind kind,
  String message,
  List<FundCommunityInsight> insights,
) {
  return CommunityAnalysisStatus(
    kind: kind,
    message: message,
    fundCount: insights.length,
    postCount: insights.fold<int>(0, (sum, insight) => sum + insight.postCount),
    replyCount: insights.fold<int>(
      0,
      (sum, insight) => sum + insight.replyCount,
    ),
  );
}
