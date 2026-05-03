import 'dart:async';

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'services.dart';

class AppController extends ChangeNotifier {
  AppController({
    required this.store,
    required this.fundRepository,
    required this.briefRepository,
    EtfFlowRepository? etfFlowRepository,
    MainlineSignalService? mainlineSignalService,
    CpoMarketService? marketService,
    OpenAiCompatibleLlmService? llmService,
    ApiSettings? initialSettings,
    AppThemePreset? initialThemePreset,
    InvestmentSector? initialActiveSector,
    List<TrackedFund>? initialTrackedFunds,
    CpoBrief? initialBrief,
    Map<String, FundSnapshot>? initialSnapshots,
    Map<String, FundPosition>? initialPositions,
    List<StockQuote>? initialHoldingQuotes,
    EtfFlowSnapshotSummary? initialEtfFlowSummary,
    EtfFlowAiDigestState? initialEtfFlowAiDigestState,
    MainlineAiInterpretation? initialMainlineAiInterpretation,
    MainlineAiInterpretationState? initialMainlineAiInterpretationState,
    this.aiStreamUpdateInterval = const Duration(milliseconds: 100),
  }) : apiSettings = initialSettings ?? const ApiSettings(),
       appThemePreset = initialThemePreset ?? AppThemePreset.skyBlue,
       activeSector = initialActiveSector ?? InvestmentSector.cpo,
       trackedFunds = List<TrackedFund>.from(
         initialTrackedFunds ?? const <TrackedFund>[],
       ),
       latestBrief = initialBrief,
       etfFlowRepository = etfFlowRepository ?? EastMoneyEtfFlowRepository(),
       mainlineSignalService = mainlineSignalService ?? MainlineSignalService(),
       marketService = marketService ?? CpoMarketService(),
       llmService = llmService ?? OpenAiCompatibleLlmService(),
       fundSnapshots = Map<String, FundSnapshot>.from(
         initialSnapshots ?? const <String, FundSnapshot>{},
       ),
       fundPositions = Map<String, FundPosition>.from(
         initialPositions ?? const <String, FundPosition>{},
       ),
       holdingQuotes = List<StockQuote>.from(
         initialHoldingQuotes ?? const <StockQuote>[],
       ),
       etfFlowSummary = initialEtfFlowSummary,
       etfFlowAiDigestState =
           initialEtfFlowAiDigestState ?? const EtfFlowAiDigestState(),
       mainlineAiInterpretation = initialMainlineAiInterpretation,
       mainlineAiInterpretationState =
           initialMainlineAiInterpretationState ??
           const MainlineAiInterpretationState() {
    appThemePresetListenable = ValueNotifier<AppThemePreset>(appThemePreset);
    _rebuildMainlineState();
  }

  final AppStore store;
  final FundRepository fundRepository;
  final BriefRepository briefRepository;
  final EtfFlowRepository etfFlowRepository;
  final MainlineSignalService mainlineSignalService;
  final CpoMarketService marketService;
  final OpenAiCompatibleLlmService llmService;
  final Duration aiStreamUpdateInterval;

  ApiSettings apiSettings;
  AppThemePreset appThemePreset;
  late final ValueNotifier<AppThemePreset> appThemePresetListenable;
  InvestmentSector activeSector;
  List<TrackedFund> trackedFunds;
  Map<String, FundSnapshot> fundSnapshots;
  Map<String, FundPosition> fundPositions;
  CpoBrief? latestBrief;
  SectorSnapshot? latestSectorSnapshot;
  List<StockQuote> latestQuotes = <StockQuote>[];
  List<StockQuote> holdingQuotes;
  List<NewsSignal> latestSignals = <NewsSignal>[];
  List<RepresentativeStock> holdingFocusStocks = <RepresentativeStock>[];
  List<RepresentativeStock> sectorLeaderStocks = <RepresentativeStock>[];
  String stockSelectionSummary = '';
  List<BriefChatMessage> briefChatMessages = <BriefChatMessage>[];
  List<BriefChatSession> briefChatSessions = <BriefChatSession>[];
  List<String> briefWarnings = <String>[];
  List<String> aiWebSearchEvents = <String>[];
  String aiReasoningSummary = '';
  AiAnalysisProgress aiAnalysisProgress = const AiAnalysisProgress.idle();
  EtfFlowSnapshotSummary? etfFlowSummary;
  EtfFlowAiDigestState etfFlowAiDigestState;
  String? mainlineSelectedFundCode;
  MainlineFundSignalSnapshot? mainlineSignalSnapshot;
  List<MainlineCandidateFund> mainlineCandidates = <MainlineCandidateFund>[];
  MainlineAiInterpretation? mainlineAiInterpretation;
  MainlineAiInterpretationState mainlineAiInterpretationState;
  DateTime? lastFundRefreshAt;
  DateTime? lastStockRefreshAt;
  DateTime? lastEtfFlowRefreshAt;
  bool isRefreshingFunds = false;
  bool isRefreshingFundsSilently = false;
  bool isRefreshingStocks = false;
  bool isRefreshingEtfFlow = false;
  bool isRefreshingMainline = false;
  bool _pendingFundRefresh = false;
  bool isHydrating = false;
  bool hasHydrated = false;
  bool isGeneratingBrief = false;
  bool isStreamingAiAnalysis = false;
  bool isSendingBriefQuestion = false;
  bool isTestingConnection = false;
  String? fundError;
  String? briefError;
  String? stockError;
  String? etfFlowError;
  String? mainlineError;
  String? briefChatError;
  String? connectionMessage;
  bool? connectionSucceeded;
  Future<void>? _hydrateFuture;
  Timer? _aiProgressTimer;
  DateTime? _aiProgressStartedAt;
  int _workspaceLoadVersion = 0;
  int _fundRefreshVersion = 0;
  int _mainlineRefreshVersion = 0;
  int _mainlineAiVersion = 0;
  int _stockRefreshVersion = 0;
  int _etfFlowRefreshVersion = 0;
  int _briefGenerationVersion = 0;
  bool _isAppForeground = true;
  bool _pendingBriefRetryAfterBackground = false;
  int _briefBackgroundRetryAttempts = 0;
  int? _backgroundedBriefGenerationVersion;

  static const int _maxBriefBackgroundRetries = 1;

  SectorConfig get sectorConfig => sectorConfigFor(activeSector);
  bool get isAppForeground => _isAppForeground;

  bool _isCurrentWorkspaceRequest(InvestmentSector sector, int requestVersion) {
    return activeSector == sector && _workspaceLoadVersion == requestVersion;
  }

  bool _isCurrentFundRefresh(InvestmentSector sector, int requestVersion) {
    return activeSector == sector && _fundRefreshVersion == requestVersion;
  }

  bool _isCurrentMainlineRefresh(InvestmentSector sector, int requestVersion) {
    return activeSector == sector && _mainlineRefreshVersion == requestVersion;
  }

  bool _isCurrentMainlineAiRequest(
    InvestmentSector sector,
    String code,
    int requestVersion,
  ) {
    return activeSector == sector &&
        mainlineSelectedFundCode == code &&
        _mainlineAiVersion == requestVersion;
  }

  bool _isCurrentStockRefresh(InvestmentSector sector, int requestVersion) {
    return activeSector == sector && _stockRefreshVersion == requestVersion;
  }

  bool _isCurrentBriefGeneration(InvestmentSector sector, int requestVersion) {
    return activeSector == sector && _briefGenerationVersion == requestVersion;
  }

  bool _wasBriefGenerationBackgrounded(int requestVersion) {
    return _backgroundedBriefGenerationVersion == requestVersion;
  }

  void handleAppVisibilityChanged({required bool isForeground}) {
    if (_isAppForeground == isForeground) {
      return;
    }
    _isAppForeground = isForeground;
    if (!isForeground) {
      if (isGeneratingBrief || isStreamingAiAnalysis) {
        _backgroundedBriefGenerationVersion = _briefGenerationVersion;
        aiAnalysisProgress = aiAnalysisProgress.copyWith(
          title: '后台保持中',
          detail: '应用已切入后台，长时间模型流式请求可能被系统中断；回到前台后会自动恢复或重试。',
          elapsedSeconds: _aiProgressElapsedSeconds(),
        );
        notifyListeners();
      }
      return;
    }
    if (_pendingBriefRetryAfterBackground && !isGeneratingBrief) {
      _runQueuedBriefRetryAfterBackground();
      return;
    }
    if (isGeneratingBrief &&
        _wasBriefGenerationBackgrounded(_briefGenerationVersion)) {
      aiAnalysisProgress = aiAnalysisProgress.copyWith(
        title: '已回到前台',
        detail: '生成任务仍在进行；如果后台期间网络流被中断，会自动重试一次。',
        elapsedSeconds: _aiProgressElapsedSeconds(),
      );
      notifyListeners();
    }
  }

  void _startAiAnalysisProgress() {
    _aiProgressStartedAt = DateTime.now();
    _aiProgressTimer?.cancel();
    aiAnalysisProgress = const AiAnalysisProgress(
      phase: AiAnalysisPhase.collectingData,
      progress: 0.08,
      title: '采集公开材料',
      detail: '正在拉取基金、行情、新闻和社区情绪材料。',
    );
    _aiProgressTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isStreamingAiAnalysis && !isGeneratingBrief) {
        return;
      }
      aiAnalysisProgress = aiAnalysisProgress.copyWith(
        elapsedSeconds: _aiProgressElapsedSeconds(),
      );
      notifyListeners();
    });
  }

  void _updateAiAnalysisProgress(
    AiAnalysisPhase phase, {
    required double progress,
    required String title,
    required String detail,
    bool notify = true,
  }) {
    aiAnalysisProgress = AiAnalysisProgress(
      phase: phase,
      progress: progress,
      title: title,
      detail: detail,
      elapsedSeconds: _aiProgressElapsedSeconds(),
    );
    if (notify) {
      notifyListeners();
    }
  }

  void _finishAiAnalysisProgress({
    required bool success,
    String? detail,
    bool notify = true,
  }) {
    _aiProgressTimer?.cancel();
    _aiProgressTimer = null;
    aiAnalysisProgress = AiAnalysisProgress(
      phase: success ? AiAnalysisPhase.completed : AiAnalysisPhase.failed,
      progress: success ? 1 : aiAnalysisProgress.progress,
      title: success ? '分析完成' : '分析失败',
      detail: detail ?? (success ? 'AI 简报已生成。' : '已回退到规则引擎结果。'),
      elapsedSeconds: _aiProgressElapsedSeconds(),
    );
    if (notify) {
      notifyListeners();
    }
  }

  void _resetAiAnalysisProgress() {
    _aiProgressTimer?.cancel();
    _aiProgressTimer = null;
    _aiProgressStartedAt = null;
    aiAnalysisProgress = const AiAnalysisProgress.idle();
  }

  bool _prepareBriefRetryAfterBackground({
    required int requestVersion,
    required Object error,
    required CpoBrief? previousBrief,
  }) {
    if (!_wasBriefGenerationBackgrounded(requestVersion) ||
        _briefBackgroundRetryAttempts >= _maxBriefBackgroundRetries) {
      return false;
    }
    _briefBackgroundRetryAttempts += 1;
    _pendingBriefRetryAfterBackground = true;
    briefError = null;
    final detail = describeError(error);
    final retryMessage = _isAppForeground
        ? '切后台期间生成任务中断，正在自动重试。'
        : '切后台期间生成任务中断，回到前台后会自动重试。';
    final warning = '$retryMessage 原因：$detail';
    if (!briefWarnings.contains(warning)) {
      briefWarnings = <String>[...briefWarnings, warning];
    }
    if (latestBrief == null && previousBrief != null) {
      latestBrief = previousBrief;
    }
    _aiProgressTimer?.cancel();
    _aiProgressTimer = null;
    aiAnalysisProgress = AiAnalysisProgress(
      phase: AiAnalysisPhase.waitingForModel,
      progress: aiAnalysisProgress.progress,
      title: _isAppForeground ? '正在自动重试' : '等待前台恢复',
      detail: retryMessage,
      elapsedSeconds: _aiProgressElapsedSeconds(),
    );
    return true;
  }

  void _runQueuedBriefRetryAfterBackground() {
    if (!_pendingBriefRetryAfterBackground ||
        !_isAppForeground ||
        isGeneratingBrief) {
      return;
    }
    _pendingBriefRetryAfterBackground = false;
    briefWarnings = briefWarnings
        .where((warning) => !warning.contains('回到前台后会自动重试'))
        .toList();
    unawaited(generateBrief(retryAfterBackground: true));
  }

  int _aiProgressElapsedSeconds() {
    final startedAt = _aiProgressStartedAt;
    if (startedAt == null) {
      return 0;
    }
    return DateTime.now().difference(startedAt).inSeconds;
  }

  String _promptAssemblyDetail(CommunityAnalysisStatus communityStatus) {
    switch (communityStatus.kind) {
      case CommunityAnalysisStatusKind.aiEnhanced:
        return '基金、行情、新闻和 AI 打标后的社区情绪已就绪，正在组装 Prompt。';
      case CommunityAnalysisStatusKind.ruleBased:
        return '基金、行情、新闻和规则分析后的社区情绪已就绪，正在组装 Prompt。';
      case CommunityAnalysisStatusKind.fallback:
        return '社区模型打标失败后已用规则兜底，正在组装 Prompt；下次更新仍会重新采集并尝试 AI 打标。';
      case CommunityAnalysisStatusKind.failed:
        return '社区情绪本次采集失败，正在用其余材料组装 Prompt；下次更新仍会重新采集。';
      case CommunityAnalysisStatusKind.noSamples:
        return '社区情绪本次无有效样本，正在用基金、行情和新闻材料组装 Prompt。';
      case CommunityAnalysisStatusKind.unavailable:
        return '社区情绪当前不可用，正在用基金、行情和新闻材料组装 Prompt。';
      case CommunityAnalysisStatusKind.skipped:
        return '社区情绪本次未触发，正在用基金、行情和新闻材料组装 Prompt。';
    }
  }

  static AppController create() {
    final fundRepository = EastMoneyFundRepository();
    final etfFlowRepository = EastMoneyEtfFlowRepository();
    final marketService = CpoMarketService();
    final llmService = OpenAiCompatibleLlmService();
    return AppController(
      store: SharedPrefsAppStore(),
      fundRepository: fundRepository,
      etfFlowRepository: etfFlowRepository,
      briefRepository: LiveBriefRepository(
        fundRepository: fundRepository,
        marketService: marketService,
        llmService: llmService,
      ),
      marketService: marketService,
      llmService: llmService,
    );
  }

  static Future<AppController> bootstrap() async {
    final controller = AppController.create();
    await controller.hydrate();
    return controller;
  }

  Future<void> hydrate() {
    return _hydrateFuture ??= _hydrate();
  }

  Future<void> _hydrate() async {
    isHydrating = true;
    notifyListeners();
    try {
      final themePresetFuture = store.loadAppThemePreset();
      final settingsFuture = store.loadApiSettings();
      final activeSectorFuture = store.loadActiveSector();
      final etfFlowSummaryFuture = store.loadCachedEtfFlowSnapshotSummary();

      _setThemePreset(await themePresetFuture);
      apiSettings = await settingsFuture;
      activeSector = await activeSectorFuture;
      etfFlowSummary = await etfFlowSummaryFuture;
      await _loadActiveWorkspace();
      final cachedBrief = latestBrief;
      latestBrief = _reparseCachedAiBrief(cachedBrief);
      await _migrateCurrentBriefSessionFromHistory(sector: activeSector);
      if (cachedBrief?.aiAnalysisMarkdown.trim().isNotEmpty == true) {
        unawaited(store.saveCachedBrief(latestBrief, sector: activeSector));
      }
      hasHydrated = true;
    } catch (_) {
      _hydrateFuture = null;
      rethrow;
    } finally {
      isHydrating = false;
      notifyListeners();
    }
  }

  Future<void> _loadActiveWorkspace() async {
    final sector = activeSector;
    final state = await _loadWorkspaceState(sector);
    _applyWorkspaceState(state);
  }

  Future<_WorkspaceState> _loadWorkspaceState(InvestmentSector sector) async {
    final config = sectorConfigFor(sector);
    final fundsFuture = store.loadTrackedFunds(sector: sector);
    final snapshotsFuture = store.loadFundSnapshots(sector: sector);
    final positionsFuture = store.loadFundPositions(sector: sector);
    final mainlineSelectedCodeFuture = store.loadMainlineSelectedFundCode(
      sector: sector,
    );
    final cachedBriefFuture = store.loadCachedBrief(sector: sector);
    final chatMessagesFuture = store.loadBriefChatMessages(sector: sector);
    final chatSessionsFuture = store.loadBriefChatSessions(sector: sector);

    var nextTrackedFunds = await fundsFuture;
    final nextSnapshots = await snapshotsFuture;
    final nextPositions = await positionsFuture;
    final nextMainlineSelectedCode = await mainlineSelectedCodeFuture;
    final nextBrief = await cachedBriefFuture;
    final nextMessages = await chatMessagesFuture;
    final nextSessions = await chatSessionsFuture;
    if (nextTrackedFunds.isEmpty && config.defaultFunds.isNotEmpty) {
      nextTrackedFunds = List<TrackedFund>.from(config.defaultFunds);
      await store.saveTrackedFunds(nextTrackedFunds, sector: sector);
    }
    return _WorkspaceState(
      trackedFunds: nextTrackedFunds,
      fundSnapshots: nextSnapshots,
      fundPositions: nextPositions,
      mainlineSelectedFundCode: nextMainlineSelectedCode,
      latestBrief: nextBrief,
      briefChatMessages: nextMessages,
      briefChatSessions: nextSessions,
    );
  }

  void _applyWorkspaceState(_WorkspaceState state) {
    trackedFunds = List<TrackedFund>.from(state.trackedFunds);
    fundSnapshots = Map<String, FundSnapshot>.from(state.fundSnapshots);
    fundPositions = Map<String, FundPosition>.from(state.fundPositions);
    mainlineSelectedFundCode = _resolveMainlineSelectedCode(
      state.mainlineSelectedFundCode,
    );
    latestBrief = state.latestBrief;
    briefChatMessages = List<BriefChatMessage>.from(state.briefChatMessages);
    briefChatSessions = List<BriefChatSession>.from(state.briefChatSessions);
    latestSectorSnapshot = null;
    latestQuotes = <StockQuote>[];
    holdingQuotes = <StockQuote>[];
    latestSignals = <NewsSignal>[];
    holdingFocusStocks = <RepresentativeStock>[];
    sectorLeaderStocks = <RepresentativeStock>[];
    stockSelectionSummary = '';
    briefWarnings = <String>[];
    aiWebSearchEvents = <String>[];
    aiReasoningSummary = '';
    fundError = null;
    briefError = null;
    stockError = null;
    briefChatError = null;
    mainlineError = null;
    _resetMainlineAiInterpretation();
    _rebuildMainlineState();
    lastFundRefreshAt = null;
    lastStockRefreshAt = null;
  }

  Future<void> switchSector(InvestmentSector sector) async {
    if (sector == activeSector && !isHydrating) {
      return;
    }
    final requestVersion = ++_workspaceLoadVersion;
    activeSector = sector;
    _fundRefreshVersion += 1;
    _mainlineRefreshVersion += 1;
    _mainlineAiVersion += 1;
    _stockRefreshVersion += 1;
    _briefGenerationVersion += 1;
    _pendingFundRefresh = false;
    isRefreshingFunds = false;
    isRefreshingFundsSilently = false;
    isRefreshingMainline = false;
    _resetMainlineAiInterpretation();
    isRefreshingStocks = false;
    isGeneratingBrief = false;
    isStreamingAiAnalysis = false;
    _resetAiAnalysisProgress();
    isHydrating = true;
    notifyListeners();
    try {
      await store.saveActiveSector(sector);
      final state = await _loadWorkspaceState(sector);
      if (!_isCurrentWorkspaceRequest(sector, requestVersion)) {
        return;
      }
      _applyWorkspaceState(state);
      latestBrief = _reparseCachedAiBrief(latestBrief);
      await _migrateCurrentBriefSessionFromHistory(sector: sector);
    } finally {
      if (_isCurrentWorkspaceRequest(sector, requestVersion)) {
        isHydrating = false;
        notifyListeners();
      }
    }
  }

  Future<void> saveThemePreset(AppThemePreset preset) async {
    if (preset == appThemePreset) {
      return;
    }
    _setThemePreset(preset);
    await store.saveAppThemePreset(preset);
  }

  Future<void> refreshEtfFlow({bool runAi = true}) async {
    if (isRefreshingEtfFlow) {
      return;
    }
    final requestVersion = ++_etfFlowRefreshVersion;
    isRefreshingEtfFlow = true;
    etfFlowError = null;
    if (runAi && apiSettings.isReady) {
      etfFlowAiDigestState = EtfFlowAiDigestState(
        status: EtfFlowAiDigestStatus.generating,
        message: '规则矩阵已先行生成，正在请求模型增强解读。',
        updatedAtIso: DateTime.now().toIso8601String(),
      );
    } else {
      etfFlowAiDigestState = const EtfFlowAiDigestState();
    }
    notifyListeners();

    EtfFlowSnapshotSummary? nextSummary;
    try {
      final shareBaselines = await store.loadEtfShareBaselines();
      final snapshot = await etfFlowRepository.fetchSnapshot(
        shareBaselines: shareBaselines,
      );
      if (_etfFlowRefreshVersion != requestVersion) {
        return;
      }
      await store.saveEtfShareBaselines(
        _etfShareBaselinesFromSnapshot(snapshot),
      );
      nextSummary = snapshot.toCachedSummary(bucketLimit: 50);
      etfFlowSummary = nextSummary;
      lastEtfFlowRefreshAt = snapshot.updatedAt;
      await store.saveCachedEtfFlowSnapshotSummary(nextSummary);
      notifyListeners();
    } catch (error) {
      if (_etfFlowRefreshVersion == requestVersion) {
        etfFlowError = 'ETF资金刷新失败：${describeError(error)}';
        if (etfFlowSummary != null) {
          etfFlowSummary = _summaryWithSourceStatus(
            etfFlowSummary!,
            SourceStatus(
              id: 'eastmoney_etf_realtime',
              label: '东方财富实时行情',
              quality: DataQuality.degraded,
              message: '实时接口失败，已保留上一版缓存。',
              updatedAtIso: DateTime.now().toIso8601String(),
              details: <String>[describeError(error)],
            ),
          );
        }
        etfFlowAiDigestState = const EtfFlowAiDigestState(
          status: EtfFlowAiDigestStatus.failed,
          message: '实时数据刷新失败，本次未触发AI增强。',
        );
      }
      return;
    } finally {
      if (_etfFlowRefreshVersion == requestVersion) {
        isRefreshingEtfFlow = false;
        notifyListeners();
      }
    }

    if (!runAi || !apiSettings.isReady) {
      if (_etfFlowRefreshVersion == requestVersion) {
        etfFlowAiDigestState = const EtfFlowAiDigestState();
        notifyListeners();
      }
      return;
    }
    await _generateEtfFlowAiDigest(nextSummary, requestVersion);
  }

  Future<void> _generateEtfFlowAiDigest(
    EtfFlowSnapshotSummary summary,
    int requestVersion,
  ) async {
    etfFlowAiDigestState = EtfFlowAiDigestState(
      status: EtfFlowAiDigestStatus.generating,
      message: '正在生成ETF资金矩阵AI解读。',
      updatedAtIso: DateTime.now().toIso8601String(),
    );
    notifyListeners();
    try {
      final digest = await llmService.generateEtfFlowDigest(
        summary: summary,
        settings: apiSettings,
      );
      if (_etfFlowRefreshVersion != requestVersion) {
        return;
      }
      final nextSummary = summary.copyWith(digest: digest);
      etfFlowSummary = nextSummary;
      etfFlowAiDigestState = EtfFlowAiDigestState(
        status: EtfFlowAiDigestStatus.success,
        message: 'AI增强解读已生成。',
        updatedAtIso: DateTime.now().toIso8601String(),
      );
      await store.saveCachedEtfFlowSnapshotSummary(nextSummary);
    } catch (error) {
      if (_etfFlowRefreshVersion != requestVersion) {
        return;
      }
      etfFlowAiDigestState = EtfFlowAiDigestState(
        status: EtfFlowAiDigestStatus.failed,
        message: 'AI增强失败（${describeError(error)}），页面保留规则解读。',
        updatedAtIso: DateTime.now().toIso8601String(),
      );
      etfFlowError = 'AI增强失败：${describeError(error)}';
    } finally {
      if (_etfFlowRefreshVersion == requestVersion) {
        notifyListeners();
      }
    }
  }

  EtfFlowSnapshotSummary _summaryWithSourceStatus(
    EtfFlowSnapshotSummary summary,
    SourceStatus status,
  ) {
    final statuses = summary.sourceStatuses
        .where((item) => item.id != status.id)
        .toList();
    return summary.copyWith(
      sourceStatuses: <SourceStatus>[...statuses, status],
    );
  }

  Map<String, EtfShareBaseline> _etfShareBaselinesFromSnapshot(
    EtfFlowSnapshot snapshot,
  ) {
    final baselines = <String, EtfShareBaseline>{};
    for (final item in snapshot.items) {
      final estimatedShares = item.estimatedShares;
      if (estimatedShares == null || estimatedShares <= 0) {
        continue;
      }
      baselines[item.code] = EtfShareBaseline(
        code: item.code,
        estimatedShares: estimatedShares,
        price: item.price,
        updatedAtIso: snapshot.updatedAt.toIso8601String(),
      );
    }
    return baselines;
  }

  void _setThemePreset(AppThemePreset preset) {
    if (preset == appThemePreset) {
      return;
    }
    appThemePreset = preset;
    appThemePresetListenable.value = preset;
  }

  CpoBrief? _reparseCachedAiBrief(CpoBrief? brief) {
    if (brief == null || brief.aiAnalysisMarkdown.trim().isEmpty) {
      return brief;
    }
    return mergeBriefWithAiAnalysis(
      brief.copyWith(aiAnalysisMarkdown: ''),
      brief.aiAnalysisMarkdown,
    );
  }

  List<TrackedFund> get priorityFunds =>
      trackedFunds.where((fund) => fund.isPriority).toList();

  List<FundSnapshot> get orderedSnapshots {
    return trackedFunds
        .map((fund) => fundSnapshots[fund.code])
        .whereType<FundSnapshot>()
        .toList();
  }

  bool isTracked(String code) {
    return trackedFunds.any((fund) => fund.code == code);
  }

  bool isPriority(String code) {
    return trackedFunds.any((fund) => fund.code == code && fund.isPriority);
  }

  FundSnapshot? snapshotFor(String code) {
    return fundSnapshots[code];
  }

  String? _resolveMainlineSelectedCode(String? preferredCode) {
    final preferred = preferredCode?.trim() ?? '';
    if (preferred.isNotEmpty && isTracked(preferred)) {
      return preferred;
    }
    if (trackedFunds.isEmpty) {
      return null;
    }
    final priority = trackedFunds.where((fund) => fund.isPriority).toList();
    return (priority.isNotEmpty ? priority.first : trackedFunds.first).code;
  }

  void _rebuildMainlineState() {
    final selectedCode = _resolveMainlineSelectedCode(mainlineSelectedFundCode);
    mainlineSelectedFundCode = selectedCode;
    final marketInput = _mainlineMarketInput();
    final snapshots = <MainlineFundSignalSnapshot>[];
    for (final fund in trackedFunds) {
      final snapshot = fundSnapshots[fund.code];
      if (snapshot == null) {
        continue;
      }
      snapshots.add(
        mainlineSignalService.buildSnapshot(snapshot, market: marketInput),
      );
    }
    mainlineCandidates = mainlineSignalService.buildCandidates(snapshots);
    if (selectedCode == null) {
      mainlineSignalSnapshot = null;
      return;
    }
    for (final snapshot in snapshots) {
      if (snapshot.code == selectedCode) {
        mainlineSignalSnapshot = snapshot;
        return;
      }
    }
    final baseSnapshot = fundSnapshots[selectedCode];
    mainlineSignalSnapshot = baseSnapshot == null
        ? null
        : mainlineSignalService.buildSnapshot(
            baseSnapshot,
            market: marketInput,
          );
  }

  MainlineMarketInput _mainlineMarketInput() {
    return MainlineMarketInput(
      sectorSnapshot: latestSectorSnapshot,
      marketUpdatedAtIso: lastStockRefreshAt?.toIso8601String() ?? '',
      fundUpdatedAtIso: lastFundRefreshAt?.toIso8601String() ?? '',
      holdingQuotes: holdingQuotes.isNotEmpty ? holdingQuotes : latestQuotes,
      holdingFocusStocks: holdingFocusStocks,
      sectorLeaderStocks: sectorLeaderStocks,
    );
  }

  void _resetMainlineAiInterpretation() {
    mainlineAiInterpretation = null;
    mainlineAiInterpretationState = const MainlineAiInterpretationState();
  }

  Future<void> selectMainlineFund(String code) async {
    final selected = _resolveMainlineSelectedCode(code);
    if (selected == mainlineSelectedFundCode) {
      return;
    }
    _mainlineAiVersion += 1;
    mainlineSelectedFundCode = selected;
    _resetMainlineAiInterpretation();
    _rebuildMainlineState();
    await store.saveMainlineSelectedFundCode(selected, sector: activeSector);
    notifyListeners();
  }

  Future<void> refreshMainlineFund() async {
    if (isRefreshingMainline) {
      return;
    }
    final sector = activeSector;
    final requestVersion = ++_mainlineRefreshVersion;
    _mainlineAiVersion += 1;
    final selectedCode = _resolveMainlineSelectedCode(mainlineSelectedFundCode);
    if (selectedCode == null) {
      mainlineError = null;
      _resetMainlineAiInterpretation();
      _rebuildMainlineState();
      notifyListeners();
      return;
    }
    isRefreshingMainline = true;
    mainlineError = null;
    if (apiSettings.isReady) {
      mainlineAiInterpretation = null;
      mainlineAiInterpretationState = MainlineAiInterpretationState(
        status: MainlineAiInterpretationStatus.generating,
        message: '规则信号已先行生成，正在请求 AI 小白解读。',
        updatedAtIso: DateTime.now().toIso8601String(),
      );
    } else {
      _resetMainlineAiInterpretation();
    }
    notifyListeners();
    try {
      final tracked = trackedFunds.firstWhere(
        (fund) => fund.code == selectedCode,
        orElse: () => TrackedFund(code: selectedCode, name: selectedCode),
      );
      final snapshot = await fundRepository.fetchSnapshot(
        selectedCode,
        fallbackName: tracked.name,
      );
      if (!_isCurrentMainlineRefresh(sector, requestVersion)) {
        return;
      }
      fundSnapshots = <String, FundSnapshot>{
        ...fundSnapshots,
        selectedCode: snapshot,
      };
      trackedFunds = trackedFunds.map((fund) {
        if (fund.code != selectedCode) {
          return fund;
        }
        return fund.copyWith(name: snapshot.name);
      }).toList();
      await store.saveTrackedFunds(trackedFunds, sector: sector);
      await store.saveFundSnapshots(fundSnapshots, sector: sector);
      await store.saveMainlineSelectedFundCode(selectedCode, sector: sector);
      if (latestSectorSnapshot == null && !isRefreshingStocks) {
        await refreshStockMarketData(silent: true);
        if (!_isCurrentMainlineRefresh(sector, requestVersion)) {
          return;
        }
      }
      _rebuildMainlineState();
      final snapshotForAi = mainlineSignalSnapshot;
      if (snapshotForAi != null && apiSettings.isReady) {
        unawaited(
          _generateMainlineAiInterpretation(
            snapshotForAi,
            sector: sector,
            code: selectedCode,
          ),
        );
      } else if (snapshotForAi != null) {
        mainlineAiInterpretationState = const MainlineAiInterpretationState();
      }
    } catch (error) {
      if (_isCurrentMainlineRefresh(sector, requestVersion)) {
        mainlineError = '主线基金刷新失败：${describeError(error)}';
        mainlineAiInterpretationState = const MainlineAiInterpretationState(
          status: MainlineAiInterpretationStatus.failed,
          message: '主线基金刷新失败，本次未触发 AI 解读。',
        );
        _rebuildMainlineState();
      }
    } finally {
      if (_isCurrentMainlineRefresh(sector, requestVersion)) {
        isRefreshingMainline = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshMainlineAiInterpretation() async {
    final snapshot = mainlineSignalSnapshot;
    final code = mainlineSelectedFundCode;
    if (snapshot == null || code == null) {
      _resetMainlineAiInterpretation();
      notifyListeners();
      return;
    }
    if (!apiSettings.isReady) {
      mainlineAiInterpretation = null;
      mainlineAiInterpretationState = const MainlineAiInterpretationState();
      notifyListeners();
      return;
    }
    await _generateMainlineAiInterpretation(
      snapshot,
      sector: activeSector,
      code: code,
    );
  }

  Future<void> _generateMainlineAiInterpretation(
    MainlineFundSignalSnapshot snapshot, {
    required InvestmentSector sector,
    required String code,
  }) async {
    final requestVersion = ++_mainlineAiVersion;
    mainlineAiInterpretationState = MainlineAiInterpretationState(
      status: MainlineAiInterpretationStatus.generating,
      message: '正在生成主线基金 AI 解读。',
      updatedAtIso: DateTime.now().toIso8601String(),
    );
    notifyListeners();
    try {
      final interpretation = await llmService
          .generateMainlineFundInterpretation(
            snapshot: snapshot,
            settings: apiSettings,
          );
      if (!_isCurrentMainlineAiRequest(sector, code, requestVersion)) {
        return;
      }
      mainlineAiInterpretation = interpretation;
      mainlineAiInterpretationState = MainlineAiInterpretationState(
        status: MainlineAiInterpretationStatus.success,
        message: 'AI 解读已生成；若与规则结论冲突，页面优先显示 AI 结论。',
        updatedAtIso: DateTime.now().toIso8601String(),
      );
    } catch (error) {
      if (!_isCurrentMainlineAiRequest(sector, code, requestVersion)) {
        return;
      }
      mainlineAiInterpretation = null;
      mainlineAiInterpretationState = MainlineAiInterpretationState(
        status: MainlineAiInterpretationStatus.failed,
        message: 'AI 解读失败（${describeError(error)}），页面保留规则结论。',
        updatedAtIso: DateTime.now().toIso8601String(),
      );
    } finally {
      if (_isCurrentMainlineAiRequest(sector, code, requestVersion)) {
        notifyListeners();
      }
    }
  }

  FundPosition? positionFor(String code) {
    return fundPositions[code];
  }

  FundObservation? observationFor(String code) {
    final observations =
        latestBrief?.fundObservations ?? const <FundObservation>[];
    for (final observation in observations) {
      if (observation.code == code) {
        return observation;
      }
    }
    return null;
  }

  FundCommunityInsight? communityInsightFor(String code) {
    final insights =
        latestBrief?.communityInsights ?? const <FundCommunityInsight>[];
    for (final insight in insights) {
      if (insight.fundCode == code) {
        return insight;
      }
    }
    return null;
  }

  Future<List<FundSearchItem>> searchFunds(String query) {
    return fundRepository.searchFunds(query);
  }

  Future<void> refreshTrackedFunds({
    bool silent = false,
    bool realtimeOnly = false,
  }) async {
    if (isRefreshingFunds) {
      _pendingFundRefresh = true;
      return;
    }
    final sector = activeSector;
    final requestVersion = ++_fundRefreshVersion;
    final fundsToRefresh = List<TrackedFund>.from(trackedFunds);
    final startingSnapshots = Map<String, FundSnapshot>.from(fundSnapshots);
    if (fundsToRefresh.isEmpty) {
      if (_isCurrentFundRefresh(sector, requestVersion)) {
        fundSnapshots = <String, FundSnapshot>{};
        holdingQuotes = <StockQuote>[];
        isRefreshingFunds = false;
        isRefreshingFundsSilently = false;
        notifyListeners();
      }
      return;
    }
    isRefreshingFunds = true;
    isRefreshingFundsSilently = silent;
    fundError = null;
    if (!silent) {
      notifyListeners();
    }

    final refreshedNames = <String, String>{};
    final nextSnapshots = Map<String, FundSnapshot>.from(startingSnapshots);
    final failedCodes = <String>[];

    for (final fund in fundsToRefresh) {
      try {
        final snapshot = realtimeOnly && nextSnapshots.containsKey(fund.code)
            ? await fundRepository.fetchRealtimeEstimate(
                fund.code,
                fallbackName: fund.name,
              )
            : await fundRepository.fetchSnapshot(
                fund.code,
                fallbackName: fund.name,
              );
        nextSnapshots[fund.code] = realtimeOnly
            ? _mergeRealtimeSnapshot(nextSnapshots[fund.code], snapshot)
            : snapshot;
        refreshedNames[fund.code] = snapshot.name;
        if (realtimeOnly && _isCurrentFundRefresh(sector, requestVersion)) {
          final activeCodes = trackedFunds.map((fund) => fund.code).toSet();
          final liveSnapshots = Map<String, FundSnapshot>.from(nextSnapshots)
            ..removeWhere((code, _) => !activeCodes.contains(code));
          fundSnapshots = liveSnapshots;
          trackedFunds = trackedFunds.map((fund) {
            final refreshedName = refreshedNames[fund.code];
            return refreshedName == null
                ? fund
                : fund.copyWith(name: refreshedName);
          }).toList();
          notifyListeners();
        }
      } catch (_) {
        failedCodes.add(fund.code);
      }
    }

    final currentFunds = List<TrackedFund>.from(trackedFunds);
    final activeCodes = currentFunds.map((fund) => fund.code).toSet();
    nextSnapshots.removeWhere((code, _) => !activeCodes.contains(code));
    final nextTrackedFunds = currentFunds.map((fund) {
      final refreshedName = refreshedNames[fund.code];
      return refreshedName == null ? fund : fund.copyWith(name: refreshedName);
    }).toList();
    final nextHoldingQuotes = await _fetchHoldingQuotes(nextSnapshots.values);
    if (!_isCurrentFundRefresh(sector, requestVersion)) {
      isRefreshingFunds = false;
      isRefreshingFundsSilently = false;
      notifyListeners();
      if (_pendingFundRefresh) {
        _pendingFundRefresh = false;
        await refreshTrackedFunds(silent: true, realtimeOnly: realtimeOnly);
      }
      return;
    }
    trackedFunds = nextTrackedFunds;
    fundSnapshots = nextSnapshots;
    holdingQuotes = nextHoldingQuotes;
    _rebuildMainlineState();
    if (failedCodes.length == fundsToRefresh.length) {
      fundError = '基金数据刷新失败，请稍后重试。';
    } else if (failedCodes.isNotEmpty) {
      fundError = '部分基金刷新失败：${failedCodes.join('、')}';
    }

    await store.saveTrackedFunds(trackedFunds, sector: sector);
    await store.saveFundSnapshots(fundSnapshots, sector: sector);
    lastFundRefreshAt = DateTime.now();
    isRefreshingFunds = false;
    isRefreshingFundsSilently = false;
    notifyListeners();
    if (_pendingFundRefresh) {
      _pendingFundRefresh = false;
      await refreshTrackedFunds(silent: true, realtimeOnly: realtimeOnly);
    }
  }

  FundSnapshot _mergeRealtimeSnapshot(
    FundSnapshot? previous,
    FundSnapshot realtime,
  ) {
    if (previous == null) {
      return realtime;
    }
    return previous.copyWith(
      name: realtime.name,
      latestNav: realtime.latestNav,
      latestNavDate: realtime.latestNavDate,
      estimatedNav: realtime.estimatedNav,
      estimatedChangePct: realtime.estimatedChangePct,
      estimateTime: realtime.estimateTime,
    );
  }

  Future<void> refreshFundRealtime({bool silent = false}) {
    return refreshTrackedFunds(silent: silent, realtimeOnly: true);
  }

  Future<void> refreshStockMarketData({bool silent = false}) async {
    if (isRefreshingStocks) {
      return;
    }
    final sector = activeSector;
    final requestVersion = ++_stockRefreshVersion;
    isRefreshingStocks = true;
    final config = sectorConfigFor(sector);
    var workingFunds = List<TrackedFund>.from(trackedFunds);
    var workingSnapshots = Map<String, FundSnapshot>.from(fundSnapshots);
    final fallbackQuotes = List<StockQuote>.from(latestQuotes);
    final fallbackSignals = List<NewsSignal>.from(latestSignals);
    stockError = null;
    if (!silent) {
      notifyListeners();
    }

    try {
      if (workingFunds.isNotEmpty &&
          workingSnapshots.isEmpty &&
          !isRefreshingFunds) {
        await refreshTrackedFunds(silent: true);
        if (!_isCurrentStockRefresh(sector, requestVersion)) {
          return;
        }
        workingFunds = List<TrackedFund>.from(trackedFunds);
        workingSnapshots = Map<String, FundSnapshot>.from(fundSnapshots);
      }

      final prioritySnapshots = <FundSnapshot>[];
      final regularSnapshots = <FundSnapshot>[];
      for (final fund in workingFunds) {
        final snapshot = workingSnapshots[fund.code];
        if (snapshot == null) {
          continue;
        }
        if (fund.isPriority) {
          prioritySnapshots.add(snapshot);
        } else {
          regularSnapshots.add(snapshot);
        }
      }

      final warnings = <String>[];
      var sectorTargets = const <StockTarget>[];
      if (config.hasBoard) {
        try {
          sectorTargets = await marketService.fetchSectorComponentTargets(
            config,
          );
          if (!_isCurrentStockRefresh(sector, requestVersion)) {
            return;
          }
        } catch (error) {
          warnings.add(
            '${config.marketSectionLabel}成分股接口失败（${describeError(error)}），已使用核心种子标的兜底。',
          );
        }
      }

      final initialRepresentativeStocks = selectRepresentativeStocks(
        prioritySnapshots,
        regularSnapshots,
        config,
        sectorTargets: sectorTargets,
      );
      final quoteTargets = _buildDynamicQuoteTargets(
        config: config,
        holdingStocks: initialRepresentativeStocks,
        sectorTargets: sectorTargets,
        hasTrackedFunds: workingFunds.isNotEmpty,
      );

      SectorSnapshot? sectorSnapshot;
      try {
        sectorSnapshot = await marketService.fetchSectorSnapshotForConfig(
          config,
        );
        if (!_isCurrentStockRefresh(sector, requestVersion)) {
          return;
        }
      } catch (error) {
        warnings.add(
          '${config.marketSectionLabel}接口失败（${describeError(error)}），已保留上一版快照。',
        );
      }

      List<StockQuote> quotes = const <StockQuote>[];
      var quotesLoaded = false;
      if (quoteTargets.isNotEmpty) {
        try {
          quotes = await marketService.fetchQuotesByTargets(quoteTargets);
          if (!_isCurrentStockRefresh(sector, requestVersion)) {
            return;
          }
          quotesLoaded = true;
        } catch (error) {
          warnings.add('行情接口失败（${describeError(error)}），已保留上一版行情。');
        }
      } else if (workingFunds.isNotEmpty && workingSnapshots.isNotEmpty) {
        warnings.add('未在关注基金前十大持仓中识别到${config.name}代表股，本次重点个股将显示为暂无。');
      }

      if (sectorSnapshot == null && quotes.isNotEmpty) {
        sectorSnapshot = FallbackBriefGenerator().estimateSectorSnapshot(
          quotes,
          config,
        );
      }

      var stockSelection = selectDynamicRepresentativeStocks(
        priorityFunds: prioritySnapshots,
        regularFunds: regularSnapshots,
        sectorConfig: config,
        quotes: quotes,
        signals: const <NewsSignal>[],
        sectorTargets: sectorTargets,
      );
      List<NewsSignal> signals = const <NewsSignal>[];
      var signalsLoaded = false;
      final signalTargets = _signalTargetsForSelection(
        stockSelection,
        fallbackTargets: quoteTargets,
      );
      if (signalTargets.isNotEmpty) {
        try {
          signals = await marketService.fetchSignals(signalTargets);
          if (!_isCurrentStockRefresh(sector, requestVersion)) {
            return;
          }
          signalsLoaded = true;
        } catch (error) {
          warnings.add('新闻与公告采集失败（${describeError(error)}），已保留上一版信号。');
        }
      }
      stockSelection = selectDynamicRepresentativeStocks(
        priorityFunds: prioritySnapshots,
        regularFunds: regularSnapshots,
        sectorConfig: config,
        quotes: quotesLoaded ? quotes : fallbackQuotes,
        signals: signalsLoaded ? signals : fallbackSignals,
        sectorTargets: sectorTargets,
      );
      final selectedCodes = stockSelection.mergedStocks
          .map((stock) => stock.code)
          .toSet();
      final selectedQuotes = selectedCodes.isEmpty
          ? quotes
          : quotes
                .where((quote) => selectedCodes.contains(quote.code))
                .toList();

      if (!_isCurrentStockRefresh(sector, requestVersion)) {
        return;
      }
      if (quotesLoaded || quoteTargets.isEmpty) {
        latestQuotes = selectedQuotes;
      }
      if (signalsLoaded || quoteTargets.isEmpty) {
        latestSignals = signals;
      }
      holdingFocusStocks = stockSelection.holdingFocusStocks;
      sectorLeaderStocks = stockSelection.sectorLeaderStocks;
      stockSelectionSummary = stockSelection.summary;
      if (sectorSnapshot != null) {
        latestSectorSnapshot = sectorSnapshot;
      }
      lastStockRefreshAt = DateTime.now();
      _rebuildMainlineState();
      stockError = warnings.isEmpty ? null : warnings.join('\n');
    } catch (error) {
      if (_isCurrentStockRefresh(sector, requestVersion)) {
        stockError = '个股更新失败：${describeError(error)}';
      }
    } finally {
      isRefreshingStocks = false;
      notifyListeners();
    }
  }

  Future<String?> addTrackedFund(
    FundSearchItem item, {
    bool priority = false,
  }) async {
    if (isTracked(item.code)) {
      return '该基金已在跟踪列表中。';
    }
    trackedFunds = <TrackedFund>[
      ...trackedFunds,
      TrackedFund(code: item.code, name: item.name, isPriority: priority),
    ];
    mainlineSelectedFundCode ??= item.code;
    _rebuildMainlineState();
    await store.saveTrackedFunds(trackedFunds, sector: activeSector);
    await store.saveMainlineSelectedFundCode(
      mainlineSelectedFundCode,
      sector: activeSector,
    );
    notifyListeners();
    await refreshTrackedFunds(silent: true);
    return null;
  }

  Future<void> removeTrackedFund(String code) async {
    trackedFunds = trackedFunds.where((fund) => fund.code != code).toList();
    fundSnapshots.remove(code);
    fundPositions.remove(code);
    if (mainlineSelectedFundCode == code) {
      mainlineSelectedFundCode = _resolveMainlineSelectedCode(null);
    }
    _rebuildMainlineState();
    await _refreshHoldingQuotes(fundSnapshots.values);
    await store.saveTrackedFunds(trackedFunds, sector: activeSector);
    await store.saveFundSnapshots(fundSnapshots, sector: activeSector);
    await store.saveFundPositions(fundPositions, sector: activeSector);
    await store.saveMainlineSelectedFundCode(
      mainlineSelectedFundCode,
      sector: activeSector,
    );
    notifyListeners();
  }

  Future<void> saveFundPosition({
    required String code,
    required FundPositionInputMode mode,
    required double inputValue,
    required double referenceNav,
    double? cumulativeProfit,
  }) async {
    if (referenceNav <= 0 || inputValue <= 0) {
      return;
    }
    final shares = mode == FundPositionInputMode.amount
        ? inputValue / referenceNav
        : inputValue;
    final currentValue = shares * referenceNav;
    final costBasis = cumulativeProfit == null
        ? null
        : currentValue - cumulativeProfit;
    fundPositions = <String, FundPosition>{
      ...fundPositions,
      code: FundPosition(
        inputMode: mode,
        shares: shares,
        costBasis: costBasis,
        updatedAtIso: DateTime.now().toIso8601String(),
      ),
    };
    await store.saveFundPositions(fundPositions, sector: activeSector);
    notifyListeners();
  }

  Future<void> clearFundPosition(String code) async {
    if (!fundPositions.containsKey(code)) {
      return;
    }
    fundPositions = Map<String, FundPosition>.from(fundPositions)..remove(code);
    await store.saveFundPositions(fundPositions, sector: activeSector);
    notifyListeners();
  }

  Future<void> _refreshHoldingQuotes(Iterable<FundSnapshot> snapshots) async {
    holdingQuotes = await _fetchHoldingQuotes(snapshots);
  }

  Future<List<StockQuote>> _fetchHoldingQuotes(
    Iterable<FundSnapshot> snapshots,
  ) async {
    final holdingTargets = snapshots
        .expand((snapshot) => snapshot.holdings)
        .map((holding) {
          final code = holding.stockCode.trim();
          if (code.isEmpty) {
            return null;
          }
          return StockTarget(
            code: code,
            marketSymbol: stockMarketSymbolForCode(code),
            name: holding.stockName.trim().isEmpty ? code : holding.stockName,
            secId: holding.quoteSecId,
          );
        })
        .whereType<StockTarget>()
        .fold<Map<String, StockTarget>>(<String, StockTarget>{}, (map, target) {
          map[target.secId.isEmpty ? target.code : target.secId] = target;
          return map;
        })
        .values
        .toList();
    if (holdingTargets.isEmpty) {
      return <StockQuote>[];
    }
    try {
      return await marketService.fetchQuotesByTargets(holdingTargets);
    } catch (_) {
      return const <StockQuote>[];
    }
  }

  List<StockTarget> _buildDynamicQuoteTargets({
    required SectorConfig config,
    required List<RepresentativeStock> holdingStocks,
    required List<StockTarget> sectorTargets,
    required bool hasTrackedFunds,
  }) {
    final targets = <StockTarget>[
      if (hasTrackedFunds)
        ...holdingStocks.map((stock) => stock.toStockTarget()),
      ...sectorTargets,
      ...config.coreTargets,
      ...config.candidateTargets,
      if (config.indexTarget != null) config.indexTarget!,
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
    final selectedTargets = selection.mergedStocks
        .take(8)
        .map((stock) => stock.toStockTarget())
        .toList();
    if (selectedTargets.isNotEmpty) {
      return selectedTargets;
    }
    return fallbackTargets.take(8).toList();
  }

  Future<void> togglePriority(String code) async {
    trackedFunds = trackedFunds.map((fund) {
      if (fund.code == code) {
        return fund.copyWith(isPriority: !fund.isPriority);
      }
      return fund;
    }).toList();
    await store.saveTrackedFunds(trackedFunds, sector: activeSector);
    notifyListeners();
  }

  Future<void> saveApiConfig(ApiSettings settings) async {
    apiSettings = settings;
    connectionMessage = null;
    connectionSucceeded = null;
    await store.saveApiSettings(settings);
    notifyListeners();
  }

  Future<void> testApiConnection(ApiSettings settings) async {
    connectionMessage = null;
    connectionSucceeded = null;
    if (!settings.isReady) {
      connectionSucceeded = false;
      connectionMessage = '请先填写 Base URL、API Key 和模型名。';
      notifyListeners();
      return;
    }
    isTestingConnection = true;
    notifyListeners();
    try {
      final result = await llmService.testConnection(settings);
      connectionSucceeded = true;
      connectionMessage = '连接成功：$result';
    } catch (error) {
      connectionSucceeded = false;
      connectionMessage = '连接失败：${describeError(error)}';
    } finally {
      isTestingConnection = false;
      notifyListeners();
    }
  }

  String buildPromptPreview() {
    final special = trackedFunds.where((fund) => fund.isPriority).toList();
    final normal = trackedFunds.where((fund) => !fund.isPriority).toList();
    final config = sectorConfig;
    final lines = <String>[
      systemPromptForSector(
        config,
        promptStyle: apiSettings.promptStyle,
      ).trim(),
      '',
      '━━━━━━━━━━━━━━━━━━━━━━━━',
      '# 当前${config.name}跟踪基金（联动预览）',
      '━━━━━━━━━━━━━━━━━━━━━━━━',
      '重点基金：',
    ];
    if (special.isEmpty) {
      lines.add('暂无');
    } else {
      for (final fund in special) {
        lines.add('- ${fund.code} ${fund.name}');
      }
    }
    lines.add('');
    lines.add('普通跟踪基金：');
    if (normal.isEmpty) {
      lines.add('暂无');
    } else {
      for (final fund in normal) {
        lines.add('- ${fund.code} ${fund.name}');
      }
    }
    lines.add('');
    lines.add('分析风格：${promptStyleLabel(apiSettings.promptStyle)}');
    lines.add(promptStyleDescription(apiSettings.promptStyle));
    lines.add('');
    lines.add('模型网页搜索：${apiSettings.enableWebSearch ? '已启用' : '未启用'}');
    lines.add('');
    lines.add(
      '执行时会将上述基金与${config.name}行情、新闻、公告、基金快照一起注入结构化材料，并要求模型直接输出中文 Markdown 简报。',
    );
    return lines.join('\n');
  }

  Future<void> generateBrief({bool retryAfterBackground = false}) async {
    final sector = activeSector;
    final requestVersion = ++_briefGenerationVersion;
    final config = sectorConfigFor(sector);
    final settings = apiSettings;
    final shouldRunAi = settings.isReady;
    final fundsForRequest = List<TrackedFund>.from(trackedFunds);
    final previousBrief = latestBrief;
    final previousMessages = List<BriefChatMessage>.from(briefChatMessages);
    var shouldRetryAfterBackground = false;
    _backgroundedBriefGenerationVersion = null;
    if (!retryAfterBackground) {
      _briefBackgroundRetryAttempts = 0;
      _pendingBriefRetryAfterBackground = false;
    }
    isGeneratingBrief = true;
    isStreamingAiAnalysis = shouldRunAi;
    aiWebSearchEvents = <String>[];
    aiReasoningSummary = '';
    if (shouldRunAi) {
      _startAiAnalysisProgress();
    } else {
      _resetAiAnalysisProgress();
    }
    briefError = null;
    briefWarnings = <String>[];
    if (shouldRunAi) {
      latestBrief = null;
    }
    notifyListeners();

    try {
      final bundle = await briefRepository.buildBrief(
        settings,
        fundsForRequest,
        config,
        onProgress: shouldRunAi
            ? (progress) {
                if (!_isCurrentBriefGeneration(sector, requestVersion)) {
                  return;
                }
                _updateAiAnalysisProgress(
                  progress.phase,
                  progress: progress.progress,
                  title: progress.title,
                  detail: progress.detail,
                );
              }
            : null,
      );
      if (!_isCurrentBriefGeneration(sector, requestVersion)) {
        return;
      }
      if (shouldRunAi) {
        _updateAiAnalysisProgress(
          AiAnalysisPhase.preparingPrompt,
          progress: 0.88,
          title: '整理分析材料',
          detail: _promptAssemblyDetail(bundle.communityStatus),
        );
      }
      latestQuotes = bundle.quotes;
      latestSignals = bundle.signals;
      latestSectorSnapshot = bundle.sectorSnapshot ?? latestSectorSnapshot;
      holdingFocusStocks = bundle.holdingFocusStocks;
      sectorLeaderStocks = bundle.sectorLeaderStocks;
      stockSelectionSummary = bundle.stockSelectionSummary;
      briefWarnings = bundle.warnings;
      fundSnapshots = <String, FundSnapshot>{
        ...fundSnapshots,
        ...bundle.fundSnapshots,
      };
      trackedFunds = fundsForRequest.map((fund) {
        final snapshot = fundSnapshots[fund.code];
        return snapshot == null ? fund : fund.copyWith(name: snapshot.name);
      }).toList();
      final nextHoldingQuotes = await _fetchHoldingQuotes(fundSnapshots.values);
      if (!_isCurrentBriefGeneration(sector, requestVersion)) {
        return;
      }
      holdingQuotes = nextHoldingQuotes;
      _rebuildMainlineState();

      final baseBrief = bundle.brief.copyWith(aiAnalysisMarkdown: '');
      if (shouldRunAi) {
        isStreamingAiAnalysis = true;
        _updateAiAnalysisProgress(
          AiAnalysisPhase.waitingForModel,
          progress: 0.35,
          title: '等待模型响应',
          detail: '请求已发送给 ${settings.model}，如果模型联网检索，通常会在这里等待较久。',
          notify: false,
        );
        notifyListeners();
        var aiProducedMarkdown = false;
        AiStreamUpdateScheduler? streamScheduler;
        try {
          final context = _buildAnalysisContext(
            bundle,
            generatedAt: baseBrief.generatedAt,
          );
          final baseSentiment = baseBrief.sentiment;
          streamScheduler = AiStreamUpdateScheduler(
            interval: aiStreamUpdateInterval,
            onUpdate: (update) {
              if (!_isCurrentBriefGeneration(sector, requestVersion)) {
                return;
              }
              var shouldNotify = false;
              final fullText = update.fullText;
              if (fullText != null && fullText.trim().isNotEmpty) {
                // Keep the structured brief hidden until the AI stream finishes.
                _updateAiAnalysisProgress(
                  AiAnalysisPhase.streamingAnswer,
                  progress: 0.82,
                  title: '生成 AI 简报',
                  detail: '模型已经开始输出正文，正在等待完整结论。',
                  notify: false,
                );
                shouldNotify = true;
              }
              final reasoningSummary = update.reasoningSummary;
              if (reasoningSummary != null) {
                aiReasoningSummary = reasoningSummary;
                _updateAiAnalysisProgress(
                  AiAnalysisPhase.reasoning,
                  progress: 0.68,
                  title: '整合推理摘要',
                  detail: '模型正在把搜索结果、行情和基金持仓合并成交易判断。',
                  notify: false,
                );
                shouldNotify = true;
              }
              if (update.webSearchEvents.isNotEmpty) {
                var nextEvents = aiWebSearchEvents;
                for (final eventText in update.webSearchEvents) {
                  if (eventText.trim().isEmpty ||
                      nextEvents.contains(eventText)) {
                    continue;
                  }
                  nextEvents = <String>[...nextEvents, eventText];
                }
                if (!identical(nextEvents, aiWebSearchEvents)) {
                  aiWebSearchEvents = nextEvents;
                  _updateAiAnalysisProgress(
                    AiAnalysisPhase.webSearching,
                    progress: 0.52,
                    title: '联网搜索核验',
                    detail: '已捕获 ${nextEvents.length} 条搜索或网页读取动作，正在继续核验。',
                    notify: false,
                  );
                  shouldNotify = true;
                }
              }
              if (shouldNotify) {
                notifyListeners();
              }
            },
          );
          final streamed = await llmService.streamAnalysis(
            context,
            settings,
            onProgress: (fullText) {
              if (fullText.trim().isEmpty) {
                return;
              }
              streamScheduler?.pushText(fullText);
            },
            onReasoningSummary: (summary) {
              streamScheduler?.pushReasoning(summary);
            },
            onWebSearchEvent: (eventText) {
              if (eventText.trim().isEmpty) {
                return;
              }
              streamScheduler?.pushSearchEvent(eventText);
            },
          );
          streamScheduler.flush();
          if (!_isCurrentBriefGeneration(sector, requestVersion)) {
            return;
          }
          _updateAiAnalysisProgress(
            AiAnalysisPhase.finalizing,
            progress: 0.94,
            title: '融合最终简报',
            detail: 'AI 正文已返回，正在合并交易结论和结构化卡片。',
          );
          if (streamed.trim().isEmpty) {
            final nextWarnings = List<String>.from(briefWarnings);
            nextWarnings.add('AI 分析未返回正文，已使用规则引擎兜底。');
            briefWarnings = nextWarnings;
            latestBrief = _briefWithModelSourceStatus(
              baseBrief.copyWith(engine: '规则引擎（AI 失败兜底）'),
              settings: settings,
              aiTriggered: true,
              aiSucceeded: false,
              message: 'AI 未返回正文，已显示规则引擎兜底结果。',
            );
            _finishAiAnalysisProgress(
              success: false,
              detail: 'AI 未返回正文，已显示规则引擎兜底结果。',
            );
          } else {
            aiProducedMarkdown = true;
            latestBrief = _briefWithModelSourceStatus(
              mergeBriefWithAiAnalysis(baseBrief, streamed),
              settings: settings,
              aiTriggered: true,
              aiSucceeded: true,
              message: 'AI 简报已生成。',
            );
            if (latestBrief!.sentiment != baseSentiment) {
              final nextWarnings = List<String>.from(briefWarnings);
              nextWarnings.add('AI 与规则结论存在分歧，顶部交易结论已按 AI 最新判断融合更新。');
              briefWarnings = nextWarnings;
            }
            _finishAiAnalysisProgress(
              success: true,
              detail: 'AI 简报已完成并替换为最终结果。',
            );
          }
        } catch (error) {
          streamScheduler?.flush();
          if (!_isCurrentBriefGeneration(sector, requestVersion)) {
            return;
          }
          shouldRetryAfterBackground = _prepareBriefRetryAfterBackground(
            requestVersion: requestVersion,
            error: error,
            previousBrief: previousBrief,
          );
          if (shouldRetryAfterBackground) {
            return;
          }
          final nextWarnings = List<String>.from(briefWarnings);
          nextWarnings.add('AI 分析流式调用失败（${describeError(error)}），已使用规则引擎兜底。');
          briefWarnings = nextWarnings;
          latestBrief = _briefWithModelSourceStatus(
            baseBrief.copyWith(engine: '规则引擎（AI 失败兜底）'),
            settings: settings,
            aiTriggered: true,
            aiSucceeded: false,
            message: 'AI 调用失败，已显示规则引擎兜底结果。',
          );
          _finishAiAnalysisProgress(
            success: false,
            detail: 'AI 调用失败，已显示规则引擎兜底结果。',
          );
        } finally {
          streamScheduler?.dispose();
          if (_isCurrentBriefGeneration(sector, requestVersion)) {
            isStreamingAiAnalysis = false;
            if (aiProducedMarkdown &&
                settings.enableWebSearch &&
                aiWebSearchEvents.isEmpty) {
              final nextWarnings = List<String>.from(briefWarnings);
              nextWarnings.add(
                '本次流式输出未暴露联网搜索步骤，可能是当前上游未透传 Responses/web_search 事件。',
              );
              briefWarnings = nextWarnings;
            }
            notifyListeners();
          }
        }
      } else {
        latestBrief = _briefWithModelSourceStatus(
          baseBrief,
          settings: settings,
          aiTriggered: false,
          aiSucceeded: false,
          message: '模型配置不完整，本次使用规则引擎。',
        );
      }
      if (!_isCurrentBriefGeneration(sector, requestVersion)) {
        return;
      }
      if (shouldRetryAfterBackground) {
        return;
      }
      await store.saveTrackedFunds(trackedFunds, sector: sector);
      await store.saveFundSnapshots(fundSnapshots, sector: sector);
      await store.saveCachedBrief(latestBrief, sector: sector);
      if (latestBrief != null) {
        if (previousBrief != null) {
          await _archiveBriefChatSession(
            previousBrief,
            messages: previousMessages,
            sector: sector,
          );
        }
        briefChatMessages = <BriefChatMessage>[];
        briefChatError = null;
        await store.saveBriefChatMessages(briefChatMessages, sector: sector);
      }
    } catch (error) {
      if (_isCurrentBriefGeneration(sector, requestVersion)) {
        shouldRetryAfterBackground = _prepareBriefRetryAfterBackground(
          requestVersion: requestVersion,
          error: error,
          previousBrief: previousBrief,
        );
        if (!shouldRetryAfterBackground) {
          briefError = '更新失败：${describeError(error)}';
          if (latestBrief == null && previousBrief != null) {
            latestBrief = previousBrief;
          }
          if (latestBrief != null) {
            briefWarnings = <String>['本次更新失败，已保留上一版简报。'];
          }
          if (shouldRunAi) {
            _finishAiAnalysisProgress(
              success: false,
              detail: '更新失败，已保留上一版简报。',
              notify: false,
            );
          }
        }
      }
    } finally {
      if (_briefGenerationVersion == requestVersion) {
        isGeneratingBrief = false;
        isStreamingAiAnalysis = false;
        notifyListeners();
        if (shouldRetryAfterBackground) {
          _runQueuedBriefRetryAfterBackground();
        }
      }
    }
  }

  Future<void> sendBriefQuestion(String question) async {
    final trimmedQuestion = question.trim();
    if (trimmedQuestion.isEmpty || isSendingBriefQuestion) {
      return;
    }
    if (!apiSettings.isReady) {
      briefChatError = '请先在设置中补全 Base URL、API Key 和模型名。';
      notifyListeners();
      return;
    }
    if (latestBrief == null) {
      briefChatError = '请先生成一次简报，再继续追问。';
      notifyListeners();
      return;
    }
    final sector = activeSector;
    final now = DateTime.now();
    final userMessage = BriefChatMessage(
      id: 'user_${now.microsecondsSinceEpoch}',
      role: 'user',
      content: trimmedQuestion,
      createdAtIso: now.toIso8601String(),
    );
    final assistantMessage = BriefChatMessage(
      id: 'assistant_${now.microsecondsSinceEpoch}',
      role: 'assistant',
      content: '',
      createdAtIso: now.toIso8601String(),
    );
    briefChatMessages = <BriefChatMessage>[
      ...briefChatMessages,
      userMessage,
      assistantMessage,
    ];
    isSendingBriefQuestion = true;
    briefChatError = null;
    notifyListeners();

    try {
      final context = _buildCurrentAnalysisContext();
      final history = briefChatMessages
          .where((message) => message.id != assistantMessage.id)
          .toList();
      final answer = await llmService.streamFollowUpQuestion(
        context: context,
        brief: latestBrief!,
        settings: apiSettings,
        question: trimmedQuestion,
        messages: history,
        onProgress: (fullText) {
          if (fullText.trim().isEmpty) {
            return;
          }
          _replaceBriefChatMessage(
            assistantMessage.id,
            assistantMessage.copyWith(content: fullText),
          );
          notifyListeners();
        },
      );
      _replaceBriefChatMessage(
        assistantMessage.id,
        assistantMessage.copyWith(content: answer),
      );
      await store.saveBriefChatMessages(briefChatMessages, sector: sector);
    } catch (error) {
      final message = '追问失败：${describeError(error)}';
      briefChatError = message;
      _replaceBriefChatMessage(
        assistantMessage.id,
        assistantMessage.copyWith(content: message),
      );
      await store.saveBriefChatMessages(briefChatMessages, sector: sector);
    } finally {
      isSendingBriefQuestion = false;
      notifyListeners();
    }
  }

  Future<void> clearBriefChat() async {
    briefChatMessages = <BriefChatMessage>[];
    briefChatSessions = <BriefChatSession>[];
    briefChatError = null;
    await store.saveBriefChatMessages(briefChatMessages, sector: activeSector);
    await store.saveBriefChatSessions(briefChatSessions, sector: activeSector);
    notifyListeners();
  }

  Future<void> deleteBriefChatSession(String sessionId) async {
    if (sessionId.trim().isEmpty) {
      return;
    }
    final nextSessions = briefChatSessions
        .where((session) => session.id != sessionId)
        .toList();
    if (nextSessions.length == briefChatSessions.length) {
      return;
    }

    briefChatSessions = nextSessions;
    await store.saveBriefChatSessions(briefChatSessions, sector: activeSector);
    notifyListeners();
  }

  void _replaceBriefChatMessage(String id, BriefChatMessage replacement) {
    briefChatMessages = briefChatMessages.map((message) {
      if (message.id == id) {
        return replacement;
      }
      return message;
    }).toList();
  }

  String _briefChatSessionIdFor(CpoBrief brief) {
    return 'brief_${brief.generatedAtIso}';
  }

  bool _sessionMatchesBrief(BriefChatSession session, CpoBrief brief) {
    return session.id == _briefChatSessionIdFor(brief) ||
        session.briefGeneratedAtIso == brief.generatedAtIso;
  }

  Future<void> _migrateCurrentBriefSessionFromHistory({
    required InvestmentSector sector,
  }) async {
    final brief = latestBrief;
    if (brief == null || briefChatSessions.isEmpty) {
      return;
    }
    BriefChatSession? currentSession;
    final archivedSessions = <BriefChatSession>[];
    for (final session in briefChatSessions) {
      if (_sessionMatchesBrief(session, brief)) {
        currentSession ??= session;
      } else {
        archivedSessions.add(session);
      }
    }
    if (currentSession == null) {
      return;
    }
    var shouldSaveCurrentMessages = false;
    if (briefChatMessages.isEmpty && currentSession.messages.isNotEmpty) {
      briefChatMessages = List<BriefChatMessage>.from(currentSession.messages);
      shouldSaveCurrentMessages = true;
    }
    briefChatSessions = _sortBriefChatSessionsByUpdatedAt(archivedSessions);
    await store.saveBriefChatSessions(briefChatSessions, sector: sector);
    if (shouldSaveCurrentMessages) {
      await store.saveBriefChatMessages(briefChatMessages, sector: sector);
    }
  }

  Future<void> _archiveBriefChatSession(
    CpoBrief brief, {
    required List<BriefChatMessage> messages,
    required InvestmentSector sector,
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    final session = BriefChatSession(
      id: _briefChatSessionIdFor(brief),
      sector: sector,
      briefGeneratedAtIso: brief.generatedAtIso,
      briefAiMarkdown: brief.aiAnalysisMarkdown,
      messages: List<BriefChatMessage>.from(messages),
      updatedAtIso: nowIso,
    );
    briefChatSessions = _sortBriefChatSessionsByUpdatedAt(<BriefChatSession>[
      session,
      ...briefChatSessions.where((item) => item.id != session.id),
    ]).take(20).toList();
    await store.saveBriefChatSessions(briefChatSessions, sector: sector);
  }

  CpoBrief _briefWithModelSourceStatus(
    CpoBrief brief, {
    required ApiSettings settings,
    required bool aiTriggered,
    required bool aiSucceeded,
    required String message,
  }) {
    final statuses = brief.sourceStatuses
        .where((status) => status.id != 'model')
        .toList();
    final dataWarnings = brief.dataWarnings
        .where((warning) => warning.source != '模型')
        .toList();
    final modelQuality = !aiTriggered
        ? DataQuality.partial
        : aiSucceeded
        ? settings.enableWebSearch && aiWebSearchEvents.isEmpty
              ? DataQuality.partial
              : DataQuality.complete
        : DataQuality.degraded;
    final modelMessage = !aiTriggered
        ? '模型配置未完成，本次未触发 AI。'
        : aiSucceeded
        ? settings.enableWebSearch && aiWebSearchEvents.isEmpty
              ? '模型已返回正文，但上游未透传联网搜索过程。'
              : '模型增强分析已完成。'
        : message;
    if (modelQuality != DataQuality.complete) {
      dataWarnings.add(
        DataWarning(source: '模型', message: modelMessage, quality: modelQuality),
      );
    }
    final nextStatuses = <SourceStatus>[
      ...statuses,
      SourceStatus(
        id: 'model',
        label: settings.enableWebSearch ? '模型与网页搜索' : '模型分析',
        quality: modelQuality,
        message: modelMessage,
        updatedAtIso: DateTime.now().toIso8601String(),
        details: aiWebSearchEvents,
      ),
    ];
    return brief.copyWith(
      sourceStatuses: nextStatuses,
      dataWarnings: dataWarnings,
      dataQuality: briefDataQualityFromSourceStatuses(nextStatuses),
    );
  }

  BriefContext _buildCurrentAnalysisContext() {
    final prioritySnapshots = <FundSnapshot>[];
    final regularSnapshots = <FundSnapshot>[];
    for (final fund in trackedFunds) {
      final snapshot = fundSnapshots[fund.code];
      if (snapshot == null) {
        continue;
      }
      if (fund.isPriority) {
        prioritySnapshots.add(snapshot);
      } else {
        regularSnapshots.add(snapshot);
      }
    }
    var nextHoldingFocusStocks = holdingFocusStocks;
    var nextSectorLeaderStocks = sectorLeaderStocks;
    var nextStockSelectionSummary = stockSelectionSummary;
    if (nextHoldingFocusStocks.isEmpty && nextSectorLeaderStocks.isEmpty) {
      final selection = selectDynamicRepresentativeStocks(
        priorityFunds: prioritySnapshots,
        regularFunds: regularSnapshots,
        sectorConfig: sectorConfig,
        quotes: latestQuotes,
        signals: latestSignals,
      );
      nextHoldingFocusStocks = selection.holdingFocusStocks;
      nextSectorLeaderStocks = selection.sectorLeaderStocks;
      nextStockSelectionSummary = selection.summary;
    }
    return BriefContext(
      generatedAt: latestBrief?.generatedAt ?? DateTime.now(),
      sectorConfig: sectorConfig,
      sectorSnapshot: latestSectorSnapshot,
      priorityFunds: prioritySnapshots,
      regularFunds: regularSnapshots,
      quotes: latestQuotes,
      signals: latestSignals,
      representativeStocks: nextHoldingFocusStocks,
      holdingFocusStocks: nextHoldingFocusStocks,
      sectorLeaderStocks: nextSectorLeaderStocks,
      stockSelectionSummary: nextStockSelectionSummary,
      communityInsights:
          latestBrief?.communityInsights ?? const <FundCommunityInsight>[],
      communityStatus:
          latestBrief?.communityStatus ?? const CommunityAnalysisStatus(),
      dataQuality: latestBrief?.dataQuality ?? DataQuality.complete,
      sourceStatuses: latestBrief?.sourceStatuses ?? const <SourceStatus>[],
      dataWarnings: latestBrief?.dataWarnings ?? const <DataWarning>[],
    );
  }

  BriefContext _buildAnalysisContext(
    BriefBundle bundle, {
    DateTime? generatedAt,
  }) {
    final prioritySnapshots = <FundSnapshot>[];
    final regularSnapshots = <FundSnapshot>[];
    for (final fund in trackedFunds) {
      final snapshot =
          bundle.fundSnapshots[fund.code] ?? fundSnapshots[fund.code];
      if (snapshot == null) {
        continue;
      }
      if (fund.isPriority) {
        prioritySnapshots.add(snapshot);
      } else {
        regularSnapshots.add(snapshot);
      }
    }
    var nextHoldingFocusStocks = holdingFocusStocks;
    var nextSectorLeaderStocks = sectorLeaderStocks;
    var nextStockSelectionSummary = stockSelectionSummary;
    if (nextHoldingFocusStocks.isEmpty && nextSectorLeaderStocks.isEmpty) {
      final selection = selectDynamicRepresentativeStocks(
        priorityFunds: prioritySnapshots,
        regularFunds: regularSnapshots,
        sectorConfig: sectorConfig,
        quotes: latestQuotes.isNotEmpty ? latestQuotes : bundle.quotes,
        signals: latestSignals.isNotEmpty ? latestSignals : bundle.signals,
      );
      nextHoldingFocusStocks = selection.holdingFocusStocks;
      nextSectorLeaderStocks = selection.sectorLeaderStocks;
      nextStockSelectionSummary = selection.summary;
    }
    return BriefContext(
      generatedAt: generatedAt ?? latestBrief?.generatedAt ?? DateTime.now(),
      sectorConfig: sectorConfig,
      sectorSnapshot: bundle.sectorSnapshot ?? latestSectorSnapshot,
      priorityFunds: prioritySnapshots,
      regularFunds: regularSnapshots,
      quotes: bundle.quotes,
      signals: bundle.signals,
      representativeStocks: nextHoldingFocusStocks,
      holdingFocusStocks: nextHoldingFocusStocks,
      sectorLeaderStocks: nextSectorLeaderStocks,
      stockSelectionSummary: nextStockSelectionSummary,
      communityInsights: bundle.communityInsights,
      communityStatus: bundle.communityStatus,
      dataQuality: bundle.dataQuality,
      sourceStatuses: bundle.sourceStatuses,
      dataWarnings: bundle.dataWarnings,
    );
  }

  @override
  void dispose() {
    _aiProgressTimer?.cancel();
    appThemePresetListenable.dispose();
    super.dispose();
  }
}

class _WorkspaceState {
  const _WorkspaceState({
    required this.trackedFunds,
    required this.fundSnapshots,
    required this.fundPositions,
    required this.mainlineSelectedFundCode,
    required this.latestBrief,
    required this.briefChatMessages,
    required this.briefChatSessions,
  });

  final List<TrackedFund> trackedFunds;
  final Map<String, FundSnapshot> fundSnapshots;
  final Map<String, FundPosition> fundPositions;
  final String? mainlineSelectedFundCode;
  final CpoBrief? latestBrief;
  final List<BriefChatMessage> briefChatMessages;
  final List<BriefChatSession> briefChatSessions;
}

class AiStreamUpdateScheduler {
  AiStreamUpdateScheduler({
    required this.onUpdate,
    this.interval = const Duration(milliseconds: 100),
  });

  final Duration interval;
  final ValueChanged<AiStreamUpdate> onUpdate;

  Timer? _timer;
  String? _fullText;
  String? _reasoningSummary;
  final List<String> _webSearchEvents = <String>[];
  var _hasPendingUpdate = false;

  void pushText(String fullText) {
    _fullText = fullText;
    _schedule();
  }

  void pushReasoning(String summary) {
    _reasoningSummary = summary;
    _schedule();
  }

  void pushSearchEvent(String eventText) {
    _webSearchEvents.add(eventText);
    _schedule();
  }

  void flush() {
    if (!_hasPendingUpdate) {
      return;
    }
    _timer?.cancel();
    _timer = null;
    _hasPendingUpdate = false;
    final update = AiStreamUpdate(
      fullText: _fullText,
      reasoningSummary: _reasoningSummary,
      webSearchEvents: List<String>.unmodifiable(_webSearchEvents),
    );
    _webSearchEvents.clear();
    onUpdate(update);
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _webSearchEvents.clear();
    _hasPendingUpdate = false;
  }

  void _schedule() {
    _hasPendingUpdate = true;
    if (interval == Duration.zero) {
      flush();
      return;
    }
    _timer ??= Timer(interval, flush);
  }
}

class AiStreamUpdate {
  const AiStreamUpdate({
    this.fullText,
    this.reasoningSummary,
    this.webSearchEvents = const <String>[],
  });

  final String? fullText;
  final String? reasoningSummary;
  final List<String> webSearchEvents;
}

List<BriefChatSession> _sortBriefChatSessionsByUpdatedAt(
  List<BriefChatSession> sessions,
) {
  return List<BriefChatSession>.from(sessions)
    ..sort((left, right) => right.updatedAt.compareTo(left.updatedAt));
}
