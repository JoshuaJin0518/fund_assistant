part of '../../main.dart';

class BriefPage extends StatefulWidget {
  const BriefPage({
    super.key,
    required this.controller,
    required this.onNavigate,
  });

  final AppController controller;
  final ValueChanged<int> onNavigate;

  @override
  State<BriefPage> createState() => _BriefPageState();
}

class _BriefPageState extends State<BriefPage> {
  static const double _topStackGap = 12;
  static const double _contentSectionGap = 16;

  late final TextEditingController _briefQuestionController;
  late bool _isAiProcessExpanded;
  late bool _wasStreamingAiAnalysis;
  late bool _hadAiConclusion;
  bool _autoCollapsedForCurrentRun = false;

  @override
  void initState() {
    super.initState();
    _briefQuestionController = TextEditingController();
    _isAiProcessExpanded = _initialAiProcessExpanded();
    _wasStreamingAiAnalysis = widget.controller.isStreamingAiAnalysis;
    _hadAiConclusion = _hasAiConclusion(
      widget.controller.latestBrief?.aiAnalysisMarkdown ?? '',
    );
    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant BriefPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) {
      return;
    }
    oldWidget.controller.removeListener(_handleControllerChanged);
    _isAiProcessExpanded = _initialAiProcessExpanded();
    _wasStreamingAiAnalysis = widget.controller.isStreamingAiAnalysis;
    _hadAiConclusion = _hasAiConclusion(
      widget.controller.latestBrief?.aiAnalysisMarkdown ?? '',
    );
    _autoCollapsedForCurrentRun = false;
    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _briefQuestionController.dispose();
    super.dispose();
  }

  bool _initialAiProcessExpanded() {
    final controller = widget.controller;
    final hasConclusion = _hasAiConclusion(
      controller.latestBrief?.aiAnalysisMarkdown ?? '',
    );
    return controller.isStreamingAiAnalysis || !hasConclusion;
  }

  bool _hasAiConclusion(String markdown) {
    final normalized = markdown.replaceAll('*', '');
    return normalized.contains('## 【交易结论】') || normalized.contains('交易结论：');
  }

  bool _shouldShowAiProcessPanel(AppController controller) {
    return controller.isStreamingAiAnalysis ||
        controller.aiWebSearchEvents.isNotEmpty ||
        controller.aiReasoningSummary.trim().isNotEmpty;
  }

  bool _shouldShowAiAnalysisPanel(AppController controller, CpoBrief brief) {
    return controller.isStreamingAiAnalysis ||
        brief.aiAnalysisMarkdown.trim().isNotEmpty ||
        !controller.apiSettings.isReady ||
        controller.briefWarnings.any(
          (warning) => warning.contains('AI 分析流式调用失败'),
        );
  }

  String? _buildAiAnalysisStatusMessage(
    AppController controller,
    CpoBrief brief,
  ) {
    if (controller.isStreamingAiAnalysis ||
        brief.aiAnalysisMarkdown.trim().isNotEmpty) {
      return null;
    }
    if (!controller.apiSettings.isReady) {
      return '本次未触发 AI：当前模型配置不完整，需要在设置中补全 Base URL、API Key 和模型名。当前页面内容来自规则引擎。';
    }
    for (final warning in controller.briefWarnings) {
      if (warning.contains('AI 分析流式调用失败')) {
        return warning;
      }
    }
    return '本次 AI 未产出正文，请检查模型接口返回或稍后重试。';
  }

  List<String> _visibleBriefWarnings(
    AppController controller,
    CpoBrief? brief,
  ) {
    final warnings = controller.briefWarnings
        .map((warning) => warning.trim())
        .where((warning) => warning.isNotEmpty)
        .toList();
    if (brief == null || brief.dataWarnings.isEmpty) {
      return warnings.toSet().toList();
    }
    final recordedWarnings = brief.dataWarnings
        .map((warning) => warning.message.trim())
        .where((warning) => warning.isNotEmpty)
        .toList();
    return warnings
        .where(
          (warning) => !recordedWarnings.any(
            (recorded) => warning == recorded || warning.contains(recorded),
          ),
        )
        .toSet()
        .toList();
  }

  void _handleControllerChanged() {
    final isStreaming = widget.controller.isStreamingAiAnalysis;
    final hasConclusion = _hasAiConclusion(
      widget.controller.latestBrief?.aiAnalysisMarkdown ?? '',
    );
    var shouldRebuild = false;

    if (!_wasStreamingAiAnalysis && isStreaming) {
      if (!_isAiProcessExpanded) {
        _isAiProcessExpanded = true;
        shouldRebuild = true;
      }
      _autoCollapsedForCurrentRun = false;
    }

    if (!_hadAiConclusion && hasConclusion && !_autoCollapsedForCurrentRun) {
      if (_isAiProcessExpanded) {
        _isAiProcessExpanded = false;
        shouldRebuild = true;
      }
      _autoCollapsedForCurrentRun = true;
    }

    _wasStreamingAiAnalysis = isStreaming;
    _hadAiConclusion = hasConclusion;

    if (shouldRebuild && mounted) {
      setState(() {});
    }
  }

  void _toggleAiProcessExpanded() {
    setState(() {
      _isAiProcessExpanded = !_isAiProcessExpanded;
    });
  }

  Widget _buildAiProcessPanel(
    AppController controller, {
    required bool hasConclusion,
  }) {
    return _AiProcessPanel(
      webSearchEnabled: controller.apiSettings.enableWebSearch,
      events: controller.aiWebSearchEvents,
      reasoningSummary: controller.aiReasoningSummary,
      progress: controller.aiAnalysisProgress,
      isStreaming: controller.isStreamingAiAnalysis,
      isExpanded: _isAiProcessExpanded,
      hasConclusion: hasConclusion,
      onToggleExpanded: _toggleAiProcessExpanded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final palette = _paletteOf(context);
    final sectorConfig = controller.sectorConfig;
    final brief = controller.latestBrief;
    final isWaitingForAiBrief =
        controller.isStreamingAiAnalysis && brief == null;
    final visibleBriefWarnings = _visibleBriefWarnings(controller, brief);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: <Widget>[
        FilledButton.icon(
          onPressed: controller.isGeneratingBrief
              ? null
              : () => controller.generateBrief(),
          icon: controller.isGeneratingBrief
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.auto_awesome_rounded),
          label: Text(
            controller.isGeneratingBrief
                ? sectorConfig.updatingBriefLabel
                : sectorConfig.updateBriefLabel,
          ),
          style: FilledButton.styleFrom(
            backgroundColor: _brandBlue,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
        const SizedBox(height: _topStackGap),
        _AppPanel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: <Widget>[
              const Icon(Icons.layers_rounded, color: _brandBlueDark),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isWaitingForAiBrief
                      ? '当前摘要引擎：${controller.apiSettings.model} · 模型搜索与推理中'
                      : brief == null
                      ? '首次使用时，先点击“${sectorConfig.updateBriefLabel}”拉取公开基金、行情和新闻材料。'
                      : controller.isStreamingAiAnalysis
                      ? '当前摘要引擎：${brief.engine} · 模型搜索与推理中'
                      : !controller.apiSettings.isReady
                      ? '当前摘要引擎：${brief.engine} · 未触发 AI（模型配置不完整）'
                      : brief.aiAnalysisMarkdown.trim().isEmpty
                      ? '当前摘要引擎：${brief.engine} · 本次未拿到 AI 正文'
                      : '当前摘要引擎：${brief.engine} · 更新时间 ${formatCnDateTime(brief.generatedAt.toLocal())}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (brief != null) ...<Widget>[
          const SizedBox(height: _topStackGap),
          _SourceStatusPanel(brief: brief),
        ],
        if (controller.briefError != null) ...<Widget>[
          const SizedBox(height: _topStackGap),
          _InlineMessage(
            color: _softRed,
            icon: Icons.error_outline_rounded,
            text: controller.briefError!,
          ),
        ],
        if (visibleBriefWarnings.isNotEmpty) ...<Widget>[
          const SizedBox(height: _topStackGap),
          _InlineMessage(
            color: _softAmber,
            icon: Icons.info_outline_rounded,
            text: visibleBriefWarnings.join('\n'),
          ),
        ],
        const SizedBox(height: _topStackGap),
        if (isWaitingForAiBrief)
          _buildAiProcessPanel(controller, hasConclusion: false)
        else if (brief == null)
          _EmptyState(
            icon: Icons.auto_graph_rounded,
            title: '还没有生成结构化简报',
            subtitle: '首版支持手动更新。若未配置模型，会自动使用规则引擎生成可读结论。',
            actionLabel: '去配置模型',
            onAction: () => widget.onNavigate(4),
          )
        else ...<Widget>[
          _ConclusionCard(brief: brief),
          const SizedBox(height: _contentSectionGap),
          const _SectionLabel('重大更新'),
          _AppPanel(child: _AiMarkdownText(brief.majorUpdate)),
          const SizedBox(height: _contentSectionGap),
          const _SectionLabel('核心要点'),
          _AppPanel(
            child: Column(
              children: brief.corePoints
                  .map((point) => _CorePointTile(point: point))
                  .toList(),
            ),
          ),
          const SizedBox(height: _contentSectionGap),
          const _SectionLabel('市场行情与个股'),
          _AppPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _AiMarkdownText(brief.marketOverview),
                const SizedBox(height: 14),
                ...brief.stockMoves.map((item) => _StockMoveTile(item: item)),
              ],
            ),
          ),
          const SizedBox(height: _contentSectionGap),
          const _SectionLabel('公司与技术进展'),
          _AppPanel(
            child: Column(
              children: <Widget>[
                _LabeledParagraph(
                  label: '业绩兑现',
                  text: brief.companyProgress.performanceDelivery,
                ),
                _LabeledParagraph(
                  label: '产品迭代',
                  text: brief.companyProgress.productIteration,
                ),
                _LabeledParagraph(
                  label: '客户验证',
                  text: brief.companyProgress.customerValidation,
                ),
                _LabeledParagraph(
                  label: '量产突破',
                  text: brief.companyProgress.massProduction,
                  showDivider: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: _contentSectionGap),
          const _SectionLabel('政策与行业动态'),
          _AppPanel(child: _AiMarkdownText(brief.policyIndustry)),
          const SizedBox(height: _contentSectionGap),
          const _SectionLabel('重点基金观察'),
          _AppPanel(
            child: brief.fundObservations.isEmpty
                ? const Text('暂无')
                : Column(
                    children: brief.fundObservations
                        .map((item) => _FundObservationCard(item: item))
                        .toList(),
                  ),
          ),
          const SizedBox(height: _contentSectionGap),
          const _SectionLabel('社区情绪'),
          _AppPanel(
            child: Column(
              children: <Widget>[
                _CommunityStatusSummary(status: brief.communityStatus),
                if (brief.communityInsights.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 14),
                  ...brief.communityInsights.map(
                    (insight) => _CommunityInsightCard(insight: insight),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: _contentSectionGap),
          const _SectionLabel('投资观察与风险提示'),
          _AppPanel(
            child: Column(
              children: <Widget>[
                _LabeledParagraph(label: '短期催化', text: brief.outlook.shortTerm),
                _LabeledParagraph(label: '中期逻辑', text: brief.outlook.midTerm),
                _LabeledParagraph(
                  label: '当前主要风险',
                  text: brief.outlook.risks,
                  showDivider: false,
                ),
              ],
            ),
          ),
          if (_shouldShowAiProcessPanel(controller)) ...<Widget>[
            const SizedBox(height: _contentSectionGap),
            _buildAiProcessPanel(
              controller,
              hasConclusion: _hasAiConclusion(brief.aiAnalysisMarkdown),
            ),
          ],
          if (_shouldShowAiAnalysisPanel(controller, brief)) ...<Widget>[
            const SizedBox(height: _contentSectionGap),
            const _SectionLabel('AI分析'),
            _AiAnalysisPanel(
              markdown: brief.aiAnalysisMarkdown,
              isStreaming: controller.isStreamingAiAnalysis,
              statusMessage: _buildAiAnalysisStatusMessage(controller, brief),
            ),
          ],
          if (controller.briefChatSessions.isNotEmpty) ...<Widget>[
            const SizedBox(height: _contentSectionGap),
            const _SectionLabel('历史记录'),
            _BriefChatHistoryPanel(controller: controller),
          ],
          const SizedBox(height: _contentSectionGap),
          const _SectionLabel('继续追问'),
          _BriefChatPanel(
            controller: controller,
            questionController: _briefQuestionController,
            onSend: _sendBriefQuestion,
          ),
        ],
      ],
    );
  }

  Future<void> _sendBriefQuestion() async {
    final question = _briefQuestionController.text.trim();
    if (question.isEmpty) {
      return;
    }
    _briefQuestionController.clear();
    await widget.controller.sendBriefQuestion(question);
  }
}

class _BriefChatPanel extends StatelessWidget {
  const _BriefChatPanel({
    required this.controller,
    required this.questionController,
    required this.onSend,
  });

  final AppController controller;
  final TextEditingController questionController;
  final Future<void> Function() onSend;

  @override
  Widget build(BuildContext context) {
    final canAsk = controller.apiSettings.isReady;
    final palette = _paletteOf(context);
    final canSend = canAsk && !controller.isSendingBriefQuestion;
    final sendForeground = palette.isDark
        ? const Color(0xFF06121F)
        : Colors.white;
    return _AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (!canAsk)
            _InlineMessage(
              color: _softAmber,
              icon: Icons.info_outline_rounded,
              text: '配置模型后，可以基于当前简报继续追问。',
            )
          else
            Text(
              '围绕当前最新简报追问；更新简报后会开启新的追问。',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
            ),
          if (controller.briefChatError != null) ...<Widget>[
            const SizedBox(height: 12),
            _InlineMessage(
              color: _softRed,
              icon: Icons.error_outline_rounded,
              text: controller.briefChatError!,
            ),
          ],
          if (controller.briefChatMessages.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            _BriefChatThreadView(messages: controller.briefChatMessages),
          ],
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: questionController,
                  enabled: canAsk && !controller.isSendingBriefQuestion,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) {
                    if (canAsk && !controller.isSendingBriefQuestion) {
                      onSend();
                    }
                  },
                  decoration: InputDecoration(
                    hintText: canAsk ? '继续问：这次对我的基金意味着什么？' : '先去设置中配置模型',
                    filled: true,
                    fillColor: palette.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: palette.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: palette.border),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                onPressed: canSend ? onSend : null,
                style: IconButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: sendForeground,
                  disabledBackgroundColor: palette.surfaceMuted,
                  disabledForegroundColor: palette.textTertiary,
                ),
                icon: controller.isSendingBriefQuestion
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            sendForeground,
                          ),
                        ),
                      )
                    : Icon(Icons.send_rounded, color: sendForeground),
                tooltip: '发送追问',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BriefChatHistoryPanel extends StatefulWidget {
  const _BriefChatHistoryPanel({required this.controller});

  final AppController controller;

  @override
  State<_BriefChatHistoryPanel> createState() => _BriefChatHistoryPanelState();
}

class _BriefChatHistoryPanelState extends State<_BriefChatHistoryPanel> {
  static const _collapsedSessionCount = 2;

  InvestmentSector? _sector;
  var _showAllHistory = false;

  Future<void> _confirmClearAll() async {
    final confirmed = await _showIosConfirmDialog(
      context,
      title: '清空全部历史记录？',
      message: '将删除当前板块所有 AI 原话和追问对答，当前继续追问也会清空。其他板块不受影响。',
      destructiveLabel: '清空',
    );
    if (!mounted || !confirmed) {
      return;
    }
    await widget.controller.clearBriefChat();
  }

  @override
  Widget build(BuildContext context) {
    if (_sector != widget.controller.activeSector) {
      _sector = widget.controller.activeSector;
      _showAllHistory = false;
    }
    final controller = widget.controller;
    final palette = _paletteOf(context);
    final sessions = controller.briefChatSessions;
    final shouldFold = sessions.length > _collapsedSessionCount;
    final visibleSessions = shouldFold && !_showAllHistory
        ? sessions.take(_collapsedSessionCount).toList()
        : sessions;
    final hiddenCount = sessions.length - _collapsedSessionCount;
    return _AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '按简报时间归档 AI 原话和追问对答',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ),
              TextButton.icon(
                key: const ValueKey('briefChatClearAll'),
                onPressed: controller.isSendingBriefQuestion
                    ? null
                    : () => unawaited(_confirmClearAll()),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('清空全部'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...visibleSessions.map(
            (session) => _BriefChatSessionTile(
              session: session,
              canDelete: !controller.isSendingBriefQuestion,
              onDelete: () => controller.deleteBriefChatSession(session.id),
            ),
          ),
          if (shouldFold) ...<Widget>[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _showAllHistory = !_showAllHistory;
                  });
                },
                icon: Icon(
                  _showAllHistory
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 20,
                ),
                label: Text(_showAllHistory ? '收起' : '展开更多 $hiddenCount 条'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BriefChatSessionTile extends StatefulWidget {
  const _BriefChatSessionTile({
    required this.session,
    required this.canDelete,
    required this.onDelete,
  });

  final BriefChatSession session;
  final bool canDelete;
  final Future<void> Function() onDelete;

  @override
  State<_BriefChatSessionTile> createState() => _BriefChatSessionTileState();
}

class _BriefChatSessionTileState extends State<_BriefChatSessionTile> {
  var _expanded = false;

  Future<void> _confirmDelete() async {
    final confirmed = await _showIosConfirmDialog(
      context,
      title: '删除这条历史记录？',
      message: '将删除本次 AI 原话和追问对答，当前板块其他记录不受影响。',
      destructiveLabel: '删除',
    );
    if (!mounted || !confirmed) {
      return;
    }
    await widget.onDelete();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final questionCount = session.messages
        .where((message) => message.isUser)
        .length;
    final generatedAt = formatCnDateTime(session.briefGeneratedAt.toLocal());
    final palette = _paletteOf(context);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
        ),
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          onExpansionChanged: (expanded) {
            setState(() {
              _expanded = expanded;
            });
          },
          trailing: SizedBox(
            width: 74,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                IconButton(
                  key: ValueKey('briefChatSessionDelete-${session.id}'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  onPressed: widget.canDelete
                      ? () => unawaited(_confirmDelete())
                      : null,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: palette.textSecondary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: palette.accentStrong,
                  size: 22,
                ),
              ],
            ),
          ),
          title: Text(
            generatedAt,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: palette.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: Text(
            questionCount == 0 ? 'AI 原话' : 'AI 原话 · $questionCount 轮追问',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'AI 原话',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: palette.textSecondary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 260),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.divider),
              ),
              child: SingleChildScrollView(
                child: session.hasAiMarkdown
                    ? _AiMarkdownText(session.briefAiMarkdown, height: 1.6)
                    : Text(
                        '本次未返回 AI 原文。',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: palette.textTertiary,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '追问对答',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: palette.textSecondary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (session.messages.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '暂无追问。',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: palette.textTertiary),
                ),
              )
            else
              _BriefChatThreadView(messages: session.messages),
          ],
        ),
      ),
    );
  }
}

Future<bool> _showIosConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String destructiveLabel,
}) async {
  final overlay = Overlay.of(context);
  final completer = Completer<bool>();
  late final OverlayEntry entry;

  void finish(bool confirmed) {
    if (completer.isCompleted) {
      return;
    }
    completer.complete(confirmed);
    entry.remove();
  }

  entry = OverlayEntry(
    builder: (context) => _IosConfirmOverlay(
      title: title,
      message: message,
      destructiveLabel: destructiveLabel,
      onResult: finish,
    ),
  );
  overlay.insert(entry);

  return completer.future;
}

class _IosConfirmOverlay extends StatefulWidget {
  const _IosConfirmOverlay({
    required this.title,
    required this.message,
    required this.destructiveLabel,
    required this.onResult,
  });

  final String title;
  final String message;
  final String destructiveLabel;
  final ValueChanged<bool> onResult;

  @override
  State<_IosConfirmOverlay> createState() => _IosConfirmOverlayState();
}

class _IosConfirmOverlayState extends State<_IosConfirmOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;
  var _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 150),
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    unawaited(_controller.forward());
  }

  Future<void> _close(bool confirmed) async {
    if (_closing) {
      return;
    }
    _closing = true;
    await _controller.reverse();
    if (mounted) {
      widget.onResult(confirmed);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        const Positioned.fill(
          child: _GlassOverlayBackground(child: SizedBox.expand()),
        ),
        Positioned.fill(
          child: Center(
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, child) {
                final value = _animation.value;
                return Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, 16 * (1 - value)),
                    child: Transform.scale(
                      scale: 0.94 + 0.06 * value,
                      child: child,
                    ),
                  ),
                );
              },
              child: _IosConfirmCard(
                title: widget.title,
                message: widget.message,
                destructiveLabel: widget.destructiveLabel,
                onCancel: () => _close(false),
                onConfirm: () => _close(true),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _IosConfirmCard extends StatelessWidget {
  const _IosConfirmCard({
    required this.title,
    required this.message,
    required this.destructiveLabel,
    required this.onCancel,
    required this.onConfirm,
  });

  final String title;
  final String message;
  final String destructiveLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 330),
        child: Material(
          color: Colors.transparent,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.84),
                border: Border.all(color: Colors.white.withValues(alpha: 0.68)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: const Color(0xFF111827),
                                fontWeight: FontWeight.w800,
                                height: 1.22,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: const Color(0xFF111827),
                                fontWeight: FontWeight.w500,
                                height: 1.38,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0x668E8E93),
                  ),
                  SizedBox(
                    height: 50,
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: _IosConfirmAction(
                            label: '取消',
                            color: _brandBlue,
                            onTap: onCancel,
                          ),
                        ),
                        const VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: Color(0x668E8E93),
                        ),
                        Expanded(
                          child: _IosConfirmAction(
                            label: destructiveLabel,
                            color: const Color(0xFFFF3B30),
                            fontWeight: FontWeight.w600,
                            onTap: onConfirm,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IosConfirmAction extends StatelessWidget {
  const _IosConfirmAction({
    required this.label,
    required this.color,
    required this.onTap,
    this.fontWeight = FontWeight.w500,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: fontWeight,
            ),
          ),
        ),
      ),
    );
  }
}

class _BriefChatThreadView extends StatelessWidget {
  const _BriefChatThreadView({required this.messages});

  final List<BriefChatMessage> messages;

  @override
  Widget build(BuildContext context) {
    final rounds = _buildBriefChatRounds(messages);
    if (rounds.isEmpty) {
      return const SizedBox.shrink();
    }
    final shouldFoldPrevious = rounds.length >= 2;
    return Column(
      children: <Widget>[
        for (var index = 0; index < rounds.length; index += 1)
          _BriefChatRoundTile(
            round: rounds[index],
            index: index,
            initiallyExpanded:
                !shouldFoldPrevious || index == rounds.length - 1,
            collapsible: shouldFoldPrevious && index != rounds.length - 1,
          ),
      ],
    );
  }
}

class _BriefChatRound {
  const _BriefChatRound({this.userMessage, this.assistantMessage});

  final BriefChatMessage? userMessage;
  final BriefChatMessage? assistantMessage;

  Iterable<BriefChatMessage> get messages sync* {
    if (userMessage != null) {
      yield userMessage!;
    }
    if (assistantMessage != null) {
      yield assistantMessage!;
    }
  }

  String get summaryText {
    final source = userMessage?.content ?? assistantMessage?.content ?? '';
    return _compactBriefChatSummary(source);
  }

  DateTime get createdAt =>
      userMessage?.createdAt ?? assistantMessage?.createdAt ?? DateTime.now();
}

List<_BriefChatRound> _buildBriefChatRounds(List<BriefChatMessage> messages) {
  final rounds = <_BriefChatRound>[];
  BriefChatMessage? pendingUser;
  BriefChatMessage? pendingAssistant;

  void flush() {
    if (pendingUser == null && pendingAssistant == null) {
      return;
    }
    rounds.add(
      _BriefChatRound(
        userMessage: pendingUser,
        assistantMessage: pendingAssistant,
      ),
    );
    pendingUser = null;
    pendingAssistant = null;
  }

  for (final message in messages) {
    if (message.isUser) {
      flush();
      pendingUser = message;
      continue;
    }
    if (pendingUser == null || pendingAssistant != null) {
      flush();
    }
    pendingAssistant = message;
    flush();
  }
  flush();
  return rounds;
}

String _compactBriefChatSummary(String value) {
  final normalized = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (normalized.isEmpty) {
    return '等待回复';
  }
  if (normalized.length <= 24) {
    return normalized;
  }
  return '${normalized.substring(0, 24)}...';
}

class _BriefChatRoundTile extends StatefulWidget {
  const _BriefChatRoundTile({
    required this.round,
    required this.index,
    required this.initiallyExpanded,
    required this.collapsible,
  });

  final _BriefChatRound round;
  final int index;
  final bool initiallyExpanded;
  final bool collapsible;

  @override
  State<_BriefChatRoundTile> createState() => _BriefChatRoundTileState();
}

class _BriefChatRoundTileState extends State<_BriefChatRoundTile> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  void didUpdateWidget(covariant _BriefChatRoundTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.round != widget.round ||
        oldWidget.initiallyExpanded != widget.initiallyExpanded ||
        oldWidget.collapsible != widget.collapsible) {
      _expanded = widget.initiallyExpanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.collapsible) {
      return Column(
        children: widget.round.messages
            .map((message) => _BriefChatBubble(message: message))
            .toList(),
      );
    }
    final palette = _paletteOf(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              setState(() {
                _expanded = !_expanded;
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: <Widget>[
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: palette.accentStrong,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '第 ${widget.index + 1} 轮 · ${widget.round.summaryText}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatCnDateTime(widget.round.createdAt.toLocal()),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Column(
                children: widget.round.messages
                    .map((message) => _BriefChatBubble(message: message))
                    .toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _BriefChatBubble extends StatelessWidget {
  const _BriefChatBubble({required this.message});

  final BriefChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final palette = _paletteOf(context);
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser ? palette.softAccent : palette.surfaceAlt,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isUser
                ? palette.accent.withValues(alpha: 0.22)
                : palette.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              isUser ? '你' : 'AI',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: isUser ? palette.accentStrong : palette.textSecondary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            message.content.trim().isEmpty
                ? Text(
                    '正在思考...',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.textTertiary,
                    ),
                  )
                : isUser
                ? Text(
                    message.content,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(height: 1.55),
                  )
                : _AiMarkdownText(message.content, height: 1.65),
          ],
        ),
      ),
    );
  }
}

class StocksPage extends StatelessWidget {
  const StocksPage({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final sectorConfig = controller.sectorConfig;
    final quotes = controller.latestQuotes;
    final signals = controller.latestSignals;
    final refreshStatus = controller.isRefreshingStocks
        ? '${sectorConfig.name}行情与信号 · 正在刷新'
        : controller.lastStockRefreshAt == null
        ? '${sectorConfig.name}行情与信号 · 待刷新'
        : '${sectorConfig.name}行情与信号 · 最近 ${_friendlyRefreshTime(controller.lastStockRefreshAt!)}';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: <Widget>[
        _AppPanel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: <Widget>[
              Icon(
                controller.isRefreshingStocks
                    ? Icons.sync_rounded
                    : Icons.radar_rounded,
                color: palette.accentStrong,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  refreshStatus,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: controller.isRefreshingStocks
                    ? null
                    : () => controller.refreshStockMarketData(),
                icon: controller.isRefreshingStocks
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
                label: const Text('刷新'),
              ),
            ],
          ),
        ),
        if (controller.stockError != null) ...<Widget>[
          const SizedBox(height: 12),
          _InlineMessage(
            color: _softAmber,
            icon: Icons.info_outline_rounded,
            text: controller.stockError!,
          ),
        ],
        const SizedBox(height: 18),
        if (controller.latestSectorSnapshot != null) ...<Widget>[
          _SectionLabel('${sectorConfig.marketSectionLabel}快照'),
          _SectorSnapshotPanel(snapshot: controller.latestSectorSnapshot!),
          const SizedBox(height: 18),
        ],
        if (controller.latestBrief != null) ...<Widget>[
          const _SectionLabel('市场行情与个股'),
          _AppPanel(
            child: _AiMarkdownText(controller.latestBrief!.marketOverview),
          ),
          const SizedBox(height: 18),
        ],
        if (controller.holdingFocusStocks.isNotEmpty ||
            controller.sectorLeaderStocks.isNotEmpty ||
            controller.stockSelectionSummary.trim().isNotEmpty) ...<Widget>[
          const _SectionLabel('动态代表股识别'),
          _StockSelectionPanel(
            summary: controller.stockSelectionSummary,
            holdingFocusStocks: controller.holdingFocusStocks,
            sectorLeaderStocks: controller.sectorLeaderStocks,
          ),
        ],
        if (controller.latestBrief != null) const SizedBox(height: 18),
        _SectionLabel(sectorConfig.focusStocksLabel),
        _AppPanel(
          child: quotes.isEmpty
              ? Text(
                  controller.isRefreshingStocks
                      ? '正在拉取实时行情...'
                      : '暂无${sectorConfig.focusStocksLabel}行情。',
                )
              : Column(
                  children: quotes
                      .map((quote) => _QuoteTile(quote: quote))
                      .toList(),
                ),
        ),
        const SizedBox(height: 18),
        const _SectionLabel('最近公告与媒体信号'),
        _AppPanel(
          child: signals.isEmpty
              ? Text(
                  controller.isRefreshingStocks
                      ? '正在拉取公告与媒体信号...'
                      : '暂无最新公告与媒体信号。',
                )
              : Column(
                  children: signals
                      .take(12)
                      .map((signal) => _SignalTile(signal: signal))
                      .toList(),
                ),
        ),
      ],
    );
  }
}

enum _FundCardFilter { all, priority, regular }

enum _FundCardSortMode { custom, estimatedGain, holdingProfit, name }

enum _FundTrendRange { month1, month3, month6, year1, year3, inception }

const double _fundSortMenuWidth = 168;

class FundsPage extends StatefulWidget {
  const FundsPage({
    super.key,
    required this.controller,
    required this.onNavigate,
  });

  final AppController controller;
  final ValueChanged<int> onNavigate;

  @override
  State<FundsPage> createState() => _FundsPageState();
}

class _FundsPageState extends State<FundsPage> {
  late final TextEditingController _queryController;
  _FundCardFilter _filter = _FundCardFilter.all;
  _FundCardSortMode _sortMode = _FundCardSortMode.custom;
  bool _gridMode = true;
  bool _filtersExpanded = false;
  final Map<String, bool> _expandedCodes = <String, bool>{};
  final Map<String, _FundTrendRange> _selectedRanges =
      <String, _FundTrendRange>{};

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController();
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final trackedFunds = controller.trackedFunds;
    final priorityCount = trackedFunds.where((fund) => fund.isPriority).length;
    final regularCount = trackedFunds.length - priorityCount;
    final query = _queryController.text.trim().toLowerCase();
    final showRefreshBusy =
        controller.isRefreshingFunds && !controller.isRefreshingFundsSilently;
    final quoteByCode = <String, StockQuote>{
      for (final quote in controller.latestQuotes) quote.code: quote,
      for (final quote in controller.holdingQuotes) quote.code: quote,
    };
    final quoteByName = <String, StockQuote>{
      for (final quote in controller.latestQuotes)
        stockDisplayNameForCode(quote.code, fallbackName: quote.name): quote,
      for (final quote in controller.holdingQuotes)
        stockDisplayNameForCode(quote.code, fallbackName: quote.name): quote,
    };
    final indexedFunds = trackedFunds.asMap().entries.toList();
    final filtered = indexedFunds.where((entry) {
      final fund = entry.value;
      final snapshot = controller.snapshotFor(fund.code);
      final matchedFilter =
          _filter == _FundCardFilter.all ||
          (_filter == _FundCardFilter.priority && fund.isPriority) ||
          (_filter == _FundCardFilter.regular && !fund.isPriority);
      if (!matchedFilter) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      final haystack = <String>[
        fund.code,
        fund.name,
        snapshot?.name ?? '',
        snapshot?.company ?? '',
        snapshot?.manager ?? '',
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();

    filtered.sort((left, right) {
      final leftFund = left.value;
      final rightFund = right.value;
      final leftSnapshot = controller.snapshotFor(leftFund.code);
      final rightSnapshot = controller.snapshotFor(rightFund.code);
      final leftPosition = controller.positionFor(leftFund.code);
      final rightPosition = controller.positionFor(rightFund.code);
      switch (_sortMode) {
        case _FundCardSortMode.custom:
          return left.key.compareTo(right.key);
        case _FundCardSortMode.estimatedGain:
          final leftGain =
              leftSnapshot?.estimatedChangePct ??
              _holdingRealtimeChangePct(leftSnapshot, quoteByCode, quoteByName);
          final rightGain =
              rightSnapshot?.estimatedChangePct ??
              _holdingRealtimeChangePct(
                rightSnapshot,
                quoteByCode,
                quoteByName,
              );
          final result = (rightGain ?? -999).compareTo(leftGain ?? -999);
          return result == 0 ? left.key.compareTo(right.key) : result;
        case _FundCardSortMode.holdingProfit:
          final leftProfit = _buildPositionMetrics(
            leftSnapshot,
            leftPosition,
          ).totalProfit;
          final rightProfit = _buildPositionMetrics(
            rightSnapshot,
            rightPosition,
          ).totalProfit;
          final result = (rightProfit ?? -999999).compareTo(
            leftProfit ?? -999999,
          );
          return result == 0 ? left.key.compareTo(right.key) : result;
        case _FundCardSortMode.name:
          final result = (leftSnapshot?.name ?? leftFund.name).compareTo(
            rightSnapshot?.name ?? rightFund.name,
          );
          return result == 0 ? left.key.compareTo(right.key) : result;
      }
    });

    return LayoutBuilder(
      builder: (context, constraints) {
        final palette = _paletteOf(context);
        final columns = !_gridMode
            ? 1
            : constraints.maxWidth >= 1480
            ? 3
            : constraints.maxWidth >= 920
            ? 2
            : 1;
        final spacing = constraints.maxWidth >= 920 ? 18.0 : 14.0;
        final cardWidth = columns == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: <Widget>[
            _buildControlPanel(
              context,
              totalCount: trackedFunds.length,
              priorityCount: priorityCount,
              regularCount: regularCount,
            ),
            if (controller.fundError != null) ...<Widget>[
              const SizedBox(height: 12),
              _InlineMessage(
                color: _softAmber,
                icon: Icons.info_outline_rounded,
                text: controller.fundError!,
              ),
            ],
            if (controller.latestBrief != null) ...<Widget>[
              const SizedBox(height: 12),
              _AppPanel(
                padding: const EdgeInsets.all(14),
                child: _CommunityStatusSummary(
                  status: controller.latestBrief!.communityStatus,
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (trackedFunds.isEmpty)
              _EmptyState(
                icon: Icons.account_balance_wallet_outlined,
                title: '还没有跟踪基金',
                subtitle: '在基金管理页输入基金代码或名称，即可加入普通跟踪或重点跟踪。',
                actionLabel: '去添加基金',
                onAction: _openManageFundsPage,
              )
            else if (filtered.isEmpty)
              _AppPanel(
                child: Text(
                  '当前筛选条件下没有匹配基金，试试清空搜索或切换筛选。',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: palette.textTertiary),
                ),
              )
            else
              Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: filtered.map((entry) {
                  final fund = entry.value;
                  final snapshot = controller.snapshotFor(fund.code);
                  final observation = controller.observationFor(fund.code);
                  final communityInsight = controller.communityInsightFor(
                    fund.code,
                  );
                  final position = controller.positionFor(fund.code);
                  return SizedBox(
                    width: cardWidth,
                    child: _FundSnapshotPanel(
                      controller: controller,
                      fund: fund,
                      snapshot: snapshot,
                      observation: observation,
                      communityInsight: communityInsight,
                      position: position,
                      expanded: _expandedCodes[fund.code] == true,
                      quoteByCode: quoteByCode,
                      quoteByName: quoteByName,
                      isRefreshingQuotes: showRefreshBusy,
                      isTradingSession: _isSectorTradingSession(
                        controller.sectorConfig,
                        DateTime.now(),
                      ),
                      selectedRange:
                          _selectedRanges[fund.code] ?? _FundTrendRange.year1,
                      onToggleExpanded: () {
                        setState(() {
                          _expandedCodes[fund.code] =
                              !(_expandedCodes[fund.code] == true);
                        });
                      },
                      onSelectRange: (range) {
                        setState(() {
                          _selectedRanges[fund.code] = range;
                        });
                      },
                      onEditPosition: () => _openPositionEditor(fund, snapshot),
                      onRemove: () => _confirmRemoveFund(fund),
                    ),
                  );
                }).toList(),
              ),
          ],
        );
      },
    );
  }

  Widget _buildControlPanel(
    BuildContext context, {
    required int totalCount,
    required int priorityCount,
    required int regularCount,
  }) {
    final controller = widget.controller;
    final palette = _paletteOf(context);
    final showRefreshBusy =
        controller.isRefreshingFunds && !controller.isRefreshingFundsSilently;
    final refreshLabel = showRefreshBusy
        ? '正在刷新估值与重仓行情...'
        : controller.lastFundRefreshAt == null
        ? '盘中自动刷新估值与重仓行情'
        : '最近同步 ${_friendlyRefreshTime(controller.lastFundRefreshAt!)}';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border.withValues(alpha: 0.55)),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: palette.surfaceAlt,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: palette.border.withValues(alpha: 0.55),
                      ),
                    ),
                    child: TextField(
                      controller: _queryController,
                      onChanged: (_) => setState(() {}),
                      style: Theme.of(context).textTheme.bodyMedium,
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        hintText: '搜索基金名称或代码...',
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: palette.textTertiary,
                        ),
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        suffixIcon: _queryController.text.trim().isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _queryController.clear();
                                  setState(() {});
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                        suffixIconConstraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 11,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _RoundActionButton(
                  icon: showRefreshBusy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                  onTap: controller.isRefreshingFunds
                      ? null
                      : () => controller.refreshTrackedFunds(),
                  size: 44,
                ),
                const SizedBox(width: 8),
                _RoundActionButton(
                  icon: const Icon(Icons.add_rounded),
                  onTap: _openManageFundsPage,
                  size: 44,
                ),
                const SizedBox(width: 8),
                _RoundActionButton(
                  key: const ValueKey('fundFilterToggleButton'),
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 160),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(scale: animation, child: child),
                      );
                    },
                    child: Icon(
                      _filtersExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.tune_rounded,
                      key: ValueKey<bool>(_filtersExpanded),
                    ),
                  ),
                  onTap: () {
                    setState(() {
                      _filtersExpanded = !_filtersExpanded;
                    });
                  },
                  size: 44,
                ),
              ],
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final slide =
                    Tween<Offset>(
                      begin: const Offset(0, -0.06),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutCubic,
                      ),
                    );
                return SizeTransition(
                  sizeFactor: animation,
                  axisAlignment: -1,
                  child: FadeTransition(
                    opacity: animation,
                    child: SlideTransition(position: slide, child: child),
                  ),
                );
              },
              child: _filtersExpanded
                  ? Column(
                      key: const ValueKey('fundFiltersExpanded'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            _FundFilterChip(
                              label: '全部',
                              count: totalCount,
                              selected: _filter == _FundCardFilter.all,
                              onTap: () => setState(() {
                                _filter = _FundCardFilter.all;
                              }),
                            ),
                            _FundFilterChip(
                              label: '重点',
                              count: priorityCount,
                              selected: _filter == _FundCardFilter.priority,
                              onTap: () => setState(() {
                                _filter = _FundCardFilter.priority;
                              }),
                            ),
                            _FundFilterChip(
                              label: '普通',
                              count: regularCount,
                              selected: _filter == _FundCardFilter.regular,
                              onTap: () => setState(() {
                                _filter = _FundCardFilter.regular;
                              }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            _MetaPill(
                              icon: _isCnTradingSession(DateTime.now())
                                  ? Icons.auto_awesome_rounded
                                  : Icons.schedule_rounded,
                              text: refreshLabel,
                              foreground: _isCnTradingSession(DateTime.now())
                                  ? palette.accentStrong
                                  : palette.textTertiary,
                              background: _isCnTradingSession(DateTime.now())
                                  ? palette.selectedSurface
                                  : palette.surfaceMuted,
                            ),
                            _buildSortSelector(context),
                            _LayoutToggle(
                              gridMode: _gridMode,
                              onChanged: (value) {
                                setState(() {
                                  _gridMode = value;
                                });
                              },
                            ),
                          ],
                        ),
                      ],
                    )
                  : const SizedBox(
                      key: ValueKey('fundFiltersCollapsed'),
                      width: double.infinity,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openManageFundsPage() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('基金管理')),
          body: ManageFundsPage(controller: widget.controller),
        ),
      ),
    );
  }

  Widget _buildSortSelector(BuildContext context) {
    final palette = _paletteOf(context);
    return _GlassSelect<_FundCardSortMode>(
      selectedValue: _sortMode,
      menuWidth: _fundSortMenuWidth,
      menuKey: const ValueKey('fundSortMenu'),
      items: _FundCardSortMode.values
          .map(
            (mode) => _GlassSelectionItem<_FundCardSortMode>(
              value: mode,
              label: _sortModeLabel(mode),
            ),
          )
          .toList(),
      onSelected: (value) {
        setState(() {
          _sortMode = value;
        });
      },
      triggerBuilder: (context, selectedItem, menuOpen, toggleMenu) {
        return Semantics(
          button: true,
          label: '基金排序',
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const ValueKey('fundSortButton'),
              behavior: HitTestBehavior.opaque,
              onTap: toggleMenu,
              child: _MetaPill(
                icon: menuOpen
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.swap_vert_rounded,
                text: '排序 · ${selectedItem.label}',
                foreground: palette.textSecondary,
                background: palette.surfaceAlt,
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openPositionEditor(
    TrackedFund fund,
    FundSnapshot? snapshot,
  ) async {
    final referenceNav = snapshot?.latestNav ?? snapshot?.estimatedNav;
    if (referenceNav == null || referenceNav <= 0) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('当前基金还没有可用净值，稍后刷新后再设置持仓。')));
      return;
    }
    final result = await showDialog<_FundPositionDraft>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _FundPositionDialog(
        fund: fund,
        snapshot: snapshot,
        position: widget.controller.positionFor(fund.code),
      ),
    );
    if (result == null) {
      return;
    }
    if (result.clearPosition) {
      await widget.controller.clearFundPosition(fund.code);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已清除持仓设置。')));
      return;
    }
    await widget.controller.saveFundPosition(
      code: fund.code,
      mode: result.mode,
      inputValue: result.inputValue,
      referenceNav: referenceNav,
      cumulativeProfit: result.cumulativeProfit,
    );
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('持仓设置已保存。')));
  }

  Future<void> _confirmRemoveFund(TrackedFund fund) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('移除基金'),
        content: Text('确认从跟踪列表中移除 ${fund.name}（${fund.code}）吗？'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    await widget.controller.removeTrackedFund(fund.code);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('基金已从跟踪列表移除。')));
  }
}

enum _FeatureTab { etfFlow, mainlineFund, goodFund }

const String _goodFundUrl = 'https://sq.deepq.tech/star/';

class FeaturesPage extends StatefulWidget {
  const FeaturesPage({
    super.key,
    required this.controller,
    required this.onNavigate,
    this.onPlatformViewActive,
  });

  final AppController controller;
  final ValueChanged<int> onNavigate;
  final ValueChanged<bool>? onPlatformViewActive;

  @override
  State<FeaturesPage> createState() => _FeaturesPageState();
}

class _FeaturesPageState extends State<FeaturesPage> {
  _FeatureTab _tab = _FeatureTab.mainlineFund;
  String? _selectedEtfTopicKey;

  void _setTab(_FeatureTab tab) {
    if (_tab == tab) {
      return;
    }
    setState(() {
      _tab = tab;
    });
    widget.onPlatformViewActive?.call(tab == _FeatureTab.goodFund);
  }

  Future<void> _refreshEtfFlow() async {
    await widget.controller.refreshEtfFlow();
    if (!mounted) {
      return;
    }
    final error = widget.controller.etfFlowError;
    if (error != null && error.trim().isNotEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Widget _buildTabBar() {
    return _AppPanel(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 420;
          return Row(
            children: <Widget>[
              _FeatureTabButton(
                label: compact ? 'ETF' : 'ETF资金先知',
                icon: Icons.bubble_chart_rounded,
                selected: _tab == _FeatureTab.etfFlow,
                compact: compact,
                onTap: () => _setTab(_FeatureTab.etfFlow),
              ),
              _FeatureTabButton(
                label: '主线基金',
                icon: Icons.route_rounded,
                selected: _tab == _FeatureTab.mainlineFund,
                compact: compact,
                onTap: () => _setTab(_FeatureTab.mainlineFund),
              ),
              _FeatureTabButton(
                label: '真·好基',
                icon: Icons.star_rounded,
                selected: _tab == _FeatureTab.goodFund,
                compact: compact,
                onTap: () => _setTab(_FeatureTab.goodFund),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_tab == _FeatureTab.goodFund) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        child: Column(
          children: <Widget>[
            PointerInterceptor(child: _buildTabBar()),
            const SizedBox(height: 14),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: kIsWeb
                    ? ColoredBox(
                        color: Colors.white,
                        child: createIframeView(_goodFundUrl),
                      )
                    : _canUseNativeGoodFundWebView()
                    ? const _GoodFundWebView(url: _goodFundUrl)
                    : const _GoodFundFallbackPanel(url: _goodFundUrl),
              ),
            ),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: <Widget>[
        _buildTabBar(),
        const SizedBox(height: 14),
        if (_tab == _FeatureTab.etfFlow)
          _EtfFlowPage(
            controller: widget.controller,
            selectedTopicKey: _selectedEtfTopicKey,
            onRefresh: _refreshEtfFlow,
            onTopicSelected: (signal) =>
                setState(() => _selectedEtfTopicKey = signal.key),
          )
        else
          _MainlineFundPage(
            controller: widget.controller,
            onNavigateToFunds: () => widget.onNavigate(2),
          ),
      ],
    );
  }
}

bool _canUseNativeGoodFundWebView() {
  return WebViewPlatform.instance != null;
}

class _GoodFundWebView extends StatefulWidget {
  const _GoodFundWebView({required this.url});

  final String url;

  @override
  State<_GoodFundWebView> createState() => _GoodFundWebViewState();
}

class _GoodFundWebViewState extends State<_GoodFundWebView> {
  late final WebViewController _controller;
  var _progress = 0;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) {
              setState(() => _progress = progress);
            }
          },
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _failed = false;
                _progress = 0;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) {
              setState(() => _progress = 100);
            }
          },
          onWebResourceError: (_) {
            if (mounted) {
              setState(() => _failed = true);
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    if (_failed) {
      return ColoredBox(
        color: palette.surface,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.wifi_off_rounded,
                    color: palette.textTertiary,
                    size: 42,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '真·好基加载失败',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '可能是网络或目标站点限制内嵌访问，可以刷新或临时用浏览器打开。',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.textTertiary,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: <Widget>[
                      FilledButton.icon(
                        onPressed: () {
                          setState(() {
                            _failed = false;
                            _progress = 0;
                          });
                          unawaited(_controller.reload());
                        },
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('重新加载'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          unawaited(_openSource(context, widget.url));
                        },
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text('浏览器打开'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Stack(
      children: <Widget>[
        WebViewWidget(controller: _controller),
        if (_progress < 100)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: LinearProgressIndicator(value: _progress / 100),
          ),
      ],
    );
  }
}

class _GoodFundFallbackPanel extends StatelessWidget {
  const _GoodFundFallbackPanel({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return ColoredBox(
      color: palette.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.open_in_browser_rounded,
                  color: palette.accentStrong,
                  size: 42,
                ),
                const SizedBox(height: 12),
                Text(
                  '当前平台暂不支持内嵌真·好基',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '手机 App 会在这里直接打开内嵌页面；当前运行环境没有 WebView 能力。',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textTertiary,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    unawaited(_openSource(context, url));
                  },
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('浏览器打开'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureTabButton extends StatelessWidget {
  const _FeatureTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 4 : 8,
            vertical: compact ? 10 : 12,
          ),
          decoration: BoxDecoration(
            color: selected ? palette.selectedSurface : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                color: selected ? palette.accentStrong : palette.textTertiary,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: selected ? palette.accentStrong : palette.textTertiary,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EtfFlowPage extends StatelessWidget {
  const _EtfFlowPage({
    required this.controller,
    required this.selectedTopicKey,
    required this.onRefresh,
    required this.onTopicSelected,
  });

  final AppController controller;
  final String? selectedTopicKey;
  final VoidCallback onRefresh;
  final ValueChanged<EtfTopicSignal> onTopicSelected;

  @override
  Widget build(BuildContext context) {
    final summary = controller.etfFlowSummary;
    final selectedTopic = _resolveSelectedEtfTopic(summary, selectedTopicKey);
    final matrixSignals =
        summary?.matrixTopicSignals() ?? const <EtfTopicSignal>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _EtfFlowHeader(controller: controller, onRefresh: onRefresh),
        if (controller.etfFlowError != null) ...<Widget>[
          const SizedBox(height: 12),
          _InlineMessage(
            color: _softAmber,
            icon: Icons.info_outline_rounded,
            text: controller.etfFlowError!,
          ),
        ],
        const SizedBox(height: 18),
        if (summary == null)
          _EmptyState(
            icon: Icons.bubble_chart_rounded,
            title: 'ETF资金先知',
            subtitle: '点击刷新后，会拉取全市场场内ETF实时资金流，生成方向排行和主题矩阵。',
            actionLabel: '刷新ETF资金',
            onAction: onRefresh,
          )
        else ...<Widget>[
          const _SectionLabel('题材资金流向矩阵'),
          _EtfTrendMatrixPanel(
            signalsByCell: _EtfTopicMatrixCells.fromSummary(summary),
            selectedTopicKey: selectedTopic?.key,
            onTopicSelected: onTopicSelected,
          ),
          const SizedBox(height: 18),
          const _SectionLabel('题材气泡图'),
          _EtfTopicBubblePanel(
            signals: matrixSignals,
            selectedTopicKey: selectedTopic?.key,
            onTopicSelected: onTopicSelected,
          ),
          const SizedBox(height: 18),
          const _SectionLabel('ETF映射方向数据对照'),
          _EtfTopicDataPanel(
            signals: summary.topicSignals,
            selectedTopicKey: selectedTopic?.key,
            onTopicSelected: onTopicSelected,
          ),
          const SizedBox(height: 18),
          const _SectionLabel('题材说明'),
          _EtfTopicDetailPanel(
            signal: selectedTopic,
            fallbackSignals: summary.topicSignals,
          ),
        ],
      ],
    );
  }
}

EtfTopicSignal? _resolveSelectedEtfTopic(
  EtfFlowSnapshotSummary? summary,
  String? selectedTopicKey,
) {
  final signals = summary?.matrixTopicSignals() ?? const <EtfTopicSignal>[];
  if (signals.isEmpty) {
    return null;
  }
  for (final signal in signals) {
    if (signal.key == selectedTopicKey) {
      return signal;
    }
  }
  final inflowSignals =
      signals
          .where(
            (signal) =>
                signal.coverageStatus == EtfTopicCoverageStatus.complete &&
                signal.valuationPositionPct != null &&
                signal.return1yPct != null &&
                signal.rowBucket == EtfThemeFlowRow.inflow,
          )
          .toList()
        ..sort(
          (left, right) => _topicEtfFirstSortValue(
            right,
          ).compareTo(_topicEtfFirstSortValue(left)),
        );
  final matrixSignals = signals
      .where(
        (signal) =>
            signal.coverageStatus == EtfTopicCoverageStatus.complete &&
            signal.valuationPositionPct != null &&
            signal.return1yPct != null,
      )
      .toList();
  return inflowSignals.isNotEmpty
      ? inflowSignals.first
      : matrixSignals.isNotEmpty
      ? matrixSignals.first
      : signals.first;
}

class _EtfFlowHeader extends StatelessWidget {
  const _EtfFlowHeader({required this.controller, required this.onRefresh});

  final AppController controller;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final summary = controller.etfFlowSummary;
    final status = controller.isRefreshingEtfFlow
        ? 'ETF资金矩阵 · 正在刷新'
        : controller.isEnhancingEtfFlow
        ? 'ETF资金矩阵 · 后台增强'
        : summary == null
        ? 'ETF资金矩阵 · 待刷新'
        : 'ETF资金矩阵 · ${formatCnDateTime(summary.updatedAt.toLocal())}';
    return _AppPanel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: <Widget>[
          Icon(
            controller.isRefreshingEtfFlow
                ? Icons.sync_rounded
                : controller.isEnhancingEtfFlow
                ? Icons.auto_awesome_rounded
                : Icons.bubble_chart_rounded,
            color: palette.accentStrong,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  status,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  controller.isEnhancingEtfFlow
                      ? '正在补齐主题标签、热度和份额历史，完成后展示完整矩阵'
                      : summary == null
                      ? '东方财富行业/概念板块资金 · ETF代表产品'
                      : _etfSourceStatusHeadline(summary),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
                ),
                if (summary != null &&
                    summary.sourceStatuses.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  _EtfSourceStatusStrip(statuses: summary.sourceStatuses),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: controller.isRefreshingEtfFlow ? null : onRefresh,
            icon:
                controller.isRefreshingEtfFlow || controller.isEnhancingEtfFlow
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            label: const Text('刷新'),
          ),
        ],
      ),
    );
  }
}

class _EtfSourceStatusStrip extends StatelessWidget {
  const _EtfSourceStatusStrip({required this.statuses});

  final List<SourceStatus> statuses;

  @override
  Widget build(BuildContext context) {
    final sourceStatuses = _etfCoreSourceStatuses(statuses);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: sourceStatuses.map((status) {
        final color = _dataQualityColor(status.quality);
        return Tooltip(
          message: status.message,
          child: _Badge(
            text:
                '${_etfSourceShortLabel(status)} · ${dataQualityLabel(status.quality)}',
            background: color.withValues(alpha: 0.11),
            foreground: color,
          ),
        );
      }).toList(),
    );
  }
}

String _etfSourceStatusHeadline(EtfFlowSnapshotSummary summary) {
  final statuses = _etfCoreSourceStatuses(summary.sourceStatuses);
  if (statuses.isEmpty) {
    return '${dataQualityLabel(summary.dataQuality)} · 规则引擎可用';
  }
  final sourceText = statuses
      .map(
        (status) =>
            '${_etfSourceShortLabel(status)}${_dataQualityShortLabel(status.quality)}',
      )
      .join(' · ');
  return '${dataQualityLabel(summary.dataQuality)} · $sourceText';
}

List<SourceStatus> _etfCoreSourceStatuses(List<SourceStatus> statuses) {
  const order = <String>[
    'eastmoney_etf_realtime',
    'eastmoney_fund_share_flow',
    'etf_run_index_valuation',
    'eastmoney_topic_board_flow',
  ];
  final result = <SourceStatus>[];
  for (final id in order) {
    for (final status in statuses) {
      if (status.id == id) {
        result.add(status);
        break;
      }
    }
  }
  return result;
}

String _etfSourceShortLabel(SourceStatus status) {
  switch (status.id) {
    case 'eastmoney_etf_realtime':
      return 'ETF代表';
    case 'eastmoney_fund_share_flow':
      return '份额流向';
    case 'etf_run_index_valuation':
      return '位置热度';
    case 'eastmoney_topic_board_flow':
      return '题材资金';
  }
  return status.label;
}

String _dataQualityShortLabel(DataQuality quality) {
  switch (quality) {
    case DataQuality.complete:
      return '正常';
    case DataQuality.partial:
      return '部分覆盖';
    case DataQuality.degraded:
      return '降级';
    case DataQuality.unavailable:
      return '不可用';
  }
}

// ignore: unused_element
class _EtfFlowOverview extends StatelessWidget {
  const _EtfFlowOverview({required this.summary});

  final EtfFlowSnapshotSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final metrics = <_EtfOverviewMetric>[
      _EtfOverviewMetric(label: 'ETF', value: '${summary.totalCount}'),
      _EtfOverviewMetric(
        label: '成交',
        value: _moneyAmountText(summary.totalTurnoverAmount),
      ),
      _EtfOverviewMetric(
        label: '净流',
        value: _moneyAmountText(summary.totalNetFlow, signed: true),
        color: _changeColorFor(context, summary.totalNetFlow),
      ),
      _EtfOverviewMetric(
        label: '上涨',
        value: '${(summary.risingRatio * 100).toStringAsFixed(0)}%',
        color: _changeColorFor(context, summary.risingRatio - 0.5),
      ),
    ];
    return _AppPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: metrics.map((metric) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  metric.label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textTertiary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  metric.value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: metric.color ?? palette.textPrimary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _EtfOverviewMetric {
  const _EtfOverviewMetric({
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final String value;
  final Color? color;
}

// ignore: unused_element
class _EtfThemeRankPanel extends StatelessWidget {
  const _EtfThemeRankPanel({required this.signals, required this.mode});

  final List<EtfThemeSignal> signals;
  final EtfFlowMode mode;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final rankedGroups = _buildEtfRankGroups(signals, mode);
    final maxAbsValue = rankedGroups.fold<double>(
      0,
      (maxValue, group) => math.max(maxValue, group.progressValue(mode).abs()),
    );
    return _AppPanel(
      child: rankedGroups.isEmpty
          ? Text('暂无方向排行。', style: TextStyle(color: palette.textTertiary))
          : Column(
              children: rankedGroups.take(8).map((group) {
                return _EtfThemeRow(
                  group: group,
                  mode: mode,
                  maxAbsValue: maxAbsValue,
                );
              }).toList(),
            ),
    );
  }
}

class _EtfRankGroup {
  const _EtfRankGroup({
    required this.key,
    required this.label,
    required this.signals,
    required this.turnoverAmount,
    required this.intradayMainNetFlow,
    required this.shareFlowValueYi,
    required this.estimatedShareChange,
    required this.confidence,
    required this.heatPercentile,
    required this.representativeEtfs,
  });

  final String key;
  final String label;
  final List<EtfThemeSignal> signals;
  final double turnoverAmount;
  final double intradayMainNetFlow;
  final double? shareFlowValueYi;
  final double estimatedShareChange;
  final double confidence;
  final double? heatPercentile;
  final List<EtfFlowItem> representativeEtfs;

  double sortValue(EtfFlowMode mode) {
    switch (mode) {
      case EtfFlowMode.shareFlow:
        return shareFlowValueYi ?? estimatedShareChange / 100000000;
      case EtfFlowMode.intradayMainFlow:
        return intradayMainNetFlow;
    }
  }

  double progressValue(EtfFlowMode mode) => sortValue(mode);
}

List<_EtfRankGroup> _buildEtfRankGroups(
  List<EtfThemeSignal> signals,
  EtfFlowMode mode,
) {
  final grouped = <String, List<EtfThemeSignal>>{};
  for (final signal in signals) {
    final groupKey = _etfRankGroupKey(signal.themeKey);
    if (groupKey == null) {
      continue;
    }
    grouped.putIfAbsent(groupKey, () => <EtfThemeSignal>[]).add(signal);
  }

  final groups = <_EtfRankGroup>[];
  for (final entry in grouped.entries) {
    final groupSignals = entry.value;
    if (groupSignals.isEmpty) {
      continue;
    }
    var turnover = 0.0;
    var intradayFlow = 0.0;
    var estimatedShareChange = 0.0;
    var confidenceWeighted = 0.0;
    var heatWeighted = 0.0;
    var heatWeight = 0.0;
    var totalWeight = 0.0;
    var disclosedShareFlowYi = 0.0;
    var disclosedCount = 0;
    final representatives = <EtfFlowItem>[];

    for (final signal in groupSignals) {
      final weight = math.max(signal.turnoverAmount, 1);
      turnover += signal.turnoverAmount;
      intradayFlow += signal.intradayMainNetFlow;
      estimatedShareChange += signal.estimatedShareChange;
      confidenceWeighted += signal.confidence * weight;
      totalWeight += weight;
      if (signal.heatPercentile != null) {
        heatWeighted += signal.heatPercentile! * weight;
        heatWeight += weight;
      }
      if (signal.disclosedNetShareFlowYi != null) {
        disclosedShareFlowYi += signal.disclosedNetShareFlowYi!;
        disclosedCount += 1;
      }
      representatives.addAll(signal.representativeEtfs);
    }
    representatives.sort((left, right) {
      final flowCompare = (right.intradayMainNetFlow ?? 0).compareTo(
        left.intradayMainNetFlow ?? 0,
      );
      if (flowCompare != 0) {
        return flowCompare;
      }
      return (right.turnoverAmount ?? 0).compareTo(left.turnoverAmount ?? 0);
    });
    final seenCodes = <String>{};
    final uniqueRepresentatives = <EtfFlowItem>[];
    for (final item in representatives) {
      if (seenCodes.add(item.code)) {
        uniqueRepresentatives.add(item);
      }
      if (uniqueRepresentatives.length >= 4) {
        break;
      }
    }
    groups.add(
      _EtfRankGroup(
        key: entry.key,
        label: _etfRankGroupLabel(entry.key),
        signals: groupSignals,
        turnoverAmount: turnover,
        intradayMainNetFlow: intradayFlow,
        shareFlowValueYi: disclosedCount == 0 ? null : disclosedShareFlowYi,
        estimatedShareChange: estimatedShareChange,
        confidence: totalWeight <= 0 ? 0 : confidenceWeighted / totalWeight,
        heatPercentile: heatWeight <= 0 ? null : heatWeighted / heatWeight,
        representativeEtfs: uniqueRepresentatives,
      ),
    );
  }
  groups.sort((left, right) => _compareEtfRankGroups(left, right, mode));
  return groups;
}

String? _etfRankGroupKey(String themeKey) {
  switch (themeKey) {
    case 'star_growth':
    case 'ai_tech':
      return 'tech_ai';
    case 'semiconductor':
    case 'star_chip':
      return 'semiconductor_chip';
    case 'defense':
      return 'defense_space';
    case 'commodity':
      return 'commodity';
    case 'coal':
      return 'coal';
    case 'dividend':
      return 'dividend';
    case 'storage':
      return 'storage';
    case 'communication':
      return 'communication';
    case 'bank':
      return 'bank';
    case 'broker':
      return 'broker';
    case 'robot':
      return 'robot';
    case 'game':
      return 'game';
    case 'medicine':
      return 'medicine';
    case 'consumer':
      return 'consumer';
  }
  return null;
}

String _etfRankGroupLabel(String key) {
  switch (key) {
    case 'tech_ai':
      return '科技/AI';
    case 'semiconductor_chip':
      return '半导体/芯片';
    case 'defense_space':
      return '军工/商业航天';
    case 'commodity':
      return '商品';
    case 'coal':
      return '煤炭';
    case 'dividend':
      return '红利';
    case 'storage':
      return '储能';
    case 'communication':
      return '通信';
    case 'bank':
      return '银行';
    case 'broker':
      return '证券';
    case 'robot':
      return '机器人';
    case 'game':
      return '游戏';
    case 'medicine':
      return '医药';
    case 'consumer':
      return '消费';
  }
  return key;
}

int _compareEtfRankGroups(
  _EtfRankGroup left,
  _EtfRankGroup right,
  EtfFlowMode mode,
) {
  final flowCompare = right.sortValue(mode).compareTo(left.sortValue(mode));
  if (flowCompare != 0) {
    return flowCompare;
  }
  final turnoverCompare = right.turnoverAmount.compareTo(left.turnoverAmount);
  if (turnoverCompare != 0) {
    return turnoverCompare;
  }
  return right.confidence.compareTo(left.confidence);
}

class _EtfThemeRow extends StatelessWidget {
  const _EtfThemeRow({
    required this.group,
    required this.mode,
    required this.maxAbsValue,
  });

  final _EtfRankGroup group;
  final EtfFlowMode mode;
  final double maxAbsValue;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final activeValue = group.progressValue(mode);
    final flowColor = _changeColorFor(context, activeValue);
    final progress = maxAbsValue <= 0
        ? 0.04
        : (activeValue.abs() / maxAbsValue).clamp(0.04, 1.0);
    final representatives = group.representativeEtfs
        .take(3)
        .map((item) => item.name)
        .join('、');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  group.label,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                _etfThemeRankMetricText(group, mode),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: flowColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 6,
              value: progress,
              backgroundColor: palette.surfaceAlt,
              valueColor: AlwaysStoppedAnimation<Color>(flowColor),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _etfThemeRankSubtitle(group, representatives),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
        ],
      ),
    );
  }
}

String _etfThemeRankSubtitle(_EtfRankGroup group, String representatives) {
  final parts = <String>[
    '成交${_moneyAmountText(group.turnoverAmount)}',
    if (group.heatPercentile != null)
      '热度${_nullablePercentText(group.heatPercentile)}',
    '置信${(group.confidence * 100).toStringAsFixed(0)}%',
    if (representatives.trim().isNotEmpty) representatives,
  ];
  return parts.join(' · ');
}

String _etfThemeRankMetricText(_EtfRankGroup group, EtfFlowMode mode) {
  final confidence = '置信${(group.confidence * 100).toStringAsFixed(0)}%';
  switch (mode) {
    case EtfFlowMode.shareFlow:
      if (group.shareFlowValueYi != null) {
        return '申赎${_signedUnitText(group.shareFlowValueYi!, '亿份')} · $confidence';
      }
      return '估算${_signedUnitText(group.estimatedShareChange / 100000000, '亿份')} · $confidence';
    case EtfFlowMode.intradayMainFlow:
      return '净流${_moneyAmountText(group.intradayMainNetFlow, signed: true)}';
  }
}

String _signedUnitText(double value, String unit, {int digits = 1}) {
  final prefix = value >= 0 ? '+' : '';
  return '$prefix${value.toStringAsFixed(digits)}$unit';
}

// ignore: unused_element
class _EtfFlowModeControl extends StatelessWidget {
  const _EtfFlowModeControl({
    required this.selectedMode,
    required this.onChanged,
  });

  final EtfFlowMode selectedMode;
  final ValueChanged<EtfFlowMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return _AppPanel(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 520;
          return Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SizedBox(
                width: compact ? constraints.maxWidth : 220,
                child: _GlassSelect<EtfFlowMode>(
                  selectedValue: selectedMode,
                  menuWidth: 220,
                  menuKey: const ValueKey('etfFlowModeMenu'),
                  items: etfFlowModeOrder
                      .map(
                        (mode) => _GlassSelectionItem<EtfFlowMode>(
                          value: mode,
                          label: etfFlowModeLabel(mode),
                        ),
                      )
                      .toList(),
                  onSelected: onChanged,
                  triggerBuilder:
                      (context, selectedItem, menuOpen, toggleMenu) {
                        return Semantics(
                          button: true,
                          label: '资金口径',
                          child: GestureDetector(
                            key: const ValueKey('etfFlowModeButton'),
                            behavior: HitTestBehavior.opaque,
                            onTap: toggleMenu,
                            child: _MetaPill(
                              icon: menuOpen
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.account_tree_rounded,
                              text: '资金口径 · ${selectedItem.label}',
                              foreground: palette.textSecondary,
                              background: palette.surfaceAlt,
                            ),
                          ),
                        );
                      },
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: compact ? constraints.maxWidth : 520,
                ),
                child: Text(
                  etfFlowModeDescription(selectedMode),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textTertiary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

const double _etfMatrixSideWidth = 70;
const double _etfMatrixColumnMinWidth = 150;
const double _etfMatrixGap = 1;
const double _etfMatrixMinWidth =
    _etfMatrixSideWidth + _etfMatrixGap + _etfMatrixColumnMinWidth * 4;

class _EtfTrendMatrixPanel extends StatelessWidget {
  const _EtfTrendMatrixPanel({
    required this.signalsByCell,
    required this.selectedTopicKey,
    required this.onTopicSelected,
  });

  final _EtfTopicMatrixCells signalsByCell;
  final String? selectedTopicKey;
  final ValueChanged<EtfTopicSignal> onTopicSelected;

  @override
  Widget build(BuildContext context) {
    return _DarkEtfPanel(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.max(constraints.maxWidth, _etfMatrixMinWidth);
          return RepaintBoundary(
            child: SingleChildScrollView(
              key: const ValueKey('etfTopicMatrixScroll'),
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: width,
                child: Column(
                  children: <Widget>[
                    const _EtfTrendMatrixHeader(),
                    const SizedBox(height: _etfMatrixGap),
                    ...etfThemeFlowRowOrder.map((row) {
                      return Padding(
                        padding: const EdgeInsets.only(top: _etfMatrixGap),
                        child: _EtfTrendMatrixRow(
                          signalsByCell: signalsByCell,
                          row: row,
                          selectedTopicKey: selectedTopicKey,
                          onTopicSelected: onTopicSelected,
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DarkEtfPanel extends StatelessWidget {
  const _DarkEtfPanel({
    required this.child,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xFF171229),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: child,
    );
  }
}

class _EtfTrendMatrixHeader extends StatelessWidget {
  const _EtfTrendMatrixHeader();

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Row(
      children: <Widget>[
        _EtfMatrixHeaderCell(
          text: '流向',
          width: _etfMatrixSideWidth,
          color: palette.textSecondary,
        ),
        const SizedBox(width: _etfMatrixGap),
        ...etfTopicStyleColumnOrder.map((column) {
          return Expanded(
            child: _EtfMatrixHeaderCell(
              text: etfTopicStyleColumnLabel(column),
              color: _etfTrendColumnColor(column),
            ),
          );
        }),
      ],
    );
  }
}

class _EtfTrendMatrixRow extends StatelessWidget {
  const _EtfTrendMatrixRow({
    required this.signalsByCell,
    required this.row,
    required this.selectedTopicKey,
    required this.onTopicSelected,
  });

  final _EtfTopicMatrixCells signalsByCell;
  final EtfThemeFlowRow row;
  final String? selectedTopicKey;
  final ValueChanged<EtfTopicSignal> onTopicSelected;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _EtfMatrixSideCell(row: row),
          const SizedBox(width: _etfMatrixGap),
          ...etfTopicStyleColumnOrder.map((column) {
            return Expanded(
              child: _EtfTrendMatrixCell(
                column: column,
                row: row,
                selectedTopicKey: selectedTopicKey,
                signals: signalsByCell.forCell(row, column),
                onTopicSelected: onTopicSelected,
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _EtfMatrixHeaderCell extends StatelessWidget {
  const _EtfMatrixHeaderCell({
    required this.text,
    required this.color,
    this.width,
  });

  final String text;
  final Color color;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final child = Container(
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
    if (width == null) {
      return child;
    }
    return SizedBox(width: width, child: child);
  }
}

class _EtfMatrixSideCell extends StatelessWidget {
  const _EtfMatrixSideCell({required this.row});

  final EtfThemeFlowRow row;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _etfMatrixSideWidth,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _etfTrendRowColor(row),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          etfTopicFlowRowLabel(row),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _EtfTrendMatrixCell extends StatelessWidget {
  const _EtfTrendMatrixCell({
    required this.column,
    required this.row,
    required this.signals,
    required this.selectedTopicKey,
    required this.onTopicSelected,
  });

  final EtfTopicStyleColumn column;
  final EtfThemeFlowRow row;
  final List<EtfTopicSignal> signals;
  final String? selectedTopicKey;
  final ValueChanged<EtfTopicSignal> onTopicSelected;

  @override
  Widget build(BuildContext context) {
    final visibleSignals = signals.take(6).toList();
    final extraCount = signals.length - visibleSignals.length;
    final rowColor = _etfTrendRowColor(row);
    final columnColor = _etfTrendColumnColor(column);
    final hasSignals = signals.isNotEmpty;
    return Container(
      constraints: const BoxConstraints(minHeight: 112),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: hasSignals
            ? Color.alphaBlend(
                rowColor.withValues(alpha: 0.24),
                columnColor.withValues(alpha: 0.22),
              )
            : Colors.white.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: visibleSignals.isEmpty
          ? Center(
              child: Text(
                '-',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.34),
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                ...visibleSignals.map((signal) {
                  final selected = signal.key == selectedTopicKey;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: InkWell(
                      onTap: () => onTopicSelected(signal),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white.withValues(alpha: 0.16)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          signal.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                      ),
                    ),
                  );
                }),
                if (extraCount > 0)
                  Text(
                    '+$extraCount',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.70),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
    );
  }
}

class _EtfTopicMatrixCells {
  _EtfTopicMatrixCells._(this._signals);

  factory _EtfTopicMatrixCells.fromSummary(EtfFlowSnapshotSummary summary) {
    final signals = <String, List<EtfTopicSignal>>{};
    for (final signal in summary.matrixTopicSignals()) {
      final key = _key(signal.rowBucket, signal.styleColumn);
      signals.putIfAbsent(key, () => <EtfTopicSignal>[]).add(signal);
    }
    return _EtfTopicMatrixCells._(signals);
  }

  final Map<String, List<EtfTopicSignal>> _signals;

  List<EtfTopicSignal> forCell(
    EtfThemeFlowRow row,
    EtfTopicStyleColumn column,
  ) {
    return _signals[_key(row, column)] ?? const <EtfTopicSignal>[];
  }

  static String _key(EtfThemeFlowRow row, EtfTopicStyleColumn column) {
    return '${etfThemeFlowRowId(row)}:${etfTopicStyleColumnId(column)}';
  }
}

Color _etfTrendRowColor(EtfThemeFlowRow row) {
  switch (row) {
    case EtfThemeFlowRow.inflow:
      return const Color(0xFFE94B3E);
    case EtfThemeFlowRow.watch:
      return const Color(0xFF94A3B8);
    case EtfThemeFlowRow.outflow:
      return const Color(0xFF22C55E);
  }
}

Color _etfTrendColumnColor(Object column) {
  switch (column) {
    case EtfTopicStyleColumn.highRichHandsome:
      return const Color(0xFFE94B3E);
    case EtfTopicStyleColumn.newPower:
      return const Color(0xFFF59E0B);
    case EtfTopicStyleColumn.potential:
      return const Color(0xFFEAB308);
    case EtfTopicStyleColumn.coldBench:
      return const Color(0xFF22C55E);
    case EtfThemeMatrixColumn.highValuationHighHeat:
      return const Color(0xFFE94B3E);
    case EtfThemeMatrixColumn.heatRelay:
      return const Color(0xFFF59E0B);
    case EtfThemeMatrixColumn.lowValuationPotential:
      return const Color(0xFFEAB308);
    case EtfThemeMatrixColumn.highValuationLowHeat:
      return const Color(0xFF22C55E);
  }
  return const Color(0xFF64748B);
}

int _topicFlowSortOrder(EtfThemeFlowRow row) {
  switch (row) {
    case EtfThemeFlowRow.inflow:
      return 0;
    case EtfThemeFlowRow.watch:
      return 1;
    case EtfThemeFlowRow.outflow:
      return 2;
  }
}

double _topicEtfFirstSortValue(EtfTopicSignal signal) {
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

class _EtfTopicBubblePanel extends StatelessWidget {
  const _EtfTopicBubblePanel({
    required this.signals,
    required this.selectedTopicKey,
    required this.onTopicSelected,
  });

  final List<EtfTopicSignal> signals;
  final String? selectedTopicKey;
  final ValueChanged<EtfTopicSignal> onTopicSelected;

  @override
  Widget build(BuildContext context) {
    final visibleSignals = signals
        .where(
          (signal) =>
              signal.valuationPositionPct != null && signal.return1yPct != null,
        )
        .take(80)
        .toList();
    return _DarkEtfPanel(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.max(constraints.maxWidth, 760.0);
          return SingleChildScrollView(
            key: const ValueKey('etfTopicBubbleScroll'),
            scrollDirection: Axis.horizontal,
            child: RepaintBoundary(
              child: SizedBox(
                width: width,
                height: 430,
                child: _EtfTopicBubbleChart(
                  signals: visibleSignals,
                  selectedTopicKey: selectedTopicKey,
                  onTopicSelected: onTopicSelected,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EtfTopicDataPanel extends StatelessWidget {
  const _EtfTopicDataPanel({
    required this.signals,
    required this.selectedTopicKey,
    required this.onTopicSelected,
  });

  final List<EtfTopicSignal> signals;
  final String? selectedTopicKey;
  final ValueChanged<EtfTopicSignal> onTopicSelected;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final rows = _dedupeTopicRowsForDisplay(signals)
      ..sort((left, right) {
        final bucketCompare = _topicFlowSortOrder(
          left.rowBucket,
        ).compareTo(_topicFlowSortOrder(right.rowBucket));
        if (bucketCompare != 0) {
          return bucketCompare;
        }
        return _topicEtfFirstSortValue(
          right,
        ).compareTo(_topicEtfFirstSortValue(left));
      });
    return _AppPanel(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '展示 ${rows.length} 个已去重题材方向；每组代表ETF只保留一个最强解释标签',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textTertiary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _Badge(
                text: 'ETF优先口径',
                background: palette.accent.withValues(alpha: 0.12),
                foreground: palette.accentStrong,
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = math.max(constraints.maxWidth, 1360.0);
              return SingleChildScrollView(
                key: const ValueKey('etfTopicDataScroll'),
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: <Widget>[
                      const _EtfTopicDataHeader(),
                      const SizedBox(height: 6),
                      ...rows.take(160).map((signal) {
                        return _EtfTopicDataRow(
                          signal: signal,
                          selected: signal.key == selectedTopicKey,
                          onTap: () => onTopicSelected(signal),
                        );
                      }),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

List<EtfTopicSignal> _dedupeTopicRowsForDisplay(List<EtfTopicSignal> signals) {
  final ranked = signals.where(_isDisplayableTopicDataSignal).toList()
    ..sort((left, right) => right.score.compareTo(left.score));
  final result = <EtfTopicSignal>[];
  final seenNames = <String>{};
  final seenEtfSets = <String>{};
  for (final signal in ranked) {
    final nameKey = _topicDisplayDedupeNameKey(signal.displayName);
    final etfSetKey = _topicDisplayDedupeEtfSetKey(signal);
    if (nameKey.isNotEmpty && !seenNames.add(nameKey)) {
      continue;
    }
    if (etfSetKey.isNotEmpty && !seenEtfSets.add(etfSetKey)) {
      continue;
    }
    result.add(signal);
  }
  return result;
}

bool _isDisplayableTopicDataSignal(EtfTopicSignal signal) {
  return signal.coverageStatus !=
          EtfTopicCoverageStatus.missingRepresentativeEtf &&
      signal.displayName.trim().isNotEmpty &&
      signal.boardCode.trim().isNotEmpty &&
      (signal.shareChangePct5d != null ||
          signal.shareChangeValueYuan5d != null ||
          signal.turnoverAmountYuan > 0 ||
          signal.mainNetFlowYuan != 0 ||
          signal.valuationPositionPct != null ||
          signal.return1yPct != null ||
          signal.oneYearReturnPct != null ||
          signal.representativeEtfs.isNotEmpty);
}

String _topicDisplayDedupeNameKey(String value) {
  return value
      .toUpperCase()
      .replaceAll(RegExp(r'ETF|Ⅱ|II|概念|板块|指数|中证|国证|上证|深证'), '')
      .replaceAll(RegExp(r'[^0-9A-Z\u4e00-\u9fa5]+'), '')
      .trim();
}

String _topicDisplayDedupeEtfSetKey(EtfTopicSignal signal) {
  final codes =
      signal.representativeEtfs
          .map((item) => item.code.trim())
          .where((code) => code.isNotEmpty)
          .toList()
        ..sort();
  return codes.isEmpty ? '' : codes.first;
}

class _EtfTopicDataHeader extends StatelessWidget {
  const _EtfTopicDataHeader();

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: <Widget>[
          _topicDataCell(context, '板块', flex: 3, color: palette.textTertiary),
          _topicDataCell(context, '来源', flex: 2, color: palette.textTertiary),
          _topicDataCell(context, '今日主力', color: palette.textTertiary),
          _topicDataCell(context, '成交', color: palette.textTertiary),
          _topicDataCell(context, '涨跌', color: palette.textTertiary),
          _topicDataCell(context, '近5日份额%', color: palette.textTertiary),
          _topicDataCell(context, '近5日金额', color: palette.textTertiary),
          _topicDataCell(context, '60日', color: palette.textTertiary),
          _topicDataCell(context, '1年', color: palette.textTertiary),
          _topicDataCell(context, '估值位置', color: palette.textTertiary),
          _topicDataCell(context, '流向', color: palette.textTertiary),
          _topicDataCell(context, '分类', color: palette.textTertiary),
          _topicDataCell(context, 'ETF份额状态', color: palette.textTertiary),
        ],
      ),
    );
  }
}

class _EtfTopicDataRow extends StatelessWidget {
  const _EtfTopicDataRow({
    required this.signal,
    required this.selected,
    required this.onTap,
  });

  final EtfTopicSignal signal;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final flowColor = _topicFlowDisplayColor(context, signal);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 38,
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? palette.accent.withValues(alpha: 0.12)
              : palette.surfaceAlt.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected
                ? palette.accentStrong.withValues(alpha: 0.42)
                : palette.border.withValues(alpha: 0.28),
          ),
        ),
        child: Row(
          children: <Widget>[
            _topicDataCell(
              context,
              '${signal.displayName} ${signal.boardCode}',
              flex: 3,
              color: palette.textPrimary,
              fontWeight: FontWeight.w800,
            ),
            _topicDataCell(context, signal.sourceLabel, flex: 2),
            _topicDataCell(
              context,
              _moneyAmountText(signal.mainNetFlowYuan, signed: true),
              color: flowColor,
              fontWeight: FontWeight.w800,
            ),
            _topicDataCell(
              context,
              _moneyAmountText(signal.turnoverAmountYuan),
            ),
            _topicDataCell(
              context,
              _percentText(signal.changePct),
              color: _changeColorFor(context, signal.changePct),
            ),
            _topicDataCell(
              context,
              _shareChangePctText(signal),
              color: _changeColorFor(context, signal.shareChangePct5d),
            ),
            _topicDataCell(
              context,
              _shareChangeValueText(signal),
              color: _changeColorFor(context, signal.shareChangeValueYuan5d),
            ),
            _topicDataCell(
              context,
              _percentText(signal.recent60ReturnPct),
              color: _changeColorFor(context, signal.recent60ReturnPct),
            ),
            _topicDataCell(
              context,
              _percentText(signal.return1yPct ?? signal.oneYearReturnPct),
              color: _changeColorFor(
                context,
                signal.return1yPct ?? signal.oneYearReturnPct,
              ),
            ),
            _topicDataCell(
              context,
              _nullablePercentText(signal.valuationPositionPct),
            ),
            _topicDataCell(context, etfTopicFlowRowLabel(signal.rowBucket)),
            _topicDataCell(
              context,
              etfTopicStyleColumnLabel(signal.styleColumn),
            ),
            _topicDataCell(
              context,
              etfTopicCoverageStatusLabel(signal.coverageStatus),
              color: signal.coverageStatus == EtfTopicCoverageStatus.complete
                  ? _softGreen
                  : palette.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

Widget _topicDataCell(
  BuildContext context,
  String text, {
  int flex = 1,
  Color? color,
  FontWeight fontWeight = FontWeight.w700,
}) {
  final palette = _paletteOf(context);
  return Expanded(
    flex: flex,
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: color ?? palette.textSecondary,
        fontWeight: fontWeight,
      ),
    ),
  );
}

class _EtfTopicBubbleChart extends StatelessWidget {
  const _EtfTopicBubbleChart({
    required this.signals,
    required this.selectedTopicKey,
    required this.onTopicSelected,
  });

  final List<EtfTopicSignal> signals;
  final String? selectedTopicKey;
  final ValueChanged<EtfTopicSignal> onTopicSelected;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final hit = _hitTestEtfTopicBubble(
          signals,
          details.localPosition,
          context.size ?? Size.zero,
        );
        if (hit != null) {
          onTopicSelected(hit);
        }
      },
      child: CustomPaint(
        key: const ValueKey('etfTopicBubbleChart'),
        painter: _EtfTopicBubblePainter(
          signals: signals,
          selectedTopicKey: selectedTopicKey,
          textScaleFactor: MediaQuery.textScalerOf(context).scale(1),
        ),
      ),
    );
  }
}

EtfTopicSignal? _hitTestEtfTopicBubble(
  List<EtfTopicSignal> signals,
  Offset position,
  Size size,
) {
  if (signals.isEmpty || size.isEmpty) {
    return null;
  }
  final range = _EtfTopicBubbleRange.from(signals);
  final chart = _EtfTopicBubblePainter.chartRectFor(size);
  EtfTopicSignal? best;
  var bestDistance = double.infinity;
  for (final signal in signals) {
    final point = range.offsetFor(signal, chart);
    final radius = range.radiusFor(signal);
    final distance = (point - position).distance;
    if (distance <= math.max(radius + 10, 18) && distance < bestDistance) {
      best = signal;
      bestDistance = distance;
    }
  }
  return best;
}

class _EtfTopicBubblePainter extends CustomPainter {
  const _EtfTopicBubblePainter({
    required this.signals,
    required this.selectedTopicKey,
    required this.textScaleFactor,
  });

  final List<EtfTopicSignal> signals;
  final String? selectedTopicKey;
  final double textScaleFactor;

  static Rect chartRectFor(Size size) {
    return Rect.fromLTWH(52, 34, size.width - 82, size.height - 78);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final chart = chartRectFor(size);
    final range = _EtfTopicBubbleRange.from(signals);
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 1;
    for (var index = 0; index <= 4; index += 1) {
      final x = chart.left + chart.width * index / 4;
      final y = chart.top + chart.height * index / 4;
      canvas.drawLine(Offset(x, chart.top), Offset(x, chart.bottom), gridPaint);
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
    }
    final axisPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.42)
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(chart.left, chart.bottom),
      Offset(chart.right, chart.bottom),
      axisPaint,
    );
    canvas.drawLine(
      Offset(chart.left, chart.top),
      Offset(chart.left, chart.bottom),
      axisPaint,
    );
    _drawBubbleAxisLabels(canvas, chart, range);

    final labelQuota = _topicBubbleLabelQuota(signals);
    final sorted = List<EtfTopicSignal>.from(signals)
      ..sort(
        (left, right) =>
            _topicBubbleSizeValue(left).compareTo(_topicBubbleSizeValue(right)),
      );
    for (final signal in sorted) {
      final point = range.offsetFor(signal, chart);
      final radius = range.radiusFor(signal);
      final positive = _topicBubbleFlowValue(signal) >= 0;
      final selected = signal.key == selectedTopicKey;
      final color = positive
          ? const Color(0xFFFF4A45)
          : const Color(0xFF2DD26F);
      final glowPaint = Paint()
        ..color = color.withValues(alpha: selected ? 0.34 : 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawCircle(point, radius + (selected ? 8 : 5), glowPaint);
      canvas.drawCircle(
        point,
        radius,
        Paint()..color = color.withValues(alpha: positive ? 0.86 : 0.82),
      );
      if (selected) {
        canvas.drawCircle(
          point,
          radius + 3,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.86)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      if (labelQuota.contains(signal.key) || selected) {
        _drawBubbleLabel(canvas, signal.displayName, point, radius);
      }
    }
  }

  Set<String> _topicBubbleLabelQuota(List<EtfTopicSignal> signals) {
    final ranked = List<EtfTopicSignal>.from(signals)
      ..sort(
        (left, right) =>
            _topicBubbleSizeValue(right).compareTo(_topicBubbleSizeValue(left)),
      );
    return ranked.take(12).map((signal) => signal.key).toSet();
  }

  void _drawBubbleAxisLabels(
    Canvas canvas,
    Rect chart,
    _EtfTopicBubbleRange range,
  ) {
    _drawChartText(
      canvas,
      '估值位置',
      Offset(chart.center.dx - 30, chart.bottom + 36),
      Colors.white.withValues(alpha: 0.70),
      12,
      FontWeight.w700,
    );
    _drawChartText(
      canvas,
      '近1年涨幅',
      Offset(chart.left - 38, chart.top - 24),
      Colors.white.withValues(alpha: 0.70),
      12,
      FontWeight.w700,
    );
    for (var index = 0; index <= 4; index += 1) {
      final xValue = range.minX + (range.maxX - range.minX) * index / 4;
      final yValue = range.minY + (range.maxY - range.minY) * index / 4;
      final x = chart.left + chart.width * index / 4;
      final y = chart.bottom - chart.height * index / 4;
      _drawChartText(
        canvas,
        '${xValue.round()}%',
        Offset(x - 12, chart.bottom + 9),
        Colors.white.withValues(alpha: 0.50),
        10,
        FontWeight.w600,
      );
      _drawChartText(
        canvas,
        '${yValue.round()}%',
        Offset(chart.left - 44, y - 7),
        Colors.white.withValues(alpha: 0.50),
        10,
        FontWeight.w600,
      );
    }
  }

  void _drawBubbleLabel(
    Canvas canvas,
    String text,
    Offset point,
    double radius,
  ) {
    _drawChartText(
      canvas,
      text,
      Offset(point.dx + radius + 4, point.dy - 8),
      Colors.white.withValues(alpha: 0.84),
      11,
      FontWeight.w700,
      maxWidth: 86,
    );
  }

  void _drawChartText(
    Canvas canvas,
    String text,
    Offset offset,
    Color color,
    double fontSize,
    FontWeight fontWeight, {
    double maxWidth = 120,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize * textScaleFactor.clamp(1.0, 1.2),
          fontWeight: fontWeight,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _EtfTopicBubblePainter oldDelegate) {
    return oldDelegate.signals != signals ||
        oldDelegate.selectedTopicKey != selectedTopicKey ||
        oldDelegate.textScaleFactor != textScaleFactor;
  }
}

class _EtfTopicBubbleRange {
  const _EtfTopicBubbleRange({
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
    required this.maxBubbleSizeValue,
  });

  final double minX;
  final double maxX;
  final double minY;
  final double maxY;
  final double maxBubbleSizeValue;

  factory _EtfTopicBubbleRange.from(List<EtfTopicSignal> signals) {
    double minX = -10;
    double maxX = 10;
    double minY = 0;
    double maxY = 1;
    var maxBubbleSizeValue = 1.0;
    if (signals.isNotEmpty) {
      final xs = signals.map(_topicBubbleXValue);
      final ys = signals.map((signal) => signal.return1yPct ?? 0);
      minX = xs.reduce(math.min);
      maxX = xs.reduce(math.max);
      minY = ys.reduce(math.min);
      maxY = ys.reduce(math.max);
      maxBubbleSizeValue = signals
          .map(_topicBubbleSizeValue)
          .fold<double>(1, math.max);
    }
    Rect paddedRange(double min, double max) {
      if ((max - min).abs() < 1) {
        return Rect.fromLTWH(min - 5, max + 5, 0, 0);
      }
      final padding = (max - min).abs() * 0.14;
      return Rect.fromLTWH(min - padding, max + padding, 0, 0);
    }

    final xRange = paddedRange(minX, maxX);
    final yRange = paddedRange(minY, maxY);
    return _EtfTopicBubbleRange(
      minX: xRange.left,
      maxX: xRange.top,
      minY: yRange.left,
      maxY: yRange.top,
      maxBubbleSizeValue: maxBubbleSizeValue,
    );
  }

  Offset offsetFor(EtfTopicSignal signal, Rect chart) {
    final xValue = _topicBubbleXValue(signal);
    final yValue = signal.return1yPct ?? 0;
    final xRatio = maxX == minX ? 0.5 : (xValue - minX) / (maxX - minX);
    final yRatio = maxY == minY ? 0.5 : (yValue - minY) / (maxY - minY);
    return Offset(
      chart.left + chart.width * xRatio.clamp(0.0, 1.0),
      chart.bottom - chart.height * yRatio.clamp(0.0, 1.0),
    );
  }

  double radiusFor(EtfTopicSignal signal) {
    final ratio = maxBubbleSizeValue <= 0
        ? 0.0
        : _topicBubbleSizeValue(signal) / maxBubbleSizeValue;
    return 7 + math.sqrt(ratio.clamp(0.0, 1.0)) * 17;
  }
}

double _topicBubbleXValue(EtfTopicSignal signal) {
  return ((signal.valuationPositionPct ?? 0) * 100)
      .clamp(0.0, 100.0)
      .toDouble();
}

double _topicBubbleSizeValue(EtfTopicSignal signal) {
  final recent = signal.recent60ReturnPct?.abs();
  final year = signal.return1yPct?.abs() ?? signal.oneYearReturnPct?.abs();
  return (recent ?? year ?? signal.changePct?.abs() ?? 1)
      .clamp(1.0, 120.0)
      .toDouble();
}

double _topicBubbleFlowValue(EtfTopicSignal signal) {
  return signal.shareChangePct5d ?? signal.mainNetFlowYuan;
}

Color _topicFlowDisplayColor(BuildContext context, EtfTopicSignal signal) {
  final value = signal.shareChangePct5d ?? signal.mainNetFlowYuan;
  return _changeColorFor(context, value);
}

class _EtfTopicDetailPanel extends StatelessWidget {
  const _EtfTopicDetailPanel({
    required this.signal,
    required this.fallbackSignals,
  });

  final EtfTopicSignal? signal;
  final List<EtfTopicSignal> fallbackSignals;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final current =
        signal ?? (fallbackSignals.isEmpty ? null : fallbackSignals.first);
    if (current == null) {
      return _AppPanel(
        child: Text('暂无题材资金数据。', style: TextStyle(color: palette.textTertiary)),
      );
    }
    final flowColor = _topicFlowDisplayColor(context, current);
    final etfNames = current.representativeEtfs
        .take(4)
        .map((item) => '${item.name}(${item.code})')
        .join('、');
    return _AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  current.displayName,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              _Badge(
                text:
                    '${etfTopicFlowRowLabel(current.rowBucket)} · ${etfTopicStyleColumnLabel(current.styleColumn)}',
                background: flowColor.withValues(alpha: 0.12),
                foreground: flowColor,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _MetricChip(
                label: '今日主力',
                value: _moneyAmountText(current.mainNetFlowYuan, signed: true),
                color: flowColor,
              ),
              _MetricChip(
                label: '涨跌',
                value: _percentText(current.changePct),
                color: _changeColorFor(context, current.changePct),
              ),
              _MetricChip(
                label: '成交',
                value: _moneyAmountText(current.turnoverAmountYuan),
              ),
              _MetricChip(
                label: '近5日份额',
                value: _shareChangeText(current),
                color: _changeColorFor(context, current.shareChangePct5d),
              ),
              _MetricChip(
                label: '估值位置',
                value: _nullablePercentText(current.valuationPositionPct),
              ),
              _MetricChip(
                label: '近1年',
                value: _percentText(
                  current.return1yPct ?? current.oneYearReturnPct,
                ),
                color: _changeColorFor(
                  context,
                  current.return1yPct ?? current.oneYearReturnPct,
                ),
              ),
              _MetricChip(
                label: 'ETF份额状态',
                value: etfTopicCoverageStatusLabel(current.coverageStatus),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            etfNames.trim().isEmpty ? '暂无匹配代表ETF。' : '代表ETF：$etfNames',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textTertiary,
              height: 1.45,
            ),
          ),
          if (current.flowSourceLabel.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              '流向口径：${current.flowSourceLabel}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.textTertiary,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            '矩阵先按代表ETF近5日份额净申赎和成交强度排序，再映射行业概念作解释。',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textTertiary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final valueColor = color ?? palette.textPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: palette.textTertiary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

String _percentText(double? value) {
  if (value == null) {
    return '--';
  }
  final prefix = value > 0 ? '+' : '';
  return '$prefix${value.toStringAsFixed(2)}%';
}

String _shareChangeText(EtfTopicSignal signal) {
  final pct = signal.shareChangePct5d;
  final value = signal.shareChangeValueYuan5d;
  if (pct == null && value == null) {
    return etfTopicCoverageStatusLabel(signal.coverageStatus);
  }
  final pctText = pct == null ? '--' : _percentText(pct);
  final valueText = value == null
      ? ''
      : ' / ${_moneyAmountText(value, signed: true)}';
  return '$pctText$valueText';
}

String _shareChangePctText(EtfTopicSignal signal) {
  final pct = signal.shareChangePct5d;
  if (pct == null) {
    return etfTopicCoverageStatusLabel(signal.coverageStatus);
  }
  return _percentText(pct);
}

String _shareChangeValueText(EtfTopicSignal signal) {
  final value = signal.shareChangeValueYuan5d;
  if (value == null) {
    return etfTopicCoverageStatusLabel(signal.coverageStatus);
  }
  return _moneyAmountText(value, signed: true);
}

String _nullablePercentText(double? value) {
  if (value == null) {
    return '--';
  }
  return '${(value * 100).toStringAsFixed(0)}%';
}

// ignore: unused_element
class _EtfFlowSearchField extends StatelessWidget {
  const _EtfFlowSearchField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        hintText: '搜索主题、指数、ETF名称或代码',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: controller.text.trim().isEmpty
            ? null
            : IconButton(
                onPressed: controller.clear,
                icon: const Icon(Icons.close_rounded),
              ),
      ),
    );
  }
}

// ignore: unused_element
class _EtfThemeSignalDetailPanel extends StatelessWidget {
  const _EtfThemeSignalDetailPanel({
    required this.summary,
    required this.selectedMode,
    required this.selectedRow,
    required this.selectedColumn,
    required this.query,
    required this.showAllThemes,
    required this.onToggleShowAll,
  });

  final EtfFlowSnapshotSummary summary;
  final EtfFlowMode selectedMode;
  final EtfThemeFlowRow selectedRow;
  final EtfThemeMatrixColumn selectedColumn;
  final String query;
  final bool showAllThemes;
  final VoidCallback onToggleShowAll;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final normalizedQuery = query.trim().toLowerCase();
    final allSignals = summary
        .themeSignalsForCell(selectedMode, selectedRow, selectedColumn)
        .where((signal) {
          if (normalizedQuery.isEmpty) {
            return true;
          }
          final representativeMatch = signal.representativeEtfs.any(
            (item) =>
                item.name.toLowerCase().contains(normalizedQuery) ||
                item.code.toLowerCase().contains(normalizedQuery),
          );
          return signal.themeName.toLowerCase().contains(normalizedQuery) ||
              signal.indexName.toLowerCase().contains(normalizedQuery) ||
              signal.indexCode.toLowerCase().contains(normalizedQuery) ||
              representativeMatch;
        })
        .toList();
    final visibleSignals = showAllThemes
        ? allSignals
        : allSignals.take(12).toList();
    final color = _etfTrendRowColor(selectedRow);
    return _AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${etfThemeFlowRowLabel(selectedRow, selectedMode)} · ${etfThemeMatrixColumnLabel(selectedColumn)}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${etfFlowModeLabel(selectedMode)}；${etfThemeMatrixColumnDescription(selectedColumn)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.textTertiary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              _Badge(
                text: '${allSignals.length}个主题',
                background: color.withValues(alpha: 0.12),
                foreground: color,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (visibleSignals.isEmpty)
            Text('当前格子暂无主题信号。', style: TextStyle(color: palette.textTertiary))
          else
            Column(
              children: visibleSignals
                  .map(
                    (signal) => _EtfThemeSignalTile(
                      signal: signal,
                      selectedMode: selectedMode,
                    ),
                  )
                  .toList(),
            ),
          if (allSignals.length > 12) ...<Widget>[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.center,
              child: TextButton.icon(
                onPressed: onToggleShowAll,
                icon: Icon(
                  showAllThemes
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                ),
                label: Text(showAllThemes ? '收起' : '展开更多'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EtfFlowItemTile extends StatelessWidget {
  const _EtfFlowItemTile({required this.item});

  final EtfFlowItem item;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final flowColor = _changeColorFor(context, item.intradayMainNetFlow);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        _Badge(
                          text: item.code,
                          background: palette.surfaceAlt,
                          foreground: palette.textSecondary,
                        ),
                        _Badge(
                          text: item.themeName,
                          background: palette.selectedSurface,
                          foreground: palette.accentStrong,
                        ),
                        if (item.indexName.trim().isNotEmpty)
                          _Badge(
                            text: item.indexName,
                            background: palette.surfaceAlt,
                            foreground: palette.textTertiary,
                          ),
                        _Badge(
                          text: '方向内第${item.themeRank}',
                          background: palette.surfaceAlt,
                          foreground: palette.textTertiary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: '查看行情',
                onPressed: () => _openSource(context, item.quoteUrl),
                icon: const Icon(Icons.open_in_new_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _EtfMiniMetric(
                label: '涨跌幅',
                value: _signedPercent(item.changePct),
                color: _changeColorFor(context, item.changePct),
              ),
              _EtfMiniMetric(
                label: '成交额',
                value: _moneyAmountText(item.turnoverAmount),
              ),
              _EtfMiniMetric(
                label: '当前价',
                value: item.price == null
                    ? '--'
                    : item.price!.toStringAsFixed(3),
              ),
              _EtfMiniMetric(
                label: '主力净流',
                value: _moneyAmountText(item.intradayMainNetFlow, signed: true),
                color: flowColor,
              ),
              _EtfMiniMetric(
                label: '净流/成交',
                value:
                    '${((item.netFlowTurnoverRatio ?? 0) * 100).toStringAsFixed(2)}%',
                color: flowColor,
              ),
              _EtfMiniMetric(
                label: '披露净申赎',
                value: item.shareFlowDisclosure?.netPurchaseSharesYi == null
                    ? '--'
                    : '${item.shareFlowDisclosure!.netPurchaseSharesYi!.toStringAsFixed(2)}亿份',
                color: _changeColorFor(
                  context,
                  item.shareFlowDisclosure?.netPurchaseSharesYi,
                ),
              ),
              _EtfMiniMetric(
                label: '估算份额变动',
                value: item.estimatedShareChange == null
                    ? '--'
                    : '${(item.estimatedShareChange! / 100000000).toStringAsFixed(2)}亿份',
                color: _changeColorFor(context, item.estimatedShareChange),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.evidence,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textTertiary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _EtfMiniMetric extends StatelessWidget {
  const _EtfMiniMetric({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 96),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: color ?? palette.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

// ignore: unused_element
class _EtfDigestPanel extends StatelessWidget {
  const _EtfDigestPanel({required this.summary, required this.aiState});

  final EtfFlowSnapshotSummary summary;
  final EtfFlowAiDigestState aiState;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final digest = summary.digest;
    final stateColor = _etfAiStateColor(context, aiState.status);
    return _AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  digest.headline,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              _Badge(
                text: etfFlowAiDigestStatusLabel(aiState.status),
                background: stateColor.withValues(alpha: 0.12),
                foreground: stateColor,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            digest.summary,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(height: 1.6),
          ),
          if (aiState.message.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              aiState.message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
            ),
          ],
          if (digest.bullets.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            ...digest.bullets.map((text) => _EtfDigestLine(text: text)),
          ],
          if (digest.opportunities.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              '观察顺序',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: palette.textTertiary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            ...digest.opportunities.map((text) => _EtfDigestLine(text: text)),
          ],
          if (digest.risks.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              '风险过滤',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: palette.textTertiary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            ...digest.risks.map((text) => _EtfDigestLine(text: text)),
          ],
          if (digest.suggestedAction.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            _InlineMessage(
              color: palette.selectedSurface,
              icon: Icons.rule_rounded,
              foregroundColor: palette.accentStrong,
              text: digest.suggestedAction,
            ),
          ],
        ],
      ),
    );
  }
}

class _EtfDigestLine extends StatelessWidget {
  const _EtfDigestLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: palette.accentStrong,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

Color _etfAiStateColor(BuildContext context, EtfFlowAiDigestStatus status) {
  final palette = _paletteOf(context);
  switch (status) {
    case EtfFlowAiDigestStatus.success:
      return palette.successText;
    case EtfFlowAiDigestStatus.generating:
      return palette.accentStrong;
    case EtfFlowAiDigestStatus.failed:
      return palette.warningText;
    case EtfFlowAiDigestStatus.notConfigured:
      return palette.textTertiary;
  }
}

enum _MainlineSignalTone { positive, calm, warning, danger }

class _MainlineControlBar extends StatelessWidget {
  const _MainlineControlBar({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final selectedCode = controller.mainlineSelectedFundCode;
    TrackedFund? selectedFund;
    for (final fund in controller.trackedFunds) {
      if (fund.code == selectedCode) {
        selectedFund = fund;
        break;
      }
    }
    Widget buildFundSelect() {
      return _GlassSelect<String>(
        selectedValue: selectedCode ?? '',
        menuWidth: 280,
        menuKey: const ValueKey('mainlineFundSelectorMenu'),
        items: controller.trackedFunds
            .map(
              (fund) => _GlassSelectionItem<String>(
                value: fund.code,
                label: '${fund.name} · ${fund.code}',
              ),
            )
            .toList(),
        onSelected: controller.selectMainlineFund,
        triggerBuilder: (context, selectedItem, menuOpen, toggleMenu) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: toggleMenu,
            child: _MetaPill(
              icon: menuOpen
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.route_rounded,
              text: selectedFund == null
                  ? '选择主线基金'
                  : '${selectedFund.name} · ${selectedFund.code}',
              foreground: palette.textSecondary,
              background: palette.surfaceAlt,
            ),
          );
        },
      );
    }

    final refreshButton = _RoundActionButton(
      icon: controller.isRefreshingMainline
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.refresh_rounded),
      onTap: controller.isRefreshingMainline
          ? null
          : controller.refreshMainlineFund,
      size: 44,
    );
    return _AppPanel(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 640;
          if (compact) {
            return Row(
              children: <Widget>[
                Expanded(child: buildFundSelect()),
                const SizedBox(width: 8),
                refreshButton,
              ],
            );
          }
          return Row(
            children: <Widget>[
              Expanded(child: buildFundSelect()),
              const SizedBox(width: 8),
              refreshButton,
            ],
          );
        },
      ),
    );
  }
}

class _MainlineEmptyPanel extends StatelessWidget {
  const _MainlineEmptyPanel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return _AppPanel(
      padding: const EdgeInsets.all(14),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: palette.textTertiary,
          height: 1.55,
        ),
      ),
    );
  }
}

class _MainlineFundPage extends StatefulWidget {
  const _MainlineFundPage({
    required this.controller,
    required this.onNavigateToFunds,
  });

  final AppController controller;
  final VoidCallback onNavigateToFunds;

  @override
  State<_MainlineFundPage> createState() => _MainlineFundPageState();
}

class _MainlineFundPageState extends State<_MainlineFundPage> {
  String? _selectedStrategyName;

  @override
  void didUpdateWidget(covariant _MainlineFundPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final currentCode = widget.controller.mainlineSignalSnapshot?.code;
    final oldCode = oldWidget.controller.mainlineSignalSnapshot?.code;
    if (currentCode != oldCode) {
      _selectedStrategyName = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final snapshot = controller.mainlineSignalSnapshot;
    final palette = _paletteOf(context);
    if (controller.trackedFunds.isEmpty) {
      return _EmptyState(
        icon: Icons.route_rounded,
        title: '还没有跟踪基金',
        subtitle: '先在基金页添加跟踪基金，主线基金会从这些基金里生成本地规则信号和回测。',
        actionLabel: '去添加基金',
        onAction: widget.onNavigateToFunds,
      );
    }
    if (snapshot == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _MainlineControlBar(controller: controller),
          const SizedBox(height: 18),
          _InlineMessage(
            color: palette.surfaceAlt,
            icon: Icons.info_outline_rounded,
            foregroundColor: palette.textSecondary,
            text: '当前跟踪基金还没有可用快照。点击刷新后会拉取净值历史，并生成主线信号。',
          ),
        ],
      );
    }
    final signals = snapshot.signalCards.map(_mainlineSignalFromCard).toList();
    final strategies = snapshot.backtests
        .map(_mainlineStrategyFromSummary)
        .toList();
    final selectedStrategyName =
        _selectedStrategyName ??
        (strategies.isNotEmpty ? strategies.first.name : null);
    final displayedRecords = selectedStrategyName == null
        ? snapshot.trades
        : snapshot.trades
              .where((record) => record.strategyName == selectedStrategyName)
              .toList();
    final trades = displayedRecords.map(_mainlineTradeFromRecord).toList();
    final candidates = controller.mainlineCandidates
        .map(
          (candidate) => _mainlineCandidateFromModel(
            candidate,
            swarmAnalysis: controller.mainlineSwarmAnalyses[candidate.code],
          ),
        )
        .toList();
    final swarmAnalysis = controller.mainlineSwarmAnalysis;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _MainlineControlBar(controller: controller),
        const SizedBox(height: 18),
        _MainlineHeroPanel(
          snapshot: snapshot,
          interpretation: controller.mainlineAiInterpretation,
        ),
        if (controller.mainlineError != null) ...<Widget>[
          const SizedBox(height: 18),
          _InlineMessage(
            color: palette.warningBg,
            icon: Icons.info_outline_rounded,
            foregroundColor: palette.warningText,
            text: controller.mainlineError!,
          ),
        ],
        if (swarmAnalysis != null) ...<Widget>[
          const SizedBox(height: 18),
          const _SectionLabel('多因子蜂群分析'),
          _MainlineSwarmAnalysisPanel(
            controller: controller,
            analysis: swarmAnalysis,
            isGenerating: controller.isGeneratingMainlineSwarm,
            error: controller.mainlineSwarmError,
            onRefresh: controller.apiSettings.isReady
                ? controller.refreshMainlineSwarmAnalysis
                : null,
          ),
        ],
        if (snapshot.capability != MainlineDataCapability.full) ...<Widget>[
          const SizedBox(height: 18),
          _InlineMessage(
            color: palette.surfaceAlt,
            icon: Icons.data_thresholding_rounded,
            foregroundColor: palette.textSecondary,
            text:
                '${mainlineDataCapabilityLabel(snapshot.capability)}：当前有 ${snapshot.navPointCount} 个净值点，完整信号和候选排行需要至少 250 个点。',
          ),
        ],
        if (signals.isNotEmpty) ...<Widget>[
          const SizedBox(height: 18),
          const _SectionLabel('信号雷达'),
          _MainlineSignalGrid(
            signals: signals,
            help: const _MainlineInlineHelpSection(
              title: '信号解释',
              children: <_MainlineHelpItem>[
                _MainlineHelpItem('主线基因', '看这只基金自身趋势是不是够顺，不代表全市场排名。'),
                _MainlineHelpItem('价格信号', '看当前位置是偏便宜、偏正常，还是已经偏热。'),
                _MainlineHelpItem('动量信号', '看最近 20/60 个净值点有没有持续变强。'),
                _MainlineHelpItem('波动信号', '看最近震荡大不大，波动越大越容易拿不住。'),
                _MainlineHelpItem('技术信号', '看短期均线和中期均线的位置关系，辅助判断趋势。'),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        const _SectionLabel('净值与主线因子'),
        _MainlineTrendPanel(
          snapshot: snapshot,
          trades: displayedRecords,
          help: const _MainlineInlineHelpSection(
            title: '参数解释',
            children: <_MainlineHelpItem>[
              _MainlineHelpItem('基金净值', '可以理解成基金价格，线往上就是净值变高。'),
              _MainlineHelpItem('主线因子', '规则算出来的趋势强弱，越高代表越像在走主线。'),
              _MainlineHelpItem('分位', '看现在净值在近 250 个点里算高还是低。'),
              _MainlineHelpItem('MA20 / MA60', '短期平均线和中期平均线，用来观察趋势有没有走弱。'),
              _MainlineHelpItem('回撤', '从阶段高点跌下来多少，数字越大说明前面跌得越狠。'),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const _SectionLabel('策略表现'),
        strategies.isEmpty
            ? _MainlineEmptyPanel(text: '完整回测需要至少 250 个净值点。')
            : _MainlineStrategyPanel(
                strategies: strategies,
                selectedStrategyName: selectedStrategyName,
                onSelected: (strategy) {
                  setState(() => _selectedStrategyName = strategy.name);
                },
              ),
        const SizedBox(height: 18),
        const _SectionLabel('模拟交易明细'),
        trades.isEmpty
            ? _MainlineEmptyPanel(text: '暂无可展示的回测交易。')
            : _MainlineTradePanel(
                title: selectedStrategyName ?? '全部策略',
                trades: trades,
              ),
        const SizedBox(height: 18),
        const _SectionLabel('已跟踪基金信号排行'),
        candidates.isEmpty
            ? _MainlineEmptyPanel(text: '当前没有达到完整样本门槛的跟踪基金。')
            : _MainlineCandidatePanel(candidates: candidates),
        const SizedBox(height: 18),
        const _SectionLabel('AI 解读'),
        _MainlineAiInterpretationPanel(
          snapshot: snapshot,
          interpretation: controller.mainlineAiInterpretation,
          aiState: controller.mainlineAiInterpretationState,
          onRefresh: controller.refreshMainlineAiInterpretation,
          canRefresh:
              controller.apiSettings.isReady &&
              !controller.mainlineAiInterpretationState.isGenerating,
        ),
      ],
    );
  }
}

class _MainlineHeroPanel extends StatelessWidget {
  const _MainlineHeroPanel({required this.snapshot, this.interpretation});

  final MainlineFundSignalSnapshot snapshot;
  final MainlineAiInterpretation? interpretation;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final tone = _mainlineToneFromString(
      _mainlineToneForMarketState(snapshot.marketState),
    );
    final toneColor = _mainlineToneColor(context, tone);
    final contextSummary = snapshot.marketContext.summary.trim();
    final ruleDetail = contextSummary.isEmpty
        ? snapshot.rationale
        : '${snapshot.rationale}\n市场语境：$contextSummary';
    return _AppPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: palette.selectedSurface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.route_rounded, color: palette.accentStrong),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      snapshot.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        _Badge(
                          text: snapshot.code,
                          background: palette.surfaceAlt,
                          foreground: palette.textSecondary,
                        ),
                        _Badge(
                          text: snapshot.fundType.trim().isEmpty
                              ? '基金'
                              : snapshot.fundType,
                          background: palette.selectedSurface,
                          foreground: palette.accentStrong,
                        ),
                        _Badge(
                          text: mainlineDataCapabilityLabel(
                            snapshot.capability,
                          ),
                          background:
                              snapshot.capability == MainlineDataCapability.full
                              ? palette.successBg
                              : palette.warningBg,
                          foreground:
                              snapshot.capability == MainlineDataCapability.full
                              ? palette.successText
                              : palette.warningText,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Badge(
                text: '${mainlineMarketStateLabel(snapshot.marketState)}信号',
                background: toneColor.withValues(alpha: 0.12),
                foreground: toneColor,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.selectedSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border(left: BorderSide(color: palette.accent, width: 4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '当前判断：${interpretation?.conclusion ?? snapshot.conclusion}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: palette.accentStrong,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  interpretation == null
                      ? ruleDetail
                      : 'AI 优先解读：${interpretation!.summary}\n规则原结论：${snapshot.conclusion}。$ruleDetail',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.accentStrong,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _Badge(
                      text:
                          '净值 ${snapshot.marketContext.fundSnapshotDateLabel.isEmpty ? snapshot.latestNavDate ?? '未知' : snapshot.marketContext.fundSnapshotDateLabel}',
                      background: palette.surface,
                      foreground: palette.accentStrong,
                    ),
                    _Badge(
                      text:
                          '板块 ${snapshot.marketContext.marketSnapshotDateLabel.isEmpty ? '未刷新' : snapshot.marketContext.marketSnapshotDateLabel}',
                      background: snapshot.marketContext.marketStale
                          ? palette.warningBg
                          : palette.surface,
                      foreground: snapshot.marketContext.marketStale
                          ? palette.warningText
                          : palette.accentStrong,
                    ),
                    if (snapshot.marketContext.holdingSyncLabel.isNotEmpty)
                      _Badge(
                        text: '持仓同步 ${snapshot.marketContext.holdingSyncLabel}',
                        background: palette.surface,
                        foreground: palette.textSecondary,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _MainlineMetricStrip(snapshot: snapshot),
        ],
      ),
    );
  }
}

class _MainlineMetricStrip extends StatelessWidget {
  const _MainlineMetricStrip({required this.snapshot});

  final MainlineFundSignalSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        final completedTrades = snapshot.trades.where((trade) => !trade.open);
        final winCount = completedTrades
            .where((trade) => trade.returnPct > 0)
            .length;
        final winRate = completedTrades.isEmpty
            ? null
            : winCount * 100 / completedTrades.length;
        final metrics = <_MainlineMetric>[
          _MainlineMetric(
            '最新涨跌',
            _signedPercent(snapshot.latestChangePct),
            snapshot.latestNavDate ?? '最新净值',
            valueColor: _mainlineChangeColor(context, snapshot.latestChangePct),
          ),
          _MainlineMetric(
            '信号胜率',
            winRate == null ? '--' : '${winRate.toStringAsFixed(0)}%',
            snapshot.capability == MainlineDataCapability.full
                ? '规则回测'
                : '样本不足',
          ),
          _MainlineMetric('有效信号', '${snapshot.trades.length}次', '买入/止盈合计'),
          _MainlineMetric('风险状态', snapshot.riskLabel, '规则引擎'),
        ];
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: metrics.map((metric) {
            final width = compact
                ? (constraints.maxWidth - 8) / 2
                : (constraints.maxWidth - 24) / 4;
            return SizedBox(width: width, child: _MainlineMetricTile(metric));
          }).toList(),
        );
      },
    );
  }
}

class _MainlineMetricTile extends StatelessWidget {
  const _MainlineMetricTile(this.metric);

  final _MainlineMetric metric;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final valueColor =
        metric.valueColor ??
        (metric.value.startsWith('-')
            ? palette.dangerText
            : metric.value.contains('%')
            ? palette.successText
            : palette.textPrimary);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            metric.label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
          const SizedBox(height: 4),
          Text(
            metric.value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            metric.hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _MainlineSignalGrid extends StatelessWidget {
  const _MainlineSignalGrid({required this.signals, required this.help});

  final List<_MainlineSignal> signals;
  final _MainlineInlineHelpSection help;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          for (var index = 0; index < signals.length; index += 1) ...<Widget>[
            if (index > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: palette.divider.withValues(alpha: 0.9),
                ),
              ),
            _MainlineSignalCard(signals[index]),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Divider(
              height: 1,
              thickness: 1,
              color: palette.divider.withValues(alpha: 0.9),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            child: help,
          ),
        ],
      ),
    );
  }
}

class _MainlineSignalCard extends StatelessWidget {
  const _MainlineSignalCard(this.signal);

  final _MainlineSignal signal;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final color = _mainlineSignalColor(context, signal);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(signal.icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  signal.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textPrimary,
                    fontSize: 14.5,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  signal.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                    fontSize: 13,
                    height: 1.24,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 104),
            child: Text(
              signal.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: color,
                fontSize: 14.5,
                height: 1.12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 7),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ],
      ),
    );
  }
}

class _MainlineSwarmAnalysisPanel extends StatelessWidget {
  const _MainlineSwarmAnalysisPanel({
    required this.controller,
    required this.analysis,
    required this.isGenerating,
    required this.error,
    required this.onRefresh,
  });

  final AppController controller;
  final MainlineSwarmAnalysis analysis;
  final bool isGenerating;
  final String? error;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final tone = _mainlineToneForConclusion(analysis.conclusion);
    final toneColor = _mainlineToneColor(context, tone);
    return _AppPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: toneColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.hive_rounded, color: toneColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          '蜂群结论：${analysis.conclusion}',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: toneColor,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                        _Badge(
                          text: mainlineSwarmModeLabel(analysis.mode),
                          background: palette.surfaceAlt,
                          foreground: palette.textSecondary,
                        ),
                        _Badge(
                          text:
                              '置信 ${(analysis.confidence * 100).toStringAsFixed(0)}%',
                          background: palette.selectedSurface,
                          foreground: palette.accentStrong,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      analysis.actionBias,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: palette.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              if (onRefresh != null) ...<Widget>[
                const SizedBox(width: 8),
                _RoundActionButton(
                  icon: isGenerating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_rounded),
                  onTap: isGenerating ? null : onRefresh,
                  size: 42,
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          _MainlineSwarmModePanel(controller: controller),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 720;
              final radar = _MainlineSwarmRadarChart(analysis: analysis);
              final card = _MainlineSwarmActionCard(analysis: analysis);
              if (compact) {
                return Column(
                  children: <Widget>[radar, const SizedBox(height: 12), card],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(width: 280, child: radar),
                  const SizedBox(width: 14),
                  Expanded(child: card),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          if (analysis.deepAnalysis.isNotEmpty) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: palette.border.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '深度分析',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: palette.accentStrong,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    analysis.deepAnalysis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (analysis.factorInteraction.isNotEmpty) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                borderRadius: BorderRadius.circular(8),
                border: Border(
                  left: BorderSide(color: palette.accentStrong, width: 4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '因子交互分析',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: palette.accentStrong,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    analysis.factorInteraction,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          _MainlineSwarmFactorSummary(analysis: analysis),
          if (analysis.votes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            _MainlineSwarmVoteSummary(votes: analysis.votes),
          ],
          if (error != null) ...<Widget>[
            const SizedBox(height: 12),
            _InlineMessage(
              color: palette.warningBg,
              icon: Icons.info_outline_rounded,
              foregroundColor: palette.warningText,
              text: error!,
            ),
          ],
        ],
      ),
    );
  }
}

class _MainlineSwarmModePanel extends StatelessWidget {
  const _MainlineSwarmModePanel({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final selectedMode = controller.mainlineSwarmMode;
    final selectedTone = selectedMode == MainlineSwarmMode.weightOptimization
        ? _MainlineSignalTone.positive
        : selectedMode == MainlineSwarmMode.hybrid
        ? _MainlineSignalTone.calm
        : _MainlineSignalTone.warning;
    final selectedColor = _mainlineToneColor(context, selectedTone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _MainlineSwarmModeSummary(mode: selectedMode, color: selectedColor),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: mainlineSwarmModeOrder.map((mode) {
              final active = mode == selectedMode;
              return _MainlineSwarmModeChip(
                mode: mode,
                active: active,
                onTap: () => unawaited(controller.setMainlineSwarmMode(mode)),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _MainlineSwarmModeSummary extends StatelessWidget {
  const _MainlineSwarmModeSummary({required this.mode, required this.color});

  final MainlineSwarmMode mode;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              _mainlineSwarmModeVerdict(mode),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 6),
            _Badge(
              text: mode == MainlineSwarmMode.weightOptimization
                  ? '默认推荐'
                  : '辅助参考',
              background: color.withValues(alpha: 0.12),
              foreground: color,
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          mainlineSwarmModeDescription(mode),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: palette.textSecondary,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

class _MainlineSwarmModeChip extends StatelessWidget {
  const _MainlineSwarmModeChip({
    required this.mode,
    required this.active,
    required this.onTap,
  });

  final MainlineSwarmMode mode;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final color = active ? palette.accentStrong : palette.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: active ? palette.selectedSurface : palette.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? palette.accent.withValues(alpha: 0.35)
                : palette.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(_mainlineSwarmModeIcon(mode), size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              mainlineSwarmModeLabel(mode),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _mainlineSwarmModeIcon(MainlineSwarmMode mode) {
  switch (mode) {
    case MainlineSwarmMode.weightOptimization:
      return Icons.trending_up_rounded;
    case MainlineSwarmMode.agentVoting:
      return Icons.groups_2_rounded;
    case MainlineSwarmMode.hybrid:
      return Icons.join_inner_rounded;
  }
}

String _mainlineSwarmModeVerdict(MainlineSwarmMode mode) {
  switch (mode) {
    case MainlineSwarmMode.weightOptimization:
      return '首选：稳定、可回测';
    case MainlineSwarmMode.agentVoting:
      return '更像风控会诊';
    case MainlineSwarmMode.hybrid:
      return '折中但更保守';
  }
}

class _MainlineSwarmActionCard extends StatelessWidget {
  const _MainlineSwarmActionCard({required this.analysis});

  final MainlineSwarmAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final toneColor = _mainlineToneColor(
      context,
      _mainlineToneForConclusion(analysis.conclusion),
    );
    final rows = <_MainlineSwarmActionRow>[
      _MainlineSwarmActionRow('总分', analysis.totalScore.toStringAsFixed(0)),
      _MainlineSwarmActionRow('仓位倾向', analysis.positionBias),
      _MainlineSwarmActionRow('触发条件', analysis.triggerCondition),
      _MainlineSwarmActionRow('最大风险', analysis.maxRisk),
      _MainlineSwarmActionRow('证据链', analysis.evidenceChain),
      if (analysis.trendJudgment.isNotEmpty)
        _MainlineSwarmActionRow('趋势判断', analysis.trendJudgment),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: toneColor, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: rows.map((row) {
          final isScore = row.label == '总分';
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: 72,
                  child: Text(
                    row.label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textTertiary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    row.value,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: isScore ? toneColor : palette.textSecondary,
                      fontWeight: isScore ? FontWeight.w900 : FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _MainlineSwarmActionRow {
  const _MainlineSwarmActionRow(this.label, this.value);

  final String label;
  final String value;
}

class _MainlineSwarmRadarChart extends StatelessWidget {
  const _MainlineSwarmRadarChart({required this.analysis});

  final MainlineSwarmAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border.withValues(alpha: 0.45)),
      ),
      child: AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(
          key: const ValueKey('mainlineSwarmRadarChart'),
          painter: _MainlineSwarmRadarPainter(
            factors: analysis.factors,
            lineColor: _mainlineToneColor(
              context,
              _mainlineToneForConclusion(analysis.conclusion),
            ),
            gridColor: palette.border,
            textColor: palette.textSecondary,
            mutedTextColor: palette.textTertiary,
            fillColor: _mainlineToneColor(
              context,
              _mainlineToneForConclusion(analysis.conclusion),
            ).withValues(alpha: 0.18),
          ),
        ),
      ),
    );
  }
}

class _MainlineSwarmRadarPainter extends CustomPainter {
  _MainlineSwarmRadarPainter({
    required this.factors,
    required this.lineColor,
    required this.fillColor,
    required this.gridColor,
    required this.textColor,
    required this.mutedTextColor,
  });

  final List<MainlineFactorScore> factors;
  final Color lineColor;
  final Color fillColor;
  final Color gridColor;
  final Color textColor;
  final Color mutedTextColor;

  @override
  void paint(Canvas canvas, Size size) {
    final ordered = mainlineFactorAxisOrder.map((axis) {
      return factors.firstWhere(
        (factor) => factor.axis == axis,
        orElse: () => MainlineFactorScore(axis: axis, score: 0, weight: 0),
      );
    }).toList();
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.34;
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var level = 1; level <= 4; level += 1) {
      final path = Path();
      final levelRadius = radius * level / 4;
      for (var i = 0; i < ordered.length; i += 1) {
        final point = _radarPoint(center, levelRadius, i, ordered.length);
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }
    for (var i = 0; i < ordered.length; i += 1) {
      final point = _radarPoint(center, radius, i, ordered.length);
      canvas.drawLine(center, point, gridPaint);
    }
    final fillPath = Path();
    for (var i = 0; i < ordered.length; i += 1) {
      final scoreRadius = radius * (ordered[i].score.clamp(0, 100) / 100);
      final point = _radarPoint(center, scoreRadius, i, ordered.length);
      if (i == 0) {
        fillPath.moveTo(point.dx, point.dy);
      } else {
        fillPath.lineTo(point.dx, point.dy);
      }
    }
    fillPath.close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      fillPath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (var i = 0; i < ordered.length; i += 1) {
      final labelPoint = _radarPoint(center, radius + 26, i, ordered.length);
      _drawRadarLabel(canvas, labelPoint, ordered[i], size);
    }
  }

  Offset _radarPoint(Offset center, double radius, int index, int total) {
    final angle = -math.pi / 2 + math.pi * 2 * index / total;
    return Offset(
      center.dx + math.cos(angle) * radius,
      center.dy + math.sin(angle) * radius,
    );
  }

  void _drawRadarLabel(
    Canvas canvas,
    Offset anchor,
    MainlineFactorScore factor,
    Size size,
  ) {
    final label = '${factor.label}\n${factor.score.toStringAsFixed(0)}';
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          height: 1.15,
          fontWeight: FontWeight.w700,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 2,
    )..layout(maxWidth: 62);
    final dx = (anchor.dx - painter.width / 2).clamp(
      0.0,
      size.width - painter.width,
    );
    final dy = (anchor.dy - painter.height / 2).clamp(
      0.0,
      size.height - painter.height,
    );
    painter.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(covariant _MainlineSwarmRadarPainter oldDelegate) {
    return oldDelegate.factors != factors ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.textColor != textColor;
  }
}

class _MainlineSwarmFactorSummary extends StatelessWidget {
  const _MainlineSwarmFactorSummary({required this.analysis});

  final MainlineSwarmAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760
            ? 3
            : constraints.maxWidth >= 520
            ? 2
            : 1;
        final width = columns == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - (columns - 1) * 8) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: analysis.factors.map((factor) {
            final color = _mainlineFactorColor(context, factor.score);
            return SizedBox(
              width: width,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: palette.border.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            factor.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: palette.textTertiary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        Text(
                          factor.score.toStringAsFixed(0),
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: color,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: factor.score.clamp(0, 100) / 100,
                        minHeight: 5,
                        backgroundColor: palette.border.withValues(alpha: 0.3),
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '权重 ${(factor.weight * 100).toStringAsFixed(0)}% · ${factor.evidence}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _MainlineSwarmVoteSummary extends StatelessWidget {
  const _MainlineSwarmVoteSummary({required this.votes});

  final List<MainlineAgentVote> votes;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '蜂群投票',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          ...votes.take(7).map((vote) {
            final color = _mainlineToneColor(
              context,
              _mainlineToneForConclusion(vote.stance),
            );
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _Badge(
                    text: vote.stance,
                    background: color.withValues(alpha: 0.12),
                    foreground: color,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${vote.role}：${vote.reason}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    vote.score.toStringAsFixed(0),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _MainlineInlineHelpSection extends StatefulWidget {
  const _MainlineInlineHelpSection({
    required this.title,
    required this.children,
  });

  final String title;
  final List<_MainlineHelpItem> children;

  @override
  State<_MainlineInlineHelpSection> createState() =>
      _MainlineInlineHelpSectionState();
}

class _MainlineInlineHelpSectionState
    extends State<_MainlineInlineHelpSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: EdgeInsets.zero,
              child: Row(
                children: <Widget>[
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: palette.accentStrong.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Icon(
                      Icons.info_outline_rounded,
                      color: palette.accentStrong,
                      size: 15,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: palette.textPrimary,
                        fontSize: 14,
                        height: 1.16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_right_rounded,
                    color: palette.textTertiary,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_expanded) ...<Widget>[
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 520 ? 2 : 1;
              final width = columns == 1
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: widget.children
                    .map(
                      (item) => SizedBox(
                        width: width,
                        child: _MainlineHelpTile(item: item),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _EtfThemeSignalTile extends StatelessWidget {
  const _EtfThemeSignalTile({required this.signal, required this.selectedMode});

  final EtfThemeSignal signal;
  final EtfFlowMode selectedMode;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final flowColor = selectedMode == EtfFlowMode.shareFlow
        ? _changeColorFor(context, signal.shareFlowScore)
        : _changeColorFor(context, signal.intradayMainNetFlow);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      signal.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        _Badge(
                          text: etfThemeFlowRowLabel(
                            signal.rowBucket,
                            signal.flowMode,
                          ),
                          background: _etfTrendRowColor(
                            signal.rowBucket,
                          ).withValues(alpha: 0.12),
                          foreground: _etfTrendRowColor(signal.rowBucket),
                        ),
                        _Badge(
                          text: etfThemeMatrixColumnLabel(signal.columnBucket),
                          background: _etfTrendColumnColor(
                            signal.columnBucket,
                          ).withValues(alpha: 0.12),
                          foreground: _etfTrendColumnColor(signal.columnBucket),
                        ),
                        _Badge(
                          text:
                              '置信${(signal.confidence * 100).toStringAsFixed(0)}%',
                          background: palette.surfaceAlt,
                          foreground: palette.textSecondary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _EtfMiniMetric(
                label: selectedMode == EtfFlowMode.shareFlow ? '份额分数' : '盘中分数',
                value: selectedMode == EtfFlowMode.shareFlow
                    ? signal.shareFlowScore.toStringAsFixed(2)
                    : signal.intradayFlowScore.toStringAsFixed(2),
                color: flowColor,
              ),
              _EtfMiniMetric(
                label: '估值分位',
                value: _nullablePercentText(signal.valuationPercentile),
              ),
              _EtfMiniMetric(
                label: '热度',
                value: _nullablePercentText(signal.heatPercentile),
              ),
              _EtfMiniMetric(
                label: '盘中净流',
                value: _moneyAmountText(
                  signal.intradayMainNetFlow,
                  signed: true,
                ),
                color: _changeColorFor(context, signal.intradayMainNetFlow),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...signal.evidenceLines.take(4).map((line) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                line,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.textTertiary,
                  height: 1.45,
                ),
              ),
            );
          }),
          const SizedBox(height: 8),
          Column(
            children: signal.representativeEtfs
                .map((item) => _EtfFlowItemTile(item: item))
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _MainlineHelpTile extends StatelessWidget {
  const _MainlineHelpTile({required this.item});

  final _MainlineHelpItem item;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            item.label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textSecondary,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.description,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textTertiary,
              height: 1.32,
            ),
          ),
        ],
      ),
    );
  }
}

class _MainlineTrendPanel extends StatelessWidget {
  const _MainlineTrendPanel({
    required this.snapshot,
    required this.trades,
    required this.help,
  });

  final MainlineFundSignalSnapshot snapshot;
  final List<MainlineTradeRecord> trades;
  final _MainlineInlineHelpSection help;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return _AppPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '波段信号图',
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
                ),
              ),
              Wrap(
                spacing: 6,
                children: <Widget>[
                  _MainlineLegendDot(
                    color: palette.accentStrong,
                    label: '基金净值',
                  ),
                  const _MainlineLegendDot(
                    color: Color(0xFFF59E0B),
                    label: '主线因子',
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 230,
            width: double.infinity,
            child: CustomPaint(
              painter: _MainlineTrendPainter(
                palette,
                points: snapshot.chartPoints,
                trades: trades,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _Badge(
                text: '分位 ${_compactMetricPercent(snapshot.percentile250)}',
                background: palette.successBg,
                foreground: palette.successText,
              ),
              _Badge(
                text: 'MA20 ${_decimalText(snapshot.ma20)}',
                background: palette.selectedSurface,
                foreground: palette.accentStrong,
              ),
              _Badge(
                text: 'MA60 ${_decimalText(snapshot.ma60)}',
                background: palette.warningBg,
                foreground: palette.warningText,
              ),
              _Badge(
                text: '回撤 ${_compactMetricPercent(snapshot.drawdown120)}',
                background: palette.dangerBg,
                foreground: palette.dangerText,
              ),
            ],
          ),
          const SizedBox(height: 10),
          help,
        ],
      ),
    );
  }
}

class _MainlineLegendDot extends StatelessWidget {
  const _MainlineLegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: _paletteOf(context).textTertiary,
          ),
        ),
      ],
    );
  }
}

class _MainlineTrendPainter extends CustomPainter {
  _MainlineTrendPainter(
    this.palette, {
    required this.points,
    required this.trades,
  });

  static const int _maxSignalMarkerTrades = 18;
  static const double _thresholdLabelGutter = 48;

  final _AppPalette palette;
  final List<MainlineChartPoint> points;
  final List<MainlineTradeRecord> trades;

  @override
  void paint(Canvas canvas, Size size) {
    final chartRightPadding = size.width > 180 ? _thresholdLabelGutter : 8.0;
    final chart = Rect.fromLTWH(
      4,
      12,
      size.width - chartRightPadding - 4,
      size.height - 34,
    );
    final gridPaint = Paint()
      ..color = palette.divider.withValues(alpha: 0.68)
      ..strokeWidth = 1;
    final lowBand = Paint()..color = palette.successBg.withValues(alpha: 0.34);
    final highBand = Paint()..color = palette.warningBg.withValues(alpha: 0.34);
    canvas.drawRRect(
      RRect.fromRectAndRadius(chart, const Radius.circular(14)),
      Paint()..color = palette.surfaceAlt,
    );
    canvas.drawRect(
      Rect.fromLTWH(chart.left, chart.top, chart.width, chart.height * 0.26),
      highBand,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        chart.left,
        chart.bottom - chart.height * 0.28,
        chart.width,
        chart.height * 0.28,
      ),
      lowBand,
    );
    for (var i = 1; i <= 4; i += 1) {
      final y = chart.top + chart.height * i / 5;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
    }
    final displayPoints = _displayPoints(points);
    if (displayPoints.length >= 2) {
      final navValues = displayPoints.map((point) => point.nav).toList();
      final navRange = _valueRange(navValues);
      final factorRange = _factorRange(displayPoints);
      final factorValues = _scaledFactorValues(
        displayPoints,
        navRange: navRange,
        factorRange: factorRange,
      );
      final range = _valueRange(<double>[...navValues, ...factorValues]);
      _drawThresholdLine(
        canvas,
        chart,
        size: size,
        threshold: MainlineSignalService.kOverheatThreshold,
        label: '过热',
        factorRange: factorRange,
        navRange: navRange,
        chartRange: range,
        color: palette.dangerText,
      );
      _drawThresholdLine(
        canvas,
        chart,
        size: size,
        threshold: MainlineSignalService.kStartThreshold,
        label: '启动',
        factorRange: factorRange,
        navRange: navRange,
        chartRange: range,
        color: palette.warningText,
      );
      _drawThresholdLine(
        canvas,
        chart,
        size: size,
        threshold: MainlineSignalService.kSafeThreshold,
        label: '安全',
        factorRange: factorRange,
        navRange: navRange,
        chartRange: range,
        color: palette.successText,
      );
      _drawThresholdLine(
        canvas,
        chart,
        size: size,
        threshold: MainlineSignalService.kOversoldThreshold,
        label: '超跌',
        factorRange: factorRange,
        navRange: navRange,
        chartRange: range,
        color: palette.successText,
      );
      _drawLine(
        canvas,
        chart,
        navValues,
        palette.accentStrong,
        range: range,
        strokeWidth: 3,
      );
      _drawLine(
        canvas,
        chart,
        factorValues,
        const Color(0xFFF59E0B),
        range: range,
      );
      _drawTradeMarkers(canvas, chart, displayPoints, range);
      _drawDateLabels(canvas, chart, displayPoints);
    } else {
      _drawLabel(
        canvas,
        chart,
        '净值样本不足',
        chart.center.dy - 10,
        palette.textTertiary,
      );
    }
    _drawLabel(canvas, chart, '高位区', chart.top + 16, palette.warningText);
    _drawLabel(canvas, chart, '低位区', chart.bottom - 30, palette.successText);
  }

  List<MainlineChartPoint> _displayPoints(List<MainlineChartPoint> points) {
    if (points.length <= 320) {
      return points;
    }
    return points.sublist(points.length - 320);
  }

  void _drawLine(
    Canvas canvas,
    Rect chart,
    List<double> values,
    Color color, {
    required _MainlineChartRange range,
    double strokeWidth = 2.2,
  }) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path();
    for (var i = 0; i < values.length; i += 1) {
      final point = _pointFor(chart, values, i, range);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(path, paint);
  }

  Offset _pointFor(
    Rect chart,
    List<double> values,
    int index,
    _MainlineChartRange range,
  ) {
    final x = chart.left + chart.width * index / (values.length - 1);
    final normalized = ((values[index] - range.min) / (range.max - range.min))
        .clamp(0.0, 1.0);
    final y = chart.bottom - chart.height * normalized;
    return Offset(x, y);
  }

  List<double> _scaledFactorValues(
    List<MainlineChartPoint> points, {
    required _MainlineChartRange navRange,
    required _MainlineChartRange factorRange,
  }) {
    return points
        .map(
          (point) => _scaledFactorValue(
            point.factor,
            navRange: navRange,
            factorRange: factorRange,
          ),
        )
        .toList();
  }

  double _scaledFactorValue(
    double factor, {
    required _MainlineChartRange navRange,
    required _MainlineChartRange factorRange,
  }) {
    final normalized =
        ((factor - factorRange.min) / (factorRange.max - factorRange.min))
            .clamp(0.0, 1.0);
    return navRange.min + (navRange.max - navRange.min) * normalized;
  }

  _MainlineChartRange _factorRange(List<MainlineChartPoint> points) {
    final values = points.map((point) => point.factor).toList();
    values.addAll(const <double>[
      MainlineSignalService.kOversoldThreshold,
      MainlineSignalService.kSafeThreshold,
      MainlineSignalService.kStartThreshold,
      MainlineSignalService.kOverheatThreshold,
    ]);
    return _valueRange(values);
  }

  _MainlineChartRange _valueRange(List<double> values) {
    var minValue = values.first;
    var maxValue = values.first;
    for (final value in values) {
      if (value < minValue) {
        minValue = value;
      }
      if (value > maxValue) {
        maxValue = value;
      }
    }
    if (maxValue == minValue) {
      return _MainlineChartRange(minValue - 0.05, maxValue + 0.05);
    }
    final padding = (maxValue - minValue) * 0.12;
    return _MainlineChartRange(minValue - padding, maxValue + padding);
  }

  void _drawTradeMarkers(
    Canvas canvas,
    Rect chart,
    List<MainlineChartPoint> displayPoints,
    _MainlineChartRange range,
  ) {
    final navValues = displayPoints.map((point) => point.nav).toList();
    final indexByDate = <String, int>{
      for (var i = 0; i < displayPoints.length; i += 1)
        displayPoints[i].date: i,
    };
    final visibleDates = indexByDate.keys.toSet();
    final visibleTrades =
        trades
            .where(
              (trade) =>
                  visibleDates.contains(trade.startDate) ||
                  visibleDates.contains(trade.endDate),
            )
            .toList()
          ..sort((left, right) => left.startDate.compareTo(right.startDate));
    for (final trade
        in visibleTrades.length > _maxSignalMarkerTrades
            ? visibleTrades.sublist(
                visibleTrades.length - _maxSignalMarkerTrades,
              )
            : visibleTrades) {
      final startIndex = indexByDate[trade.startDate];
      if (startIndex != null) {
        _drawSignalMarker(
          canvas,
          chart,
          values: navValues,
          range: range,
          index: startIndex,
          label: '买入',
          color: palette.dangerText,
        );
      }
      final endIndex = indexByDate[trade.endDate];
      if (endIndex != null) {
        _drawSignalMarker(
          canvas,
          chart,
          values: navValues,
          range: range,
          index: endIndex,
          label: trade.open ? '持有' : '止盈',
          color: trade.open ? palette.warningText : palette.successText,
        );
      }
    }
  }

  void _drawSignalMarker(
    Canvas canvas,
    Rect chart, {
    required List<double> values,
    required _MainlineChartRange range,
    required int index,
    required String label,
    required Color color,
  }) {
    if (values.length < 2 || index < 0 || index >= values.length) {
      return;
    }
    final point = _pointFor(chart, values, index, range);
    final markerPaint = Paint()..color = color;
    canvas.drawCircle(point, 6, Paint()..color = palette.surface);
    canvas.drawCircle(point, 5, markerPaint);
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final labelOffset = Offset(
      (point.dx - textPainter.width / 2).clamp(chart.left, chart.right),
      point.dy + 9,
    );
    textPainter.paint(canvas, labelOffset);
  }

  void _drawThresholdLine(
    Canvas canvas,
    Rect chart, {
    required Size size,
    required double threshold,
    required String label,
    required _MainlineChartRange factorRange,
    required _MainlineChartRange navRange,
    required _MainlineChartRange chartRange,
    required Color color,
  }) {
    final scaled = _scaledFactorValue(
      threshold,
      navRange: navRange,
      factorRange: factorRange,
    );
    final normalized =
        ((scaled - chartRange.min) / (chartRange.max - chartRange.min)).clamp(
          0.0,
          1.0,
        );
    final y = chart.bottom - chart.height * normalized;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    _drawDashedHorizontalLine(canvas, chart.left, chart.right, y, paint);
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: color.withValues(alpha: 0.9),
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final labelX = chart.right + 7;
    final labelY = (y - textPainter.height / 2).clamp(
      0.0,
      size.height - textPainter.height,
    );
    textPainter.paint(canvas, Offset(labelX, labelY));
  }

  void _drawDashedHorizontalLine(
    Canvas canvas,
    double left,
    double right,
    double y,
    Paint paint,
  ) {
    const dashWidth = 6.0;
    const dashGap = 4.0;
    var x = left;
    while (x < right) {
      final end = (x + dashWidth).clamp(left, right);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x += dashWidth + dashGap;
    }
  }

  void _drawDateLabels(
    Canvas canvas,
    Rect chart,
    List<MainlineChartPoint> displayPoints,
  ) {
    if (displayPoints.length < 2) {
      return;
    }
    final labelIndexes = <int>{
      0,
      displayPoints.length ~/ 2,
      displayPoints.length - 1,
    };
    for (final index in labelIndexes) {
      final date = displayPoints[index].date;
      final label = date.length >= 10 ? date.substring(5) : date;
      final x = chart.left + chart.width * index / (displayPoints.length - 1);
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: palette.textTertiary,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        Offset(
          (x - textPainter.width / 2).clamp(chart.left, chart.right),
          chart.bottom + 7,
        ),
      );
    }
  }

  void _drawLabel(
    Canvas canvas,
    Rect chart,
    String text,
    double y,
    Color color,
  ) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 16,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(chart.center.dx - textPainter.width / 2, y),
    );
  }

  @override
  bool shouldRepaint(covariant _MainlineTrendPainter oldDelegate) {
    return oldDelegate.palette != palette ||
        oldDelegate.points != points ||
        oldDelegate.trades != trades;
  }
}

class _MainlineChartRange {
  const _MainlineChartRange(this.min, this.max);

  final double min;
  final double max;
}

class _MainlineStrategyPanel extends StatelessWidget {
  const _MainlineStrategyPanel({
    required this.strategies,
    required this.selectedStrategyName,
    required this.onSelected,
  });

  final List<_MainlineStrategy> strategies;
  final String? selectedStrategyName;
  final ValueChanged<_MainlineStrategy> onSelected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 640;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: strategies.map((strategy) {
            return SizedBox(
              width: compact
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 10) / 2,
              child: _MainlineStrategyCard(
                strategy: strategy,
                selected: strategy.name == selectedStrategyName,
                onTap: () => onSelected(strategy),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _MainlineStrategyCard extends StatelessWidget {
  const _MainlineStrategyCard({
    required this.strategy,
    required this.selected,
    required this.onTap,
  });

  final _MainlineStrategy strategy;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final color = _mainlineToneColor(context, strategy.tone);
    return Material(
      color: selected ? color.withValues(alpha: 0.08) : palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: selected ? color : palette.border.withValues(alpha: 0.55),
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        key: ValueKey('mainline_strategy_${strategy.name}'),
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      strategy.name,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  _Badge(
                    text: '${strategy.winRate.toStringAsFixed(0)}%',
                    background: color.withValues(alpha: 0.12),
                    foreground: color,
                  ),
                  if (selected) ...<Widget>[
                    const SizedBox(width: 6),
                    _Badge(
                      text: '当前显示',
                      background: color.withValues(alpha: 0.12),
                      foreground: color,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                strategy.stance,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
              ),
              const SizedBox(height: 14),
              _MainlineProgressBar(value: strategy.winRate / 100, color: color),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _MainlineMiniMetric(
                    label: '交易',
                    value: '${strategy.trades}次',
                  ),
                  _MainlineMiniMetric(
                    label: '未平',
                    value: '${strategy.openTrades}笔',
                  ),
                  _MainlineMiniMetric(label: '盈利', value: '${strategy.wins}次'),
                  _MainlineMiniMetric(
                    label: '均收',
                    value: _signedPercent(strategy.avgReturn),
                    color: palette.successText,
                  ),
                  _MainlineMiniMetric(
                    label: '最大回撤',
                    value: _signedPercent(strategy.maxDrawdown),
                    color: palette.dangerText,
                  ),
                  _MainlineMiniMetric(
                    label: '均持',
                    value: '${strategy.avgHoldingDays}天',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MainlineProgressBar extends StatelessWidget {
  const _MainlineProgressBar({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: 8,
        backgroundColor: palette.surfaceMuted,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }
}

class _MainlineMiniMetric extends StatelessWidget {
  const _MainlineMiniMetric({
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 72),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: color ?? palette.textPrimary,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _MainlineTradePanel extends StatelessWidget {
  const _MainlineTradePanel({required this.title, required this.trades});

  final String title;
  final List<_MainlineTrade> trades;

  @override
  Widget build(BuildContext context) {
    return _AppPanel(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text(
              '$title - 交易明细',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
          ),
          _MainlineTradeList(trades: trades),
        ],
      ),
    );
  }
}

class _MainlineTradeList extends StatefulWidget {
  const _MainlineTradeList({required this.trades});

  final List<_MainlineTrade> trades;

  @override
  State<_MainlineTradeList> createState() => _MainlineTradeListState();
}

class _MainlineTradeListState extends State<_MainlineTradeList> {
  static const int _collapsedCount = 2;
  static const int _expandedRenderLimit = 24;

  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final visibleTrades = _expanded
        ? widget.trades.take(_expandedRenderLimit).toList()
        : widget.trades.take(_collapsedCount).toList();
    final totalCount = widget.trades.length;
    final hiddenCount = totalCount - visibleTrades.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ...visibleTrades.map((trade) {
          final isLast = trade == visibleTrades.last;
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: isLast
                  ? null
                  : Border(bottom: BorderSide(color: palette.divider)),
            ),
            child: _MainlineTradeRow(trade: trade),
          );
        }),
        if (totalCount > 0) ...<Widget>[
          const SizedBox(height: 8),
          TextButton.icon(
            key: const Key('mainline_trade_expand_toggle'),
            onPressed: () => setState(() => _expanded = !_expanded),
            icon: Icon(
              _expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            ),
            label: Text(
              _expanded
                  ? '收起其余 ${totalCount - _collapsedCount} 条'
                  : '展开其余 ${totalCount - _collapsedCount} 条',
            ),
          ),
          if (_expanded && hiddenCount > 0) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              '已显示最近 $_expandedRenderLimit 条，完整历史用于统计计算。',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
            ),
          ],
        ],
      ],
    );
  }
}

class _MainlineTradeRow extends StatelessWidget {
  const _MainlineTradeRow({required this.trade});

  final _MainlineTrade trade;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final color = _changeColorFor(context, trade.returnPct);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: trade.status == '持仓中'
                ? palette.selectedSurface
                : palette.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            trade.status == '持仓中'
                ? Icons.hourglass_top_rounded
                : Icons.check_rounded,
            color: trade.status == '持仓中'
                ? palette.accentStrong
                : palette.successText,
            size: 19,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                trade.strategy,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(
                '${trade.startDate} 至 ${trade.endDate} · ${trade.holdingDays}天 · ${trade.status}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          _mainlineTradePercent(trade.returnPct),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _MainlineCandidatePanel extends StatelessWidget {
  const _MainlineCandidatePanel({required this.candidates});

  final List<_MainlineCandidateFund> candidates;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return _AppPanel(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Column(
        children: candidates.map((candidate) {
          final isLast = candidate == candidates.last;
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: isLast
                  ? null
                  : Border(bottom: BorderSide(color: palette.divider)),
            ),
            child: _MainlineCandidateRow(candidate: candidate),
          );
        }).toList(),
      ),
    );
  }
}

class _MainlineCandidateRow extends StatelessWidget {
  const _MainlineCandidateRow({required this.candidate});

  final _MainlineCandidateFund candidate;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final color = _mainlineToneColor(context, candidate.tone);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        CircleAvatar(
          radius: 20,
          backgroundColor: color.withValues(alpha: 0.12),
          foregroundColor: color,
          child: Text(
            candidate.score.toString(),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                candidate.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(
                '${candidate.code} · ${candidate.signal}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            _Badge(
              text: candidate.tag,
              background: color.withValues(alpha: 0.12),
              foreground: color,
            ),
            const SizedBox(height: 6),
            if (candidate.swarmScore != null) ...<Widget>[
              _Badge(
                text: '蜂群 ${candidate.swarmScore!.toStringAsFixed(0)}',
                background: palette.selectedSurface,
                foreground: palette.accentStrong,
              ),
              const SizedBox(height: 6),
            ],
            Text(
              _signedPercent(candidate.changePct),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _changeColorFor(context, candidate.changePct),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

Color _mainlineToneColor(BuildContext context, _MainlineSignalTone tone) {
  final palette = _paletteOf(context);
  switch (tone) {
    case _MainlineSignalTone.positive:
      return palette.successText;
    case _MainlineSignalTone.calm:
      return palette.accentStrong;
    case _MainlineSignalTone.warning:
      return palette.warningText;
    case _MainlineSignalTone.danger:
      return palette.dangerText;
  }
}

Color _mainlineSignalColor(BuildContext context, _MainlineSignal signal) {
  final palette = _paletteOf(context);
  switch (signal.title) {
    case '承压':
    case '真过热':
      return palette.dangerText;
    case '平稳':
    case '正常':
    case '启动':
    case '趋势启动':
    case '超跌':
      return palette.successText;
    case '观察':
      return palette.accentStrong;
    case '高位':
    case '高位强势':
      return palette.warningText;
  }
  return _mainlineToneColor(context, signal.tone);
}

class _MainlineAiInterpretationPanel extends StatelessWidget {
  const _MainlineAiInterpretationPanel({
    required this.snapshot,
    required this.interpretation,
    required this.aiState,
    required this.onRefresh,
    required this.canRefresh,
  });

  final MainlineFundSignalSnapshot snapshot;
  final MainlineAiInterpretation? interpretation;
  final MainlineAiInterpretationState aiState;
  final VoidCallback onRefresh;
  final bool canRefresh;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final current =
        interpretation ??
        MainlineAiInterpretation(
          headline: '规则解读：${snapshot.conclusion}',
          summary: snapshot.rationale,
          conclusion: snapshot.conclusion,
          bullets: <String>[
            '当前信号：${mainlineSignalStatusLabel(snapshot.status)}',
            '样本等级：${mainlineDataCapabilityLabel(snapshot.capability)}',
          ],
          watchItems: const <String>['先看规则结论，再看交易明细。'],
          risks: const <String>['样本不足时不要把单条交易看太重。'],
        );
    final stateColor = _mainlineAiStateColor(context, aiState.status);
    final subtitle = aiState.message.trim().isEmpty
        ? '页面会优先展示 AI 小白解读，规则结论作为补充。'
        : aiState.message;
    return _AppPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  current.headline,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
                ),
              ),
              _Badge(
                text: mainlineAiInterpretationStatusLabel(aiState.status),
                background: stateColor.withValues(alpha: 0.12),
                foreground: stateColor,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            current.summary,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(height: 1.55),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '最终结论：${current.conclusion}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.accentStrong,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: canRefresh ? onRefresh : null,
                icon: aiState.isGenerating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_rounded),
                label: Text(aiState.isGenerating ? '生成中' : '重新解读'),
              ),
            ],
          ),
          if (current.bullets.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            ...current.bullets.map((text) => _MainlineHelpBullet(text: text)),
          ],
          if (current.watchItems.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              '先看这些',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: palette.textTertiary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            ...current.watchItems.map(
              (text) => _MainlineHelpBullet(text: text),
            ),
          ],
          if (current.risks.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              '容易误读的地方',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: palette.textTertiary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            ...current.risks.map((text) => _MainlineHelpBullet(text: text)),
          ],
          if (current.riskFactors.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              '风险因素分析',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: palette.warningText,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            ...current.riskFactors.map(
              (text) => _MainlineHelpBullet(text: text),
            ),
          ],
          if (current.keyInsights.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              '关键洞察',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: palette.accentStrong,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            ...current.keyInsights.map(
              (text) => _MainlineHelpBullet(text: text),
            ),
          ],
          if (current.historicalContext.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              '历史对比',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: palette.textTertiary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              current.historicalContext,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(height: 1.55),
            ),
          ],
        ],
      ),
    );
  }
}

class _MainlineHelpBullet extends StatelessWidget {
  const _MainlineHelpBullet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: palette.accentStrong,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

Color _mainlineChangeColor(BuildContext context, double? value) {
  final palette = _paletteOf(context);
  if (value == null || value == 0) {
    return palette.textPrimary;
  }
  return value > 0 ? palette.dangerText : palette.successText;
}

Color _mainlineAiStateColor(
  BuildContext context,
  MainlineAiInterpretationStatus status,
) {
  final palette = _paletteOf(context);
  switch (status) {
    case MainlineAiInterpretationStatus.success:
      return palette.successText;
    case MainlineAiInterpretationStatus.generating:
      return palette.accentStrong;
    case MainlineAiInterpretationStatus.failed:
      return palette.dangerText;
    case MainlineAiInterpretationStatus.notConfigured:
      return palette.textTertiary;
  }
}

_MainlineSignalTone _mainlineToneFromString(String value) {
  switch (value) {
    case 'positive':
      return _MainlineSignalTone.positive;
    case 'warning':
      return _MainlineSignalTone.warning;
    case 'danger':
      return _MainlineSignalTone.danger;
    case 'calm':
    default:
      return _MainlineSignalTone.calm;
  }
}

_MainlineSignalTone _mainlineToneForConclusion(String value) {
  switch (value) {
    case '偏多':
      return _MainlineSignalTone.positive;
    case '偏谨慎':
      return _MainlineSignalTone.warning;
    default:
      return _MainlineSignalTone.calm;
  }
}

Color _mainlineFactorColor(BuildContext context, double score) {
  final palette = _paletteOf(context);
  if (score >= 70) {
    return palette.successText;
  }
  if (score <= 48) {
    return palette.warningText;
  }
  return palette.accentStrong;
}

String _mainlineToneForMarketState(MainlineMarketState state) {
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

class _MainlineHelpItem {
  const _MainlineHelpItem(this.label, this.description);

  final String label;
  final String description;
}

IconData _mainlineSignalIcon(String label) {
  switch (label) {
    case '主线基因':
      return Icons.route_outlined;
    case '价格信号':
      return Icons.warning_amber_rounded;
    case '波动信号':
      return Icons.trending_up_rounded;
    case '动量信号':
      return Icons.schedule_rounded;
    case '技术信号':
      return Icons.show_chart_rounded;
    default:
      return Icons.analytics_outlined;
  }
}

_MainlineSignal _mainlineSignalFromCard(MainlineSignalCard card) {
  return _MainlineSignal(
    label: card.label,
    title: card.title,
    caption: card.caption,
    icon: _mainlineSignalIcon(card.label),
    tone: _mainlineToneFromString(card.tone),
  );
}

_MainlineStrategy _mainlineStrategyFromSummary(
  MainlineBacktestSummary summary,
) {
  return _MainlineStrategy(
    name: summary.name,
    stance: summary.stance,
    trades: summary.trades,
    openTrades: summary.openTrades,
    wins: summary.wins,
    winRate: summary.winRate,
    avgReturn: summary.avgReturn,
    maxDrawdown: summary.maxDrawdown,
    avgHoldingDays: summary.avgHoldingDays,
    tone: _mainlineToneFromString(summary.tone),
  );
}

_MainlineTrade _mainlineTradeFromRecord(MainlineTradeRecord record) {
  return _MainlineTrade(
    status: record.status,
    strategy: record.strategyName,
    startDate: record.startDate,
    endDate: record.endDate,
    holdingDays: record.holdingDays,
    returnPct: record.returnPct,
  );
}

_MainlineCandidateFund _mainlineCandidateFromModel(
  MainlineCandidateFund candidate, {
  MainlineSwarmAnalysis? swarmAnalysis,
}) {
  return _MainlineCandidateFund(
    name: candidate.name,
    code: candidate.code,
    tag: candidate.tag,
    signal: candidate.signal,
    score: candidate.score,
    swarmScore: swarmAnalysis?.totalScore,
    changePct: candidate.changePct,
    tone: _mainlineToneFromString(candidate.tone),
  );
}

String _mainlineTradePercent(double value) {
  final rounded = value.round();
  final prefix = rounded >= 0 ? '+' : '';
  return '$prefix$rounded%';
}

String _compactMetricPercent(double? value) {
  if (value == null) {
    return '--';
  }
  return '${value.toStringAsFixed(1)}%';
}

class _MainlineMetric {
  const _MainlineMetric(this.label, this.value, this.hint, {this.valueColor});

  final String label;
  final String value;
  final String hint;
  final Color? valueColor;
}

class _MainlineSignal {
  const _MainlineSignal({
    required this.label,
    required this.title,
    required this.caption,
    required this.icon,
    required this.tone,
  });

  final String label;
  final String title;
  final String caption;
  final IconData icon;
  final _MainlineSignalTone tone;
}

class _MainlineStrategy {
  const _MainlineStrategy({
    required this.name,
    required this.stance,
    required this.trades,
    required this.openTrades,
    required this.wins,
    required this.winRate,
    required this.avgReturn,
    required this.maxDrawdown,
    required this.avgHoldingDays,
    required this.tone,
  });

  final String name;
  final String stance;
  final int trades;
  final int openTrades;
  final int wins;
  final double winRate;
  final double avgReturn;
  final double maxDrawdown;
  final int avgHoldingDays;
  final _MainlineSignalTone tone;
}

class _MainlineTrade {
  const _MainlineTrade({
    required this.status,
    required this.strategy,
    required this.startDate,
    required this.endDate,
    required this.holdingDays,
    required this.returnPct,
  });

  final String status;
  final String strategy;
  final String startDate;
  final String endDate;
  final int holdingDays;
  final double returnPct;
}

class _MainlineCandidateFund {
  const _MainlineCandidateFund({
    required this.name,
    required this.code,
    required this.tag,
    required this.signal,
    required this.score,
    required this.swarmScore,
    required this.changePct,
    required this.tone,
  });

  final String name;
  final String code;
  final String tag;
  final String signal;
  final int score;
  final double? swarmScore;
  final double? changePct;
  final _MainlineSignalTone tone;
}

class ManageFundsPage extends StatefulWidget {
  const ManageFundsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<ManageFundsPage> createState() => _ManageFundsPageState();
}

class _ManageFundsPageState extends State<ManageFundsPage> {
  late final TextEditingController _queryController;
  late final FocusNode _queryFocusNode;
  late InvestmentSector _activeSector;
  bool _searching = false;
  String? _message;
  List<FundSearchItem> _results = const <FundSearchItem>[];

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController();
    _queryFocusNode = FocusNode();
    _activeSector = widget.controller.activeSector;
    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _queryFocusNode.dispose();
    _queryController.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _resetIfSectorChanged() {
    final sector = widget.controller.activeSector;
    if (_activeSector == sector) {
      return;
    }
    _activeSector = sector;
    _queryFocusNode.unfocus();
    _queryController.clear();
    _searching = false;
    _message = null;
    _results = const <FundSearchItem>[];
  }

  @override
  Widget build(BuildContext context) {
    _resetIfSectorChanged();
    final palette = _paletteOf(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: <Widget>[
        const _SectionLabel('添加基金'),
        _AppPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _queryController,
                      focusNode: _queryFocusNode,
                      decoration: const InputDecoration(
                        hintText: '输入 6 位基金代码或基金名称',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                      onSubmitted: (_) => _search(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: _searching ? null : _search,
                    child: _searching
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('验证'),
                  ),
                ],
              ),
              if (_message != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _message!,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.textSecondary),
                ),
              ],
              if (_results.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                ..._results
                    .take(6)
                    .map(
                      (item) => _SearchResultTile(
                        item: item,
                        tracked: widget.controller.isTracked(item.code),
                        priority: widget.controller.isPriority(item.code),
                        onAdd: () => _handleAdd(item),
                      ),
                    ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        const _SectionLabel('跟踪列表'),
        _AppPanel(
          child: widget.controller.trackedFunds.isEmpty
              ? const Text('暂无跟踪基金。')
              : Column(
                  children: widget.controller.trackedFunds
                      .map(
                        (fund) => _TrackedFundTile(
                          fund: fund,
                          snapshot: widget.controller.snapshotFor(fund.code),
                          onTogglePriority: () =>
                              widget.controller.togglePriority(fund.code),
                          onRemove: () =>
                              widget.controller.removeTrackedFund(fund.code),
                        ),
                      )
                      .toList(),
                ),
        ),
        const SizedBox(height: 18),
        const _SectionLabel('Prompt 联动预览'),
        _AppPanel(
          child: SelectableText(
            widget.controller.buildPromptPreview(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontFamily: 'monospace',
              height: 1.65,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _search() async {
    final query = _queryController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _message = '请输入基金代码或名称。';
        _results = const <FundSearchItem>[];
      });
      return;
    }
    setState(() {
      _searching = true;
      _message = null;
    });
    final sector = widget.controller.activeSector;
    try {
      final results = await widget.controller.searchFunds(query);
      if (!mounted || widget.controller.activeSector != sector) {
        return;
      }
      setState(() {
        _results = results;
        _message = results.isEmpty ? '未找到匹配基金，请检查输入。' : null;
      });
    } catch (_) {
      if (!mounted || widget.controller.activeSector != sector) {
        return;
      }
      setState(() {
        _results = const <FundSearchItem>[];
        _message = '基金校验失败，请稍后重试。';
      });
    } finally {
      if (mounted && widget.controller.activeSector == sector) {
        setState(() {
          _searching = false;
        });
      }
    }
  }

  Future<void> _handleAdd(FundSearchItem item) async {
    final message = await widget.controller.addTrackedFund(item);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message ?? '已添加 ${item.name} 到跟踪列表。')),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _ApiProfileGlassSelector extends StatelessWidget {
  const _ApiProfileGlassSelector({
    required this.profiles,
    required this.activeProfileId,
    required this.onChanged,
  });

  final List<ApiProfile> profiles;
  final String activeProfileId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return _GlassSelect<String>(
      selectedValue: activeProfileId,
      menuWidth: _apiProfileMenuWidth,
      menuKey: const ValueKey('apiProfileSelectorMenu'),
      items: profiles
          .map(
            (profile) => _GlassSelectionItem<String>(
              value: profile.id,
              label: profile.displayName,
            ),
          )
          .toList(),
      onSelected: onChanged,
      triggerBuilder: (context, selectedItem, menuOpen, toggleMenu) {
        return Semantics(
          button: true,
          label: '当前 API 配置',
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const ValueKey('apiProfileSelectorButton'),
              behavior: HitTestBehavior.opaque,
              onTap: toggleMenu,
              child: InputDecorator(
                isFocused: menuOpen,
                isEmpty: false,
                decoration: const InputDecoration(labelText: '当前 API 配置'),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        selectedItem.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      menuOpen
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: palette.accentStrong,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _baseUrlController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _modelController;
  late final TextEditingController _profileNameController;
  late List<ApiProfile> _profiles;
  late String _activeProfileId;
  late ApiSettings _lastSyncedSettings;
  bool _obscureKey = true;
  late bool _enableWebSearch;
  late PromptStyle _promptStyle;
  late AppThemePreset _themePreset;

  @override
  void initState() {
    super.initState();
    _lastSyncedSettings = widget.controller.apiSettings;
    _profiles = List<ApiProfile>.from(_lastSyncedSettings.effectiveProfiles);
    final activeProfile = _lastSyncedSettings.activeProfile;
    _activeProfileId = activeProfile.id;
    _baseUrlController = TextEditingController(text: activeProfile.baseUrl);
    _apiKeyController = TextEditingController(text: activeProfile.apiKey);
    _modelController = TextEditingController(text: activeProfile.model);
    _profileNameController = TextEditingController(text: activeProfile.name);
    _enableWebSearch = activeProfile.enableWebSearch;
    _promptStyle = _lastSyncedSettings.promptStyle;
    _themePreset = widget.controller.appThemePreset;
    _baseUrlController.addListener(_handleDraftChanged);
    _apiKeyController.addListener(_handleDraftChanged);
    _modelController.addListener(_handleDraftChanged);
    _profileNameController.addListener(_handleDraftChanged);
    widget.controller.addListener(_handleControllerSettingsChanged);
    widget.controller.appThemePresetListenable.addListener(
      _handleThemePresetChanged,
    );
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerSettingsChanged);
      oldWidget.controller.appThemePresetListenable.removeListener(
        _handleThemePresetChanged,
      );
      widget.controller.addListener(_handleControllerSettingsChanged);
      widget.controller.appThemePresetListenable.addListener(
        _handleThemePresetChanged,
      );
      _syncFromControllerIfSafe(force: true);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerSettingsChanged);
    widget.controller.appThemePresetListenable.removeListener(
      _handleThemePresetChanged,
    );
    _baseUrlController.removeListener(_handleDraftChanged);
    _apiKeyController.removeListener(_handleDraftChanged);
    _modelController.removeListener(_handleDraftChanged);
    _profileNameController.removeListener(_handleDraftChanged);
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    _profileNameController.dispose();
    super.dispose();
  }

  void _handleDraftChanged() {
    if (!mounted) {
      return;
    }
    setState(() {});
  }

  void _handleControllerSettingsChanged() {
    if (!mounted) {
      return;
    }
    _syncFromControllerIfSafe();
  }

  void _handleThemePresetChanged() {
    if (!mounted) {
      return;
    }
    final nextThemePreset = widget.controller.appThemePresetListenable.value;
    if (nextThemePreset == _themePreset) {
      return;
    }
    setState(() {
      _themePreset = nextThemePreset;
    });
  }

  void _syncFromControllerIfSafe({bool force = false}) {
    final nextSettings = widget.controller.apiSettings;
    final nextThemePreset = widget.controller.appThemePreset;
    final themeChanged = nextThemePreset != _themePreset;
    if (_settingsEqual(nextSettings, _lastSyncedSettings)) {
      if (themeChanged) {
        setState(() {
          _themePreset = nextThemePreset;
        });
      }
      return;
    }
    final hasLocalChanges = !_settingsEqual(
      _draftSettings,
      _lastSyncedSettings,
    );
    _lastSyncedSettings = nextSettings;
    if (!force && hasLocalChanges) {
      setState(() {
        _themePreset = nextThemePreset;
      });
      return;
    }
    setState(() {
      _loadSettings(nextSettings);
      _themePreset = nextThemePreset;
    });
  }

  ApiProfile get _draftProfile => ApiProfile(
    id: _activeProfileId,
    name: _profileNameController.text.trim(),
    baseUrl: _baseUrlController.text.trim(),
    apiKey: _apiKeyController.text.trim(),
    model: _modelController.text.trim(),
    enableWebSearch: _enableWebSearch,
  );

  List<ApiProfile> get _profilesWithDraft {
    var replaced = false;
    final updated = _profiles.map((profile) {
      if (profile.id == _activeProfileId) {
        replaced = true;
        return _draftProfile;
      }
      return profile;
    }).toList();
    if (!replaced) {
      updated.add(_draftProfile);
    }
    return updated;
  }

  ApiSettings get _draftSettings => ApiSettings.fromProfiles(
    profiles: _profilesWithDraft,
    activeProfileId: _activeProfileId,
    promptStyle: _promptStyle,
  );

  bool _hasUnsavedChanges(ApiSettings saved, ApiSettings draft) {
    return !_settingsEqual(saved, draft);
  }

  bool _settingsEqual(ApiSettings left, ApiSettings right) {
    if (left.activeProfileId != right.activeProfileId) {
      return false;
    }
    if (left.promptStyle != right.promptStyle) {
      return false;
    }
    return _profilesEqual(left.effectiveProfiles, right.effectiveProfiles);
  }

  bool _profilesEqual(List<ApiProfile> left, List<ApiProfile> right) {
    if (left.length != right.length) {
      return false;
    }
    for (var index = 0; index < left.length; index++) {
      final leftProfile = left[index];
      final rightProfile = right[index];
      if (leftProfile.id != rightProfile.id ||
          leftProfile.name.trim() != rightProfile.name.trim() ||
          leftProfile.baseUrl.trim() != rightProfile.baseUrl.trim() ||
          leftProfile.apiKey.trim() != rightProfile.apiKey.trim() ||
          leftProfile.model.trim() != rightProfile.model.trim() ||
          leftProfile.enableWebSearch != rightProfile.enableWebSearch) {
        return false;
      }
    }
    return true;
  }

  void _selectProfile(String? profileId) {
    if (profileId == null || profileId == _activeProfileId) {
      return;
    }
    final updatedProfiles = _profilesWithDraft;
    final nextProfile = updatedProfiles.firstWhere(
      (profile) => profile.id == profileId,
      orElse: () => updatedProfiles.first,
    );
    setState(() {
      _profiles = updatedProfiles;
      _activeProfileId = nextProfile.id;
      _loadDraftProfile(nextProfile);
    });
    unawaited(_persistCurrentApiSelection());
  }

  void _addProfile() {
    final updatedProfiles = _profilesWithDraft;
    final nextProfile = ApiProfile(
      id: 'api_${DateTime.now().microsecondsSinceEpoch}',
      name: 'API ${updatedProfiles.length + 1}',
    );
    setState(() {
      _profiles = <ApiProfile>[...updatedProfiles, nextProfile];
      _activeProfileId = nextProfile.id;
      _loadDraftProfile(nextProfile);
    });
  }

  void _deleteProfile() {
    final updatedProfiles = _profilesWithDraft;
    if (updatedProfiles.length <= 1) {
      return;
    }
    final remainingProfiles = updatedProfiles
        .where((profile) => profile.id != _activeProfileId)
        .toList();
    final nextProfile = remainingProfiles.first;
    setState(() {
      _profiles = remainingProfiles;
      _activeProfileId = nextProfile.id;
      _loadDraftProfile(nextProfile);
    });
    unawaited(_persistCurrentApiSelection());
  }

  void _loadDraftProfile(ApiProfile profile) {
    _baseUrlController.removeListener(_handleDraftChanged);
    _apiKeyController.removeListener(_handleDraftChanged);
    _modelController.removeListener(_handleDraftChanged);
    _profileNameController.removeListener(_handleDraftChanged);
    _baseUrlController.text = profile.baseUrl;
    _apiKeyController.text = profile.apiKey;
    _modelController.text = profile.model;
    _profileNameController.text = profile.name;
    _enableWebSearch = profile.enableWebSearch;
    _baseUrlController.addListener(_handleDraftChanged);
    _apiKeyController.addListener(_handleDraftChanged);
    _modelController.addListener(_handleDraftChanged);
    _profileNameController.addListener(_handleDraftChanged);
  }

  void _loadSettings(ApiSettings settings) {
    final activeProfile = settings.activeProfile;
    _profiles = List<ApiProfile>.from(settings.effectiveProfiles);
    _activeProfileId = activeProfile.id;
    _promptStyle = settings.promptStyle;
    _loadDraftProfile(activeProfile);
  }

  @override
  Widget build(BuildContext context) {
    final savedSettings = widget.controller.apiSettings;
    final draftSettings = _draftSettings;
    final currentProfiles = _profilesWithDraft;
    final hasUnsavedChanges = _hasUnsavedChanges(savedSettings, draftSettings);
    final palette = _paletteOf(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: <Widget>[
        const _SectionLabel('外观'),
        _AppPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<AppThemePreset>(
                  showSelectedIcon: false,
                  segments: <ButtonSegment<AppThemePreset>>[
                    ButtonSegment<AppThemePreset>(
                      value: AppThemePreset.skyBlue,
                      icon: const Icon(Icons.water_drop_outlined),
                      label: Text(appThemePresetLabel(AppThemePreset.skyBlue)),
                    ),
                    ButtonSegment<AppThemePreset>(
                      value: AppThemePreset.mono,
                      icon: const Icon(Icons.contrast_rounded),
                      label: Text(appThemePresetLabel(AppThemePreset.mono)),
                    ),
                    ButtonSegment<AppThemePreset>(
                      value: AppThemePreset.dark,
                      icon: const Icon(Icons.dark_mode_outlined),
                      label: Text(appThemePresetLabel(AppThemePreset.dark)),
                    ),
                  ],
                  selected: <AppThemePreset>{_themePreset},
                  onSelectionChanged: (selection) {
                    final preset = selection.first;
                    setState(() {
                      _themePreset = preset;
                    });
                    unawaited(widget.controller.saveThemePreset(preset));
                  },
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '当前主题会立即生效，并在下次打开应用时自动恢复。',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.textTertiary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const _SectionLabel('模型接口'),
        _AppPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '填写模型服务地址、密钥和模型名称后，可以生成更完整的分析；未配置时，应用仍会使用本地规则生成简报。密钥会单独安全保存。${kIsWeb ? '当前为浏览器预览，部分模型服务可能不允许网页直接访问，连接失败时可换用支持网页调用的服务。' : ''}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: palette.textSecondary,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _ApiProfileGlassSelector(
                      profiles: currentProfiles,
                      activeProfileId: _activeProfileId,
                      onChanged: _selectProfile,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: '新增 API 配置',
                    child: IconButton.filledTonal(
                      onPressed: _addProfile,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Tooltip(
                    message: '删除当前配置',
                    child: IconButton.outlined(
                      onPressed: currentProfiles.length <= 1
                          ? null
                          : _deleteProfile,
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _baseUrlController,
                decoration: const InputDecoration(
                  labelText: 'Base URL',
                  hintText: 'https://your-endpoint.example.com/v1',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _apiKeyController,
                obscureText: _obscureKey,
                decoration: InputDecoration(
                  labelText: 'API Key',
                  suffixIcon: IconButton(
                    onPressed: () {
                      setState(() {
                        _obscureKey = !_obscureKey;
                      });
                    },
                    icon: Icon(
                      _obscureKey
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _modelController,
                decoration: const InputDecoration(
                  labelText: 'Model',
                  hintText: 'gpt-4.1 / deepseek-chat / claude-sonnet-4',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _profileNameController,
                decoration: const InputDecoration(
                  labelText: '配置名称',
                  hintText: 'OpenAI 主账号 / DeepSeek 备用',
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _enableWebSearch,
                onChanged: (value) {
                  setState(() {
                    _enableWebSearch = value;
                  });
                },
                title: const Text('启用网页搜索'),
                subtitle: const Text('开启后，分析时会优先补充最新网页资料；如果当前模型不支持，会自动改用普通分析。'),
              ),
              const SizedBox(height: 12),
              Text(
                '分析风格',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: palette.textSecondary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<PromptStyle>(
                  showSelectedIcon: false,
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    padding: WidgetStateProperty.all(
                      const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    iconSize: WidgetStateProperty.all(18),
                    textStyle: WidgetStateProperty.all(
                      Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  segments: <ButtonSegment<PromptStyle>>[
                    ButtonSegment<PromptStyle>(
                      value: PromptStyle.steadyAction,
                      icon: const Icon(Icons.shield_outlined),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          promptStyleLabel(PromptStyle.steadyAction),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                    ButtonSegment<PromptStyle>(
                      value: PromptStyle.aggressiveTrading,
                      icon: const Icon(Icons.bolt_outlined),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          promptStyleLabel(PromptStyle.aggressiveTrading),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                  ],
                  selected: <PromptStyle>{_promptStyle},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _promptStyle = selection.first;
                    });
                  },
                ),
              ),
              const SizedBox(height: 8),
              Text(
                promptStyleDescription(_promptStyle),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('保存配置'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.controller.isTestingConnection
                          ? null
                          : _testConnection,
                      icon: widget.controller.isTestingConnection
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.link_rounded),
                      label: const Text('测试连接'),
                    ),
                  ),
                ],
              ),
              if (widget.controller.connectionMessage != null) ...<Widget>[
                const SizedBox(height: 12),
                _InlineMessage(
                  color: widget.controller.connectionSucceeded == true
                      ? _softGreen
                      : _softAmber,
                  icon: widget.controller.connectionSucceeded == true
                      ? Icons.check_circle_outline_rounded
                      : Icons.info_outline_rounded,
                  text: widget.controller.connectionMessage!,
                  foregroundColor: widget.controller.connectionSucceeded == true
                      ? const Color(0xFF0C7B53)
                      : const Color(0xFF7C4D12),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        const _SectionLabel('当前状态'),
        _AppPanel(
          child: Column(
            children: <Widget>[
              _MetricRow(
                label: '摘要引擎',
                value: savedSettings.isReady ? '模型增强 + 规则回退' : '规则引擎',
              ),
              _MetricRow(
                label: '当前配置',
                value: draftSettings.activeProfile.displayName,
              ),
              _MetricRow(
                label: '已保存 API',
                value: '${currentProfiles.length} 个',
              ),
              _MetricRow(
                label: '保存状态',
                value: hasUnsavedChanges ? '有未保存修改' : '已与当前输入同步',
              ),
              _MetricRow(
                label: 'Base URL（当前输入）',
                value: draftSettings.baseUrl.trim().isEmpty ? '未填写' : '已填写',
              ),
              _MetricRow(
                label: 'API Key（当前输入）',
                value: draftSettings.apiKey.trim().isEmpty ? '未填写' : '已填写',
              ),
              _MetricRow(
                label: '模型名（当前输入）',
                value: draftSettings.model.trim().isEmpty
                    ? '未填写'
                    : draftSettings.model,
              ),
              _MetricRow(
                label: '网页搜索（当前输入）',
                value: draftSettings.enableWebSearch ? '已启用' : '未启用',
              ),
              _MetricRow(
                label: '当前主题',
                value: appThemePresetLabel(_themePreset),
              ),
              _MetricRow(
                label: '分析风格（当前输入）',
                value: promptStyleLabel(draftSettings.promptStyle),
                showDivider: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const _SectionLabel('产品边界'),
        _AppPanel(
          child: Column(
            children: const <Widget>[
              _MetricRow(label: '更新方式', value: '手动更新'),
              _MetricRow(label: '重点基金', value: '支持多只配置'),
              _MetricRow(label: '结论边界', value: '仅供观察，不构成投资建议'),
              _MetricRow(label: '登录支付', value: '首版不包含'),
              _MetricRow(label: '密钥存储', value: 'API Key 单独写入安全存储'),
              _MetricRow(
                label: '数据链路',
                value: '基金公开接口 + 行情新闻 + 基金吧社区情绪 + 可选网页搜索',
                showDivider: false,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final settings = _draftSettings;
    await widget.controller.saveApiConfig(settings);
    if (!mounted) {
      return;
    }
    setState(() {
      _profiles = settings.effectiveProfiles;
      _lastSyncedSettings = settings;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          settings.isReady
              ? '“${settings.activeProfile.displayName}”已保存。'
              : '已保存，当前配置仍将优先使用规则引擎。',
        ),
      ),
    );
  }

  Future<void> _persistCurrentApiSelection() async {
    final settings = _draftSettings;
    await widget.controller.saveApiConfig(settings);
    if (!mounted) {
      return;
    }
    setState(() {
      _profiles = settings.effectiveProfiles;
      _lastSyncedSettings = settings;
    });
  }

  Future<void> _testConnection() async {
    await widget.controller.testApiConnection(_draftSettings);
  }
}
