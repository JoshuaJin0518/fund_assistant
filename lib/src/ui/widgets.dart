part of '../../main.dart';

class _SectorSnapshotPanel extends StatelessWidget {
  const _SectorSnapshotPanel({required this.snapshot});

  final SectorSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final leaderCode = snapshot.leadingStockCode;
    final leaderMarket = snapshot.leadingStockMarket;
    final leaderUrl = leaderCode == null || leaderCode.isEmpty
        ? ''
        : 'https://quote.eastmoney.com/unify/r/${leaderMarket ?? 0}.$leaderCode';
    return _AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  snapshot.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _openSource(context, snapshot.sourceUrl),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('板块来源'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricTile(
                  label: '成交额',
                  value: _moneyAmountText(snapshot.turnoverAmountYuan),
                  hint: '东方财富板块快照',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  label: '主力净流入',
                  value: _moneyAmountText(
                    snapshot.mainNetInflowYuan,
                    signed: true,
                  ),
                  hint: '板块资金流向',
                  accentColor: _changeColorFor(
                    context,
                    snapshot.mainNetInflowYuan,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  label: '热度变化',
                  value: _signedPercent(snapshot.changePct),
                  hint:
                      '上涨${snapshot.upCount ?? '--'} / 下跌${snapshot.downCount ?? '--'}',
                  accentColor: _changeColorFor(context, snapshot.changePct),
                ),
              ),
            ],
          ),
          if ((snapshot.leadingStockName ?? '').isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                _Badge(
                  text:
                      '领涨股 ${snapshot.leadingStockName} ${_signedPercent(snapshot.leadingStockChangePct)}',
                  background: palette.selectedSurface,
                  foreground: palette.accentStrong,
                ),
                if (leaderUrl.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => _openSource(context, leaderUrl),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('查看个股'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ConclusionCard extends StatelessWidget {
  const _ConclusionCard({required this.brief});

  final CpoBrief brief;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final decision = brief.effectiveActionDecision;
    final sentiment = decision.sentiment ?? brief.sentiment;
    final sentimentColor = _sentimentColor(sentiment);
    return _AppPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '交易结论',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              _Badge(
                text: briefSentimentLabel(sentiment),
                background: sentimentColor.withValues(alpha: 0.12),
                foreground: sentimentColor,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.selectedSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border(left: BorderSide(color: palette.accent, width: 4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  briefSentimentLabel(sentiment),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: palette.accentStrong,
                  ),
                ),
                const SizedBox(height: 6),
                _AiMarkdownText(
                  decision.suggestedAction.trim().isEmpty
                      ? brief.coreReason
                      : decision.suggestedAction,
                  height: 1.55,
                  color: palette.accentStrong,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _LabeledParagraph(label: '仓位倾向', text: decision.positionBias),
          _LabeledParagraph(label: '触发条件', text: decision.triggerCondition),
          _LabeledParagraph(
            label: '证据链',
            text: decision.evidenceChain,
            showDivider: false,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _Badge(
                text: brief.engine,
                background: palette.selectedSurface,
                foreground: palette.accentStrong,
              ),
              _Badge(
                text: dataQualityLabel(brief.dataQuality),
                background: _dataQualityColor(
                  brief.dataQuality,
                ).withValues(alpha: 0.13),
                foreground: _dataQualityColor(brief.dataQuality),
              ),
              _Badge(
                text: '最大风险：${decision.maxRisk}',
                background: palette.warningBg,
                foreground: palette.warningText,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '仅供观察和复盘，不构成投资建议；请结合自身风险承受能力独立判断。',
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

class _AiAnalysisPanel extends StatelessWidget {
  const _AiAnalysisPanel({
    required this.markdown,
    required this.isStreaming,
    this.statusMessage,
  });

  final String markdown;
  final bool isStreaming;
  final String? statusMessage;

  @override
  Widget build(BuildContext context) {
    final content = markdown.trim();
    final palette = _paletteOf(context);
    return _AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (isStreaming) ...<Widget>[
            Row(
              children: <Widget>[
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text(
                  'AI正在分析',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          if (content.isEmpty)
            Text(
              statusMessage ?? 'AI正在分析',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
            )
          else
            _AiMarkdownText(content, height: 1.65, selectable: !isStreaming),
        ],
      ),
    );
  }
}

class _AiProcessPanel extends StatelessWidget {
  const _AiProcessPanel({
    required this.webSearchEnabled,
    required this.events,
    required this.reasoningSummary,
    required this.progress,
    required this.isStreaming,
    required this.isExpanded,
    required this.hasConclusion,
    required this.onToggleExpanded,
  });

  final bool webSearchEnabled;
  final List<String> events;
  final String reasoningSummary;
  final AiAnalysisProgress progress;
  final bool isStreaming;
  final bool isExpanded;
  final bool hasConclusion;
  final VoidCallback onToggleExpanded;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final summary = reasoningSummary.trim();
    final statusText = _buildStatusText(summary);
    final shouldShowProgress = progress.phase != AiAnalysisPhase.idle;
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: const BorderRadius.all(Radius.circular(24)),
              onTap: onToggleExpanded,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: palette.selectedSurface,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.travel_explore_rounded,
                        color: palette.accentStrong,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '模型搜索与推理过程',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            statusText,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: palette.textSecondary,
                                  height: 1.45,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: palette.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: isExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Divider(height: 1),
                        const SizedBox(height: 16),
                        if (shouldShowProgress) ...<Widget>[
                          _AiProgressView(progress: progress),
                          const SizedBox(height: 18),
                        ],
                        Text(
                          '联网搜索',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: palette.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 10),
                        ..._buildSearchContent(context),
                        const SizedBox(height: 18),
                        Text(
                          '推理摘要',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: palette.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          summary.isEmpty
                              ? (isStreaming ? '正在等待推理摘要...' : '暂无')
                              : summary,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                height: 1.6,
                                color: palette.textPrimary,
                              ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  String _buildStatusText(String summary) {
    if (progress.phase != AiAnalysisPhase.idle) {
      final elapsed = _formatElapsedSeconds(progress.elapsedSeconds);
      final percent = (progress.progress.clamp(0, 1) * 100).round();
      return '${progress.title} · 约 $percent% · 已等待 $elapsed';
    }
    final searchStatus = webSearchEnabled
        ? (events.isEmpty
              ? (isStreaming ? '搜索中' : '暂无搜索动作')
              : '${events.length} 条搜索动作')
        : '未启用联网搜索';
    final reasoningStatus = summary.isEmpty
        ? (isStreaming ? '推理中' : '暂无推理摘要')
        : '已生成推理摘要';
    final suffix = hasConclusion ? ' · 已拿到模型结论' : '';
    return '$searchStatus · $reasoningStatus$suffix';
  }

  List<Widget> _buildSearchContent(BuildContext context) {
    final palette = _paletteOf(context);
    if (!webSearchEnabled) {
      return <Widget>[_buildMutedLine(context, '本次未启用联网搜索。')];
    }
    if (events.isEmpty) {
      return <Widget>[
        _buildMutedLine(context, isStreaming ? '正在等待联网搜索动作...' : '暂无'),
      ];
    }
    return events
        .map(
          (event) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Icon(
                    Icons.travel_explore_rounded,
                    size: 16,
                    color: palette.accentStrong,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    event,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      height: 1.55,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        )
        .toList();
  }

  Widget _buildMutedLine(BuildContext context, String text) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: _paletteOf(context).textSecondary,
      ),
    );
  }
}

class _AiProgressView extends StatelessWidget {
  const _AiProgressView({required this.progress});

  final AiAnalysisProgress progress;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final value = progress.progress.clamp(0, 1).toDouble();
    final elapsed = _formatElapsedSeconds(progress.elapsedSeconds);
    final stepIndex = _aiProgressStepIndex(progress.phase);
    final failed = progress.phase == AiAnalysisPhase.failed;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                failed
                    ? Icons.error_outline_rounded
                    : progress.phase == AiAnalysisPhase.completed
                    ? Icons.check_circle_rounded
                    : Icons.auto_awesome_rounded,
                size: 20,
                color: failed
                    ? palette.dangerText
                    : progress.phase == AiAnalysisPhase.completed
                    ? palette.successText
                    : palette.accentStrong,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  progress.title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              _Badge(
                text: '${(value * 100).round()}% · $elapsed',
                background: failed ? palette.dangerBg : palette.selectedSurface,
                foreground: failed ? palette.dangerText : palette.accentStrong,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 8,
              backgroundColor: palette.surfaceMuted,
              valueColor: AlwaysStoppedAnimation<Color>(
                failed ? palette.dangerText : palette.accent,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            progress.detail,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textSecondary,
              height: 1.45,
            ),
          ),
          if (progress.isActive) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: Color(0xFFB54708),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '请耐心等候，切入后台可能会导致任务失败。',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF7C4D12),
                      height: 1.45,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _aiProgressStepLabels.asMap().entries.map((entry) {
              final index = entry.key;
              final isDone =
                  progress.phase == AiAnalysisPhase.completed ||
                  (!failed && index < stepIndex);
              final isCurrent = index == stepIndex && !isDone;
              return _AiProgressStepChip(
                label: entry.value,
                done: isDone,
                current: isCurrent,
                failed: failed && isCurrent,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _AiProgressStepChip extends StatelessWidget {
  const _AiProgressStepChip({
    required this.label,
    required this.done,
    required this.current,
    required this.failed,
  });

  final String label;
  final bool done;
  final bool current;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final color = failed
        ? palette.dangerText
        : done
        ? palette.successText
        : current
        ? palette.accentStrong
        : palette.textSecondary;
    final background = failed
        ? palette.dangerBg
        : done
        ? palette.successBg
        : current
        ? palette.selectedSurface
        : palette.surfaceMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            failed
                ? Icons.error_outline_rounded
                : done
                ? Icons.check_rounded
                : current
                ? Icons.hourglass_top_rounded
                : Icons.circle_outlined,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

const List<String> _aiProgressStepLabels = <String>[
  '采集材料',
  '组装 Prompt',
  '等待模型',
  '联网核验',
  '推理整合',
  '生成正文',
  '融合简报',
];

int _aiProgressStepIndex(AiAnalysisPhase phase) {
  switch (phase) {
    case AiAnalysisPhase.idle:
    case AiAnalysisPhase.collectingData:
      return 0;
    case AiAnalysisPhase.preparingPrompt:
      return 1;
    case AiAnalysisPhase.waitingForModel:
      return 2;
    case AiAnalysisPhase.webSearching:
      return 3;
    case AiAnalysisPhase.reasoning:
      return 4;
    case AiAnalysisPhase.streamingAnswer:
      return 5;
    case AiAnalysisPhase.finalizing:
    case AiAnalysisPhase.completed:
    case AiAnalysisPhase.failed:
      return 6;
  }
}

String _formatElapsedSeconds(int seconds) {
  if (seconds < 60) {
    return '${seconds}s';
  }
  final minutes = seconds ~/ 60;
  final remainder = seconds % 60;
  return '${minutes}m ${remainder.toString().padLeft(2, '0')}s';
}

class _FundSnapshotPanel extends StatelessWidget {
  const _FundSnapshotPanel({
    required this.controller,
    required this.fund,
    required this.snapshot,
    required this.observation,
    required this.communityInsight,
    required this.position,
    required this.expanded,
    required this.quoteByCode,
    required this.quoteByName,
    required this.isRefreshingQuotes,
    required this.isTradingSession,
    required this.selectedRange,
    required this.onToggleExpanded,
    required this.onSelectRange,
    required this.onEditPosition,
    required this.onRemove,
  });

  final AppController controller;
  final TrackedFund fund;
  final FundSnapshot? snapshot;
  final FundObservation? observation;
  final FundCommunityInsight? communityInsight;
  final FundPosition? position;
  final bool expanded;
  final Map<String, StockQuote> quoteByCode;
  final Map<String, StockQuote> quoteByName;
  final bool isRefreshingQuotes;
  final bool isTradingSession;
  final _FundTrendRange selectedRange;
  final VoidCallback onToggleExpanded;
  final ValueChanged<_FundTrendRange> onSelectRange;
  final VoidCallback onEditPosition;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final holdings = snapshot?.holdings ?? const <FundHolding>[];
    final visibleHoldings = expanded
        ? holdings.take(10).toList()
        : holdings.take(4).toList();
    final navHistory = _ascendingNavHistory(
      snapshot?.navHistory ?? const <FundNavPoint>[],
    );
    final filteredHistory = _historyForRange(navHistory, selectedRange);
    final trendReturn = _historyReturn(filteredHistory);
    final latestChangePct = _latestFundChangePct(snapshot);
    final latestNavChangePct = _latestNavChangePct(snapshot);
    final positionMetrics = _buildPositionMetrics(snapshot, position);
    final headerBadges = <Widget>[
      if (fund.isPriority)
        _Badge(
          text: '重点跟踪',
          background: palette.selectedSurface,
          foreground: palette.accentStrong,
        ),
      if (observation != null)
        _Badge(
          text: observation!.impact,
          background: _impactColor(observation!.impact).withValues(alpha: 0.14),
          foreground: _impactColor(observation!.impact),
        ),
      if (communityInsight != null && communityInsight!.hasData) ...<Widget>[
        _Badge(
          text:
              '讨论 ${communityInsight!.postCount}帖/${communityInsight!.replyCount}评',
          background: palette.selectedSurface,
          foreground: palette.accentStrong,
        ),
        _Badge(
          text: '焦虑 ${communityInsight!.holdingAnxietyScore}',
          background: palette.warningBg,
          foreground: palette.warningText,
        ),
        _Badge(
          text: '赎回 ${communityInsight!.redemptionTendencyScore}',
          background: palette.dangerBg,
          foreground: palette.dangerText,
        ),
      ],
    ];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: palette.border.withValues(alpha: 0.55)),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: fund.isPriority
                        ? palette.selectedSurface
                        : palette.surfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    fund.isPriority
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: palette.accentStrong,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        snapshot?.name ?? fund.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontSize: 18,
                              height: 1.18,
                              letterSpacing: 0,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          Text(
                            '#${fund.code}',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: palette.textSecondary,
                                  fontSize: 14,
                                  letterSpacing: 0,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          if (snapshot?.estimateTime != null) ...<Widget>[
                            const SizedBox(width: 5),
                            Icon(
                              Icons.verified_rounded,
                              size: 16,
                              color: palette.successText,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _TinyIconButton(
                      icon: Icons.settings_rounded,
                      background: palette.surfaceAlt,
                      foreground: palette.accentStrong,
                      onTap: onEditPosition,
                    ),
                    const SizedBox(width: 8),
                    _TinyIconButton(
                      icon: Icons.delete_rounded,
                      background: palette.dangerBg,
                      foreground: palette.dangerText,
                      onTap: onRemove,
                    ),
                  ],
                ),
              ],
            ),
            if (headerBadges.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 52),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: headerBadges,
                ),
              ),
            ],
            if (snapshot?.estimateTime != null) ...<Widget>[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 52),
                child: _EstimateTimeText(value: snapshot!.estimateTime!),
              ),
            ],
            if ((snapshot?.company ?? '').isNotEmpty ||
                (snapshot?.manager ?? '').isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 52),
                child: Text(
                  [
                    if ((snapshot?.company ?? '').isNotEmpty) snapshot!.company,
                    if ((snapshot?.manager ?? '').isNotEmpty) snapshot!.manager,
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
                ),
              ),
            ],
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 620 ? 4 : 2;
                final gap = 10.0;
                final itemWidth =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: <Widget>[
                    SizedBox(
                      width: itemWidth,
                      child: _FundMetricCell(
                        label: '单位净值',
                        value: _decimalText(snapshot?.latestNav),
                        valueColor: palette.textPrimary,
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _FundMetricCell(
                        label: '净值日涨跌',
                        value: _signedPercent(latestNavChangePct),
                        valueColor: _changeColorFor(
                          context,
                          latestNavChangePct,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _FundMetricCell(
                        label: '估值净值',
                        value: _decimalText(snapshot?.estimatedNav),
                        valueColor: palette.textPrimary,
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _FundMetricCell(
                        label: '估值涨跌幅',
                        value: _signedPercent(latestChangePct),
                        valueColor: _changeColorFor(context, latestChangePct),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            if (positionMetrics.isConfigured)
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 540 ? 3 : 1;
                  final gap = 12.0;
                  final itemWidth = columns == 1
                      ? constraints.maxWidth
                      : (constraints.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: <Widget>[
                      SizedBox(
                        width: itemWidth,
                        child: _PositionMetricCell(
                          label: '持仓金额',
                          value: _currencyText(positionMetrics.marketValue),
                          valueColor: palette.textPrimary,
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: _PositionMetricCell(
                          label: '当日收益',
                          value: _currencyText(
                            positionMetrics.dailyProfit,
                            signed: true,
                          ),
                          valueColor: _changeColorFor(
                            context,
                            positionMetrics.dailyProfit,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: _PositionMetricCell(
                          label: '持有收益',
                          value: _currencyText(
                            positionMetrics.totalProfit,
                            signed: true,
                          ),
                          valueColor: _changeColorFor(
                            context,
                            positionMetrics.totalProfit,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              )
            else
              _PositionPromptCard(onTap: onEditPosition),
            if (communityInsight != null &&
                communityInsight!.hasData) ...<Widget>[
              const SizedBox(height: 18),
              _FundCommunitySummary(insight: communityInsight!),
            ],
            const SizedBox(height: 18),
            if (navHistory.length >= 2) ...<Widget>[
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Text(
                    '业绩走势',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_trendRangeLabel(selectedRange)}涨跌幅 ${_signedPercent(trendReturn)}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: _changeColorFor(context, trendReturn),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 220,
                child: _FundTrendChart(points: filteredHistory),
              ),
              const SizedBox(height: 12),
              _RangeTabs(
                selectedRange: selectedRange,
                onChanged: onSelectRange,
              ),
              const SizedBox(height: 18),
            ],
            Row(
              children: <Widget>[
                Text(
                  '前10重仓股票',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 8),
                if ((snapshot?.reportDate ?? '').isNotEmpty)
                  Text(
                    snapshot!.reportDate!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                const Spacer(),
                Text(
                  '当日涨跌 / 占比',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (visibleHoldings.isEmpty)
              Text(
                '暂无披露持仓。',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: palette.textTertiary),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 620 ? 2 : 1;
                  final gap = 12.0;
                  final itemWidth = columns == 1
                      ? constraints.maxWidth
                      : (constraints.maxWidth - gap) / 2;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: visibleHoldings.map((holding) {
                      final quote =
                          quoteByCode[holding.stockCode] ??
                          quoteByName[holding.stockName];
                      return SizedBox(
                        width: itemWidth,
                        child: _HoldingTile(
                          holding: holding,
                          quote: quote,
                          isRefreshingQuotes: isRefreshingQuotes,
                          isTradingSession: isTradingSession,
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            if (holdings.length > 4) ...<Widget>[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onToggleExpanded,
                  icon: Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                  ),
                  label: Text(expanded ? '收起重仓股' : '展开全部重仓股'),
                ),
              ),
            ] else
              const SizedBox(height: 8),
            if (observation != null) ...<Widget>[
              const SizedBox(height: 16),
              Text(
                observation!.rationale,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  height: 1.55,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                observation!.basis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.textTertiary,
                  height: 1.45,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FundPositionMetrics {
  const _FundPositionMetrics({
    this.isConfigured = false,
    this.marketValue,
    this.dailyProfit,
    this.totalProfit,
  });

  final bool isConfigured;
  final double? marketValue;
  final double? dailyProfit;
  final double? totalProfit;
}

class _FundPositionDraft {
  const _FundPositionDraft({
    this.mode = FundPositionInputMode.amount,
    this.inputValue = 0,
    this.cumulativeProfit,
    this.clearPosition = false,
  });

  final FundPositionInputMode mode;
  final double inputValue;
  final double? cumulativeProfit;
  final bool clearPosition;
}

class _FundPositionDialog extends StatefulWidget {
  const _FundPositionDialog({
    required this.fund,
    required this.snapshot,
    required this.position,
  });

  final TrackedFund fund;
  final FundSnapshot? snapshot;
  final FundPosition? position;

  @override
  State<_FundPositionDialog> createState() => _FundPositionDialogState();
}

class _FundPositionDialogState extends State<_FundPositionDialog> {
  late FundPositionInputMode _mode;
  late final TextEditingController _amountController;
  late final TextEditingController _sharesController;
  late final TextEditingController _profitController;
  String? _errorText;

  double? get _referenceNav =>
      widget.snapshot?.latestNav ?? widget.snapshot?.estimatedNav;

  @override
  void initState() {
    super.initState();
    _mode = widget.position?.inputMode ?? FundPositionInputMode.amount;
    final referenceNav = _referenceNav;
    final marketValue = widget.position?.marketValue(referenceNav);
    final totalProfit = widget.position?.totalProfit(referenceNav);
    _amountController = TextEditingController(
      text: marketValue == null ? '' : marketValue.toStringAsFixed(2),
    );
    _sharesController = TextEditingController(
      text: widget.position?.shares == null
          ? ''
          : widget.position!.shares!.toStringAsFixed(2),
    );
    _profitController = TextEditingController(
      text: totalProfit == null ? '' : totalProfit.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _sharesController.dispose();
    _profitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final referenceNav = _referenceNav;
    final valueController = _mode == FundPositionInputMode.amount
        ? _amountController
        : _sharesController;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 600),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: palette.border),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: palette.shadow,
              blurRadius: 36,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.settings_rounded, size: 28),
                const SizedBox(width: 12),
                Text(
                  '设置持仓',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.snapshot?.name ?? widget.fund.name,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '#${widget.fund.code}',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: palette.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (referenceNav != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceAlt,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: RichText(
                      text: TextSpan(
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                        children: <InlineSpan>[
                          const TextSpan(text: '最新净值：'),
                          TextSpan(
                            text: _decimalText(referenceNav),
                            style: TextStyle(color: palette.accentStrong),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                Expanded(
                  child: _DialogModeButton(
                    label: '按金额',
                    selected: _mode == FundPositionInputMode.amount,
                    onTap: () {
                      setState(() {
                        _mode = FundPositionInputMode.amount;
                        _errorText = null;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DialogModeButton(
                    label: '按份额',
                    selected: _mode == FundPositionInputMode.shares,
                    onTap: () {
                      setState(() {
                        _mode = FundPositionInputMode.shares;
                        _errorText = null;
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              _mode == FundPositionInputMode.amount ? '持有金额 *' : '持有份额 *',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: valueController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                hintText: _mode == FundPositionInputMode.amount
                    ? '请输入持有总金额'
                    : '请输入持有总份额',
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              '持有收益',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _profitController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: const InputDecoration(hintText: '请输入持有总收益（可为负）'),
            ),
            const SizedBox(height: 20),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: referenceNav == null ? null : _handleSave,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF57B8E6),
                    ),
                    child: const Text('保存'),
                  ),
                ),
              ],
            ),
            if (widget.position?.isConfigured == true) ...<Widget>[
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(const _FundPositionDraft(clearPosition: true)),
                  child: const Text('清除当前持仓'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _handleSave() {
    final rawInput =
        (_mode == FundPositionInputMode.amount
                ? _amountController.text
                : _sharesController.text)
            .replaceAll(',', '')
            .replaceAll('¥', '')
            .trim();
    final inputValue = double.tryParse(rawInput);
    if (inputValue == null || inputValue <= 0) {
      setState(() {
        _errorText = _mode == FundPositionInputMode.amount
            ? '请输入有效的持有金额'
            : '请输入有效的持有份额';
      });
      return;
    }
    final rawProfit = _profitController.text.replaceAll(',', '').trim();
    final profit = rawProfit.isEmpty ? null : double.tryParse(rawProfit);
    Navigator.of(context).pop(
      _FundPositionDraft(
        mode: _mode,
        inputValue: inputValue,
        cumulativeProfit: profit,
      ),
    );
  }
}

class _DialogModeButton extends StatelessWidget {
  const _DialogModeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? palette.selectedSurface : palette.surfaceAlt,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: selected ? palette.accentStrong : palette.textSecondary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundActionButton extends StatelessWidget {
  const _RoundActionButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 52,
  });

  final Widget icon;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final radius = math.max(14.0, size * 0.34);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: onTap == null ? palette.surfaceMuted : palette.surfaceAlt,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: palette.border.withValues(alpha: 0.55)),
        ),
        child: Center(child: icon),
      ),
    );
  }
}

class _FundFilterChip extends StatelessWidget {
  const _FundFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? palette.selectedSurface : palette.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          '$label ($count)',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: selected ? palette.accentStrong : palette.textSecondary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.text,
    required this.foreground,
    required this.background,
  });

  final IconData icon;
  final String text;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LayoutToggle extends StatelessWidget {
  const _LayoutToggle({required this.gridMode, required this.onChanged});

  final bool gridMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _LayoutToggleButton(
            icon: Icons.grid_view_rounded,
            selected: gridMode,
            onTap: () => onChanged(true),
          ),
          _LayoutToggleButton(
            icon: Icons.view_agenda_rounded,
            selected: !gridMode,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _LayoutToggleButton extends StatelessWidget {
  const _LayoutToggleButton({
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected ? palette.accentStrong : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          size: 18,
          color: selected
              ? (palette.isDark ? const Color(0xFF06121F) : Colors.white)
              : palette.textTertiary,
        ),
      ),
    );
  }
}

class _EstimateTimeText extends StatelessWidget {
  const _EstimateTimeText({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          '估值时间 ${_compactEstimateTime(value)}',
          maxLines: 1,
          textAlign: TextAlign.left,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: palette.textSecondary,
            fontSize: 12,
            letterSpacing: 0,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

String _compactEstimateTime(String value) {
  final match = RegExp(
    r'(\d{4})-(\d{2})-(\d{2})\s+(\d{2}:\d{2})',
  ).firstMatch(value);
  if (match == null) {
    return value;
  }
  return '${match.group(2)}-${match.group(3)} ${match.group(4)}';
}

class _TinyIconButton extends StatelessWidget {
  const _TinyIconButton({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, size: 20, color: foreground),
      ),
    );
  }
}

class _FundMetricCell extends StatelessWidget {
  const _FundMetricCell({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _PositionMetricCell extends StatelessWidget {
  const _PositionMetricCell({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _PositionPromptCard extends StatelessWidget {
  const _PositionPromptCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.surfaceAlt,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.tune_rounded, color: palette.accentStrong),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '未设置持仓，点击后可计算持仓金额、当日收益和持有收益。',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: palette.textSecondary,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Icon(Icons.chevron_right_rounded, color: palette.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _HoldingTile extends StatelessWidget {
  const _HoldingTile({
    required this.holding,
    required this.quote,
    required this.isRefreshingQuotes,
    required this.isTradingSession,
  });

  final FundHolding holding;
  final StockQuote? quote;
  final bool isRefreshingQuotes;
  final bool isTradingSession;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final quoteColor = _changeColorFor(context, quote?.changePct);
    final changeText = quote?.changePct == null
        ? isRefreshingQuotes
              ? '行情同步中'
              : isTradingSession
              ? '报价暂不可用'
              : '休市待同步'
        : _signedPercent(quote?.changePct);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              holding.stockName,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: quote?.changePct == null
                  ? palette.surfaceMuted
                  : quoteColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              changeText,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: quote?.changePct == null
                    ? palette.textTertiary
                    : quoteColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${holding.weightPct?.toStringAsFixed(2) ?? '--'}%',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: palette.accentStrong,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _FundTrendChart extends StatefulWidget {
  const _FundTrendChart({required this.points});

  final List<FundNavPoint> points;

  @override
  State<_FundTrendChart> createState() => _FundTrendChartState();
}

class _FundTrendChartState extends State<_FundTrendChart> {
  int? _selectedIndex;

  void _selectAt(Offset localPosition, Size size) {
    if (widget.points.length < 2) {
      return;
    }
    final chartRect = _TrendChartPainter.chartRectFor(size);
    final ratio = ((localPosition.dx - chartRect.left) / chartRect.width)
        .clamp(0.0, 1.0)
        .toDouble();
    final index = (ratio * (widget.points.length - 1)).round();
    if (_selectedIndex == index) {
      return;
    }
    setState(() {
      _selectedIndex = index;
    });
  }

  void _clearSelection() {
    if (_selectedIndex == null) {
      return;
    }
    setState(() {
      _selectedIndex = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.points.length < 2) {
      return const SizedBox.shrink();
    }
    final palette = _paletteOf(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPressStart: (details) =>
                _selectAt(details.localPosition, size),
            onLongPressMoveUpdate: (details) =>
                _selectAt(details.localPosition, size),
            onLongPressEnd: (_) => _clearSelection(),
            onHorizontalDragStart: (details) =>
                _selectAt(details.localPosition, size),
            onHorizontalDragUpdate: (details) =>
                _selectAt(details.localPosition, size),
            onHorizontalDragEnd: (_) => _clearSelection(),
            child: CustomPaint(
              painter: _TrendChartPainter(
                points: widget.points,
                selectedIndex: _selectedIndex,
                labelStyle: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
                gridColor: palette.divider,
                lineColor: palette.dangerText,
                crosshairColor: palette.textTertiary,
                pointBorderColor: palette.surfaceAlt,
                tooltipBackground: palette.isDark
                    ? palette.surfaceMuted.withValues(alpha: 0.96)
                    : const Color(0xDD0F172A),
                tooltipForeground: palette.isDark
                    ? palette.textPrimary
                    : Colors.white,
              ),
              size: Size.infinite,
            ),
          );
        },
      ),
    );
  }
}

class _RangeTabs extends StatelessWidget {
  const _RangeTabs({required this.selectedRange, required this.onChanged});

  final _FundTrendRange selectedRange;
  final ValueChanged<_FundTrendRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    const ranges = <_FundTrendRange>[
      _FundTrendRange.month1,
      _FundTrendRange.month3,
      _FundTrendRange.month6,
      _FundTrendRange.year1,
      _FundTrendRange.year3,
      _FundTrendRange.inception,
    ];
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: ranges.map((range) {
          final active = range == selectedRange;
          return Expanded(
            child: InkWell(
              onTap: () => onChanged(range),
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: active ? palette.selectedSurface : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  _trendRangeLabel(range),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: active ? palette.accentStrong : palette.textTertiary,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _TrendChartPainter extends CustomPainter {
  _TrendChartPainter({
    required this.points,
    required this.selectedIndex,
    required this.gridColor,
    required this.lineColor,
    required this.crosshairColor,
    required this.pointBorderColor,
    required this.tooltipBackground,
    required this.tooltipForeground,
    this.labelStyle,
  });

  final List<FundNavPoint> points;
  final int? selectedIndex;
  final Color gridColor;
  final Color lineColor;
  final Color crosshairColor;
  final Color pointBorderColor;
  final Color tooltipBackground;
  final Color tooltipForeground;
  final TextStyle? labelStyle;

  static Rect chartRectFor(Size size) {
    return Rect.fromLTWH(
      46,
      14,
      math.max(size.width - 58, 1),
      math.max(size.height - 42, 1),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) {
      return;
    }
    final baseNav = points.first.unitNav <= 0 ? 1.0 : points.first.unitNav;
    final values = points
        .map((point) => (point.unitNav / baseNav - 1) * 100)
        .toList();
    var minValue = values.reduce(math.min);
    var maxValue = values.reduce(math.max);
    minValue = math.min(minValue, 0);
    maxValue = math.max(maxValue, 0);
    final padding = math.max((maxValue - minValue).abs() * 0.12, 0.35);
    minValue -= padding;
    maxValue += padding;
    final range = math.max(maxValue - minValue, 0.0001);
    final chartRect = chartRectFor(size);
    final path = Path();
    final fillPath = Path();

    for (var i = 0; i < points.length; i++) {
      final x = chartRect.left + chartRect.width * i / (points.length - 1);
      final normalized = (values[i] - minValue) / range;
      final y = chartRect.top + chartRect.height * (1 - normalized);
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, chartRect.bottom);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(chartRect.right, chartRect.bottom);
    fillPath.close();

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i < 5; i++) {
      final y = chartRect.top + chartRect.height * i / 4;
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        gridPaint,
      );
      final value = maxValue - range * i / 4;
      _drawText(
        canvas,
        _axisPercent(value),
        Offset(0, y - 8),
        style: labelStyle,
      );
    }
    _drawText(
      canvas,
      _shortDate(points.first.date),
      Offset(chartRect.left, chartRect.bottom + 6),
      style: labelStyle,
    );
    _drawText(
      canvas,
      _shortDate(points[points.length ~/ 2].date),
      Offset(chartRect.left + chartRect.width / 2 - 20, chartRect.bottom + 6),
      style: labelStyle,
    );
    _drawText(
      canvas,
      _shortDate(points.last.date),
      Offset(chartRect.right - 36, chartRect.bottom + 6),
      style: labelStyle,
    );

    final gradient = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          lineColor.withValues(alpha: 0.26),
          lineColor.withValues(alpha: 0.04),
        ],
      ).createShader(chartRect);
    canvas.drawPath(fillPath, gradient);

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);

    final selected = selectedIndex;
    if (selected == null || selected < 0 || selected >= points.length) {
      return;
    }
    final selectedX =
        chartRect.left + chartRect.width * selected / (points.length - 1);
    final selectedY =
        chartRect.top +
        chartRect.height * (1 - (values[selected] - minValue) / range);
    final crosshairPaint = Paint()
      ..color = crosshairColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(selectedX, chartRect.top),
      Offset(selectedX, chartRect.bottom),
      crosshairPaint,
    );
    canvas.drawLine(
      Offset(chartRect.left, selectedY),
      Offset(chartRect.right, selectedY),
      crosshairPaint,
    );
    canvas.drawCircle(
      Offset(selectedX, selectedY),
      5,
      Paint()..color = lineColor,
    );
    canvas.drawCircle(
      Offset(selectedX, selectedY),
      8,
      Paint()
        ..color = pointBorderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    final tooltipText =
        '${points[selected].date}  ${_axisPercent(values[selected])}  净值 ${points[selected].unitNav.toStringAsFixed(4)}';
    _drawTooltip(canvas, size, selectedX, selectedY, tooltipText);
  }

  @override
  bool shouldRepaint(covariant _TrendChartPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.labelStyle != labelStyle ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.crosshairColor != crosshairColor ||
        oldDelegate.pointBorderColor != pointBorderColor ||
        oldDelegate.tooltipBackground != tooltipBackground ||
        oldDelegate.tooltipForeground != tooltipForeground;
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset, {
    TextStyle? style,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: style ?? const TextStyle(fontSize: 11, color: Color(0xFF667085)),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 92);
    painter.paint(canvas, offset);
  }

  void _drawTooltip(
    Canvas canvas,
    Size size,
    double anchorX,
    double anchorY,
    String text,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ).copyWith(color: tooltipForeground),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(size.width - 24, 80));
    final width = painter.width + 18;
    final height = painter.height + 12;
    final maxLeft = math.max(4.0, size.width - width - 4);
    final maxTop = math.max(4.0, size.height - height - 4);
    final left = (anchorX - width / 2).clamp(4.0, maxLeft).toDouble();
    final top = (anchorY - height - 14).clamp(4.0, maxTop).toDouble();
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, width, height),
      const Radius.circular(10),
    );
    canvas.drawRRect(rect, Paint()..color = tooltipBackground);
    painter.paint(canvas, Offset(left + 9, top + 6));
  }

  String _axisPercent(double value) {
    final prefix = value >= 0 ? '+' : '';
    return '$prefix${value.toStringAsFixed(2)}%';
  }
}

class _QuoteTile extends StatelessWidget {
  const _QuoteTile({required this.quote});

  final StockQuote quote;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final color = _changeColorFor(context, quote.changePct);
    final displayName = stockDisplayNameForCode(
      quote.code,
      fallbackName: quote.name,
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.divider)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  displayName,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  quote.code,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                _decimalText(quote.currentPrice, digits: 2),
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                _signedPercent(quote.changePct),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: 82,
            child: Text(
              _tradeAmountText(quote.tradeAmountYuan),
              textAlign: TextAlign.right,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignalTile extends StatelessWidget {
  const _SignalTile({required this.signal});

  final NewsSignal signal;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final published = DateTime.tryParse(signal.publishedAt)?.toLocal();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.divider)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: palette.accent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  signal.title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${signal.source} · ${signal.targetName} · ${signal.credibility}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
                ),
                if (signal.url.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      TextButton.icon(
                        onPressed: () => _openSource(context, signal.url),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('打开来源'),
                      ),
                      TextButton.icon(
                        onPressed: () => _copyToClipboard(context, signal.url),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('复制链接'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            published == null ? signal.source : formatCnDate(published),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _CorePointTile extends StatelessWidget {
  const _CorePointTile({required this.point});

  final CorePoint point;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.divider)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(top: 5),
            decoration: const BoxDecoration(
              color: Color(0xFF639922),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _AiMarkdownText(point.judgement, height: 1.55),
                const SizedBox(height: 6),
                _AiMarkdownText(
                  '${point.event} ${point.logic}',
                  height: 1.55,
                  color: palette.textSecondary,
                ),
                const SizedBox(height: 6),
                _AiMarkdownText(point.sourceLabel, color: palette.textTertiary),
                if (point.sourceUrl.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      TextButton.icon(
                        onPressed: () => _openSource(context, point.sourceUrl),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('打开来源'),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            _copyToClipboard(context, point.sourceUrl),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('复制链接'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StockMoveTile extends StatelessWidget {
  const _StockMoveTile({required this.item});

  final StockMove item;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _AiMarkdownText(
            item.code.isEmpty ? item.name : '${item.name} · ${item.code}',
            weight: FontWeight.w700,
            size: Theme.of(context).textTheme.bodyLarge?.fontSize,
          ),
          const SizedBox(height: 6),
          _AiMarkdownText(item.summary, color: palette.textSecondary),
          const SizedBox(height: 6),
          _AiMarkdownText(item.judgement, height: 1.5),
        ],
      ),
    );
  }
}

class _StockSelectionPanel extends StatefulWidget {
  const _StockSelectionPanel({
    required this.summary,
    required this.holdingFocusStocks,
    required this.sectorLeaderStocks,
  });

  final String summary;
  final List<RepresentativeStock> holdingFocusStocks;
  final List<RepresentativeStock> sectorLeaderStocks;

  @override
  State<_StockSelectionPanel> createState() => _StockSelectionPanelState();
}

class _StockSelectionPanelState extends State<_StockSelectionPanel> {
  bool _summaryExpanded = false;

  @override
  void didUpdateWidget(covariant _StockSelectionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.summary != widget.summary) {
      _summaryExpanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final summary = widget.summary.trim();
    return _AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _StockSelectionGroup(
            title: '与你基金相关',
            emptyText: '暂无明确持仓代表股',
            stocks: widget.holdingFocusStocks,
          ),
          const SizedBox(height: 16),
          _StockSelectionGroup(
            title: '板块今日龙头',
            emptyText: '暂无明确板块龙头',
            stocks: widget.sectorLeaderStocks,
          ),
          if (summary.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            InkWell(
              onTap: () {
                setState(() {
                  _summaryExpanded = !_summaryExpanded;
                });
              },
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: palette.textTertiary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '识别说明',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: palette.textSecondary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Icon(
                      _summaryExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: palette.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
            if (_summaryExpanded) ...<Widget>[
              const SizedBox(height: 10),
              _AiMarkdownText(
                summary,
                height: 1.55,
                color: palette.textSecondary,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _StockSelectionGroup extends StatelessWidget {
  const _StockSelectionGroup({
    required this.title,
    required this.emptyText,
    required this.stocks,
  });

  final String title;
  final String emptyText;
  final List<RepresentativeStock> stocks;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: palette.surfaceAlt,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border.withValues(alpha: 0.55)),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 3,
                height: 16,
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (stocks.isNotEmpty)
                _Badge(
                  text: '${stocks.length}只',
                  background: palette.surfaceMuted,
                  foreground: palette.textSecondary,
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (stocks.isEmpty)
          Text(
            emptyText,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: palette.textTertiary),
          )
        else
          Column(
            children: stocks
                .map((stock) => _RepresentativeStockTile(stock: stock))
                .toList(),
          ),
      ],
    );
  }
}

class _RepresentativeStockTile extends StatefulWidget {
  const _RepresentativeStockTile({required this.stock});

  final RepresentativeStock stock;

  @override
  State<_RepresentativeStockTile> createState() =>
      _RepresentativeStockTileState();
}

class _RepresentativeStockTileState extends State<_RepresentativeStockTile>
    with SingleTickerProviderStateMixin {
  bool _detailsExpanded = false;

  @override
  void didUpdateWidget(covariant _RepresentativeStockTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stock.code != widget.stock.code ||
        oldWidget.stock.reason != widget.stock.reason ||
        oldWidget.stock.relatedNewsTitles != widget.stock.relatedNewsTitles) {
      _detailsExpanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final stock = widget.stock;
    final hasDetails =
        stock.reason.trim().isNotEmpty || stock.relatedNewsTitles.isNotEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${stock.name} · ${stock.code}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              _Badge(
                text: '评分 ${stock.totalScore.toStringAsFixed(0)}',
                background: palette.selectedSurface,
                foreground: palette.accentStrong,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (stock.isHoldingFocus)
                _Badge(
                  text: '持仓相关',
                  background: palette.successBg,
                  foreground: palette.successText,
                ),
              if (stock.isSectorLeader)
                _Badge(
                  text: '板块龙头',
                  background: palette.warningBg,
                  foreground: palette.warningText,
                ),
              if (stock.isOverlappedCore)
                _Badge(
                  text: '重合核心',
                  background: palette.selectedSurface,
                  foreground: palette.accentStrong,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '持仓${stock.holdingScore.toStringAsFixed(0)} / 行情${stock.marketScore.toStringAsFixed(0)} / 新闻${stock.newsScore.toStringAsFixed(0)}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
                ),
              ),
              if (hasDetails)
                Semantics(
                  button: true,
                  label: _detailsExpanded ? '收起依据' : '展开依据',
                  child: InkWell(
                    key: ValueKey<String>('stockEvidenceToggle-${stock.code}'),
                    onTap: () {
                      setState(() {
                        _detailsExpanded = !_detailsExpanded;
                      });
                    },
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: AnimatedRotation(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        turns: _detailsExpanded ? 0.5 : 0,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: palette.textTertiary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (hasDetails) ...<Widget>[
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _detailsExpanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          if (stock.reason.trim().isNotEmpty)
                            _AiMarkdownText(stock.reason, height: 1.5),
                          if (stock.relatedNewsTitles.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 6),
                            _AiMarkdownText(
                              '关联信号：${stock.relatedNewsTitles.join('；')}',
                              height: 1.5,
                              color: palette.textSecondary,
                            ),
                          ],
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }
}

class _FundObservationCard extends StatelessWidget {
  const _FundObservationCard({required this.item});

  final FundObservation item;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${item.name} · ${item.code}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              _Badge(
                text: item.impact,
                background: _impactColor(item.impact).withValues(alpha: 0.14),
                foreground: _impactColor(item.impact),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _AiMarkdownText(item.disclosedInfo, color: palette.textTertiary),
          const SizedBox(height: 10),
          _AiMarkdownText(item.rationale, height: 1.55),
          const SizedBox(height: 8),
          _AiMarkdownText(item.basis, color: palette.textTertiary),
        ],
      ),
    );
  }
}

class _CommunityInsightCard extends StatelessWidget {
  const _CommunityInsightCard({required this.insight});

  final FundCommunityInsight insight;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final color = _communitySentimentColor(insight.overallSentiment);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${insight.fundName} · ${insight.fundCode}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              _Badge(
                text: insight.overallSentiment,
                background: color.withValues(alpha: 0.14),
                foreground: color,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _Badge(
                text: '样本 ${insight.postCount}帖/${insight.replyCount}评',
                background: palette.selectedSurface,
                foreground: palette.accentStrong,
              ),
              _Badge(
                text: '阅读 ${_compactInt(insight.readCount)}',
                background: palette.surfaceMuted,
                foreground: palette.textSecondary,
              ),
              _Badge(
                text: '正面 ${insight.positivePercentage}%',
                background: palette.successBg,
                foreground: palette.successText,
              ),
              _Badge(
                text: '消极 ${insight.negativePercentage}%',
                background: palette.dangerBg,
                foreground: palette.dangerText,
              ),
              _Badge(
                text: '焦虑 ${insight.holdingAnxietyScore}',
                background: palette.warningBg,
                foreground: palette.warningText,
              ),
              _Badge(
                text: '赎回 ${insight.redemptionTendencyScore}',
                background: palette.dangerBg,
                foreground: palette.dangerText,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _AiMarkdownText(insight.summary, height: 1.55),
          const SizedBox(height: 8),
          Text(
            '主题：${insight.topTopics.join('、')}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textTertiary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '认知偏差：${insight.topCognitiveBiases.join('、')}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: palette.textTertiary,
              height: 1.45,
            ),
          ),
          if (insight.representativeSamples.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            ...insight.representativeSamples.map(
              (sample) => _CommunitySampleLine(sample: sample),
            ),
          ],
          if (insight.positiveHighlight.hasData ||
              insight.negativeHighlight.hasData) ...<Widget>[
            const SizedBox(height: 12),
            if (insight.positiveHighlight.hasData)
              _CommunityHighlightTile(
                label: '正面热评',
                highlight: insight.positiveHighlight,
                color: const Color(0xFF0C7B53),
              ),
            if (insight.negativeHighlight.hasData)
              _CommunityHighlightTile(
                label: '消极热评',
                highlight: insight.negativeHighlight,
                color: const Color(0xFFC2410C),
              ),
          ],
        ],
      ),
    );
  }
}

class _CommunityStatusSummary extends StatelessWidget {
  const _CommunityStatusSummary({required this.status});

  final CommunityAnalysisStatus status;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final color = _communityStatusColor(status.kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(_communityStatusIcon(status.kind), color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                status.message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: palette.textSecondary,
                  height: 1.45,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _Badge(
              text: communityAnalysisStatusLabel(status.kind),
              background: color.withValues(alpha: 0.14),
              foreground: color,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _Badge(
              text: '基金 ${status.fundCount}',
              background: palette.selectedSurface,
              foreground: palette.accentStrong,
            ),
            _Badge(
              text: '样本 ${status.postCount}帖/${status.replyCount}评',
              background: status.hasSamples
                  ? palette.successBg
                  : palette.surfaceMuted,
              foreground: status.hasSamples
                  ? palette.successText
                  : palette.textSecondary,
            ),
          ],
        ),
      ],
    );
  }
}

class _SourceStatusPanel extends StatefulWidget {
  const _SourceStatusPanel({required this.brief});

  final CpoBrief brief;

  @override
  State<_SourceStatusPanel> createState() => _SourceStatusPanelState();
}

class _SourceStatusPanelState extends State<_SourceStatusPanel> {
  bool _isExpanded = false;

  @override
  void didUpdateWidget(covariant _SourceStatusPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.brief.generatedAtIso != widget.brief.generatedAtIso) {
      _isExpanded = false;
    }
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
    });
  }

  @override
  Widget build(BuildContext context) {
    final brief = widget.brief;
    final statuses = brief.sourceStatuses;
    final palette = _paletteOf(context);
    if (statuses.isEmpty) {
      return _InlineMessage(
        color: _softAmber,
        icon: Icons.info_outline_rounded,
        text: '这份简报来自旧缓存，尚未记录逐项数据源状态；建议手动更新一次后再参考行动卡。',
      );
    }
    final qualityTitle = _briefDataQualityTitle(brief);
    return _AppPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                _dataQualityIcon(brief.dataQuality),
                color: _dataQualityColor(brief.dataQuality),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '数据质量：$qualityTitle',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _Badge(
                text: formatCnDateTime(brief.generatedAt.toLocal()),
                background: palette.surfaceMuted,
                foreground: palette.textSecondary,
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: _isExpanded ? '收起数据源状态' : '展开数据源状态',
                onPressed: _toggleExpanded,
                icon: Icon(
                  _isExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                ),
                color: palette.textTertiary,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (_isExpanded) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              '核心行情、基金和新闻信号用于生成行动卡；社区情绪与模型搜索属于增强项，缺失时仅降低置信度。',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: statuses.map((status) {
                final color = _dataQualityColor(status.quality);
                return Tooltip(
                  message: status.details.isEmpty
                      ? status.message
                      : '${status.message}\n${status.details.join('\n')}',
                  child: _Badge(
                    text:
                        '${status.label} · ${dataQualityLabel(status.quality)}',
                    background: color.withValues(alpha: 0.12),
                    foreground: color,
                  ),
                );
              }).toList(),
            ),
            if (brief.dataWarnings.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              _InlineMessage(
                color: _softAmber,
                icon: Icons.warning_amber_rounded,
                text: brief.dataWarnings
                    .map((warning) => '${warning.source}：${warning.message}')
                    .toSet()
                    .join('\n'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

String _briefDataQualityTitle(CpoBrief brief) {
  if (brief.dataQuality == DataQuality.partial &&
      hasCompleteCoreSourceStatuses(brief.sourceStatuses) &&
      hasEnhancementSourceGap(brief.sourceStatuses)) {
    return '核心数据完整，增强项缺口';
  }
  return dataQualityLabel(brief.dataQuality);
}

Color _communityStatusColor(CommunityAnalysisStatusKind kind) {
  switch (kind) {
    case CommunityAnalysisStatusKind.aiEnhanced:
      return const Color(0xFF0C7B53);
    case CommunityAnalysisStatusKind.ruleBased:
      return _brandBlueDark;
    case CommunityAnalysisStatusKind.fallback:
      return const Color(0xFFB54708);
    case CommunityAnalysisStatusKind.failed:
      return const Color(0xFFC2410C);
    case CommunityAnalysisStatusKind.noSamples:
    case CommunityAnalysisStatusKind.unavailable:
    case CommunityAnalysisStatusKind.skipped:
      return const Color(0xFF667085);
  }
}

Color _dataQualityColor(DataQuality quality) {
  switch (quality) {
    case DataQuality.complete:
      return const Color(0xFF0C7B53);
    case DataQuality.partial:
      return _brandBlueDark;
    case DataQuality.degraded:
      return const Color(0xFFB54708);
    case DataQuality.unavailable:
      return const Color(0xFFC2410C);
  }
}

IconData _dataQualityIcon(DataQuality quality) {
  switch (quality) {
    case DataQuality.complete:
      return Icons.verified_rounded;
    case DataQuality.partial:
      return Icons.rule_rounded;
    case DataQuality.degraded:
      return Icons.report_problem_rounded;
    case DataQuality.unavailable:
      return Icons.error_outline_rounded;
  }
}

IconData _communityStatusIcon(CommunityAnalysisStatusKind kind) {
  switch (kind) {
    case CommunityAnalysisStatusKind.aiEnhanced:
      return Icons.auto_awesome_rounded;
    case CommunityAnalysisStatusKind.ruleBased:
      return Icons.rule_rounded;
    case CommunityAnalysisStatusKind.fallback:
      return Icons.report_problem_rounded;
    case CommunityAnalysisStatusKind.failed:
      return Icons.error_outline_rounded;
    case CommunityAnalysisStatusKind.noSamples:
      return Icons.forum_outlined;
    case CommunityAnalysisStatusKind.unavailable:
      return Icons.cloud_off_rounded;
    case CommunityAnalysisStatusKind.skipped:
      return Icons.info_outline_rounded;
  }
}

class _FundCommunitySummary extends StatelessWidget {
  const _FundCommunitySummary({required this.insight});

  final FundCommunityInsight insight;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    final color = _communitySentimentColor(insight.overallSentiment);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              '社区情绪',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 8),
            _Badge(
              text: insight.overallSentiment,
              background: color.withValues(alpha: 0.14),
              foreground: color,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _Badge(
              text: '主题 ${insight.topTopics.take(2).join('、')}',
              background: palette.selectedSurface,
              foreground: palette.accentStrong,
            ),
            _Badge(
              text: '偏差 ${insight.topCognitiveBiases.take(2).join('、')}',
              background: palette.surfaceMuted,
              foreground: palette.textSecondary,
            ),
            _Badge(
              text: '正面 ${insight.positivePercentage}%',
              background: palette.successBg,
              foreground: palette.successText,
            ),
            _Badge(
              text: '消极 ${insight.negativePercentage}%',
              background: palette.dangerBg,
              foreground: palette.dangerText,
            ),
          ],
        ),
        const SizedBox(height: 8),
        _AiMarkdownText(insight.summary, height: 1.5),
        if (insight.positiveHighlight.hasData) ...<Widget>[
          const SizedBox(height: 8),
          _CommunityHighlightTile(
            label: '正面热评',
            highlight: insight.positiveHighlight,
            color: const Color(0xFF0C7B53),
          ),
        ],
        if (insight.negativeHighlight.hasData) ...<Widget>[
          const SizedBox(height: 8),
          _CommunityHighlightTile(
            label: '消极热评',
            highlight: insight.negativeHighlight,
            color: const Color(0xFFC2410C),
          ),
        ],
        if (insight.representativeSamples.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          _CommunitySampleLine(sample: insight.representativeSamples.first),
        ],
      ],
    );
  }
}

class _CommunitySampleLine extends StatelessWidget {
  const _CommunitySampleLine({required this.sample});

  final String sample;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.format_quote_rounded,
            size: 16,
            color: palette.textTertiary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              sample,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.textSecondary,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommunityHighlightTile extends StatelessWidget {
  const _CommunityHighlightTile({
    required this.label,
    required this.highlight,
    required this.color,
  });

  final String label;
  final CommunityHighlight highlight;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return InkWell(
      onTap: () => _openSource(context, highlight.url),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: palette.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(Icons.link_rounded, size: 16, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '$label · 热度 ${_compactInt(highlight.heatScore)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    highlight.text,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _compactInt(int value) {
  if (value >= 10000) {
    final wan = value / 10000;
    return '${wan.toStringAsFixed(wan >= 10 ? 0 : 1)}万';
  }
  return value.toString();
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({
    required this.item,
    required this.tracked,
    required this.priority,
    required this.onAdd,
  });

  final FundSearchItem item;
  final bool tracked;
  final bool priority;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.name,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.code} · ${item.type.isEmpty ? '基金' : item.type}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.textSecondary),
                ),
                if (item.company.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    item.company,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                ],
                if (item.manager.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    item.manager,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          tracked
              ? _Badge(
                  text: priority ? '重点跟踪中' : '已跟踪',
                  background: palette.selectedSurface,
                  foreground: palette.accentStrong,
                )
              : FilledButton.tonal(onPressed: onAdd, child: const Text('添加')),
        ],
      ),
    );
  }
}

class _TrackedFundTile extends StatelessWidget {
  const _TrackedFundTile({
    required this.fund,
    required this.snapshot,
    required this.onTogglePriority,
    required this.onRemove,
  });

  final TrackedFund fund;
  final FundSnapshot? snapshot;
  final VoidCallback onTogglePriority;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.divider)),
      ),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 20,
            backgroundColor: fund.isPriority
                ? palette.selectedSurface
                : palette.successBg,
            foregroundColor: fund.isPriority
                ? palette.accentStrong
                : palette.successText,
            child: Text(
              _initialFromName(snapshot?.name ?? fund.name),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  snapshot?.name ?? fund.name,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '${fund.code} · ${fund.isPriority ? '重点跟踪' : '普通跟踪'}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.textSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onTogglePriority,
            icon: Icon(
              fund.isPriority ? Icons.star_rounded : Icons.star_outline_rounded,
              color: fund.isPriority
                  ? palette.accentStrong
                  : palette.textTertiary,
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: Icon(Icons.close_rounded, color: palette.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.hint,
    this.accentColor,
  });

  final String label;
  final String value;
  final String hint;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: accentColor ?? palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hint,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  final String label;
  final String value;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(bottom: BorderSide(color: palette.divider))
            : null,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: palette.textTertiary),
            ),
          ),
        ],
      ),
    );
  }
}

class _LabeledParagraph extends StatelessWidget {
  const _LabeledParagraph({
    required this.label,
    required this.text,
    this.showDivider = true,
  });

  final String label;
  final String text;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(bottom: BorderSide(color: palette.divider))
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: _AiMarkdownText(text)),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: palette.textTertiary,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AppPanel extends StatelessWidget {
  const _AppPanel({
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: palette.surface,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: palette.border.withValues(alpha: 0.55)),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.text,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _InlineMessage extends StatelessWidget {
  const _InlineMessage({
    required this.color,
    required this.icon,
    required this.text,
    this.foregroundColor = const Color(0xFF7C4D12),
  });

  final Color color;
  final IconData icon;
  final String text;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: foregroundColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: foregroundColor,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return _AppPanel(
      child: Column(
        children: <Widget>[
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: palette.softAccent,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: palette.accentStrong, size: 30),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              height: 1.6,
              color: palette.textTertiary,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onAction,
            icon: Icon(icon),
            label: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

/// Inline Markdown renderer for AI-fed text content.
///
/// Ensures consistent styling (font, height, color, link handling) across
/// all daily-report panels that now display AI-generated rich text.
class _AiMarkdownText extends StatelessWidget {
  const _AiMarkdownText(
    this.data, {
    this.height,
    this.color,
    this.weight,
    this.size,
    this.selectable = true,
  });

  final String data;
  final double? height;
  final Color? color;
  final FontWeight? weight;
  final double? size;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteOf(context);
    return MarkdownBody(
      data: data,
      selectable: selectable,
      softLineBreak: true,
      onTapLink: (text, href, title) => _openSource(context, href ?? ''),
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: Theme.of(context).textTheme.bodyMedium?.copyWith(
          height: height ?? 1.6,
          color: color ?? palette.textPrimary,
          fontWeight: weight,
          fontSize: size,
        ),
        h1: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
          color: palette.textPrimary,
        ),
        h2: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
          color: palette.textPrimary,
        ),
        h3: Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: palette.textPrimary,
        ),
        listBullet: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: palette.textPrimary),
        blockquoteDecoration: BoxDecoration(
          color: palette.softAccent,
          borderRadius: BorderRadius.circular(12),
          border: Border(left: BorderSide(color: palette.accent, width: 3)),
        ),
        blockquotePadding: const EdgeInsets.all(12),
      ),
    );
  }
}
