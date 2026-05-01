part of '../services.dart';

String describeError(Object error) {
  final raw = error.toString().trim();
  final normalized = raw
      .replaceFirst(RegExp(r'^(Exception|Error):\s*'), '')
      .replaceAll(RegExp(r',?\s*uri=https?://\S+'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return normalized.isEmpty ? '未知错误' : normalized;
}

CpoBrief mergeBriefWithAiAnalysis(
  CpoBrief baseBrief,
  String markdown, {
  bool mergeContentSections = true,
}) {
  final structured = StructuredBriefAnalysis.tryParse(markdown);
  if (structured != null) {
    return structured.mergeInto(baseBrief, originalText: markdown);
  }
  final normalized = _normalizeSectionHeaders(markdown);
  final inferredSections = _inferLoosePromptSections(
    normalized,
    baseBrief.fundObservations,
  );
  final sections = <String, String>{
    ...inferredSections,
    ..._extractMarkdownSections(normalized),
  };
  final conclusion = _extractAiTradingConclusion(sections, normalized);

  // Existing top-level extractions
  final majorUpdate = _extractFirstMeaningfulLine(
    _findSection(sections, '重大更新'),
  );
  final shortTerm = _extractLabeledMarkdownValue(
    _findSection(sections, '投资观察与风险提示'),
    '短期催化',
  );
  final midTerm = _extractLabeledMarkdownValue(
    _findSection(sections, '投资观察与风险提示'),
    '中期逻辑',
  );
  final risks = _extractLabeledMarkdownValue(
    _findSection(sections, '投资观察与风险提示'),
    '当前主要风险',
  );

  // New: extract and merge all remaining structured sections from AI output
  final aiCorePoints = _parseAiCorePoints(_findSection(sections, '核心要点'));
  final aiMarketOverview = _parseAiSectionText(_findSection(sections, '市场行情'));
  final aiStockMoves = _parseAiStockMoves(_findSection(sections, '市场行情'));
  final companyProgressText =
      _findSection(sections, '公司与技术进展') ??
      _extractMarkdownSectionByTitle(normalized, '公司与技术进展');
  final aiCompanyProgress = _parseAiCompanyProgress(companyProgressText);
  final aiPolicyIndustry = _parseAiSectionText(_findSection(sections, '政策与行业'));
  final aiFundObservations = _parseAiFundObservations(
    _findSection(sections, '基金观察'),
    baseBrief.fundObservations,
  );

  final nextSentiment = conclusion.sentiment ?? baseBrief.sentiment;
  final nextCoreReason = conclusion.coreReason ?? baseBrief.coreReason;
  final nextMaxRisk = conclusion.maxRisk ?? baseBrief.maxRisk;
  final nextActionDecision = conclusion.toActionDecision(
    fallback: ActionDecision.fromBrief(
      sentiment: nextSentiment,
      coreReason: nextCoreReason,
      maxRisk: nextMaxRisk,
    ),
    base: baseBrief.effectiveActionDecision,
  );

  return baseBrief.copyWith(
    majorUpdate: mergeContentSections
        ? majorUpdate ?? baseBrief.majorUpdate
        : baseBrief.majorUpdate,
    corePoints: mergeContentSections
        ? aiCorePoints ?? baseBrief.corePoints
        : baseBrief.corePoints,
    marketOverview: mergeContentSections
        ? aiMarketOverview ?? baseBrief.marketOverview
        : baseBrief.marketOverview,
    stockMoves: mergeContentSections
        ? aiStockMoves ?? baseBrief.stockMoves
        : baseBrief.stockMoves,
    companyProgress: mergeContentSections
        ? aiCompanyProgress ?? baseBrief.companyProgress
        : baseBrief.companyProgress,
    policyIndustry: mergeContentSections
        ? aiPolicyIndustry ?? baseBrief.policyIndustry
        : baseBrief.policyIndustry,
    fundObservations: mergeContentSections
        ? aiFundObservations ?? baseBrief.fundObservations
        : baseBrief.fundObservations,
    outlook:
        mergeContentSections &&
            (shortTerm != null || midTerm != null || risks != null)
        ? InvestmentOutlook(
            shortTerm: shortTerm ?? baseBrief.outlook.shortTerm,
            midTerm: midTerm ?? baseBrief.outlook.midTerm,
            risks: risks ?? baseBrief.outlook.risks,
          )
        : baseBrief.outlook,
    sentiment: nextSentiment,
    coreReason: nextCoreReason,
    maxRisk: nextMaxRisk,
    actionDecision: nextActionDecision,
    aiAnalysisMarkdown: markdown,
  );
}

CpoBrief mergeBriefWithAiStreamPreview(CpoBrief baseBrief, String markdown) {
  final normalized = _normalizeSectionHeaders(markdown);
  final sections = _extractMarkdownSections(normalized);
  final conclusion = _extractAiTradingConclusion(sections, normalized);
  return baseBrief.copyWith(
    sentiment: conclusion.sentiment ?? baseBrief.sentiment,
    coreReason: conclusion.coreReason ?? baseBrief.coreReason,
    maxRisk: conclusion.maxRisk ?? baseBrief.maxRisk,
    actionDecision: conclusion.toActionDecision(
      fallback: ActionDecision.fromBrief(
        sentiment: conclusion.sentiment ?? baseBrief.sentiment,
        coreReason: conclusion.coreReason ?? baseBrief.coreReason,
        maxRisk: conclusion.maxRisk ?? baseBrief.maxRisk,
      ),
      base: baseBrief.effectiveActionDecision,
    ),
    aiAnalysisMarkdown: markdown,
  );
}

class _AiTradingConclusion {
  const _AiTradingConclusion({
    this.sentiment,
    this.coreReason,
    this.maxRisk,
    this.suggestedAction,
    this.positionBias,
    this.triggerCondition,
    this.evidenceChain,
  });

  final BriefSentiment? sentiment;
  final String? coreReason;
  final String? maxRisk;
  final String? suggestedAction;
  final String? positionBias;
  final String? triggerCondition;
  final String? evidenceChain;

  ActionDecision toActionDecision({
    required ActionDecision fallback,
    required ActionDecision base,
  }) {
    final aiDecision = ActionDecision(
      sentiment: sentiment,
      suggestedAction: suggestedAction ?? '',
      positionBias: positionBias ?? '',
      triggerCondition: triggerCondition ?? '',
      evidenceChain: evidenceChain ?? '',
      maxRisk: maxRisk ?? '',
    );
    if (aiDecision.isEmpty) {
      return base.mergeFallback(fallback);
    }
    return aiDecision.mergeFallback(fallback);
  }
}

_AiTradingConclusion _extractAiTradingConclusion(
  Map<String, String> sections,
  String normalizedMarkdown,
) {
  final conclusionSection = _findSection(sections, '交易结论');
  final candidateBlocks = <String>[
    ?conclusionSection,
    normalizedMarkdown,
  ].where((block) => block.trim().isNotEmpty).toList();

  BriefSentiment? sentiment;
  String? coreReason;
  String? maxRisk;
  String? suggestedAction;
  String? positionBias;
  String? triggerCondition;
  String? evidenceChain;
  for (final block in candidateBlocks) {
    sentiment ??= _parseBriefSentimentFromText(
      _extractLabeledMarkdownValueByAliases(block, const <String>[
        '交易结论',
        '最终结论',
        '结论',
        '交易建议',
        '投资结论',
      ]),
    );
    sentiment ??= _parseBriefSentimentFromConclusionBlock(block);

    coreReason ??= _extractLabeledMarkdownValueByAliases(block, const <String>[
      '核心理由',
      '判断依据',
      '核心判断',
      '理由',
    ]);
    coreReason ??= _extractReasonFromConclusionBlock(block);

    maxRisk ??= _extractLabeledMarkdownValueByAliases(block, const <String>[
      '最大风险',
      '主要风险',
      '风险提示',
      '风险',
    ]);

    suggestedAction ??= _extractLabeledMarkdownValueByAliases(
      block,
      const <String>['建议动作', '行动建议', '操作建议', '动作'],
    );
    positionBias ??= _extractLabeledMarkdownValueByAliases(
      block,
      const <String>['仓位倾向', '仓位建议', '仓位'],
    );
    triggerCondition ??= _extractLabeledMarkdownValueByAliases(
      block,
      const <String>['触发条件', '观察触发', '触发'],
    );
    evidenceChain ??= _extractLabeledMarkdownValueByAliases(
      block,
      const <String>['证据链', '证据', '依据链'],
    );

    if (sentiment != null &&
        coreReason != null &&
        maxRisk != null &&
        suggestedAction != null &&
        positionBias != null &&
        triggerCondition != null &&
        evidenceChain != null) {
      break;
    }
  }

  return _AiTradingConclusion(
    sentiment: sentiment,
    coreReason: coreReason == null ? null : _stripConclusionNoise(coreReason),
    maxRisk: maxRisk == null ? null : _stripConclusionNoise(maxRisk),
    suggestedAction: suggestedAction == null
        ? null
        : _stripConclusionNoise(suggestedAction),
    positionBias: positionBias == null
        ? null
        : _stripConclusionNoise(positionBias),
    triggerCondition: triggerCondition == null
        ? null
        : _stripConclusionNoise(triggerCondition),
    evidenceChain: evidenceChain == null
        ? null
        : _stripConclusionNoise(evidenceChain),
  );
}

/// Flexible section lookup: tries exact match first, falls back to substring.
String? _findSection(Map<String, String> sections, String keyword) {
  if (sections.containsKey(keyword)) return sections[keyword];
  for (final key in sections.keys) {
    if (key.contains(keyword)) return sections[key];
  }
  return null;
}

String? _extractMarkdownSectionByTitle(String markdown, String title) {
  final buffer = StringBuffer();
  var inTarget = false;
  for (final line in const LineSplitter().convert(markdown)) {
    final heading = _matchMarkdownSectionHeading(line);
    if (heading != null) {
      if (inTarget) {
        break;
      }
      if (heading.title == title || heading.title.contains(title)) {
        inTarget = true;
        if (heading.inlineContent.isNotEmpty) {
          buffer.writeln(heading.inlineContent);
        }
      }
      continue;
    }
    final plainHeading = _plainMarkdownHeading(line);
    if (plainHeading == title) {
      if (inTarget) {
        break;
      }
      inTarget = true;
      continue;
    }
    if (inTarget) {
      buffer.writeln(line);
    }
  }
  final value = buffer.toString().trim();
  return value.isEmpty ? null : value;
}

String _plainMarkdownHeading(String rawLine) {
  return rawLine
      .trim()
      .replaceFirst(RegExp(r'^#{1,6}\s*'), '')
      .replaceAll(RegExp(r'[*_`【】\s]'), '')
      .replaceFirst(RegExp(r'[：:].*$'), '')
      .trim();
}

/// Extracts plain section text for string-typed brief fields.
String? _parseAiSectionText(String? text) {
  if (text == null || text.trim().isEmpty) return null;
  return text.trim();
}

/// Parses [CorePoint] list from the "核心要点" section.
///
/// Two-pass parsing:
///   1. Strict — regex matching the canonical format
///      `**[判断句]** → 事件简述 → 影响逻辑 → 【来源】`.
///   2. Fallback — look for `**bold**` statements, then numbered/bullet lists.
///   3. Last resort — wrap the entire section text as a single point so the
///      panel never goes empty when AI produced content without strict structure.
List<CorePoint>? _parseAiCorePoints(String? text) {
  if (text == null || text.trim().isEmpty) return null;

  // Pass 1 — strict structured format
  final strictPattern = RegExp(
    r'(?:\d+[.、]\s*|[-+•·]\s*)?\*\*(.+?)\*\*\s*[→➡]\s*(.+?)\s*[→➡]\s*(.+?)\s*[→➡]\s*【(.+?)】',
  );
  final strict = strictPattern
      .allMatches(text)
      .map(
        (m) => CorePoint(
          judgement: m.group(1)!.trim(),
          event: m.group(2)!.trim(),
          logic: m.group(3)!.trim(),
          sourceLabel: '【${m.group(4)}】'.trim(),
          sourceUrl: '',
        ),
      )
      .toList();
  if (strict.isNotEmpty) return strict;

  // Pass 2 — simplified: **judgement** rest-of-line
  final simplePattern = RegExp(
    r'(?:\d+[.、]\s*|[-+•·]\s*)?\*\*(.+?)\*\*[：:]?\s*(.+)',
  );
  final simple = simplePattern
      .allMatches(text)
      .map(
        (m) => CorePoint(
          judgement: m.group(1)!.trim(),
          event: m.group(2)!.trim(),
          logic: '',
          sourceLabel: '',
          sourceUrl: '',
        ),
      )
      .toList();
  if (simple.isNotEmpty) return simple;

  // Pass 3 — numbered / bullet lines with no bold
  final linePattern = RegExp(r'(?:\d+[.、]\s*|[-+•·]\s*)(.+)');
  final lines = linePattern
      .allMatches(text)
      .map(
        (m) => CorePoint(
          judgement: m.group(1)!.trim(),
          event: '',
          logic: '',
          sourceLabel: '',
          sourceUrl: '',
        ),
      )
      .toList();
  if (lines.isNotEmpty) return lines;

  // Pass 4 — last resort: whole text as a single point
  final cleaned = text.trim();
  if (cleaned.isEmpty) return null;
  return <CorePoint>[
    CorePoint(
      judgement: cleaned,
      event: '',
      logic: '',
      sourceLabel: '',
      sourceUrl: '',
    ),
  ];
}

/// Parses [StockMove] list from the "市场行情与个股" section.
///
/// 1. Tries structured format: `标的名 → 表现摘要 → 简要判断`.
/// 2. Falls back to bold-prefixed lines: `**标的名** 内容`.
/// 3. Last resort — wraps the whole section text as a single stock entry.
List<StockMove>? _parseAiStockMoves(String? text) {
  if (text == null || text.trim().isEmpty) return null;

  // Pass 1 — structured: Name → summary → judgement
  final moves = <StockMove>[];
  bool inStockList = false;
  for (final rawLine in const LineSplitter().convert(text)) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.contains('重点个股') || line.contains('板块整体')) {
      inStockList = true;
      continue;
    }
    if (!inStockList) continue;
    if (line.startsWith('##') || line.startsWith('---')) continue;
    final match = RegExp(
      r'^\s*(?:[-+•·]\s*)?(.+?)\s*[→➡]\s*(.+?)\s*[→➡]\s*(.+)$',
    ).firstMatch(line);
    if (match != null) {
      moves.add(
        StockMove(
          code: '',
          name: match.group(1)!.trim(),
          summary: match.group(2)!.trim(),
          judgement: match.group(3)!.trim(),
        ),
      );
    }
  }
  if (moves.isNotEmpty) return moves;

  // Pass 2 — bold-name lines: **标的名** rest-of-line content
  final boldPattern = RegExp(r'\*\*(.+?)\*\*\s*(.+)');
  for (final rawLine in const LineSplitter().convert(text)) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final m = boldPattern.firstMatch(line);
    if (m != null) {
      moves.add(
        StockMove(
          code: '',
          name: m.group(1)!.trim(),
          summary: m.group(2)!.trim(),
          judgement: '',
        ),
      );
    }
  }
  if (moves.isNotEmpty) return moves;

  // Pass 3 — last resort: whole text as a single entry
  final cleaned = text.trim();
  if (cleaned.isEmpty) return null;
  return <StockMove>[
    StockMove(code: '', name: '个股动态', summary: cleaned, judgement: ''),
  ];
}

/// Parses [CompanyProgress] from the "公司与技术进展" section.
///
/// 1. Tries labeled extraction (业绩兑现 / 产品迭代 / 客户验证 / 量产突破).
/// 2. Falls back to keyword matching for looser formats.
/// 3. Last resort: wraps the whole section text as performanceDelivery.
CompanyProgress? _parseAiCompanyProgress(String? text) {
  if (text == null || text.trim().isEmpty) return null;

  // Pass 1 — labeled extraction. Parse line by line so markdown-decorated
  // labels like `**客户验证：**` still terminate the previous field.
  final blocks = _extractCompanyProgressBlocks(text);
  final performance = blocks['业绩兑现'];
  final iteration = blocks['产品迭代'];
  final validation = blocks['客户验证'];
  final massProduction = blocks['量产突破'];
  if (performance != null ||
      iteration != null ||
      validation != null ||
      massProduction != null) {
    return CompanyProgress(
      performanceDelivery: performance ?? '暂无',
      productIteration: iteration ?? '暂无',
      customerValidation: validation ?? '暂无',
      massProduction: massProduction ?? '暂无',
    );
  }

  // Pass 2 — keyword-based fallback
  final kwPattern = RegExp(
    r'(?:^|\n)\s*(?:\d+[.、]\s*|[-+•·]\s*)?(?:\*\*)?(业绩|产品|客户|量产)[^：:\n]*[：:]\s*(.+)',
    multiLine: true,
  );
  final kwMatches = <String, String>{};
  for (final m in kwPattern.allMatches(text)) {
    final label = switch (m.group(1)) {
      '业绩' => '业绩兑现',
      '产品' => '产品迭代',
      '客户' => '客户验证',
      '量产' => '量产突破',
      _ => null,
    };
    if (label == null || kwMatches.containsKey(label)) continue;
    final value = _normalizeCompanyProgressValue(m.group(2) ?? '');
    if (value != null) {
      kwMatches[label] = value;
    }
  }
  if (kwMatches.isNotEmpty) {
    return CompanyProgress(
      performanceDelivery: kwMatches['业绩兑现'] ?? '暂无',
      productIteration: kwMatches['产品迭代'] ?? '暂无',
      customerValidation: kwMatches['客户验证'] ?? '暂无',
      massProduction: kwMatches['量产突破'] ?? '暂无',
    );
  }

  // Pass 3 — last resort: whole text
  final cleaned = text.trim();
  if (cleaned.isEmpty) return null;
  return CompanyProgress(
    performanceDelivery: cleaned,
    productIteration: '暂无',
    customerValidation: '暂无',
    massProduction: '暂无',
  );
}

const Set<String> _companyProgressLabels = <String>{
  '业绩兑现',
  '产品迭代',
  '客户验证',
  '量产突破',
};

Map<String, String> _extractCompanyProgressBlocks(String text) {
  final blocks = <String, String>{};
  String? currentLabel;
  final buffer = <String>[];

  void flush() {
    final label = currentLabel;
    if (label == null) return;
    final value = _normalizeCompanyProgressValue(buffer.join('\n'));
    if (value != null) {
      blocks[label] = value;
    }
    currentLabel = null;
    buffer.clear();
  }

  for (final rawLine in const LineSplitter().convert(text)) {
    final line = rawLine.trim();
    if (line.startsWith('##') || line.startsWith('---')) {
      flush();
      continue;
    }
    if (line.isEmpty) {
      continue;
    }

    final labelLine = _matchCompanyProgressLabelLine(line);
    if (labelLine != null) {
      flush();
      currentLabel = labelLine.key;
      if (labelLine.value.trim().isNotEmpty) {
        buffer.add(labelLine.value.trim());
      }
      continue;
    }

    if (currentLabel != null) {
      buffer.add(line);
    }
  }
  flush();

  return blocks;
}

MapEntry<String, String>? _matchCompanyProgressLabelLine(String rawLine) {
  var line = rawLine
      .trim()
      .replaceFirst(RegExp(r'^#{1,6}\s*'), '')
      .replaceFirst(RegExp(r'^(?:[-+•·]\s+|\d+[.、]\s*)'), '')
      .trim();
  if (line.isEmpty) return null;

  for (final label in _companyProgressLabels) {
    final escaped = RegExp.escape(label);
    final plain = line.replaceAll(RegExp(r'[*_`]+'), '').trim();
    if (plain == label) {
      return MapEntry(label, '');
    }
    final plainMatch = RegExp(
      '^$escaped\\s*(?:[：:]|[-—])\\s*(.*)\$',
    ).firstMatch(plain);
    if (plainMatch != null) {
      return MapEntry(label, plainMatch.group(1) ?? '');
    }
    final patterns = <RegExp>[
      RegExp('^\\*{0,2}\\s*$escaped\\s*\\*{0,2}\\s*[：:]\\s*\\*{0,2}\\s*(.*)\$'),
      RegExp('^\\*{0,2}\\s*$escaped\\s*[：:]\\s*\\*{0,2}\\s*(.*)\$'),
      RegExp('^\\*{0,2}\\s*$escaped\\s*\\*{0,2}\\s*[-—]\\s*(.*)\$'),
      RegExp('^\\*{0,2}\\s*$escaped\\s*\\*{0,2}\\s*\$'),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(line);
      if (match != null) {
        return MapEntry(
          label,
          match.groupCount >= 1 ? match.group(1) ?? '' : '',
        );
      }
    }
  }

  return null;
}

String? _normalizeCompanyProgressValue(String rawValue) {
  final lines = <String>[];
  for (final rawLine in const LineSplitter().convert(rawValue)) {
    var line = rawLine.trim();
    if (line.isEmpty || line == '---') continue;
    line = _stripCompanyProgressLabelPrefix(line).trim();
    final placeholder = line
        .replaceAll(RegExp(r'[\s*_`：:]+'), '')
        .replaceAll('。', '');
    if (placeholder.isEmpty || placeholder == '-' || placeholder == '—') {
      continue;
    }
    lines.add(line);
  }
  final cleaned = lines.join('\n').trim();
  if (cleaned.isEmpty) return null;
  return cleaned;
}

String _stripCompanyProgressLabelPrefix(String line) {
  var result = line;
  for (final label in _companyProgressLabels) {
    result = result.replaceFirst(
      RegExp(
        '^\\*{0,2}\\s*${RegExp.escape(label)}\\s*\\*{0,2}\\s*[：:]\\s*\\*{0,2}\\s*',
      ),
      '',
    );
    result = result.replaceFirst(
      RegExp('^\\*{0,2}\\s*${RegExp.escape(label)}\\s*[：:]\\s*\\*{0,2}\\s*'),
      '',
    );
  }
  return result;
}

/// Parses [FundObservation] list from the "基金观察" section.
///
/// For each base fund observation, checks whether the AI text mentions
/// that fund (by code or name) and attempts to extract updated fields
/// from labeled sub-blocks (已披露信息 / 影响判断 / 标注依据来源).
///
/// If per-fund matching fails but the section has content, falls back to
/// creating observations with the section text as disclosed info so the
/// AI analysis is still visible in the fund panel.
List<FundObservation>? _parseAiFundObservations(
  String? text,
  List<FundObservation> baseObservations,
) {
  if (text == null || text.trim().isEmpty) return null;
  if (baseObservations.isEmpty) return null;
  final sectionText = text.trim();
  final parsed = <FundObservation>[];
  var matchedAnyFund = false;

  for (final base in baseObservations) {
    final block =
        _findFundObservationBlock(sectionText, base, baseObservations) ??
        (baseObservations.length == 1 ? sectionText : null);
    if (block == null || block.trim().isEmpty) {
      parsed.add(base);
      continue;
    }

    matchedAnyFund = true;

    final disclosed = _safeFundObservationValue(
      _extractLabeledMarkdownValueByAliases(block, const <String>[
        '已披露信息',
        '最新净值',
        '定期报告要点',
      ]),
      base,
      baseObservations,
    );
    final impactLine = _safeFundObservationValue(
      _extractLabeledMarkdownValue(block, '影响判断'),
      base,
      baseObservations,
    );
    final basisLine = _safeFundObservationValue(
      _extractLabeledMarkdownValueByAliases(block, const <String>[
        '标注依据来源',
        '依据来源',
        '标注依据',
      ]),
      base,
      baseObservations,
    );

    final fallbackBody = _safeFundObservationValue(
      _fundObservationBody(block, baseObservations),
      base,
      baseObservations,
    );

    String impact = base.impact;
    if (impactLine != null) {
      if (impactLine.contains('受益')) {
        impact = '受益';
      } else if (impactLine.contains('承压')) {
        impact = '承压';
      } else if (impactLine.contains('中性')) {
        impact = '中性';
      }
    }
    final rationale =
        impactLine?.replaceFirst(RegExp(r'^(受益|承压|中性)\s*[，,、]?\s*'), '') ??
        base.rationale;

    parsed.add(
      FundObservation(
        code: base.code,
        name: base.name,
        disclosedInfo: disclosed ?? fallbackBody ?? base.disclosedInfo,
        impact: impact,
        rationale: rationale,
        basis: basisLine ?? base.basis,
      ),
    );
  }
  return matchedAnyFund && parsed.isNotEmpty ? parsed : null;
}

String? _findFundObservationBlock(
  String text,
  FundObservation target,
  List<FundObservation> observations,
) {
  final lines = const LineSplitter().convert(text);
  int? start;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (_isFundObservationBlockStart(line, observations) &&
        _mentionsFund(line, target)) {
      start = i;
      break;
    }
  }
  if (start == null) {
    return null;
  }

  var end = lines.length;
  for (var i = start + 1; i < lines.length; i++) {
    final line = lines[i];
    if (_isFundObservationBlockStart(line, observations) &&
        !_mentionsFund(line, target)) {
      end = i;
      break;
    }
  }
  final block = lines.sublist(start, end).join('\n').trim();
  return block.isEmpty ? null : block;
}

bool _isFundObservationBlockStart(
  String line,
  List<FundObservation> observations,
) {
  final trimmed = line.trim();
  if (trimmed.isEmpty || !_mentionsAnyFund(trimmed, observations)) {
    return false;
  }
  return RegExp(r'^#{1,6}\s*').hasMatch(trimmed) ||
      RegExp(r'^(?:[-+•·]\s*|\d+[.、]\s*)').hasMatch(trimmed) ||
      trimmed.contains('基金观察') ||
      trimmed.length <= 80;
}

String? _safeFundObservationValue(
  String? value,
  FundObservation target,
  List<FundObservation> observations,
) {
  final cleaned = value?.trim();
  if (cleaned == null || cleaned.isEmpty) {
    return null;
  }
  if (_mentionsOtherFundWithoutSelf(cleaned, target, observations)) {
    return null;
  }
  return cleaned;
}

String? _fundObservationBody(String block, List<FundObservation> observations) {
  final bodyLines = <String>[];
  for (final rawLine in const LineSplitter().convert(block)) {
    final line = rawLine.trim();
    if (line.isEmpty) {
      continue;
    }
    if (_isFundObservationBlockStart(line, observations)) {
      continue;
    }
    bodyLines.add(line);
  }
  final body = bodyLines.join('\n').trim();
  return body.isEmpty ? null : body;
}

bool _mentionsOtherFundWithoutSelf(
  String text,
  FundObservation target,
  List<FundObservation> observations,
) {
  if (_mentionsFund(text, target)) {
    return false;
  }
  return observations.any(
    (observation) =>
        observation.code != target.code && _mentionsFund(text, observation),
  );
}

bool _mentionsAnyFund(String text, List<FundObservation> observations) {
  return observations.any((observation) => _mentionsFund(text, observation));
}

bool _mentionsFund(String text, FundObservation observation) {
  final code = observation.code.trim();
  final name = observation.name.trim();
  return (code.isNotEmpty && text.contains(code)) ||
      (name.isNotEmpty && text.contains(name));
}

/// Normalizes section headers that lack 【】 brackets.
///
/// Some models omit the brackets and write `## 核心要点` instead of
/// `## 【核心要点】`. This function adds brackets for known section names
/// so that [_extractMarkdownSections] can still find them.
String _normalizeSectionHeaders(String markdown) {
  const knownSections = <String>[
    '重大更新',
    '核心要点',
    '市场行情与个股',
    '市场行情',
    '公司与技术进展',
    '政策与行业动态',
    '政策与行业',
    '基金观察',
    '投资观察与风险提示',
    '交易结论',
  ];
  var result = markdown;
  for (final section in knownSections) {
    result = result.replaceAllMapped(
      RegExp('^##\\s*${RegExp.escape(section)}\\s*\$', multiLine: true),
      (_) => '## 【$section】',
    );
  }
  return result;
}

Map<String, String> _extractMarkdownSections(String markdown) {
  final lines = const LineSplitter().convert(markdown);
  final sections = <String, String>{};
  String? currentTitle;
  final buffer = StringBuffer();

  void flush() {
    if (currentTitle == null) {
      return;
    }
    sections[currentTitle] = buffer.toString().trim();
    buffer.clear();
  }

  for (final line in lines) {
    final heading = _matchMarkdownSectionHeading(line);
    if (heading != null) {
      flush();
      currentTitle = heading.title;
      if (heading.inlineContent.isNotEmpty) {
        buffer.writeln(heading.inlineContent);
      }
      continue;
    }
    if (currentTitle != null) {
      buffer.writeln(line);
    }
  }
  flush();
  return _mergePromptShapeSections(markdown, sections);
}

Map<String, String> _mergePromptShapeSections(
  String markdown,
  Map<String, String> headingSections,
) {
  final sections = Map<String, String>.from(headingSections);
  final chunks = _splitMarkdownPromptChunks(markdown);
  if (chunks.length < 2) {
    return sections;
  }

  final assigned = <int, String>{};
  for (var i = 0; i < chunks.length; i++) {
    final title = _classifyPromptChunk(chunks[i]);
    if (title == null) continue;
    assigned[i] = title;
    _appendSectionIfMissing(sections, title, chunks[i]);
  }

  var cursor = 0;
  for (var i = 0; i < chunks.length; i++) {
    if (assigned.containsKey(i)) {
      cursor = _promptSectionIndex(assigned[i]!) + 1;
      continue;
    }
    final chunk = chunks[i].trim();
    if (chunk.isEmpty) continue;

    while (cursor < _knownMarkdownSections.length &&
        sections.containsKey(_knownMarkdownSections[cursor])) {
      cursor++;
    }
    if (cursor >= _knownMarkdownSections.length) break;

    final title = _knownMarkdownSections[cursor];
    _appendSectionIfMissing(sections, title, chunk);
    cursor++;
  }

  return sections;
}

Map<String, String> _inferLoosePromptSections(
  String markdown,
  List<FundObservation> baseObservations,
) {
  final lines = const LineSplitter()
      .convert(markdown)
      .map((line) => line.trimRight())
      .toList();
  if (lines.every((line) => line.trim().isEmpty)) {
    return const <String, String>{};
  }

  final marketStart = _firstLooseLineIndex(
    lines,
    (line) => _lineHasAnyLooseLabel(line, const <String>['板块整体', '重点个股']),
  );
  final companyStart = _firstLooseLineIndex(
    lines,
    (line) => _matchCompanyProgressLabelLine(line) != null,
  );
  final policyStart = _firstLooseLineIndex(
    lines,
    (line) => _lineHasAnyLooseLabel(line, const <String>[
      '政策与行业动态',
      '政策与行业',
      '行业动态',
      '政策动态',
    ]),
  );
  final fundStart = baseObservations.isEmpty
      ? null
      : _firstLooseLineIndex(
          lines,
          (line) => _isFundObservationBlockStart(line, baseObservations),
        );
  final outlookStart = _firstLooseLineIndex(
    lines,
    (line) =>
        _lineHasAnyLooseLabel(line, const <String>['短期催化', '中期逻辑']) ||
        _lineHasAnyLooseLabel(line, const <String>['当前主要风险', '主要风险']),
  );
  final conclusionStart = _firstLooseLineIndex(
    lines,
    (line) =>
        _lineHasAnyLooseLabel(line, const <String>['交易结论', '最终结论', '投资结论']),
  );

  final sections = <String, String>{};
  final firstContentStart = _minPositive(<int?>[
    marketStart,
    companyStart,
    policyStart,
    fundStart,
    outlookStart,
    conclusionStart,
  ]);

  final majorIndex = _firstLooseLineIndex(
    lines,
    (line) => _looksLikeLooseMajorUpdateLine(line),
    endExclusive: firstContentStart,
  );
  if (majorIndex != null) {
    _putLooseSection(sections, '重大更新', _cleanLooseLine(lines[majorIndex]));
  }

  final coreStart = majorIndex == null ? 0 : majorIndex + 1;
  final coreEnd = firstContentStart ?? lines.length;
  if (coreStart < coreEnd) {
    final coreText = _sliceLooseLines(lines, coreStart, coreEnd);
    if (_looksLikeCorePointChunk(coreText) ||
        _containsAnyLooseArrowOrBullet(coreText)) {
      _putLooseSection(sections, '核心要点', coreText);
    }
  }

  if (marketStart != null) {
    _putLooseSection(
      sections,
      '市场行情与个股',
      _sliceLooseLines(
        lines,
        marketStart,
        _nextLooseBoundary(lines.length, marketStart, <int?>[
          companyStart,
          policyStart,
          fundStart,
          outlookStart,
          conclusionStart,
        ]),
      ),
    );
  }

  if (companyStart != null) {
    _putLooseSection(
      sections,
      '公司与技术进展',
      _sliceLooseLines(
        lines,
        companyStart,
        _nextLooseBoundary(lines.length, companyStart, <int?>[
          policyStart,
          fundStart,
          outlookStart,
          conclusionStart,
        ]),
      ),
    );
  }

  if (policyStart != null) {
    _putLooseSection(
      sections,
      '政策与行业动态',
      _sliceLooseLines(
        lines,
        policyStart,
        _nextLooseBoundary(lines.length, policyStart, <int?>[
          fundStart,
          outlookStart,
          conclusionStart,
        ]),
      ),
    );
  }

  if (fundStart != null) {
    _putLooseSection(
      sections,
      '基金观察',
      _sliceLooseLines(
        lines,
        fundStart,
        _nextLooseBoundary(lines.length, fundStart, <int?>[
          outlookStart,
          conclusionStart,
        ]),
      ),
    );
  }

  if (outlookStart != null) {
    _putLooseSection(
      sections,
      '投资观察与风险提示',
      _sliceLooseLines(
        lines,
        outlookStart,
        _nextLooseBoundary(lines.length, outlookStart, <int?>[conclusionStart]),
      ),
    );
  }

  if (conclusionStart != null) {
    _putLooseSection(
      sections,
      '交易结论',
      _sliceLooseLines(lines, conclusionStart, lines.length),
    );
  }

  return sections;
}

int? _firstLooseLineIndex(
  List<String> lines,
  bool Function(String line) test, {
  int? endExclusive,
}) {
  final end = endExclusive == null || endExclusive > lines.length
      ? lines.length
      : endExclusive;
  for (var index = 0; index < end; index++) {
    if (test(lines[index])) {
      return index;
    }
  }
  return null;
}

int? _minPositive(List<int?> values) {
  int? result;
  for (final value in values) {
    if (value == null) continue;
    if (result == null || value < result) {
      result = value;
    }
  }
  return result;
}

int _nextLooseBoundary(int fallback, int start, List<int?> candidates) {
  var result = fallback;
  for (final candidate in candidates) {
    if (candidate != null && candidate > start && candidate < result) {
      result = candidate;
    }
  }
  return result;
}

void _putLooseSection(
  Map<String, String> sections,
  String title,
  String content,
) {
  final cleaned = content.trim();
  if (cleaned.isEmpty || sections.containsKey(title)) {
    return;
  }
  sections[title] = cleaned;
}

String _sliceLooseLines(List<String> lines, int start, int end) {
  if (start < 0 || start >= lines.length || end <= start) {
    return '';
  }
  return lines
      .sublist(start, end > lines.length ? lines.length : end)
      .map(_cleanLooseLine)
      .where((line) => line.trim().isNotEmpty)
      .join('\n')
      .trim();
}

String _cleanLooseLine(String line) {
  return line
      .replaceAll(RegExp(r'^\s*[-━─=]{3,}\s*$'), '')
      .replaceAll(RegExp(r'[*_`]+'), '')
      .trim();
}

bool _lineHasAnyLooseLabel(String line, List<String> labels) {
  final cleaned = _cleanLooseLine(
    line,
  ).replaceFirst(RegExp(r'^(?:[-+•·]\s*|\d+[.、]\s*)'), '').trim();
  if (cleaned.isEmpty) return false;
  for (final label in labels) {
    final escaped = RegExp.escape(label);
    if (RegExp('^$escaped\\s*(?:[：:]|[-—]|\\s*\$)').hasMatch(cleaned)) {
      return true;
    }
  }
  return false;
}

bool _looksLikeLooseMajorUpdateLine(String line) {
  final cleaned = _cleanLooseLine(
    line,
  ).replaceFirst(RegExp(r'^(?:[-+•·]\s*|\d+[.、]\s*)'), '').trim();
  if (cleaned.isEmpty) return false;
  return cleaned.startsWith('重大更新') ||
      cleaned.startsWith('本期无重大') ||
      cleaned.contains('重大突发更新');
}

bool _containsAnyLooseArrowOrBullet(String text) {
  for (final rawLine in const LineSplitter().convert(text)) {
    final line = rawLine.trim();
    if (line.contains('→') || line.contains('➡')) {
      return true;
    }
    if (RegExp(r'^(?:[-+•·]\s*|\d+[.、]\s*)').hasMatch(line)) {
      return true;
    }
  }
  return false;
}

List<String> _splitMarkdownPromptChunks(String markdown) {
  final chunks = <String>[];
  final buffer = StringBuffer();

  void flush() {
    final value = buffer.toString().trim();
    if (value.isNotEmpty) {
      chunks.add(value);
    }
    buffer.clear();
  }

  for (final line in const LineSplitter().convert(markdown)) {
    if (_isMarkdownDividerLine(line)) {
      flush();
      continue;
    }
    buffer.writeln(line);
  }
  flush();
  return chunks;
}

bool _isMarkdownDividerLine(String line) {
  final normalized = line.trim().replaceAll(' ', '');
  if (normalized.length < 3) return false;
  return RegExp(r'^[-_*━─=]{3,}$').hasMatch(normalized);
}

String? _classifyPromptChunk(String chunk) {
  final text = chunk.trim();
  if (text.isEmpty) return null;
  final plain = text.replaceAll(RegExp(r'[*_`]+'), '');

  if (_containsAnyLabel(plain, const <String>['交易结论', '最终结论']) &&
      _containsAnyLabel(plain, const <String>['核心理由', '最大风险'])) {
    return '交易结论';
  }
  if (_containsAnyLabel(plain, const <String>['短期催化', '中期逻辑']) &&
      _containsAnyLabel(plain, const <String>['当前主要风险', '主要风险'])) {
    return '投资观察与风险提示';
  }
  if (_containsAnyLabel(plain, const <String>['已披露信息', '影响判断']) &&
      _containsAnyLabel(plain, const <String>['标注依据来源', '依据来源'])) {
    return '基金观察';
  }
  if (_extractCompanyProgressBlocks(plain).isNotEmpty) {
    return '公司与技术进展';
  }
  if (_containsAnyLabel(plain, const <String>['板块整体', '重点个股'])) {
    return '市场行情与个股';
  }
  if (_looksLikeCorePointChunk(plain)) {
    return '核心要点';
  }
  return null;
}

bool _containsAnyLabel(String text, List<String> labels) {
  return labels.any(
    (label) => RegExp('${RegExp.escape(label)}\\s*[：:\\-—]').hasMatch(text),
  );
}

bool _looksLikeCorePointChunk(String text) {
  final lines = const LineSplitter().convert(text);
  var bulletCount = 0;
  var arrowCount = 0;
  for (final rawLine in lines) {
    final line = rawLine.trim();
    if (RegExp(r'^(?:[-+•·]\s*|\d+[.、]\s*)').hasMatch(line)) {
      bulletCount++;
    }
    if (line.contains('→') || line.contains('➡')) {
      arrowCount++;
    }
  }
  return bulletCount >= 2 && arrowCount >= 2;
}

void _appendSectionIfMissing(
  Map<String, String> sections,
  String title,
  String content,
) {
  final cleaned = content.trim();
  if (cleaned.isEmpty || sections.containsKey(title)) return;
  sections[title] = cleaned;
}

int _promptSectionIndex(String title) {
  final index = _knownMarkdownSections.indexOf(title);
  return index < 0 ? 0 : index;
}

class _MarkdownSectionHeading {
  const _MarkdownSectionHeading({
    required this.title,
    required this.inlineContent,
  });

  final String title;
  final String inlineContent;
}

const List<String> _knownMarkdownSections = <String>[
  '重大更新',
  '核心要点',
  '市场行情与个股',
  '公司与技术进展',
  '政策与行业动态',
  '基金观察',
  '投资观察与风险提示',
  '交易结论',
];

const Map<String, String> _markdownSectionAliases = <String, String>{
  '市场行情': '市场行情与个股',
  '政策与行业': '政策与行业动态',
  '重点基金观察': '基金观察',
  '投资观察与风险': '投资观察与风险提示',
  '投资观察': '投资观察与风险提示',
};

_MarkdownSectionHeading? _matchMarkdownSectionHeading(String rawLine) {
  final trimmed = rawLine.trim();
  if (trimmed.isEmpty) return null;

  final hasMarkdownHeading = RegExp(r'^#{1,6}\s*').hasMatch(trimmed);
  var line = trimmed
      .replaceFirst(RegExp(r'^#{1,6}\s*'), '')
      .replaceFirst(RegExp(r'^(?:[-+•·]\s+|\d+[.、]\s*)'), '')
      .replaceFirst(RegExp(r'^[一二三四五六七八九十]+[、.]\s*'), '')
      .trim();
  line = line.replaceFirst(RegExp(r'^\*{1,2}'), '').trim();
  line = line.replaceFirst(RegExp(r'\*{1,2}$'), '').trim();
  if (line.isEmpty) return null;

  final candidates = <MapEntry<String, String>>[
    ..._knownMarkdownSections.map((title) => MapEntry(title, title)),
    ..._markdownSectionAliases.entries,
  ];
  candidates.sort((a, b) => b.key.length.compareTo(a.key.length));

  for (final candidate in candidates) {
    final match = _matchSectionCandidate(
      line,
      candidate.key,
      allowLooseInline: hasMarkdownHeading,
    );
    if (match != null) {
      return _MarkdownSectionHeading(
        title: candidate.value,
        inlineContent: match,
      );
    }
  }
  return null;
}

String? _matchSectionCandidate(
  String line,
  String section, {
  required bool allowLooseInline,
}) {
  final escaped = RegExp.escape(section);
  final prefix = section == '基金观察' ? r'(?:[\dA-Za-z]+\s*)?' : '';
  final bracketedPattern = RegExp(
    '^\\*{0,2}\\s*【\\s*$prefix$escaped\\s*】\\s*\\*{0,2}\\s*(?:[：:\\-—]\\s*(.*))?\$',
  );
  final bracketed = bracketedPattern.firstMatch(line);
  if (bracketed != null) {
    return _cleanMarkdownSectionInlineContent(bracketed.group(1));
  }

  final explicitPattern = RegExp(
    '^\\*{0,2}\\s*$prefix$escaped\\s*\\*{0,2}\\s*(?:[：:\\-—]\\s*(.*)|\$)',
  );
  final explicit = explicitPattern.firstMatch(line);
  if (explicit != null) {
    return _cleanMarkdownSectionInlineContent(explicit.group(1));
  }

  if (!allowLooseInline) return null;
  final loosePattern = RegExp(
    '^\\*{0,2}\\s*$prefix$escaped\\s*\\*{0,2}\\s+(.+)\$',
  );
  final loose = loosePattern.firstMatch(line);
  if (loose != null) {
    return _cleanMarkdownSectionInlineContent(loose.group(1));
  }
  return null;
}

String _cleanMarkdownSectionInlineContent(String? content) {
  return (content ?? '')
      .replaceFirst(RegExp(r'^\*{1,2}\s*'), '')
      .replaceFirst(RegExp(r'\s*\*{1,2}$'), '')
      .trim();
}

String? _extractFirstMeaningfulLine(String? text) {
  if (text == null) {
    return null;
  }
  for (final rawLine in const LineSplitter().convert(text)) {
    final line = rawLine.replaceAll('*', '').trim();
    if (line.isNotEmpty) {
      return line;
    }
  }
  return null;
}

String? _extractLabeledMarkdownValue(String? text, String label) {
  return _extractLabeledMarkdownValueByAliases(text, <String>[label]);
}

String? _extractLabeledMarkdownValueByAliases(
  String? text,
  List<String> labels,
) {
  if (text == null || text.trim().isEmpty) {
    return null;
  }
  for (final rawLine in const LineSplitter().convert(text)) {
    final line = rawLine
        .replaceAll('*', '')
        .replaceFirst(RegExp(r'^(?:[-+•·]\s*|\d+[.、]\s*)'), '')
        .trim();
    for (final label in labels) {
      final match = RegExp(
        '^${RegExp.escape(label)}\\s*(?:[：:]|[-—])\\s*(.+)\$',
      ).firstMatch(line);
      if (match != null) {
        final value = match.group(1)?.trim() ?? '';
        return value.isEmpty ? null : value;
      }
    }
  }
  return null;
}

BriefSentiment? _parseBriefSentimentFromConclusionBlock(String text) {
  for (final rawLine in const LineSplitter().convert(text)) {
    final line = rawLine
        .replaceAll('*', '')
        .replaceFirst(RegExp(r'^(?:[-+•·]\s*|\d+[.、]\s*)'), '')
        .trim();
    if (line.isEmpty || line.startsWith('##') || line.startsWith('---')) {
      continue;
    }
    final sentiment = _parseBriefSentimentFromText(line);
    if (sentiment != null) {
      return sentiment;
    }
  }
  return null;
}

BriefSentiment? _parseBriefSentimentFromText(String? value) {
  if (value == null) {
    return null;
  }
  final normalized = value
      .replaceAll(RegExp(r'[\s\[\]【】（）()]'), '')
      .replaceAll('：', ':')
      .trim();
  if (normalized.isEmpty) {
    return null;
  }
  final looksLikePlaceholder =
      normalized.contains('偏多') &&
      normalized.contains('中性') &&
      normalized.contains('偏谨慎') &&
      RegExp(r'[/／|、,，]').hasMatch(normalized);
  if (looksLikePlaceholder) {
    return null;
  }
  final hasBullish =
      normalized.contains('偏多') ||
      normalized.contains('看多') ||
      normalized.contains('积极') ||
      normalized.contains('乐观');
  final hasCautious =
      normalized.contains('偏谨慎') ||
      normalized.contains('谨慎') ||
      normalized.contains('承压') ||
      normalized.contains('防守') ||
      normalized.contains('看空');
  final hasNeutral =
      normalized.contains('中性') ||
      normalized.contains('观望') ||
      normalized.contains('震荡');

  if (hasCautious && !hasBullish) {
    return BriefSentiment.cautious;
  }
  if (hasBullish && !hasCautious) {
    return BriefSentiment.bullish;
  }
  if (hasNeutral) {
    return BriefSentiment.neutral;
  }
  if (hasCautious) {
    return BriefSentiment.cautious;
  }
  if (hasBullish) {
    return BriefSentiment.bullish;
  }
  return null;
}

String? _extractReasonFromConclusionBlock(String text) {
  for (final rawLine in const LineSplitter().convert(text)) {
    final line = rawLine
        .replaceAll('*', '')
        .replaceFirst(RegExp(r'^(?:[-•]\s*|\d+[.、]\s*)'), '')
        .trim();
    if (line.isEmpty ||
        line.startsWith('##') ||
        line.startsWith('---') ||
        line.contains('最大风险') ||
        line.contains('主要风险') ||
        line.contains('风险提示')) {
      continue;
    }
    final reason = _stripConclusionNoise(line);
    if (reason.isNotEmpty &&
        reason != line &&
        !_isOnlyBriefSentiment(reason) &&
        !_looksLikeConclusionPlaceholder(reason)) {
      return reason;
    }
  }
  return null;
}

String _stripConclusionNoise(String value) {
  var result = value.trim();
  result = result.replaceFirst(
    RegExp(r'^(交易结论|最终结论|结论|交易建议|投资结论)\s*[：:\-—]\s*'),
    '',
  );
  result = result.replaceFirst(RegExp(r'^(偏多|中性|偏谨慎)\s*[，,。；;：:\-—]?\s*'), '');
  return result.trim();
}

bool _isOnlyBriefSentiment(String value) {
  final normalized = value.replaceAll(RegExp(r'[\s。.]'), '');
  return normalized == '偏多' || normalized == '中性' || normalized == '偏谨慎';
}

bool _looksLikeConclusionPlaceholder(String value) {
  final normalized = value.replaceAll(RegExp(r'\s+'), '');
  return normalized.contains('偏多') &&
      normalized.contains('中性') &&
      normalized.contains('偏谨慎') &&
      RegExp(r'[/／|、,，]').hasMatch(normalized);
}
