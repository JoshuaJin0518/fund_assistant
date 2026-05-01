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

enum _FeatureTab { etfFlow, lazyPortfolio, goodFund }

class FeaturesPage extends StatefulWidget {
  const FeaturesPage({
    super.key,
    required this.controller,
    this.onPlatformViewActive,
  });

  final AppController controller;
  final ValueChanged<bool>? onPlatformViewActive;

  @override
  State<FeaturesPage> createState() => _FeaturesPageState();
}

class _FeaturesPageState extends State<FeaturesPage> {
  _FeatureTab _tab = _FeatureTab.etfFlow;

  void _setTab(_FeatureTab tab) {
    if (_tab == tab) {
      return;
    }
    setState(() {
      _tab = tab;
    });
    widget.onPlatformViewActive?.call(tab == _FeatureTab.goodFund);
  }

  Widget _buildTabBar() {
    return _AppPanel(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        children: <Widget>[
          _FeatureTabButton(
            label: 'ETF资金先知',
            icon: Icons.bubble_chart_rounded,
            selected: _tab == _FeatureTab.etfFlow,
            onTap: () => _setTab(_FeatureTab.etfFlow),
          ),
          _FeatureTabButton(
            label: '躺系养基',
            icon: Icons.self_improvement_rounded,
            selected: _tab == _FeatureTab.lazyPortfolio,
            onTap: () => _setTab(_FeatureTab.lazyPortfolio),
          ),
          _FeatureTabButton(
            label: '真·好基',
            icon: Icons.star_rounded,
            selected: _tab == _FeatureTab.goodFund,
            onTap: () => _setTab(_FeatureTab.goodFund),
          ),
        ],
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
                child: ColoredBox(
                  color: Colors.white,
                  child: createIframeView('https://sq.deepq.tech/star/'),
                ),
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
        _ComingSoonFeature(
          title: _tab == _FeatureTab.etfFlow ? 'ETF资金先知' : '躺系养基',
          icon: _tab == _FeatureTab.etfFlow
              ? Icons.bubble_chart_rounded
              : Icons.self_improvement_rounded,
          text: _tab == _FeatureTab.etfFlow
              ? '后续会接入ETF份额、赛道资金流和估值位置，做流入/观望/流出矩阵。'
              : '后续会把持仓、风险偏好和主线标签组合成更省心的基金自动驾驶视图。',
        ),
      ],
    );
  }
}

class _FeatureTabButton extends StatelessWidget {
  const _FeatureTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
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

class _ComingSoonFeature extends StatelessWidget {
  const _ComingSoonFeature({
    required this.title,
    required this.icon,
    required this.text,
  });

  final String title;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return _EmptyState(
      icon: icon,
      title: title,
      subtitle: text,
      actionLabel: '敬请期待',
      onAction: () {},
    );
  }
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
