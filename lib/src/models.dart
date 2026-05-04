import 'dart:convert';

const Object _copySentinel = Object();

enum BriefSentiment { bullish, neutral, cautious }

enum InvestmentSector { cpo, semiconductor, nasdaq, commercialSpace }

enum PromptStyle { steadyAction, aggressiveTrading }

enum AppThemePreset { skyBlue, mono, dark }

String appThemePresetId(AppThemePreset preset) {
  switch (preset) {
    case AppThemePreset.skyBlue:
      return 'sky_blue';
    case AppThemePreset.mono:
      return 'mono';
    case AppThemePreset.dark:
      return 'dark';
  }
}

AppThemePreset appThemePresetFromId(String? value) {
  switch (value) {
    case 'mono':
      return AppThemePreset.mono;
    case 'dark':
      return AppThemePreset.dark;
    case 'sky_blue':
    default:
      return AppThemePreset.skyBlue;
  }
}

String appThemePresetLabel(AppThemePreset preset) {
  switch (preset) {
    case AppThemePreset.skyBlue:
      return '淡蓝';
    case AppThemePreset.mono:
      return '黑白灰';
    case AppThemePreset.dark:
      return '深色';
  }
}

String promptStyleId(PromptStyle style) {
  switch (style) {
    case PromptStyle.steadyAction:
      return 'steady_action';
    case PromptStyle.aggressiveTrading:
      return 'aggressive_trading';
  }
}

PromptStyle promptStyleFromId(String? value) {
  switch (value) {
    case 'aggressive_trading':
      return PromptStyle.aggressiveTrading;
    case 'steady_action':
    default:
      return PromptStyle.steadyAction;
  }
}

String promptStyleLabel(PromptStyle style) {
  switch (style) {
    case PromptStyle.steadyAction:
      return '稳健行动派';
    case PromptStyle.aggressiveTrading:
      return '短线激进派';
  }
}

String promptStyleDescription(PromptStyle style) {
  switch (style) {
    case PromptStyle.steadyAction:
      return '先给行动倾向，但更重证据链、触发条件和风险边界。';
    case PromptStyle.aggressiveTrading:
      return '更重盘中强弱、龙头切换和快速防守，动作倾向更直接。';
  }
}

String investmentSectorId(InvestmentSector sector) {
  switch (sector) {
    case InvestmentSector.cpo:
      return 'cpo';
    case InvestmentSector.semiconductor:
      return 'semiconductor';
    case InvestmentSector.nasdaq:
      return 'nasdaq';
    case InvestmentSector.commercialSpace:
      return 'commercial_space';
  }
}

InvestmentSector investmentSectorFromId(String? value) {
  switch (value) {
    case 'semiconductor':
      return InvestmentSector.semiconductor;
    case 'nasdaq':
      return InvestmentSector.nasdaq;
    case 'commercial_space':
      return InvestmentSector.commercialSpace;
    case 'cpo':
    default:
      return InvestmentSector.cpo;
  }
}

String briefSentimentLabel(BriefSentiment sentiment) {
  switch (sentiment) {
    case BriefSentiment.bullish:
      return '偏多';
    case BriefSentiment.neutral:
      return '中性';
    case BriefSentiment.cautious:
      return '偏谨慎';
  }
}

BriefSentiment briefSentimentFromLabel(String? value) {
  switch (value) {
    case '偏多':
      return BriefSentiment.bullish;
    case '偏谨慎':
      return BriefSentiment.cautious;
    default:
      return BriefSentiment.neutral;
  }
}

String formatCnDate(DateTime date) {
  return '${date.month}月${date.day}日';
}

String formatCnDateTime(DateTime date) {
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '${formatCnDate(date)} $hour:$minute';
}

double? tryParseNum(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toDouble();
  }
  final normalized = value.toString().replaceAll(',', '').trim();
  if (normalized.isEmpty || normalized == '--') {
    return null;
  }
  return double.tryParse(normalized);
}

String nonEmptyOrFallback(String? value, [String fallback = '暂无']) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? fallback : trimmed;
}

List<String> stringListFromJson(dynamic value) {
  return (value as List<dynamic>? ?? <dynamic>[])
      .map((entry) => entry.toString().trim())
      .where((entry) => entry.isNotEmpty)
      .toList();
}

int intFromJson(dynamic value, [int fallback = 0]) {
  final parsed = tryParseNum(value);
  if (parsed == null) {
    return fallback;
  }
  return parsed.round();
}

int? tryParseInt(dynamic value) {
  return tryParseNum(value)?.round();
}

bool boolFromJson(dynamic value) {
  if (value is bool) {
    return value;
  }
  final normalized = value?.toString().trim().toLowerCase() ?? '';
  return normalized == 'true' || normalized == '1' || normalized == 'yes';
}

int scoreFromJson(dynamic value) {
  final score = intFromJson(value);
  if (score < 0) {
    return 0;
  }
  if (score > 100) {
    return 100;
  }
  return score;
}

enum DataQuality { complete, partial, degraded, unavailable }

String dataQualityId(DataQuality quality) {
  switch (quality) {
    case DataQuality.complete:
      return 'complete';
    case DataQuality.partial:
      return 'partial';
    case DataQuality.degraded:
      return 'degraded';
    case DataQuality.unavailable:
      return 'unavailable';
  }
}

DataQuality dataQualityFromId(String? value) {
  switch (value) {
    case 'complete':
      return DataQuality.complete;
    case 'degraded':
      return DataQuality.degraded;
    case 'unavailable':
      return DataQuality.unavailable;
    case 'partial':
    default:
      return DataQuality.partial;
  }
}

String dataQualityLabel(DataQuality quality) {
  switch (quality) {
    case DataQuality.complete:
      return '数据完整';
    case DataQuality.partial:
      return '部分缺口';
    case DataQuality.degraded:
      return '降级可用';
    case DataQuality.unavailable:
      return '数据不可用';
  }
}

int _dataQualityRank(DataQuality quality) {
  switch (quality) {
    case DataQuality.complete:
      return 0;
    case DataQuality.partial:
      return 1;
    case DataQuality.degraded:
      return 2;
    case DataQuality.unavailable:
      return 3;
  }
}

DataQuality worstDataQuality(Iterable<DataQuality> qualities) {
  var worst = DataQuality.complete;
  for (final quality in qualities) {
    if (_dataQualityRank(quality) > _dataQualityRank(worst)) {
      worst = quality;
    }
  }
  return worst;
}

DataQuality dataQualityFromSourceStatuses(Iterable<SourceStatus> statuses) {
  final effectiveStatuses = statuses.toList();
  if (effectiveStatuses.isEmpty) {
    return DataQuality.partial;
  }
  return worstDataQuality(effectiveStatuses.map((status) => status.quality));
}

const Set<String> briefCoreSourceIds = <String>{
  'sector',
  'funds',
  'quotes',
  'news',
};

const Set<String> briefEnhancementSourceIds = <String>{'community', 'model'};

bool isCoreBriefSourceStatus(SourceStatus status) {
  return briefCoreSourceIds.contains(status.id);
}

bool isEnhancementBriefSourceStatus(SourceStatus status) {
  return briefEnhancementSourceIds.contains(status.id);
}

bool hasCompleteCoreSourceStatuses(Iterable<SourceStatus> statuses) {
  final coreStatuses = statuses.where(isCoreBriefSourceStatus).toList();
  return coreStatuses.isNotEmpty &&
      coreStatuses.every((status) => status.quality == DataQuality.complete);
}

bool hasEnhancementSourceGap(Iterable<SourceStatus> statuses) {
  return statuses.any(
    (status) =>
        isEnhancementBriefSourceStatus(status) &&
        status.quality != DataQuality.complete,
  );
}

DataQuality briefDataQualityFromSourceStatuses(
  Iterable<SourceStatus> statuses,
) {
  final effectiveStatuses = statuses.toList();
  if (effectiveStatuses.isEmpty) {
    return DataQuality.partial;
  }
  final coreStatuses = effectiveStatuses
      .where(isCoreBriefSourceStatus)
      .toList();
  if (coreStatuses.isEmpty) {
    return dataQualityFromSourceStatuses(effectiveStatuses);
  }
  final coreQuality = dataQualityFromSourceStatuses(coreStatuses);
  if (coreQuality == DataQuality.complete &&
      hasEnhancementSourceGap(effectiveStatuses)) {
    return DataQuality.partial;
  }
  return coreQuality;
}

class DataWarning {
  const DataWarning({
    required this.source,
    required this.message,
    this.quality = DataQuality.partial,
  });

  final String source;
  final String message;
  final DataQuality quality;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'source': source,
      'message': message,
      'quality': dataQualityId(quality),
    };
  }

  factory DataWarning.fromJson(Map<String, dynamic> json) {
    return DataWarning(
      source: nonEmptyOrFallback(json['source']?.toString(), '数据源'),
      message: nonEmptyOrFallback(json['message']?.toString(), '数据源存在缺口。'),
      quality: dataQualityFromId(json['quality']?.toString()),
    );
  }

  factory DataWarning.fromMessage(String message) {
    final normalized = message.trim();
    final source = _warningSourceFromMessage(normalized);
    final quality = normalized.contains('失败') || normalized.contains('不可用')
        ? DataQuality.degraded
        : DataQuality.partial;
    return DataWarning(
      source: source,
      message: normalized.isEmpty ? '数据源存在缺口。' : normalized,
      quality: quality,
    );
  }
}

String _warningSourceFromMessage(String message) {
  if (message.contains('基金吧') || message.contains('社区')) {
    return '社区情绪';
  }
  if (message.contains('行情') || message.contains('代表股')) {
    return '行情';
  }
  if (message.contains('新闻') || message.contains('公告')) {
    return '新闻公告';
  }
  if (message.contains('基金')) {
    return '基金';
  }
  if (message.contains('板块') || message.contains('指数')) {
    return '板块';
  }
  if (message.contains('AI') ||
      message.contains('模型') ||
      message.contains('搜索')) {
    return '模型';
  }
  return '数据源';
}

class SourceStatus {
  const SourceStatus({
    required this.id,
    required this.label,
    this.quality = DataQuality.complete,
    this.message = '正常',
    this.updatedAtIso = '',
    this.details = const <String>[],
  });

  final String id;
  final String label;
  final DataQuality quality;
  final String message;
  final String updatedAtIso;
  final List<String> details;

  bool get isHealthy => quality == DataQuality.complete;

  DateTime? get updatedAt =>
      updatedAtIso.trim().isEmpty ? null : DateTime.tryParse(updatedAtIso);

  SourceStatus copyWith({
    String? id,
    String? label,
    DataQuality? quality,
    String? message,
    String? updatedAtIso,
    List<String>? details,
  }) {
    return SourceStatus(
      id: id ?? this.id,
      label: label ?? this.label,
      quality: quality ?? this.quality,
      message: message ?? this.message,
      updatedAtIso: updatedAtIso ?? this.updatedAtIso,
      details: details ?? this.details,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'label': label,
      'quality': dataQualityId(quality),
      'message': message,
      'updatedAtIso': updatedAtIso,
      'details': details,
    };
  }

  factory SourceStatus.fromJson(Map<String, dynamic> json) {
    return SourceStatus(
      id: json['id']?.toString() ?? '',
      label: nonEmptyOrFallback(json['label']?.toString(), '数据源'),
      quality: dataQualityFromId(json['quality']?.toString()),
      message: nonEmptyOrFallback(json['message']?.toString(), '正常'),
      updatedAtIso: json['updatedAtIso']?.toString() ?? '',
      details: stringListFromJson(json['details']),
    );
  }
}

enum MarketThemeHeatState { normal, filtered, noData }

String marketThemeHeatStateId(MarketThemeHeatState state) {
  switch (state) {
    case MarketThemeHeatState.normal:
      return 'normal';
    case MarketThemeHeatState.filtered:
      return 'filtered';
    case MarketThemeHeatState.noData:
      return 'noData';
  }
}

MarketThemeHeatState marketThemeHeatStateFromId(String? value) {
  switch (value) {
    case 'normal':
      return MarketThemeHeatState.normal;
    case 'filtered':
      return MarketThemeHeatState.filtered;
    case 'noData':
      return MarketThemeHeatState.noData;
    default:
      return MarketThemeHeatState.normal;
  }
}

class MarketThemeHeat {
  const MarketThemeHeat({
    required this.theme,
    required this.boardCode,
    required this.boardName,
    this.changePct,
    this.turnoverYi,
    this.netFlowYi,
    this.upCount,
    this.downCount,
    this.leaderName,
    this.leaderChangePct,
    this.rawHeatScore = 0,
    this.boostHeatScore = 0,
    this.state = MarketThemeHeatState.normal,
  });

  final String theme;
  final String boardCode;
  final String boardName;
  final double? changePct;
  final double? turnoverYi;
  final double? netFlowYi;
  final int? upCount;
  final int? downCount;
  final String? leaderName;
  final double? leaderChangePct;
  final double rawHeatScore;
  final double boostHeatScore;
  final MarketThemeHeatState state;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'theme': theme,
    'boardCode': boardCode,
    'boardName': boardName,
    'changePct': _compactNumber(changePct),
    'turnoverYi': _compactNumber(turnoverYi),
    'netFlowYi': _compactNumber(netFlowYi),
    'upCount': upCount,
    'downCount': downCount,
    'leaderName': leaderName,
    'leaderChangePct': _compactNumber(leaderChangePct),
    'rawHeatScore': _compactNumber(rawHeatScore),
    'boostHeatScore': _compactNumber(boostHeatScore),
    'state': marketThemeHeatStateId(state),
  };

  factory MarketThemeHeat.fromJson(Map<String, dynamic> json) =>
      MarketThemeHeat(
        theme: json['theme']?.toString() ?? '',
        boardCode: json['boardCode']?.toString() ?? '',
        boardName: json['boardName']?.toString() ?? '',
        changePct: tryParseNum(json['changePct']),
        turnoverYi: tryParseNum(json['turnoverYi']),
        netFlowYi: tryParseNum(json['netFlowYi']),
        upCount: intFromJson(json['upCount']),
        downCount: intFromJson(json['downCount']),
        leaderName: json['leaderName']?.toString(),
        leaderChangePct: tryParseNum(json['leaderChangePct']),
        rawHeatScore: tryParseNum(json['rawHeatScore']) ?? 0,
        boostHeatScore: tryParseNum(json['boostHeatScore']) ?? 0,
        state: marketThemeHeatStateFromId(json['state']?.toString()),
      );
}

enum EtfFlowBucket { inflow, mildVolume, overheated, outflow, watch }

const List<EtfFlowBucket> etfFlowBucketOrder = <EtfFlowBucket>[
  EtfFlowBucket.inflow,
  EtfFlowBucket.mildVolume,
  EtfFlowBucket.overheated,
  EtfFlowBucket.outflow,
  EtfFlowBucket.watch,
];

String etfFlowBucketId(EtfFlowBucket bucket) {
  switch (bucket) {
    case EtfFlowBucket.inflow:
      return 'inflow';
    case EtfFlowBucket.mildVolume:
      return 'mild_volume';
    case EtfFlowBucket.overheated:
      return 'overheated';
    case EtfFlowBucket.outflow:
      return 'outflow';
    case EtfFlowBucket.watch:
      return 'watch';
  }
}

EtfFlowBucket etfFlowBucketFromId(String? value) {
  switch (value) {
    case 'inflow':
      return EtfFlowBucket.inflow;
    case 'mild_volume':
      return EtfFlowBucket.mildVolume;
    case 'overheated':
      return EtfFlowBucket.overheated;
    case 'outflow':
      return EtfFlowBucket.outflow;
    case 'watch':
    default:
      return EtfFlowBucket.watch;
  }
}

String etfFlowBucketLabel(EtfFlowBucket bucket) {
  switch (bucket) {
    case EtfFlowBucket.inflow:
      return '资金正在进';
    case EtfFlowBucket.mildVolume:
      return '温和放量';
    case EtfFlowBucket.overheated:
      return '过热拥挤';
    case EtfFlowBucket.outflow:
      return '流出退潮';
    case EtfFlowBucket.watch:
      return '观察';
  }
}

String etfFlowBucketShortLabel(EtfFlowBucket bucket) {
  switch (bucket) {
    case EtfFlowBucket.inflow:
      return '流入';
    case EtfFlowBucket.mildVolume:
      return '放量';
    case EtfFlowBucket.overheated:
      return '过热';
    case EtfFlowBucket.outflow:
      return '流出';
    case EtfFlowBucket.watch:
      return '观察';
  }
}

String etfFlowBucketDescription(EtfFlowBucket bucket) {
  switch (bucket) {
    case EtfFlowBucket.inflow:
      return '净流/成交占比和成交额排名靠前，涨幅没有明显过热。';
    case EtfFlowBucket.mildVolume:
      return '涨幅不高但净流、成交同步放大，偏向资金试探。';
    case EtfFlowBucket.overheated:
      return '涨幅、成交额和净流强度同步靠前，需要留意拥挤交易。';
    case EtfFlowBucket.outflow:
      return '净流出占比高，并伴随跌幅或成交放大。';
    case EtfFlowBucket.watch:
      return '信号不足、冲突或流动性偏弱，暂作跟踪。';
  }
}

enum EtfFlowMode { shareFlow, intradayMainFlow }

const List<EtfFlowMode> etfFlowModeOrder = <EtfFlowMode>[
  EtfFlowMode.shareFlow,
  EtfFlowMode.intradayMainFlow,
];

String etfFlowModeId(EtfFlowMode mode) {
  switch (mode) {
    case EtfFlowMode.shareFlow:
      return 'share_flow';
    case EtfFlowMode.intradayMainFlow:
      return 'intraday_main_flow';
  }
}

EtfFlowMode etfFlowModeFromId(String? value) {
  switch (value) {
    case 'intraday_main_flow':
      return EtfFlowMode.intradayMainFlow;
    case 'share_flow':
    default:
      return EtfFlowMode.shareFlow;
  }
}

String etfFlowModeLabel(EtfFlowMode mode) {
  switch (mode) {
    case EtfFlowMode.shareFlow:
      return '份额净申赎';
    case EtfFlowMode.intradayMainFlow:
      return '盘中主力资金';
  }
}

String etfFlowModeDescription(EtfFlowMode mode) {
  switch (mode) {
    case EtfFlowMode.shareFlow:
      return '交易所近5日份额历史优先，披露申购赎回和本地基线作兜底。';
    case EtfFlowMode.intradayMainFlow:
      return '东方财富盘中主力净流，适合观察短线热度。';
  }
}

enum EtfThemeFlowRow { inflow, watch, outflow }

const List<EtfThemeFlowRow> etfThemeFlowRowOrder = <EtfThemeFlowRow>[
  EtfThemeFlowRow.inflow,
  EtfThemeFlowRow.watch,
  EtfThemeFlowRow.outflow,
];

String etfThemeFlowRowId(EtfThemeFlowRow row) {
  switch (row) {
    case EtfThemeFlowRow.inflow:
      return 'inflow';
    case EtfThemeFlowRow.watch:
      return 'watch';
    case EtfThemeFlowRow.outflow:
      return 'outflow';
  }
}

EtfThemeFlowRow etfThemeFlowRowFromId(String? value) {
  switch (value) {
    case 'inflow':
      return EtfThemeFlowRow.inflow;
    case 'outflow':
      return EtfThemeFlowRow.outflow;
    case 'watch':
    default:
      return EtfThemeFlowRow.watch;
  }
}

String etfThemeFlowRowLabel(EtfThemeFlowRow row, EtfFlowMode mode) {
  switch (mode) {
    case EtfFlowMode.shareFlow:
      switch (row) {
        case EtfThemeFlowRow.inflow:
          return '净申购';
        case EtfThemeFlowRow.watch:
          return '观望';
        case EtfThemeFlowRow.outflow:
          return '净赎回';
      }
    case EtfFlowMode.intradayMainFlow:
      switch (row) {
        case EtfThemeFlowRow.inflow:
          return '盘中流入';
        case EtfThemeFlowRow.watch:
          return '观望';
        case EtfThemeFlowRow.outflow:
          return '盘中流出';
      }
  }
}

String etfTopicFlowRowLabel(EtfThemeFlowRow row) {
  switch (row) {
    case EtfThemeFlowRow.inflow:
      return '流入';
    case EtfThemeFlowRow.watch:
      return '观望';
    case EtfThemeFlowRow.outflow:
      return '流出';
  }
}

enum EtfTopicStyleColumn { highRichHandsome, newPower, potential, coldBench }

const List<EtfTopicStyleColumn> etfTopicStyleColumnOrder =
    <EtfTopicStyleColumn>[
      EtfTopicStyleColumn.highRichHandsome,
      EtfTopicStyleColumn.newPower,
      EtfTopicStyleColumn.potential,
      EtfTopicStyleColumn.coldBench,
    ];

String etfTopicStyleColumnId(EtfTopicStyleColumn column) {
  switch (column) {
    case EtfTopicStyleColumn.highRichHandsome:
      return 'high_rich_handsome';
    case EtfTopicStyleColumn.newPower:
      return 'new_power';
    case EtfTopicStyleColumn.potential:
      return 'potential';
    case EtfTopicStyleColumn.coldBench:
      return 'cold_bench';
  }
}

EtfTopicStyleColumn etfTopicStyleColumnFromId(String? value) {
  switch (value) {
    case 'high_rich_handsome':
      return EtfTopicStyleColumn.highRichHandsome;
    case 'potential':
      return EtfTopicStyleColumn.potential;
    case 'cold_bench':
      return EtfTopicStyleColumn.coldBench;
    case 'new_power':
    default:
      return EtfTopicStyleColumn.newPower;
  }
}

String etfTopicStyleColumnLabel(EtfTopicStyleColumn column) {
  switch (column) {
    case EtfTopicStyleColumn.highRichHandsome:
      return '高位强势';
    case EtfTopicStyleColumn.newPower:
      return '趋势成长';
    case EtfTopicStyleColumn.potential:
      return '低位修复';
    case EtfTopicStyleColumn.coldBench:
      return '高位滞涨';
  }
}

String etfTopicStyleColumnDescription(EtfTopicStyleColumn column) {
  switch (column) {
    case EtfTopicStyleColumn.highRichHandsome:
      return '价格位置偏高，近1年涨幅排名靠前。';
    case EtfTopicStyleColumn.newPower:
      return '近1年涨幅排名靠前，价格位置仍处于中位区间。';
    case EtfTopicStyleColumn.potential:
      return '价格位置偏低，处于修复或蓄势阶段。';
    case EtfTopicStyleColumn.coldBench:
      return '价格位置偏高，但近1年涨幅排名落后。';
  }
}

enum EtfTopicCoverageStatus {
  complete,
  missingRepresentativeEtf,
  missingShareHistory,
}

String etfTopicCoverageStatusId(EtfTopicCoverageStatus status) {
  switch (status) {
    case EtfTopicCoverageStatus.complete:
      return 'complete';
    case EtfTopicCoverageStatus.missingRepresentativeEtf:
      return 'missing_representative_etf';
    case EtfTopicCoverageStatus.missingShareHistory:
      return 'missing_share_history';
  }
}

EtfTopicCoverageStatus etfTopicCoverageStatusFromId(String? value) {
  switch (value) {
    case 'missing_representative_etf':
      return EtfTopicCoverageStatus.missingRepresentativeEtf;
    case 'missing_share_history':
      return EtfTopicCoverageStatus.missingShareHistory;
    case 'complete':
    default:
      return EtfTopicCoverageStatus.complete;
  }
}

String etfTopicCoverageStatusLabel(EtfTopicCoverageStatus status) {
  switch (status) {
    case EtfTopicCoverageStatus.complete:
      return '份额完整';
    case EtfTopicCoverageStatus.missingRepresentativeEtf:
      return '缺代表ETF';
    case EtfTopicCoverageStatus.missingShareHistory:
      return '缺近5日份额';
  }
}

enum EtfThemeMatrixColumn {
  highValuationHighHeat,
  heatRelay,
  lowValuationPotential,
  highValuationLowHeat,
}

const List<EtfThemeMatrixColumn> etfThemeMatrixColumnOrder =
    <EtfThemeMatrixColumn>[
      EtfThemeMatrixColumn.highValuationHighHeat,
      EtfThemeMatrixColumn.heatRelay,
      EtfThemeMatrixColumn.lowValuationPotential,
      EtfThemeMatrixColumn.highValuationLowHeat,
    ];

String etfThemeMatrixColumnId(EtfThemeMatrixColumn column) {
  switch (column) {
    case EtfThemeMatrixColumn.highValuationHighHeat:
      return 'high_valuation_high_heat';
    case EtfThemeMatrixColumn.heatRelay:
      return 'heat_relay';
    case EtfThemeMatrixColumn.lowValuationPotential:
      return 'low_valuation_potential';
    case EtfThemeMatrixColumn.highValuationLowHeat:
      return 'high_valuation_low_heat';
  }
}

EtfThemeMatrixColumn etfThemeMatrixColumnFromId(String? value) {
  switch (value) {
    case 'high_valuation_high_heat':
      return EtfThemeMatrixColumn.highValuationHighHeat;
    case 'low_valuation_potential':
      return EtfThemeMatrixColumn.lowValuationPotential;
    case 'high_valuation_low_heat':
      return EtfThemeMatrixColumn.highValuationLowHeat;
    case 'heat_relay':
    default:
      return EtfThemeMatrixColumn.heatRelay;
  }
}

String etfThemeMatrixColumnLabel(EtfThemeMatrixColumn column) {
  switch (column) {
    case EtfThemeMatrixColumn.highValuationHighHeat:
      return '高估高热';
    case EtfThemeMatrixColumn.heatRelay:
      return '热度接力';
    case EtfThemeMatrixColumn.lowValuationPotential:
      return '低估蓄势';
    case EtfThemeMatrixColumn.highValuationLowHeat:
      return '高估低热';
  }
}

String etfThemeMatrixColumnDescription(EtfThemeMatrixColumn column) {
  switch (column) {
    case EtfThemeMatrixColumn.highValuationHighHeat:
      return '估值分位和热度都偏高，重点看拥挤风险。';
    case EtfThemeMatrixColumn.heatRelay:
      return '估值未进入高估区，热度明显转强。';
    case EtfThemeMatrixColumn.lowValuationPotential:
      return '估值偏低，热度尚未充分释放。';
    case EtfThemeMatrixColumn.highValuationLowHeat:
      return '估值偏高但热度偏弱，资金验证不足。';
  }
}

enum EtfFlowAiDigestStatus { notConfigured, generating, success, failed }

String etfFlowAiDigestStatusId(EtfFlowAiDigestStatus status) {
  switch (status) {
    case EtfFlowAiDigestStatus.notConfigured:
      return 'not_configured';
    case EtfFlowAiDigestStatus.generating:
      return 'generating';
    case EtfFlowAiDigestStatus.success:
      return 'success';
    case EtfFlowAiDigestStatus.failed:
      return 'failed';
  }
}

EtfFlowAiDigestStatus etfFlowAiDigestStatusFromId(String? value) {
  switch (value) {
    case 'generating':
      return EtfFlowAiDigestStatus.generating;
    case 'success':
      return EtfFlowAiDigestStatus.success;
    case 'failed':
      return EtfFlowAiDigestStatus.failed;
    case 'not_configured':
    default:
      return EtfFlowAiDigestStatus.notConfigured;
  }
}

String etfFlowAiDigestStatusLabel(EtfFlowAiDigestStatus status) {
  switch (status) {
    case EtfFlowAiDigestStatus.notConfigured:
      return '规则解读';
    case EtfFlowAiDigestStatus.generating:
      return 'AI生成中';
    case EtfFlowAiDigestStatus.success:
      return 'AI增强';
    case EtfFlowAiDigestStatus.failed:
      return 'AI失败';
  }
}

class EtfFlowAiDigestState {
  const EtfFlowAiDigestState({
    this.status = EtfFlowAiDigestStatus.notConfigured,
    this.message = '模型配置未完成，当前使用规则解读。',
    this.updatedAtIso = '',
  });

  final EtfFlowAiDigestStatus status;
  final String message;
  final String updatedAtIso;

  bool get isGenerating => status == EtfFlowAiDigestStatus.generating;

  DateTime? get updatedAt =>
      updatedAtIso.trim().isEmpty ? null : DateTime.tryParse(updatedAtIso);

  EtfFlowAiDigestState copyWith({
    EtfFlowAiDigestStatus? status,
    String? message,
    String? updatedAtIso,
  }) {
    return EtfFlowAiDigestState(
      status: status ?? this.status,
      message: message ?? this.message,
      updatedAtIso: updatedAtIso ?? this.updatedAtIso,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'status': etfFlowAiDigestStatusId(status),
      'message': message,
      'updatedAtIso': updatedAtIso,
    };
  }

  factory EtfFlowAiDigestState.fromJson(Map<String, dynamic> json) {
    return EtfFlowAiDigestState(
      status: etfFlowAiDigestStatusFromId(json['status']?.toString()),
      message: nonEmptyOrFallback(json['message']?.toString(), '当前使用规则解读。'),
      updatedAtIso: json['updatedAtIso']?.toString() ?? '',
    );
  }
}

enum MainlineAiInterpretationStatus {
  notConfigured,
  generating,
  success,
  failed,
}

String mainlineAiInterpretationStatusId(MainlineAiInterpretationStatus status) {
  switch (status) {
    case MainlineAiInterpretationStatus.notConfigured:
      return 'not_configured';
    case MainlineAiInterpretationStatus.generating:
      return 'generating';
    case MainlineAiInterpretationStatus.success:
      return 'success';
    case MainlineAiInterpretationStatus.failed:
      return 'failed';
  }
}

MainlineAiInterpretationStatus mainlineAiInterpretationStatusFromId(
  String? value,
) {
  switch (value) {
    case 'generating':
      return MainlineAiInterpretationStatus.generating;
    case 'success':
      return MainlineAiInterpretationStatus.success;
    case 'failed':
      return MainlineAiInterpretationStatus.failed;
    case 'not_configured':
    default:
      return MainlineAiInterpretationStatus.notConfigured;
  }
}

String mainlineAiInterpretationStatusLabel(
  MainlineAiInterpretationStatus status,
) {
  switch (status) {
    case MainlineAiInterpretationStatus.notConfigured:
      return '规则解读';
    case MainlineAiInterpretationStatus.generating:
      return 'AI生成中';
    case MainlineAiInterpretationStatus.success:
      return 'AI解读';
    case MainlineAiInterpretationStatus.failed:
      return 'AI失败';
  }
}

class MainlineAiInterpretation {
  const MainlineAiInterpretation({
    required this.headline,
    required this.summary,
    required this.conclusion,
    this.bullets = const <String>[],
    this.watchItems = const <String>[],
    this.risks = const <String>[],
    this.riskFactors = const <String>[],
    this.keyInsights = const <String>[],
    this.historicalContext = '',
    this.updatedAtIso = '',
  });

  final String headline;
  final String summary;
  final String conclusion;
  final List<String> bullets;
  final List<String> watchItems;
  final List<String> risks;
  final List<String> riskFactors;
  final List<String> keyInsights;
  final String historicalContext;
  final String updatedAtIso;

  DateTime? get updatedAt =>
      updatedAtIso.trim().isEmpty ? null : DateTime.tryParse(updatedAtIso);

  MainlineAiInterpretation copyWith({
    String? headline,
    String? summary,
    String? conclusion,
    List<String>? bullets,
    List<String>? watchItems,
    List<String>? risks,
    List<String>? riskFactors,
    List<String>? keyInsights,
    String? historicalContext,
    String? updatedAtIso,
  }) {
    return MainlineAiInterpretation(
      headline: headline ?? this.headline,
      summary: summary ?? this.summary,
      conclusion: conclusion ?? this.conclusion,
      bullets: bullets ?? this.bullets,
      watchItems: watchItems ?? this.watchItems,
      risks: risks ?? this.risks,
      riskFactors: riskFactors ?? this.riskFactors,
      keyInsights: keyInsights ?? this.keyInsights,
      historicalContext: historicalContext ?? this.historicalContext,
      updatedAtIso: updatedAtIso ?? this.updatedAtIso,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'headline': headline,
      'summary': summary,
      'conclusion': conclusion,
      'bullets': bullets,
      'watchItems': watchItems,
      'risks': risks,
      'riskFactors': riskFactors,
      'keyInsights': keyInsights,
      'historicalContext': historicalContext,
      'updatedAtIso': updatedAtIso,
    };
  }

  factory MainlineAiInterpretation.fromJson(Map<String, dynamic> json) {
    return MainlineAiInterpretation(
      headline: nonEmptyOrFallback(json['headline']?.toString(), '主线基金规则解读'),
      summary: nonEmptyOrFallback(json['summary']?.toString(), '暂无解读。'),
      conclusion: nonEmptyOrFallback(json['conclusion']?.toString(), '暂无结论。'),
      bullets: stringListFromJson(json['bullets']).take(4).toList(),
      watchItems: stringListFromJson(json['watchItems']).take(4).toList(),
      risks: stringListFromJson(json['risks']).take(4).toList(),
      riskFactors: stringListFromJson(json['riskFactors']).take(3).toList(),
      keyInsights: stringListFromJson(json['keyInsights']).take(3).toList(),
      historicalContext: json['historicalContext']?.toString() ?? '',
      updatedAtIso: json['updatedAtIso']?.toString() ?? '',
    );
  }
}

class MainlineAiInterpretationState {
  const MainlineAiInterpretationState({
    this.status = MainlineAiInterpretationStatus.notConfigured,
    this.message = '模型配置未完成，当前使用规则解读。',
    this.updatedAtIso = '',
  });

  final MainlineAiInterpretationStatus status;
  final String message;
  final String updatedAtIso;

  bool get isGenerating => status == MainlineAiInterpretationStatus.generating;

  DateTime? get updatedAt =>
      updatedAtIso.trim().isEmpty ? null : DateTime.tryParse(updatedAtIso);

  MainlineAiInterpretationState copyWith({
    MainlineAiInterpretationStatus? status,
    String? message,
    String? updatedAtIso,
  }) {
    return MainlineAiInterpretationState(
      status: status ?? this.status,
      message: message ?? this.message,
      updatedAtIso: updatedAtIso ?? this.updatedAtIso,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'status': mainlineAiInterpretationStatusId(status),
      'message': message,
      'updatedAtIso': updatedAtIso,
    };
  }

  factory MainlineAiInterpretationState.fromJson(Map<String, dynamic> json) {
    return MainlineAiInterpretationState(
      status: mainlineAiInterpretationStatusFromId(json['status']?.toString()),
      message: nonEmptyOrFallback(json['message']?.toString(), '当前使用规则解读。'),
      updatedAtIso: json['updatedAtIso']?.toString() ?? '',
    );
  }
}

class EtfShareFlowDisclosure {
  const EtfShareFlowDisclosure({
    required this.disclosedAt,
    this.purchaseSharesYi,
    this.redemptionSharesYi,
    this.endingSharesYi,
    this.endingNetAssetYi,
  });

  final String disclosedAt;
  final double? purchaseSharesYi;
  final double? redemptionSharesYi;
  final double? endingSharesYi;
  final double? endingNetAssetYi;

  double? get netPurchaseSharesYi {
    if (purchaseSharesYi == null && redemptionSharesYi == null) {
      return null;
    }
    return (purchaseSharesYi ?? 0) - (redemptionSharesYi ?? 0);
  }

  bool get hasData =>
      disclosedAt.trim().isNotEmpty ||
      purchaseSharesYi != null ||
      redemptionSharesYi != null ||
      endingSharesYi != null ||
      endingNetAssetYi != null;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'disclosedAt': disclosedAt,
      'purchaseSharesYi': _compactNumber(purchaseSharesYi),
      'redemptionSharesYi': _compactNumber(redemptionSharesYi),
      'endingSharesYi': _compactNumber(endingSharesYi),
      'endingNetAssetYi': _compactNumber(endingNetAssetYi),
    };
  }

  Map<String, dynamic> toCompactPromptJson() {
    return <String, dynamic>{
      'disclosedAt': disclosedAt,
      'purchaseSharesYi': _compactNumber(purchaseSharesYi),
      'redemptionSharesYi': _compactNumber(redemptionSharesYi),
      'netPurchaseSharesYi': _compactNumber(netPurchaseSharesYi),
      'endingSharesYi': _compactNumber(endingSharesYi),
      'endingNetAssetYi': _compactNumber(endingNetAssetYi),
    };
  }

  factory EtfShareFlowDisclosure.fromJson(Map<String, dynamic> json) {
    return EtfShareFlowDisclosure(
      disclosedAt: json['disclosedAt']?.toString() ?? '',
      purchaseSharesYi: tryParseNum(json['purchaseSharesYi']),
      redemptionSharesYi: tryParseNum(json['redemptionSharesYi']),
      endingSharesYi: tryParseNum(json['endingSharesYi']),
      endingNetAssetYi: tryParseNum(json['endingNetAssetYi']),
    );
  }
}

class EtfShareBaseline {
  const EtfShareBaseline({
    required this.code,
    required this.estimatedShares,
    required this.price,
    required this.updatedAtIso,
  });

  final String code;
  final double estimatedShares;
  final double? price;
  final String updatedAtIso;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'estimatedShares': _compactNumber(estimatedShares, 4),
      'price': _compactNumber(price, 4),
      'updatedAtIso': updatedAtIso,
    };
  }

  factory EtfShareBaseline.fromJson(Map<String, dynamic> json) {
    return EtfShareBaseline(
      code: json['code']?.toString() ?? '',
      estimatedShares: tryParseNum(json['estimatedShares']) ?? 0,
      price: tryParseNum(json['price']),
      updatedAtIso: json['updatedAtIso']?.toString() ?? '',
    );
  }
}

class EtfFlowItem {
  const EtfFlowItem({
    required this.code,
    required this.market,
    required this.name,
    required this.quoteUrl,
    this.price,
    this.changePct,
    this.turnoverAmount,
    this.totalMarketValue,
    this.freeFloatMarketValue,
    this.intradayMainNetFlow,
    this.netFlowTurnoverRatio,
    this.estimatedShares,
    this.estimatedShareChange,
    this.shareFlowDisclosure,
    this.shareFlowConfidence = 0,
    this.flowRatioPercentile = 0,
    this.turnoverPercentile = 0,
    this.changePctPercentile = 0,
    this.flowRatioRank = 0,
    this.turnoverRank = 0,
    this.changePctRank = 0,
    this.themeRank = 0,
    this.themeKey = 'other',
    this.themeName = '其他',
    this.indexCode = '',
    this.indexName = '',
    this.theme = '其他',
    this.bucket = EtfFlowBucket.watch,
    this.score = 0,
    this.evidence = '',
  });

  final String code;
  final int market;
  final String name;
  final String quoteUrl;
  final double? price;
  final double? changePct;
  final double? turnoverAmount;
  final double? totalMarketValue;
  final double? freeFloatMarketValue;
  final double? intradayMainNetFlow;
  final double? netFlowTurnoverRatio;
  final double? estimatedShares;
  final double? estimatedShareChange;
  final EtfShareFlowDisclosure? shareFlowDisclosure;
  final double shareFlowConfidence;
  final double flowRatioPercentile;
  final double turnoverPercentile;
  final double changePctPercentile;
  final int flowRatioRank;
  final int turnoverRank;
  final int changePctRank;
  final int themeRank;
  final String themeKey;
  final String themeName;
  final String indexCode;
  final String indexName;
  final String theme;
  final EtfFlowBucket bucket;
  final double score;
  final String evidence;

  bool get hasPositiveFlow => (intradayMainNetFlow ?? 0) > 0;

  bool get hasNegativeFlow => (intradayMainNetFlow ?? 0) < 0;

  EtfFlowItem copyWith({
    String? code,
    int? market,
    String? name,
    String? quoteUrl,
    Object? price = _copySentinel,
    Object? changePct = _copySentinel,
    Object? turnoverAmount = _copySentinel,
    Object? totalMarketValue = _copySentinel,
    Object? freeFloatMarketValue = _copySentinel,
    Object? intradayMainNetFlow = _copySentinel,
    Object? netFlowTurnoverRatio = _copySentinel,
    Object? estimatedShares = _copySentinel,
    Object? estimatedShareChange = _copySentinel,
    EtfShareFlowDisclosure? shareFlowDisclosure,
    double? shareFlowConfidence,
    double? flowRatioPercentile,
    double? turnoverPercentile,
    double? changePctPercentile,
    int? flowRatioRank,
    int? turnoverRank,
    int? changePctRank,
    int? themeRank,
    String? themeKey,
    String? themeName,
    String? indexCode,
    String? indexName,
    String? theme,
    EtfFlowBucket? bucket,
    double? score,
    String? evidence,
  }) {
    return EtfFlowItem(
      code: code ?? this.code,
      market: market ?? this.market,
      name: name ?? this.name,
      quoteUrl: quoteUrl ?? this.quoteUrl,
      price: identical(price, _copySentinel) ? this.price : price as double?,
      changePct: identical(changePct, _copySentinel)
          ? this.changePct
          : changePct as double?,
      turnoverAmount: identical(turnoverAmount, _copySentinel)
          ? this.turnoverAmount
          : turnoverAmount as double?,
      totalMarketValue: identical(totalMarketValue, _copySentinel)
          ? this.totalMarketValue
          : totalMarketValue as double?,
      freeFloatMarketValue: identical(freeFloatMarketValue, _copySentinel)
          ? this.freeFloatMarketValue
          : freeFloatMarketValue as double?,
      intradayMainNetFlow: identical(intradayMainNetFlow, _copySentinel)
          ? this.intradayMainNetFlow
          : intradayMainNetFlow as double?,
      netFlowTurnoverRatio: identical(netFlowTurnoverRatio, _copySentinel)
          ? this.netFlowTurnoverRatio
          : netFlowTurnoverRatio as double?,
      estimatedShares: identical(estimatedShares, _copySentinel)
          ? this.estimatedShares
          : estimatedShares as double?,
      estimatedShareChange: identical(estimatedShareChange, _copySentinel)
          ? this.estimatedShareChange
          : estimatedShareChange as double?,
      shareFlowDisclosure: shareFlowDisclosure ?? this.shareFlowDisclosure,
      shareFlowConfidence: shareFlowConfidence ?? this.shareFlowConfidence,
      flowRatioPercentile: flowRatioPercentile ?? this.flowRatioPercentile,
      turnoverPercentile: turnoverPercentile ?? this.turnoverPercentile,
      changePctPercentile: changePctPercentile ?? this.changePctPercentile,
      flowRatioRank: flowRatioRank ?? this.flowRatioRank,
      turnoverRank: turnoverRank ?? this.turnoverRank,
      changePctRank: changePctRank ?? this.changePctRank,
      themeRank: themeRank ?? this.themeRank,
      themeKey: themeKey ?? this.themeKey,
      themeName: themeName ?? this.themeName,
      indexCode: indexCode ?? this.indexCode,
      indexName: indexName ?? this.indexName,
      theme: theme ?? this.theme,
      bucket: bucket ?? this.bucket,
      score: score ?? this.score,
      evidence: evidence ?? this.evidence,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'market': market,
      'name': name,
      'quoteUrl': quoteUrl,
      'price': _compactNumber(price),
      'changePct': _compactNumber(changePct),
      'turnoverAmount': _compactNumber(turnoverAmount, 0),
      'totalMarketValue': _compactNumber(totalMarketValue, 0),
      'freeFloatMarketValue': _compactNumber(freeFloatMarketValue, 0),
      'intradayMainNetFlow': _compactNumber(intradayMainNetFlow, 0),
      'netFlowTurnoverRatio': _compactNumber(netFlowTurnoverRatio, 6),
      'estimatedShares': _compactNumber(estimatedShares, 4),
      'estimatedShareChange': _compactNumber(estimatedShareChange, 4),
      'shareFlowDisclosure': shareFlowDisclosure?.toJson(),
      'shareFlowConfidence': _compactNumber(shareFlowConfidence, 4),
      'flowRatioPercentile': _compactNumber(flowRatioPercentile, 4),
      'turnoverPercentile': _compactNumber(turnoverPercentile, 4),
      'changePctPercentile': _compactNumber(changePctPercentile, 4),
      'flowRatioRank': flowRatioRank,
      'turnoverRank': turnoverRank,
      'changePctRank': changePctRank,
      'themeRank': themeRank,
      'themeKey': themeKey,
      'themeName': themeName,
      'indexCode': indexCode,
      'indexName': indexName,
      'theme': theme,
      'bucket': etfFlowBucketId(bucket),
      'score': _compactNumber(score, 4),
      'evidence': evidence,
    };
  }

  Map<String, dynamic> toCompactPromptJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'themeKey': themeKey,
      'themeName': themeName,
      'indexCode': indexCode,
      'indexName': indexName,
      'bucket': etfFlowBucketLabel(bucket),
      'price': _compactNumber(price),
      'changePct': _compactNumber(changePct),
      'turnoverYi': _compactNumber((turnoverAmount ?? 0) / 100000000),
      'mainNetFlowYi': _compactNumber((intradayMainNetFlow ?? 0) / 100000000),
      'netFlowTurnoverRatioPct': _compactNumber(
        (netFlowTurnoverRatio ?? 0) * 100,
      ),
      'estimatedShareChangeYi': _compactNumber(
        estimatedShareChange == null ? null : estimatedShareChange! / 100000000,
      ),
      'shareFlowConfidence': _compactNumber(shareFlowConfidence, 2),
      if (shareFlowDisclosure?.hasData == true)
        'shareFlowDisclosure': shareFlowDisclosure!.toCompactPromptJson(),
      'score': _compactNumber(score, 2),
      'evidence': _compactPromptText(evidence, 120),
    };
  }

  factory EtfFlowItem.fromJson(Map<String, dynamic> json) {
    final disclosureJson = json['shareFlowDisclosure'];
    return EtfFlowItem(
      code: json['code']?.toString() ?? '',
      market: intFromJson(json['market']),
      name: json['name']?.toString() ?? '',
      quoteUrl: json['quoteUrl']?.toString() ?? '',
      price: tryParseNum(json['price']),
      changePct: tryParseNum(json['changePct']),
      turnoverAmount: tryParseNum(json['turnoverAmount']),
      totalMarketValue: tryParseNum(json['totalMarketValue']),
      freeFloatMarketValue: tryParseNum(json['freeFloatMarketValue']),
      intradayMainNetFlow: tryParseNum(json['intradayMainNetFlow']),
      netFlowTurnoverRatio: tryParseNum(json['netFlowTurnoverRatio']),
      estimatedShares: tryParseNum(json['estimatedShares']),
      estimatedShareChange: tryParseNum(json['estimatedShareChange']),
      shareFlowDisclosure: disclosureJson is Map
          ? EtfShareFlowDisclosure.fromJson(
              Map<String, dynamic>.from(disclosureJson),
            )
          : null,
      shareFlowConfidence: tryParseNum(json['shareFlowConfidence']) ?? 0,
      flowRatioPercentile: tryParseNum(json['flowRatioPercentile']) ?? 0,
      turnoverPercentile: tryParseNum(json['turnoverPercentile']) ?? 0,
      changePctPercentile: tryParseNum(json['changePctPercentile']) ?? 0,
      flowRatioRank: intFromJson(json['flowRatioRank']),
      turnoverRank: intFromJson(json['turnoverRank']),
      changePctRank: intFromJson(json['changePctRank']),
      themeRank: intFromJson(json['themeRank']),
      themeKey: nonEmptyOrFallback(json['themeKey']?.toString(), 'other'),
      themeName: nonEmptyOrFallback(
        json['themeName']?.toString() ?? json['theme']?.toString(),
        '其他',
      ),
      indexCode: json['indexCode']?.toString() ?? '',
      indexName: json['indexName']?.toString() ?? '',
      theme: nonEmptyOrFallback(
        json['theme']?.toString() ?? json['themeName']?.toString(),
        '其他',
      ),
      bucket: etfFlowBucketFromId(json['bucket']?.toString()),
      score: tryParseNum(json['score']) ?? 0,
      evidence: json['evidence']?.toString() ?? '',
    );
  }
}

class EtfThemeFlow {
  const EtfThemeFlow({
    required this.themeName,
    required this.etfCount,
    this.turnoverAmount = 0,
    this.netFlow = 0,
    this.risingRatio = 0,
    this.representativeEtfs = const <String>[],
    this.strengthScore = 0,
  });

  final String themeName;
  final int etfCount;
  final double turnoverAmount;
  final double netFlow;
  final double risingRatio;
  final List<String> representativeEtfs;
  final double strengthScore;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'themeName': themeName,
      'etfCount': etfCount,
      'turnoverAmount': _compactNumber(turnoverAmount, 0),
      'netFlow': _compactNumber(netFlow, 0),
      'risingRatio': _compactNumber(risingRatio, 4),
      'representativeEtfs': representativeEtfs,
      'strengthScore': _compactNumber(strengthScore, 4),
    };
  }

  Map<String, dynamic> toCompactPromptJson() {
    return <String, dynamic>{
      'themeName': themeName,
      'etfCount': etfCount,
      'turnoverYi': _compactNumber(turnoverAmount / 100000000),
      'netFlowYi': _compactNumber(netFlow / 100000000),
      'risingRatioPct': _compactNumber(risingRatio * 100, 2),
      'representativeEtfs': representativeEtfs.take(4).toList(),
      'strengthScore': _compactNumber(strengthScore, 2),
    };
  }

  factory EtfThemeFlow.fromJson(Map<String, dynamic> json) {
    return EtfThemeFlow(
      themeName: nonEmptyOrFallback(json['themeName']?.toString(), '其他'),
      etfCount: intFromJson(json['etfCount']),
      turnoverAmount: tryParseNum(json['turnoverAmount']) ?? 0,
      netFlow: tryParseNum(json['netFlow']) ?? 0,
      risingRatio: tryParseNum(json['risingRatio']) ?? 0,
      representativeEtfs: stringListFromJson(json['representativeEtfs']),
      strengthScore: tryParseNum(json['strengthScore']) ?? 0,
    );
  }
}

class EtfThemeSignal {
  const EtfThemeSignal({
    required this.themeKey,
    required this.themeName,
    required this.indexCode,
    required this.indexName,
    required this.flowMode,
    required this.rowBucket,
    required this.columnBucket,
    this.valuationPercentile,
    this.heatPercentile,
    this.shareFlowScore = 0,
    this.intradayFlowScore = 0,
    this.turnoverAmount = 0,
    this.intradayMainNetFlow = 0,
    this.disclosedNetShareFlowYi,
    this.estimatedShareChange = 0,
    this.confidence = 0,
    this.score = 0,
    this.representativeEtfs = const <EtfFlowItem>[],
    this.evidenceLines = const <String>[],
    this.sourceStatuses = const <SourceStatus>[],
  });

  final String themeKey;
  final String themeName;
  final String indexCode;
  final String indexName;
  final EtfFlowMode flowMode;
  final EtfThemeFlowRow rowBucket;
  final EtfThemeMatrixColumn columnBucket;
  final double? valuationPercentile;
  final double? heatPercentile;
  final double shareFlowScore;
  final double intradayFlowScore;
  final double turnoverAmount;
  final double intradayMainNetFlow;
  final double? disclosedNetShareFlowYi;
  final double estimatedShareChange;
  final double confidence;
  final double score;
  final List<EtfFlowItem> representativeEtfs;
  final List<String> evidenceLines;
  final List<SourceStatus> sourceStatuses;

  double get activeFlowScore {
    switch (flowMode) {
      case EtfFlowMode.shareFlow:
        return shareFlowScore;
      case EtfFlowMode.intradayMainFlow:
        return intradayFlowScore;
    }
  }

  String get displayName => indexName.trim().isEmpty ? themeName : indexName;

  bool get hasValuation => valuationPercentile != null;

  bool get hasHeat => heatPercentile != null;

  EtfThemeSignal copyWith({
    String? themeKey,
    String? themeName,
    String? indexCode,
    String? indexName,
    EtfFlowMode? flowMode,
    EtfThemeFlowRow? rowBucket,
    EtfThemeMatrixColumn? columnBucket,
    double? valuationPercentile,
    double? heatPercentile,
    double? shareFlowScore,
    double? intradayFlowScore,
    double? turnoverAmount,
    double? intradayMainNetFlow,
    double? disclosedNetShareFlowYi,
    double? estimatedShareChange,
    double? confidence,
    double? score,
    List<EtfFlowItem>? representativeEtfs,
    List<String>? evidenceLines,
    List<SourceStatus>? sourceStatuses,
  }) {
    return EtfThemeSignal(
      themeKey: themeKey ?? this.themeKey,
      themeName: themeName ?? this.themeName,
      indexCode: indexCode ?? this.indexCode,
      indexName: indexName ?? this.indexName,
      flowMode: flowMode ?? this.flowMode,
      rowBucket: rowBucket ?? this.rowBucket,
      columnBucket: columnBucket ?? this.columnBucket,
      valuationPercentile: valuationPercentile ?? this.valuationPercentile,
      heatPercentile: heatPercentile ?? this.heatPercentile,
      shareFlowScore: shareFlowScore ?? this.shareFlowScore,
      intradayFlowScore: intradayFlowScore ?? this.intradayFlowScore,
      turnoverAmount: turnoverAmount ?? this.turnoverAmount,
      intradayMainNetFlow: intradayMainNetFlow ?? this.intradayMainNetFlow,
      disclosedNetShareFlowYi:
          disclosedNetShareFlowYi ?? this.disclosedNetShareFlowYi,
      estimatedShareChange: estimatedShareChange ?? this.estimatedShareChange,
      confidence: confidence ?? this.confidence,
      score: score ?? this.score,
      representativeEtfs: representativeEtfs ?? this.representativeEtfs,
      evidenceLines: evidenceLines ?? this.evidenceLines,
      sourceStatuses: sourceStatuses ?? this.sourceStatuses,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'themeKey': themeKey,
      'themeName': themeName,
      'indexCode': indexCode,
      'indexName': indexName,
      'flowMode': etfFlowModeId(flowMode),
      'rowBucket': etfThemeFlowRowId(rowBucket),
      'columnBucket': etfThemeMatrixColumnId(columnBucket),
      'valuationPercentile': _compactNumber(valuationPercentile, 4),
      'heatPercentile': _compactNumber(heatPercentile, 4),
      'shareFlowScore': _compactNumber(shareFlowScore, 4),
      'intradayFlowScore': _compactNumber(intradayFlowScore, 4),
      'turnoverAmount': _compactNumber(turnoverAmount, 0),
      'intradayMainNetFlow': _compactNumber(intradayMainNetFlow, 0),
      'disclosedNetShareFlowYi': _compactNumber(disclosedNetShareFlowYi),
      'estimatedShareChange': _compactNumber(estimatedShareChange, 4),
      'confidence': _compactNumber(confidence, 4),
      'score': _compactNumber(score, 4),
      'representativeEtfs': representativeEtfs
          .map((item) => item.toJson())
          .toList(),
      'evidenceLines': evidenceLines,
      'sourceStatuses': sourceStatuses
          .map((status) => status.toJson())
          .toList(),
    };
  }

  Map<String, dynamic> toCompactPromptJson() {
    return <String, dynamic>{
      'themeName': themeName,
      'indexCode': indexCode,
      'indexName': indexName,
      'flowMode': etfFlowModeLabel(flowMode),
      'rowBucket': etfThemeFlowRowLabel(rowBucket, flowMode),
      'columnBucket': etfThemeMatrixColumnLabel(columnBucket),
      'valuationPercentilePct': _compactNumber(
        valuationPercentile == null ? null : valuationPercentile! * 100,
        2,
      ),
      'heatPercentilePct': _compactNumber(
        heatPercentile == null ? null : heatPercentile! * 100,
        2,
      ),
      'shareFlowScore': _compactNumber(shareFlowScore, 2),
      'intradayFlowScore': _compactNumber(intradayFlowScore, 2),
      'turnoverYi': _compactNumber(turnoverAmount / 100000000),
      'mainNetFlowYi': _compactNumber(intradayMainNetFlow / 100000000),
      'disclosedNetShareFlowYi': _compactNumber(disclosedNetShareFlowYi),
      'estimatedShareChangeYi': _compactNumber(
        estimatedShareChange / 100000000,
      ),
      'confidencePct': _compactNumber(confidence * 100, 0),
      'representativeEtfs': representativeEtfs
          .take(5)
          .map((item) => item.toCompactPromptJson())
          .toList(),
      'evidenceLines': evidenceLines
          .take(5)
          .map((line) => _compactPromptText(line, 120))
          .toList(),
    };
  }

  factory EtfThemeSignal.fromJson(Map<String, dynamic> json) {
    return EtfThemeSignal(
      themeKey: nonEmptyOrFallback(json['themeKey']?.toString(), 'other'),
      themeName: nonEmptyOrFallback(json['themeName']?.toString(), '其他'),
      indexCode: json['indexCode']?.toString() ?? '',
      indexName: json['indexName']?.toString() ?? '',
      flowMode: etfFlowModeFromId(json['flowMode']?.toString()),
      rowBucket: etfThemeFlowRowFromId(json['rowBucket']?.toString()),
      columnBucket: etfThemeMatrixColumnFromId(
        json['columnBucket']?.toString(),
      ),
      valuationPercentile: tryParseNum(json['valuationPercentile']),
      heatPercentile: tryParseNum(json['heatPercentile']),
      shareFlowScore: tryParseNum(json['shareFlowScore']) ?? 0,
      intradayFlowScore: tryParseNum(json['intradayFlowScore']) ?? 0,
      turnoverAmount: tryParseNum(json['turnoverAmount']) ?? 0,
      intradayMainNetFlow: tryParseNum(json['intradayMainNetFlow']) ?? 0,
      disclosedNetShareFlowYi: tryParseNum(json['disclosedNetShareFlowYi']),
      estimatedShareChange: tryParseNum(json['estimatedShareChange']) ?? 0,
      confidence: tryParseNum(json['confidence']) ?? 0,
      score: tryParseNum(json['score']) ?? 0,
      representativeEtfs:
          (json['representativeEtfs'] as List<dynamic>? ?? <dynamic>[])
              .whereType<Map>()
              .map((entry) {
                return EtfFlowItem.fromJson(Map<String, dynamic>.from(entry));
              })
              .toList(),
      evidenceLines: stringListFromJson(json['evidenceLines']),
      sourceStatuses: (json['sourceStatuses'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((entry) {
            return SourceStatus.fromJson(Map<String, dynamic>.from(entry));
          })
          .toList(),
    );
  }
}

class EtfTopicSignal {
  const EtfTopicSignal({
    required this.key,
    required this.name,
    required this.boardCode,
    required this.rowBucket,
    required this.styleColumn,
    this.sourceLabel = '',
    this.mainNetFlowYuan = 0,
    this.turnoverAmountYuan = 0,
    this.changePct,
    this.recent60ReturnPct,
    this.oneYearReturnPct,
    this.return1yPct,
    this.yearToDateReturnPct,
    this.valuationPercentile,
    this.positionPercentile,
    this.valuationPositionPct,
    this.heatPercentile,
    this.shareFlowScore,
    this.shareChangePct5d,
    this.shareChangeValueYuan5d,
    this.coverageStatus = EtfTopicCoverageStatus.complete,
    this.flowSourceLabel = '',
    this.themeKey = '',
    this.score = 0,
    this.representativeEtfs = const <EtfFlowItem>[],
  });

  final String key;
  final String name;
  final String boardCode;
  final String sourceLabel;
  final double mainNetFlowYuan;
  final double turnoverAmountYuan;
  final double? changePct;
  final double? recent60ReturnPct;
  final double? oneYearReturnPct;
  final double? return1yPct;
  final double? yearToDateReturnPct;
  final double? valuationPercentile;
  final double? positionPercentile;
  final double? valuationPositionPct;
  final double? heatPercentile;
  final double? shareFlowScore;
  final double? shareChangePct5d;
  final double? shareChangeValueYuan5d;
  final EtfTopicCoverageStatus coverageStatus;
  final String flowSourceLabel;
  final String themeKey;
  final EtfThemeFlowRow rowBucket;
  final EtfTopicStyleColumn styleColumn;
  final double score;
  final List<EtfFlowItem> representativeEtfs;

  String get displayName => name.trim().isEmpty ? boardCode : name;

  bool get isInflow => mainNetFlowYuan > 0;

  EtfTopicSignal copyWith({
    String? key,
    String? name,
    String? boardCode,
    String? sourceLabel,
    double? mainNetFlowYuan,
    double? turnoverAmountYuan,
    double? changePct,
    double? recent60ReturnPct,
    double? oneYearReturnPct,
    double? return1yPct,
    Object? yearToDateReturnPct = _copySentinel,
    Object? valuationPercentile = _copySentinel,
    Object? positionPercentile = _copySentinel,
    Object? valuationPositionPct = _copySentinel,
    Object? heatPercentile = _copySentinel,
    Object? shareFlowScore = _copySentinel,
    Object? shareChangePct5d = _copySentinel,
    Object? shareChangeValueYuan5d = _copySentinel,
    EtfTopicCoverageStatus? coverageStatus,
    String? flowSourceLabel,
    String? themeKey,
    EtfThemeFlowRow? rowBucket,
    EtfTopicStyleColumn? styleColumn,
    double? score,
    List<EtfFlowItem>? representativeEtfs,
  }) {
    return EtfTopicSignal(
      key: key ?? this.key,
      name: name ?? this.name,
      boardCode: boardCode ?? this.boardCode,
      sourceLabel: sourceLabel ?? this.sourceLabel,
      mainNetFlowYuan: mainNetFlowYuan ?? this.mainNetFlowYuan,
      turnoverAmountYuan: turnoverAmountYuan ?? this.turnoverAmountYuan,
      changePct: changePct ?? this.changePct,
      recent60ReturnPct: recent60ReturnPct ?? this.recent60ReturnPct,
      oneYearReturnPct: oneYearReturnPct ?? this.oneYearReturnPct,
      return1yPct: return1yPct ?? this.return1yPct,
      yearToDateReturnPct: identical(yearToDateReturnPct, _copySentinel)
          ? this.yearToDateReturnPct
          : yearToDateReturnPct as double?,
      valuationPercentile: identical(valuationPercentile, _copySentinel)
          ? this.valuationPercentile
          : valuationPercentile as double?,
      positionPercentile: identical(positionPercentile, _copySentinel)
          ? this.positionPercentile
          : positionPercentile as double?,
      valuationPositionPct: identical(valuationPositionPct, _copySentinel)
          ? this.valuationPositionPct
          : valuationPositionPct as double?,
      heatPercentile: identical(heatPercentile, _copySentinel)
          ? this.heatPercentile
          : heatPercentile as double?,
      shareFlowScore: identical(shareFlowScore, _copySentinel)
          ? this.shareFlowScore
          : shareFlowScore as double?,
      shareChangePct5d: identical(shareChangePct5d, _copySentinel)
          ? this.shareChangePct5d
          : shareChangePct5d as double?,
      shareChangeValueYuan5d: identical(shareChangeValueYuan5d, _copySentinel)
          ? this.shareChangeValueYuan5d
          : shareChangeValueYuan5d as double?,
      coverageStatus: coverageStatus ?? this.coverageStatus,
      flowSourceLabel: flowSourceLabel ?? this.flowSourceLabel,
      themeKey: themeKey ?? this.themeKey,
      rowBucket: rowBucket ?? this.rowBucket,
      styleColumn: styleColumn ?? this.styleColumn,
      score: score ?? this.score,
      representativeEtfs: representativeEtfs ?? this.representativeEtfs,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'key': key,
      'name': name,
      'boardCode': boardCode,
      'sourceLabel': sourceLabel,
      'mainNetFlowYuan': _compactNumber(mainNetFlowYuan, 0),
      'turnoverAmountYuan': _compactNumber(turnoverAmountYuan, 0),
      'changePct': _compactNumber(changePct, 2),
      'recent60ReturnPct': _compactNumber(recent60ReturnPct, 2),
      'oneYearReturnPct': _compactNumber(oneYearReturnPct, 2),
      'return1yPct': _compactNumber(return1yPct, 2),
      'yearToDateReturnPct': _compactNumber(yearToDateReturnPct, 2),
      'valuationPercentile': _compactNumber(valuationPercentile, 4),
      'positionPercentile': _compactNumber(positionPercentile, 4),
      'valuationPositionPct': _compactNumber(valuationPositionPct, 4),
      'heatPercentile': _compactNumber(heatPercentile, 4),
      'shareFlowScore': _compactNumber(shareFlowScore, 4),
      'shareChangePct5d': _compactNumber(shareChangePct5d, 4),
      'shareChangeValueYuan5d': _compactNumber(shareChangeValueYuan5d, 0),
      'coverageStatus': etfTopicCoverageStatusId(coverageStatus),
      'flowSourceLabel': flowSourceLabel,
      'themeKey': themeKey,
      'rowBucket': etfThemeFlowRowId(rowBucket),
      'styleColumn': etfTopicStyleColumnId(styleColumn),
      'score': _compactNumber(score, 4),
      'representativeEtfs': representativeEtfs
          .map((item) => item.toJson())
          .toList(),
    };
  }

  Map<String, dynamic> toCompactPromptJson() {
    return <String, dynamic>{
      'name': displayName,
      'boardCode': boardCode,
      'source': sourceLabel,
      'flow': etfTopicFlowRowLabel(rowBucket),
      'style': etfTopicStyleColumnLabel(styleColumn),
      'mainNetFlowYi': _compactNumber(mainNetFlowYuan / 100000000),
      'turnoverYi': _compactNumber(turnoverAmountYuan / 100000000),
      'changePct': _compactNumber(changePct, 2),
      'recent60ReturnPct': _compactNumber(recent60ReturnPct, 2),
      'oneYearReturnPct': _compactNumber(oneYearReturnPct, 2),
      'return1yPct': _compactNumber(return1yPct, 2),
      'yearToDateReturnPct': _compactNumber(yearToDateReturnPct, 2),
      'positionPercentile': _compactNumber(positionPercentile, 4),
      'valuationPositionPct': _compactNumber(valuationPositionPct, 4),
      'heatPercentile': _compactNumber(heatPercentile, 4),
      'shareFlowScore': _compactNumber(shareFlowScore, 4),
      'shareChangePct5d': _compactNumber(shareChangePct5d, 4),
      'shareChangeValueYi5d': _compactNumber(
        (shareChangeValueYuan5d ?? 0) / 100000000,
      ),
      'coverageStatus': etfTopicCoverageStatusLabel(coverageStatus),
      'flowSource': flowSourceLabel,
      'representativeEtfs': representativeEtfs
          .take(4)
          .map((item) => item.toCompactPromptJson())
          .toList(),
    };
  }

  factory EtfTopicSignal.fromJson(Map<String, dynamic> json) {
    return EtfTopicSignal(
      key: nonEmptyOrFallback(json['key']?.toString(), 'topic'),
      name: nonEmptyOrFallback(json['name']?.toString(), '题材'),
      boardCode: json['boardCode']?.toString() ?? '',
      sourceLabel: json['sourceLabel']?.toString() ?? '',
      mainNetFlowYuan: tryParseNum(json['mainNetFlowYuan']) ?? 0,
      turnoverAmountYuan: tryParseNum(json['turnoverAmountYuan']) ?? 0,
      changePct: tryParseNum(json['changePct']),
      recent60ReturnPct: tryParseNum(json['recent60ReturnPct']),
      oneYearReturnPct: tryParseNum(json['oneYearReturnPct']),
      return1yPct: tryParseNum(json['return1yPct']),
      yearToDateReturnPct: tryParseNum(json['yearToDateReturnPct']),
      valuationPercentile: tryParseNum(json['valuationPercentile']),
      positionPercentile: tryParseNum(json['positionPercentile']),
      valuationPositionPct: tryParseNum(json['valuationPositionPct']),
      heatPercentile: tryParseNum(json['heatPercentile']),
      shareFlowScore: tryParseNum(json['shareFlowScore']),
      shareChangePct5d: tryParseNum(json['shareChangePct5d']),
      shareChangeValueYuan5d: tryParseNum(json['shareChangeValueYuan5d']),
      coverageStatus: etfTopicCoverageStatusFromId(
        json['coverageStatus']?.toString(),
      ),
      flowSourceLabel: json['flowSourceLabel']?.toString() ?? '',
      themeKey: json['themeKey']?.toString() ?? '',
      rowBucket: etfThemeFlowRowFromId(json['rowBucket']?.toString()),
      styleColumn: etfTopicStyleColumnFromId(json['styleColumn']?.toString()),
      score: tryParseNum(json['score']) ?? 0,
      representativeEtfs:
          (json['representativeEtfs'] as List<dynamic>? ?? <dynamic>[])
              .whereType<Map>()
              .map((entry) {
                return EtfFlowItem.fromJson(Map<String, dynamic>.from(entry));
              })
              .toList(),
    );
  }
}

class EtfFlowDigest {
  const EtfFlowDigest({
    this.engine = '规则引擎',
    required this.generatedAtIso,
    required this.headline,
    required this.summary,
    this.bullets = const <String>[],
    this.opportunities = const <String>[],
    this.risks = const <String>[],
    this.suggestedAction = '',
  });

  final String engine;
  final String generatedAtIso;
  final String headline;
  final String summary;
  final List<String> bullets;
  final List<String> opportunities;
  final List<String> risks;
  final String suggestedAction;

  DateTime get generatedAt =>
      DateTime.tryParse(generatedAtIso) ?? DateTime.now();

  EtfFlowDigest copyWith({
    String? engine,
    String? generatedAtIso,
    String? headline,
    String? summary,
    List<String>? bullets,
    List<String>? opportunities,
    List<String>? risks,
    String? suggestedAction,
  }) {
    return EtfFlowDigest(
      engine: engine ?? this.engine,
      generatedAtIso: generatedAtIso ?? this.generatedAtIso,
      headline: headline ?? this.headline,
      summary: summary ?? this.summary,
      bullets: bullets ?? this.bullets,
      opportunities: opportunities ?? this.opportunities,
      risks: risks ?? this.risks,
      suggestedAction: suggestedAction ?? this.suggestedAction,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'engine': engine,
      'generatedAtIso': generatedAtIso,
      'headline': headline,
      'summary': summary,
      'bullets': bullets,
      'opportunities': opportunities,
      'risks': risks,
      'suggestedAction': suggestedAction,
    };
  }

  factory EtfFlowDigest.fromJson(Map<String, dynamic> json) {
    final nowIso = DateTime.now().toIso8601String();
    return EtfFlowDigest(
      engine: nonEmptyOrFallback(json['engine']?.toString(), '规则引擎'),
      generatedAtIso: json['generatedAtIso']?.toString() ?? nowIso,
      headline: nonEmptyOrFallback(json['headline']?.toString(), 'ETF资金矩阵已更新'),
      summary: nonEmptyOrFallback(json['summary']?.toString(), '暂无解读。'),
      bullets: stringListFromJson(json['bullets']),
      opportunities: stringListFromJson(json['opportunities']),
      risks: stringListFromJson(json['risks']),
      suggestedAction: json['suggestedAction']?.toString() ?? '',
    );
  }
}

class EtfFlowSnapshotSummary {
  const EtfFlowSnapshotSummary({
    required this.updatedAtIso,
    required this.totalCount,
    required this.totalTurnoverAmount,
    required this.totalNetFlow,
    required this.upCount,
    required this.downCount,
    required this.inflowCount,
    required this.outflowCount,
    required this.themes,
    required this.buckets,
    required this.digest,
    this.topicSignals = const <EtfTopicSignal>[],
    this.themeSignals = const <EtfThemeSignal>[],
    this.sourceStatuses = const <SourceStatus>[],
  });

  final String updatedAtIso;
  final int totalCount;
  final double totalTurnoverAmount;
  final double totalNetFlow;
  final int upCount;
  final int downCount;
  final int inflowCount;
  final int outflowCount;
  final List<EtfThemeFlow> themes;
  final Map<EtfFlowBucket, List<EtfFlowItem>> buckets;
  final EtfFlowDigest digest;
  final List<EtfTopicSignal> topicSignals;
  final List<EtfThemeSignal> themeSignals;
  final List<SourceStatus> sourceStatuses;

  DateTime get updatedAt => DateTime.tryParse(updatedAtIso) ?? DateTime.now();

  DataQuality get dataQuality => dataQualityFromSourceStatuses(sourceStatuses);

  bool get hasData => totalCount > 0;

  double get risingRatio => totalCount <= 0 ? 0 : upCount / totalCount;

  List<EtfFlowItem> bucketItems(EtfFlowBucket bucket) {
    return buckets[bucket] ?? const <EtfFlowItem>[];
  }

  List<EtfTopicSignal> topicSignalsForCell(
    EtfThemeFlowRow row,
    EtfTopicStyleColumn column,
  ) {
    final signals = matrixTopicSignals()
        .where(
          (signal) => signal.rowBucket == row && signal.styleColumn == column,
        )
        .toList();
    signals.sort((left, right) => right.score.compareTo(left.score));
    return signals;
  }

  List<EtfTopicSignal> matrixTopicSignals() {
    final signals = <EtfTopicSignal>[];
    final seenTopicKeys = <String>{};
    final seenEtfSets = <String>{};
    final ranked = topicSignals.where(_isDisplayableMatrixTopicSignal).toList()
      ..sort((left, right) => right.score.compareTo(left.score));
    for (final signal in ranked) {
      final topicKey = _matrixTopicNameKey(signal.displayName);
      final etfSetKey = _matrixTopicEtfSetKey(signal);
      if (topicKey.isNotEmpty && !seenTopicKeys.add(topicKey)) {
        continue;
      }
      if (etfSetKey.isNotEmpty && !seenEtfSets.add(etfSetKey)) {
        continue;
      }
      signals.add(signal);
    }
    signals.sort((left, right) => right.score.compareTo(left.score));
    return signals;
  }

  bool _isDisplayableMatrixTopicSignal(EtfTopicSignal signal) {
    return signal.coverageStatus !=
            EtfTopicCoverageStatus.missingRepresentativeEtf &&
        signal.displayName.trim().isNotEmpty &&
        signal.boardCode.trim().isNotEmpty &&
        _hasTopicDisplayEvidence(signal);
  }

  bool _hasTopicDisplayEvidence(EtfTopicSignal signal) {
    return signal.shareChangePct5d != null ||
        signal.shareChangeValueYuan5d != null ||
        signal.turnoverAmountYuan > 0 ||
        signal.mainNetFlowYuan != 0 ||
        signal.valuationPositionPct != null ||
        signal.return1yPct != null ||
        signal.oneYearReturnPct != null ||
        signal.representativeEtfs.isNotEmpty;
  }

  String _matrixTopicNameKey(String value) {
    return value
        .toUpperCase()
        .replaceAll(RegExp(r'ETF|Ⅱ|II|概念|板块|指数|中证|国证|上证|深证'), '')
        .replaceAll(RegExp(r'[^0-9A-Z\u4e00-\u9fa5]+'), '')
        .trim();
  }

  String _matrixTopicEtfSetKey(EtfTopicSignal signal) {
    final codes =
        signal.representativeEtfs
            .map((item) => item.code.trim())
            .where((code) => code.isNotEmpty)
            .toList()
          ..sort();
    if (codes.isEmpty) {
      return '';
    }
    return codes.first;
  }

  List<EtfThemeSignal> themeSignalsForMode(EtfFlowMode mode) {
    final signals = themeSignals
        .where((signal) => signal.flowMode == mode)
        .toList();
    signals.sort((left, right) => right.score.compareTo(left.score));
    return signals;
  }

  List<EtfThemeSignal> themeSignalsForCell(
    EtfFlowMode mode,
    EtfThemeFlowRow row,
    EtfThemeMatrixColumn column,
  ) {
    final signals = themeSignalsForMode(mode)
        .where(
          (signal) => signal.rowBucket == row && signal.columnBucket == column,
        )
        .toList();
    signals.sort((left, right) => right.score.compareTo(left.score));
    return signals;
  }

  EtfFlowSnapshotSummary copyWith({
    String? updatedAtIso,
    int? totalCount,
    double? totalTurnoverAmount,
    double? totalNetFlow,
    int? upCount,
    int? downCount,
    int? inflowCount,
    int? outflowCount,
    List<EtfThemeFlow>? themes,
    Map<EtfFlowBucket, List<EtfFlowItem>>? buckets,
    EtfFlowDigest? digest,
    List<EtfTopicSignal>? topicSignals,
    List<EtfThemeSignal>? themeSignals,
    List<SourceStatus>? sourceStatuses,
  }) {
    return EtfFlowSnapshotSummary(
      updatedAtIso: updatedAtIso ?? this.updatedAtIso,
      totalCount: totalCount ?? this.totalCount,
      totalTurnoverAmount: totalTurnoverAmount ?? this.totalTurnoverAmount,
      totalNetFlow: totalNetFlow ?? this.totalNetFlow,
      upCount: upCount ?? this.upCount,
      downCount: downCount ?? this.downCount,
      inflowCount: inflowCount ?? this.inflowCount,
      outflowCount: outflowCount ?? this.outflowCount,
      themes: themes ?? this.themes,
      buckets: buckets ?? this.buckets,
      digest: digest ?? this.digest,
      topicSignals: topicSignals ?? this.topicSignals,
      themeSignals: themeSignals ?? this.themeSignals,
      sourceStatuses: sourceStatuses ?? this.sourceStatuses,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'updatedAtIso': updatedAtIso,
      'totalCount': totalCount,
      'totalTurnoverAmount': _compactNumber(totalTurnoverAmount, 0),
      'totalNetFlow': _compactNumber(totalNetFlow, 0),
      'upCount': upCount,
      'downCount': downCount,
      'inflowCount': inflowCount,
      'outflowCount': outflowCount,
      'themes': themes.map((theme) => theme.toJson()).toList(),
      'topicSignals': topicSignals.map((signal) => signal.toJson()).toList(),
      'themeSignals': themeSignals.map((signal) => signal.toJson()).toList(),
      'buckets': <String, dynamic>{
        for (final bucket in etfFlowBucketOrder)
          etfFlowBucketId(bucket): bucketItems(
            bucket,
          ).map((item) => item.toJson()).toList(),
      },
      'digest': digest.toJson(),
      'sourceStatuses': sourceStatuses
          .map((status) => status.toJson())
          .toList(),
    };
  }

  Map<String, dynamic> toCompactPromptJson() {
    return <String, dynamic>{
      'updatedAtIso': updatedAtIso,
      'overview': <String, dynamic>{
        'totalCount': totalCount,
        'totalTurnoverYi': _compactNumber(totalTurnoverAmount / 100000000),
        'totalNetFlowYi': _compactNumber(totalNetFlow / 100000000),
        'risingRatioPct': _compactNumber(risingRatio * 100, 2),
        'inflowCount': inflowCount,
        'outflowCount': outflowCount,
      },
      'themes': themes.take(10).map((theme) {
        return theme.toCompactPromptJson();
      }).toList(),
      'topicSignals': topicSignals
          .take(18)
          .map((signal) => signal.toCompactPromptJson())
          .toList(),
      'themeSignals': <String, dynamic>{
        for (final mode in etfFlowModeOrder)
          etfFlowModeLabel(mode): themeSignalsForMode(
            mode,
          ).take(12).map((signal) => signal.toCompactPromptJson()).toList(),
      },
      'buckets': <String, dynamic>{
        for (final bucket in etfFlowBucketOrder)
          etfFlowBucketLabel(bucket): bucketItems(
            bucket,
          ).take(8).map((item) => item.toCompactPromptJson()).toList(),
      },
      'ruleDigest': digest.toJson(),
      'sourceStatuses': sourceStatuses.map(_compactSourceStatusJson).toList(),
    };
  }

  String encode() {
    return jsonEncode(toJson());
  }

  factory EtfFlowSnapshotSummary.decode(String value) {
    return EtfFlowSnapshotSummary.fromJson(
      Map<String, dynamic>.from(jsonDecode(value) as Map),
    );
  }

  factory EtfFlowSnapshotSummary.fromJson(Map<String, dynamic> json) {
    final rawBuckets = json['buckets'] is Map
        ? Map<String, dynamic>.from(json['buckets'] as Map)
        : <String, dynamic>{};
    return EtfFlowSnapshotSummary(
      updatedAtIso:
          json['updatedAtIso']?.toString() ?? DateTime.now().toIso8601String(),
      totalCount: intFromJson(json['totalCount']),
      totalTurnoverAmount: tryParseNum(json['totalTurnoverAmount']) ?? 0,
      totalNetFlow: tryParseNum(json['totalNetFlow']) ?? 0,
      upCount: intFromJson(json['upCount']),
      downCount: intFromJson(json['downCount']),
      inflowCount: intFromJson(json['inflowCount']),
      outflowCount: intFromJson(json['outflowCount']),
      themes: (json['themes'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((entry) {
            return EtfThemeFlow.fromJson(Map<String, dynamic>.from(entry));
          })
          .toList(),
      topicSignals: (json['topicSignals'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((entry) {
            return EtfTopicSignal.fromJson(Map<String, dynamic>.from(entry));
          })
          .toList(),
      themeSignals: (json['themeSignals'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((entry) {
            return EtfThemeSignal.fromJson(Map<String, dynamic>.from(entry));
          })
          .toList(),
      buckets: <EtfFlowBucket, List<EtfFlowItem>>{
        for (final bucket in etfFlowBucketOrder)
          bucket:
              (rawBuckets[etfFlowBucketId(bucket)] as List<dynamic>? ??
                      <dynamic>[])
                  .whereType<Map>()
                  .map((entry) {
                    return EtfFlowItem.fromJson(
                      Map<String, dynamic>.from(entry),
                    );
                  })
                  .toList(),
      },
      digest: json['digest'] is Map
          ? EtfFlowDigest.fromJson(
              Map<String, dynamic>.from(json['digest'] as Map),
            )
          : EtfFlowDigest(
              generatedAtIso: DateTime.now().toIso8601String(),
              headline: 'ETF资金矩阵已更新',
              summary: '暂无解读。',
            ),
      sourceStatuses: (json['sourceStatuses'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((entry) {
            return SourceStatus.fromJson(Map<String, dynamic>.from(entry));
          })
          .toList(),
    );
  }
}

class EtfFlowSnapshot {
  const EtfFlowSnapshot({
    required this.updatedAt,
    required this.items,
    required this.themes,
    required this.buckets,
    required this.digest,
    this.topicSignals = const <EtfTopicSignal>[],
    this.themeSignals = const <EtfThemeSignal>[],
    this.sourceStatuses = const <SourceStatus>[],
  });

  final DateTime updatedAt;
  final List<EtfFlowItem> items;
  final List<EtfThemeFlow> themes;
  final Map<EtfFlowBucket, List<EtfFlowItem>> buckets;
  final EtfFlowDigest digest;
  final List<EtfTopicSignal> topicSignals;
  final List<EtfThemeSignal> themeSignals;
  final List<SourceStatus> sourceStatuses;

  EtfFlowSnapshot copyWith({
    DateTime? updatedAt,
    List<EtfFlowItem>? items,
    List<EtfThemeFlow>? themes,
    Map<EtfFlowBucket, List<EtfFlowItem>>? buckets,
    EtfFlowDigest? digest,
    List<EtfTopicSignal>? topicSignals,
    List<EtfThemeSignal>? themeSignals,
    List<SourceStatus>? sourceStatuses,
  }) {
    return EtfFlowSnapshot(
      updatedAt: updatedAt ?? this.updatedAt,
      items: items ?? this.items,
      themes: themes ?? this.themes,
      buckets: buckets ?? this.buckets,
      digest: digest ?? this.digest,
      topicSignals: topicSignals ?? this.topicSignals,
      themeSignals: themeSignals ?? this.themeSignals,
      sourceStatuses: sourceStatuses ?? this.sourceStatuses,
    );
  }

  EtfFlowSnapshotSummary toCachedSummary({int bucketLimit = 50}) {
    final effectiveLimit = bucketLimit <= 0 ? 50 : bucketLimit;
    final totalTurnover = items.fold<double>(
      0,
      (sum, item) => sum + (item.turnoverAmount ?? 0),
    );
    final totalNetFlow = items.fold<double>(
      0,
      (sum, item) => sum + (item.intradayMainNetFlow ?? 0),
    );
    return EtfFlowSnapshotSummary(
      updatedAtIso: updatedAt.toIso8601String(),
      totalCount: items.length,
      totalTurnoverAmount: totalTurnover,
      totalNetFlow: totalNetFlow,
      upCount: items.where((item) => (item.changePct ?? 0) > 0).length,
      downCount: items.where((item) => (item.changePct ?? 0) < 0).length,
      inflowCount: items
          .where((item) => (item.intradayMainNetFlow ?? 0) > 0)
          .length,
      outflowCount: items
          .where((item) => (item.intradayMainNetFlow ?? 0) < 0)
          .length,
      themes: themes.take(30).toList(),
      topicSignals: topicSignals.toList(),
      themeSignals: themeSignals.take(80).toList(),
      buckets: <EtfFlowBucket, List<EtfFlowItem>>{
        for (final bucket in etfFlowBucketOrder)
          bucket: (buckets[bucket] ?? const <EtfFlowItem>[])
              .take(effectiveLimit)
              .toList(),
      },
      digest: digest,
      sourceStatuses: sourceStatuses,
    );
  }
}

class Result<T, W> {
  const Result(this.value, {this.warnings = const []});

  final T value;
  final List<W> warnings;

  bool get hasWarnings => warnings.isNotEmpty;
}

class FundAiAssistState {
  const FundAiAssistState({
    this.markdown = '',
    this.error,
    this.isStreaming = false,
    this.version = 0,
    this.requestedAtIso,
  });

  final String markdown;
  final String? error;
  final bool isStreaming;
  final int version;
  final String? requestedAtIso;

  FundAiAssistState copyWith({
    String? markdown,
    bool clearMarkdown = false,
    String? error,
    bool clearError = false,
    bool? isStreaming,
    int? version,
    String? requestedAtIso,
  }) {
    return FundAiAssistState(
      markdown: clearMarkdown ? '' : markdown ?? this.markdown,
      error: clearError ? null : error ?? this.error,
      isStreaming: isStreaming ?? this.isStreaming,
      version: version ?? this.version,
      requestedAtIso: requestedAtIso ?? this.requestedAtIso,
    );
  }
}

class ApiProfile {
  const ApiProfile({
    required this.id,
    this.name = '',
    this.baseUrl = '',
    this.apiKey = '',
    this.model = '',
    this.enableWebSearch = false,
  });

  final String id;
  final String name;
  final String baseUrl;
  final String apiKey;
  final String model;
  final bool enableWebSearch;

  bool get isReady =>
      baseUrl.trim().isNotEmpty &&
      apiKey.trim().isNotEmpty &&
      model.trim().isNotEmpty;

  String get displayName {
    final trimmedName = name.trim();
    if (trimmedName.isNotEmpty) {
      return trimmedName;
    }
    final trimmedModel = model.trim();
    if (trimmedModel.isNotEmpty) {
      return trimmedModel;
    }
    final trimmedBaseUrl = baseUrl.trim();
    if (trimmedBaseUrl.isNotEmpty) {
      return trimmedBaseUrl;
    }
    return '未命名 API';
  }

  ApiProfile copyWith({
    String? id,
    String? name,
    String? baseUrl,
    String? apiKey,
    String? model,
    bool? enableWebSearch,
  }) {
    return ApiProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      enableWebSearch: enableWebSearch ?? this.enableWebSearch,
    );
  }

  Map<String, dynamic> toJson({bool includeApiKey = true}) {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'baseUrl': baseUrl,
      if (includeApiKey) 'apiKey': apiKey,
      'model': model,
      'enableWebSearch': enableWebSearch,
    };
  }

  factory ApiProfile.fromJson(Map<String, dynamic> json) {
    return ApiProfile(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      baseUrl: json['baseUrl']?.toString() ?? '',
      apiKey: json['apiKey']?.toString() ?? '',
      model: json['model']?.toString() ?? '',
      enableWebSearch: json['enableWebSearch'] == true,
    );
  }
}

class LlmProviderProfile {
  const LlmProviderProfile({
    required this.name,
    required this.baseUrl,
    required this.model,
    this.supportsResponses = false,
    this.supportsWebSearch = false,
    this.supportsReasoningSummary = false,
    this.supportsStreaming = true,
  });

  final String name;
  final String baseUrl;
  final String model;
  final bool supportsResponses;
  final bool supportsWebSearch;
  final bool supportsReasoningSummary;
  final bool supportsStreaming;

  String get capabilityLabel {
    final capabilities = <String>[
      if (supportsStreaming) 'SSE',
      if (supportsResponses) 'Responses',
      if (supportsWebSearch) '网页搜索',
      if (supportsReasoningSummary) '推理摘要',
    ];
    return capabilities.isEmpty
        ? '普通 Chat Completions'
        : capabilities.join(' / ');
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      'baseUrl': baseUrl,
      'model': model,
      'supportsResponses': supportsResponses,
      'supportsWebSearch': supportsWebSearch,
      'supportsReasoningSummary': supportsReasoningSummary,
      'supportsStreaming': supportsStreaming,
    };
  }

  factory LlmProviderProfile.fromJson(Map<String, dynamic> json) {
    return LlmProviderProfile(
      name: nonEmptyOrFallback(json['name']?.toString(), '未命名模型服务'),
      baseUrl: json['baseUrl']?.toString() ?? '',
      model: json['model']?.toString() ?? '',
      supportsResponses: json['supportsResponses'] == true,
      supportsWebSearch: json['supportsWebSearch'] == true,
      supportsReasoningSummary: json['supportsReasoningSummary'] == true,
      supportsStreaming: json['supportsStreaming'] != false,
    );
  }

  factory LlmProviderProfile.fromSettings(ApiSettings settings) {
    final baseUrl = settings.baseUrl.trim();
    final model = settings.model.trim();
    final looksLikeOpenAi =
        baseUrl.contains('api.openai.com') || baseUrl.endsWith('/responses');
    return LlmProviderProfile(
      name: settings.activeProfile.displayName,
      baseUrl: baseUrl,
      model: model,
      supportsResponses: settings.enableWebSearch || looksLikeOpenAi,
      supportsWebSearch: settings.enableWebSearch,
      supportsReasoningSummary: settings.enableWebSearch,
    );
  }
}

class ApiSettings {
  const ApiSettings({
    this.baseUrl = '',
    this.apiKey = '',
    this.model = '',
    this.enableWebSearch = false,
    this.promptStyle = PromptStyle.steadyAction,
    this.activeProfileId = defaultProfileId,
    this.profiles = const <ApiProfile>[],
  });

  static const String defaultProfileId = 'default';

  final String baseUrl;
  final String apiKey;
  final String model;
  final bool enableWebSearch;
  final PromptStyle promptStyle;
  final String activeProfileId;
  final List<ApiProfile> profiles;

  bool get isReady =>
      baseUrl.trim().isNotEmpty &&
      apiKey.trim().isNotEmpty &&
      model.trim().isNotEmpty;

  ApiProfile get activeProfile {
    final normalizedProfiles = effectiveProfiles;
    return normalizedProfiles.firstWhere(
      (profile) => profile.id == activeProfileId,
      orElse: () => normalizedProfiles.first,
    );
  }

  List<ApiProfile> get effectiveProfiles {
    if (profiles.isNotEmpty) {
      return profiles;
    }
    return <ApiProfile>[
      ApiProfile(
        id: activeProfileId.trim().isEmpty
            ? defaultProfileId
            : activeProfileId.trim(),
        name: '默认 API',
        baseUrl: baseUrl,
        apiKey: apiKey,
        model: model,
        enableWebSearch: enableWebSearch,
      ),
    ];
  }

  ApiSettings copyWith({
    String? baseUrl,
    String? apiKey,
    String? model,
    bool? enableWebSearch,
    PromptStyle? promptStyle,
    String? activeProfileId,
    List<ApiProfile>? profiles,
  }) {
    final nextActiveProfileId = activeProfileId ?? this.activeProfileId;
    final nextBaseUrl = baseUrl ?? this.baseUrl;
    final nextApiKey = apiKey ?? this.apiKey;
    final nextModel = model ?? this.model;
    final nextEnableWebSearch = enableWebSearch ?? this.enableWebSearch;
    final nextPromptStyle = promptStyle ?? this.promptStyle;
    var nextProfiles = profiles ?? this.profiles;
    if (nextProfiles.isNotEmpty &&
        (baseUrl != null ||
            apiKey != null ||
            model != null ||
            enableWebSearch != null)) {
      nextProfiles = nextProfiles
          .map(
            (profile) => profile.id == nextActiveProfileId
                ? profile.copyWith(
                    baseUrl: nextBaseUrl,
                    apiKey: nextApiKey,
                    model: nextModel,
                    enableWebSearch: nextEnableWebSearch,
                  )
                : profile,
          )
          .toList();
    }
    return ApiSettings(
      baseUrl: nextBaseUrl,
      apiKey: nextApiKey,
      model: nextModel,
      enableWebSearch: nextEnableWebSearch,
      promptStyle: nextPromptStyle,
      activeProfileId: nextActiveProfileId,
      profiles: nextProfiles,
    );
  }

  Map<String, dynamic> toJson({bool includeApiKeys = true}) {
    return <String, dynamic>{
      'baseUrl': baseUrl,
      if (includeApiKeys) 'apiKey': apiKey,
      'model': model,
      'enableWebSearch': enableWebSearch,
      'promptStyle': promptStyleId(promptStyle),
      'activeProfileId': activeProfileId,
      'profiles': profiles
          .map((profile) => profile.toJson(includeApiKey: includeApiKeys))
          .toList(),
    };
  }

  factory ApiSettings.fromJson(Map<String, dynamic> json) {
    final profiles = (json['profiles'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map>()
        .map((entry) => ApiProfile.fromJson(Map<String, dynamic>.from(entry)))
        .where((profile) => profile.id.trim().isNotEmpty)
        .toList();
    return ApiSettings(
      baseUrl: json['baseUrl']?.toString() ?? '',
      apiKey: json['apiKey']?.toString() ?? '',
      model: json['model']?.toString() ?? '',
      enableWebSearch: json['enableWebSearch'] == true,
      promptStyle: promptStyleFromId(json['promptStyle']?.toString()),
      activeProfileId: json['activeProfileId']?.toString() ?? defaultProfileId,
      profiles: profiles,
    );
  }

  factory ApiSettings.fromProfiles({
    required List<ApiProfile> profiles,
    required String activeProfileId,
    PromptStyle promptStyle = PromptStyle.steadyAction,
  }) {
    final normalizedProfiles = profiles.isEmpty
        ? const <ApiProfile>[ApiProfile(id: defaultProfileId, name: '默认 API')]
        : profiles;
    final normalizedActiveId =
        normalizedProfiles.any((profile) => profile.id == activeProfileId)
        ? activeProfileId
        : normalizedProfiles.first.id;
    final activeProfile = normalizedProfiles.firstWhere(
      (profile) => profile.id == normalizedActiveId,
    );
    return ApiSettings(
      baseUrl: activeProfile.baseUrl,
      apiKey: activeProfile.apiKey,
      model: activeProfile.model,
      enableWebSearch: activeProfile.enableWebSearch,
      promptStyle: promptStyle,
      activeProfileId: normalizedActiveId,
      profiles: normalizedProfiles,
    );
  }
}

class TrackedFund {
  const TrackedFund({
    required this.code,
    required this.name,
    this.isPriority = false,
  });

  final String code;
  final String name;
  final bool isPriority;

  TrackedFund copyWith({String? code, String? name, bool? isPriority}) {
    return TrackedFund(
      code: code ?? this.code,
      name: name ?? this.name,
      isPriority: isPriority ?? this.isPriority,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'isPriority': isPriority,
    };
  }

  factory TrackedFund.fromJson(Map<String, dynamic> json) {
    return TrackedFund(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      isPriority: json['isPriority'] == true,
    );
  }
}

enum FundPositionInputMode { amount, shares }

String fundPositionInputModeLabel(FundPositionInputMode mode) {
  switch (mode) {
    case FundPositionInputMode.amount:
      return '按金额';
    case FundPositionInputMode.shares:
      return '按份额';
  }
}

FundPositionInputMode fundPositionInputModeFromRaw(String? value) {
  switch (value) {
    case 'shares':
      return FundPositionInputMode.shares;
    default:
      return FundPositionInputMode.amount;
  }
}

class FundPosition {
  const FundPosition({
    this.inputMode = FundPositionInputMode.amount,
    this.shares,
    this.costBasis,
    this.updatedAtIso,
  });

  final FundPositionInputMode inputMode;
  final double? shares;
  final double? costBasis;
  final String? updatedAtIso;

  bool get isConfigured => (shares ?? 0) > 0;

  DateTime? get updatedAt =>
      updatedAtIso == null ? null : DateTime.tryParse(updatedAtIso!);

  double? marketValue(double? nav) {
    if (nav == null || shares == null) {
      return null;
    }
    return shares! * nav;
  }

  double? totalProfit(double? nav) {
    final value = marketValue(nav);
    if (value == null || costBasis == null) {
      return null;
    }
    return value - costBasis!;
  }

  FundPosition copyWith({
    FundPositionInputMode? inputMode,
    double? shares,
    double? costBasis,
    String? updatedAtIso,
  }) {
    return FundPosition(
      inputMode: inputMode ?? this.inputMode,
      shares: shares ?? this.shares,
      costBasis: costBasis ?? this.costBasis,
      updatedAtIso: updatedAtIso ?? this.updatedAtIso,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'inputMode': inputMode.name,
      'shares': shares,
      'costBasis': costBasis,
      'updatedAtIso': updatedAtIso,
    };
  }

  factory FundPosition.fromJson(Map<String, dynamic> json) {
    return FundPosition(
      inputMode: fundPositionInputModeFromRaw(json['inputMode']?.toString()),
      shares: tryParseNum(json['shares']),
      costBasis: tryParseNum(json['costBasis']),
      updatedAtIso: json['updatedAtIso']?.toString(),
    );
  }
}

class FundSearchItem {
  const FundSearchItem({
    required this.code,
    required this.name,
    required this.type,
    required this.company,
    this.manager = '',
    this.latestNav,
    this.latestNavDate,
  });

  final String code;
  final String name;
  final String type;
  final String company;
  final String manager;
  final double? latestNav;
  final String? latestNavDate;
}

class FundHolding {
  const FundHolding({
    required this.stockCode,
    required this.stockName,
    this.quoteSecId = '',
    this.weightPct,
    this.sharesWan,
    this.marketValueWan,
  });

  final String stockCode;
  final String stockName;
  final String quoteSecId;
  final double? weightPct;
  final double? sharesWan;
  final double? marketValueWan;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'stockCode': stockCode,
      'stockName': stockName,
      'quoteSecId': quoteSecId,
      'weightPct': weightPct,
      'sharesWan': sharesWan,
      'marketValueWan': marketValueWan,
    };
  }

  Map<String, dynamic> toCompactPromptJson() {
    return <String, dynamic>{
      'stockCode': stockCode,
      'stockName': stockName,
      if (quoteSecId.trim().isNotEmpty) 'quoteSecId': quoteSecId,
      'weightPct': _compactNumber(weightPct),
    };
  }

  factory FundHolding.fromJson(Map<String, dynamic> json) {
    return FundHolding(
      stockCode: json['stockCode']?.toString() ?? '',
      stockName: json['stockName']?.toString() ?? '',
      quoteSecId: json['quoteSecId']?.toString() ?? '',
      weightPct: tryParseNum(json['weightPct']),
      sharesWan: tryParseNum(json['sharesWan']),
      marketValueWan: tryParseNum(json['marketValueWan']),
    );
  }
}

class FundNavPoint {
  const FundNavPoint({
    required this.date,
    required this.unitNav,
    this.changePct,
  });

  final String date;
  final double unitNav;
  final double? changePct;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'date': date,
      'unitNav': unitNav,
      'changePct': changePct,
    };
  }

  factory FundNavPoint.fromJson(Map<String, dynamic> json) {
    return FundNavPoint(
      date: json['date']?.toString() ?? '',
      unitNav: tryParseNum(json['unitNav']) ?? 0,
      changePct: tryParseNum(json['changePct']),
    );
  }
}

class FundSnapshot {
  const FundSnapshot({
    required this.code,
    required this.name,
    required this.type,
    required this.company,
    this.manager = '',
    this.latestNav,
    this.latestNavDate,
    this.estimatedNav,
    this.estimatedChangePct,
    this.estimateTime,
    this.oneMonthReturn,
    this.reportDate,
    this.holdings = const <FundHolding>[],
    this.navHistory = const <FundNavPoint>[],
    this.dailyReturn,
  });

  final String code;
  final String name;
  final String type;
  final String company;
  final String manager;
  final double? latestNav;
  final String? latestNavDate;
  final double? estimatedNav;
  final double? estimatedChangePct;
  final String? estimateTime;
  final double? oneMonthReturn;
  final String? reportDate;
  final List<FundHolding> holdings;
  final List<FundNavPoint> navHistory;
  final double? dailyReturn;

  FundSnapshot copyWith({
    String? code,
    String? name,
    String? type,
    String? company,
    String? manager,
    double? latestNav,
    String? latestNavDate,
    double? estimatedNav,
    double? estimatedChangePct,
    String? estimateTime,
    double? oneMonthReturn,
    String? reportDate,
    List<FundHolding>? holdings,
    List<FundNavPoint>? navHistory,
    double? dailyReturn,
  }) {
    return FundSnapshot(
      code: code ?? this.code,
      name: name ?? this.name,
      type: type ?? this.type,
      company: company ?? this.company,
      manager: manager ?? this.manager,
      latestNav: latestNav ?? this.latestNav,
      latestNavDate: latestNavDate ?? this.latestNavDate,
      estimatedNav: estimatedNav ?? this.estimatedNav,
      estimatedChangePct: estimatedChangePct ?? this.estimatedChangePct,
      estimateTime: estimateTime ?? this.estimateTime,
      oneMonthReturn: oneMonthReturn ?? this.oneMonthReturn,
      reportDate: reportDate ?? this.reportDate,
      holdings: holdings ?? this.holdings,
      navHistory: navHistory ?? this.navHistory,
      dailyReturn: dailyReturn ?? this.dailyReturn,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'type': type,
      'company': company,
      'manager': manager,
      'latestNav': latestNav,
      'latestNavDate': latestNavDate,
      'estimatedNav': estimatedNav,
      'estimatedChangePct': estimatedChangePct,
      'estimateTime': estimateTime,
      'oneMonthReturn': oneMonthReturn,
      'reportDate': reportDate,
      'holdings': holdings.map((holding) => holding.toJson()).toList(),
      'navHistory': navHistory.map((item) => item.toJson()).toList(),
      'dailyReturn': dailyReturn,
    };
  }

  Map<String, dynamic> toCompactPromptJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'type': type,
      'company': company,
      if (manager.trim().isNotEmpty) 'manager': manager,
      'latestNav': _compactNumber(latestNav),
      'latestNavDate': latestNavDate,
      'estimatedNav': _compactNumber(estimatedNav),
      'estimatedChangePct': _compactNumber(estimatedChangePct),
      'estimateTime': estimateTime,
      'oneMonthReturn': _compactNumber(oneMonthReturn),
      'reportDate': reportDate,
      'holdings': holdings
          .take(10)
          .map((holding) => holding.toCompactPromptJson())
          .toList(),
      if (navHistory.isNotEmpty)
        'navSummary': _compactFundNavSummary(navHistory),
    };
  }

  factory FundSnapshot.fromJson(Map<String, dynamic> json) {
    return FundSnapshot(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      company: json['company']?.toString() ?? '',
      manager: json['manager']?.toString() ?? '',
      latestNav: tryParseNum(json['latestNav']),
      latestNavDate: json['latestNavDate']?.toString(),
      estimatedNav: tryParseNum(json['estimatedNav']),
      estimatedChangePct: tryParseNum(json['estimatedChangePct']),
      estimateTime: json['estimateTime']?.toString(),
      oneMonthReturn: tryParseNum(json['oneMonthReturn']),
      reportDate: json['reportDate']?.toString(),
      holdings: (json['holdings'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) => FundHolding.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
      navHistory: (json['navHistory'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) => FundNavPoint.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
      dailyReturn: tryParseNum(json['dailyReturn']),
    );
  }
}

enum MainlineDataCapability { basicOnly, shortSignal, partialSignal, full }

String mainlineDataCapabilityId(MainlineDataCapability capability) {
  switch (capability) {
    case MainlineDataCapability.basicOnly:
      return 'basic_only';
    case MainlineDataCapability.shortSignal:
      return 'short_signal';
    case MainlineDataCapability.partialSignal:
      return 'partial_signal';
    case MainlineDataCapability.full:
      return 'full';
  }
}

MainlineDataCapability mainlineDataCapabilityFromId(String? value) {
  switch (value) {
    case 'short_signal':
      return MainlineDataCapability.shortSignal;
    case 'partial_signal':
      return MainlineDataCapability.partialSignal;
    case 'full':
      return MainlineDataCapability.full;
    case 'basic_only':
    default:
      return MainlineDataCapability.basicOnly;
  }
}

String mainlineDataCapabilityLabel(MainlineDataCapability capability) {
  switch (capability) {
    case MainlineDataCapability.basicOnly:
      return '数据不足';
    case MainlineDataCapability.shortSignal:
      return '短线样本';
    case MainlineDataCapability.partialSignal:
      return '样本不足';
    case MainlineDataCapability.full:
      return '完整样本';
  }
}

enum MainlineSignalStatus {
  oversold,
  overheated,
  holding,
  starting,
  safe,
  watch,
  insufficient,
}

enum MainlineMarketState {
  highPositionStrong,
  trueOverheated,
  trendStarting,
  trendHolding,
  lowRepair,
  watch,
  insufficient,
}

String mainlineSignalStatusId(MainlineSignalStatus status) {
  switch (status) {
    case MainlineSignalStatus.oversold:
      return 'oversold';
    case MainlineSignalStatus.overheated:
      return 'overheated';
    case MainlineSignalStatus.holding:
      return 'holding';
    case MainlineSignalStatus.starting:
      return 'starting';
    case MainlineSignalStatus.safe:
      return 'safe';
    case MainlineSignalStatus.watch:
      return 'watch';
    case MainlineSignalStatus.insufficient:
      return 'insufficient';
  }
}

MainlineSignalStatus mainlineSignalStatusFromId(String? value) {
  switch (value) {
    case 'oversold':
      return MainlineSignalStatus.oversold;
    case 'overheated':
      return MainlineSignalStatus.overheated;
    case 'holding':
      return MainlineSignalStatus.holding;
    case 'starting':
      return MainlineSignalStatus.starting;
    case 'safe':
      return MainlineSignalStatus.safe;
    case 'watch':
      return MainlineSignalStatus.watch;
    case 'insufficient':
    default:
      return MainlineSignalStatus.insufficient;
  }
}

String mainlineSignalStatusLabel(MainlineSignalStatus status) {
  switch (status) {
    case MainlineSignalStatus.oversold:
      return '超跌';
    case MainlineSignalStatus.overheated:
      return '过热';
    case MainlineSignalStatus.holding:
      return '持有';
    case MainlineSignalStatus.starting:
      return '启动';
    case MainlineSignalStatus.safe:
      return '低位/安全';
    case MainlineSignalStatus.watch:
      return '观察';
    case MainlineSignalStatus.insufficient:
      return '数据不足';
  }
}

String mainlineMarketStateId(MainlineMarketState state) {
  switch (state) {
    case MainlineMarketState.highPositionStrong:
      return 'high_position_strong';
    case MainlineMarketState.trueOverheated:
      return 'true_overheated';
    case MainlineMarketState.trendStarting:
      return 'trend_starting';
    case MainlineMarketState.trendHolding:
      return 'trend_holding';
    case MainlineMarketState.lowRepair:
      return 'low_repair';
    case MainlineMarketState.watch:
      return 'watch';
    case MainlineMarketState.insufficient:
      return 'insufficient';
  }
}

MainlineMarketState mainlineMarketStateFromId(String? value) {
  switch (value) {
    case 'high_position_strong':
      return MainlineMarketState.highPositionStrong;
    case 'true_overheated':
      return MainlineMarketState.trueOverheated;
    case 'trend_starting':
      return MainlineMarketState.trendStarting;
    case 'trend_holding':
      return MainlineMarketState.trendHolding;
    case 'low_repair':
      return MainlineMarketState.lowRepair;
    case 'watch':
      return MainlineMarketState.watch;
    case 'insufficient':
    default:
      return MainlineMarketState.insufficient;
  }
}

String mainlineMarketStateLabel(MainlineMarketState state) {
  switch (state) {
    case MainlineMarketState.highPositionStrong:
      return '高位强势';
    case MainlineMarketState.trueOverheated:
      return '真过热';
    case MainlineMarketState.trendStarting:
      return '趋势启动';
    case MainlineMarketState.trendHolding:
      return '趋势持有';
    case MainlineMarketState.lowRepair:
      return '低位修复';
    case MainlineMarketState.watch:
      return '观察';
    case MainlineMarketState.insufficient:
      return '样本不足';
  }
}

enum MainlineSwarmMode { weightOptimization, agentVoting, hybrid }

const List<MainlineSwarmMode> mainlineSwarmModeOrder = <MainlineSwarmMode>[
  MainlineSwarmMode.weightOptimization,
  MainlineSwarmMode.agentVoting,
  MainlineSwarmMode.hybrid,
];

String mainlineSwarmModeId(MainlineSwarmMode mode) {
  switch (mode) {
    case MainlineSwarmMode.weightOptimization:
      return 'weight_optimization';
    case MainlineSwarmMode.agentVoting:
      return 'agent_voting';
    case MainlineSwarmMode.hybrid:
      return 'hybrid';
  }
}

MainlineSwarmMode mainlineSwarmModeFromId(String? value) {
  switch (value) {
    case 'agent_voting':
      return MainlineSwarmMode.agentVoting;
    case 'hybrid':
      return MainlineSwarmMode.hybrid;
    case 'weight_optimization':
    default:
      return MainlineSwarmMode.weightOptimization;
  }
}

String mainlineSwarmModeLabel(MainlineSwarmMode mode) {
  switch (mode) {
    case MainlineSwarmMode.weightOptimization:
      return '权重寻优';
    case MainlineSwarmMode.agentVoting:
      return '多智能体投票';
    case MainlineSwarmMode.hybrid:
      return '混合模式';
  }
}

String mainlineSwarmModeDescription(MainlineSwarmMode mode) {
  switch (mode) {
    case MainlineSwarmMode.weightOptimization:
      return '用历史净值和回测表现挑权重，最适合做默认排序和日常观察。';
    case MainlineSwarmMode.agentVoting:
      return '六个规则角色分别打分，适合看分歧和风险，不一定最适合排序。';
    case MainlineSwarmMode.hybrid:
      return '先权重寻优，再用投票校验；分歧大时会更保守。';
  }
}

enum MainlineFactorAxis {
  trend,
  momentum,
  pricePosition,
  riskDefense,
  holdingResonance,
  capitalHeat,
}

const List<MainlineFactorAxis> mainlineFactorAxisOrder = <MainlineFactorAxis>[
  MainlineFactorAxis.trend,
  MainlineFactorAxis.momentum,
  MainlineFactorAxis.pricePosition,
  MainlineFactorAxis.riskDefense,
  MainlineFactorAxis.holdingResonance,
  MainlineFactorAxis.capitalHeat,
];

String mainlineFactorAxisId(MainlineFactorAxis axis) {
  switch (axis) {
    case MainlineFactorAxis.trend:
      return 'trend';
    case MainlineFactorAxis.momentum:
      return 'momentum';
    case MainlineFactorAxis.pricePosition:
      return 'price_position';
    case MainlineFactorAxis.riskDefense:
      return 'risk_defense';
    case MainlineFactorAxis.holdingResonance:
      return 'holding_resonance';
    case MainlineFactorAxis.capitalHeat:
      return 'capital_heat';
  }
}

MainlineFactorAxis mainlineFactorAxisFromId(String? value) {
  switch (value) {
    case 'momentum':
      return MainlineFactorAxis.momentum;
    case 'price_position':
      return MainlineFactorAxis.pricePosition;
    case 'risk_defense':
      return MainlineFactorAxis.riskDefense;
    case 'holding_resonance':
      return MainlineFactorAxis.holdingResonance;
    case 'capital_heat':
      return MainlineFactorAxis.capitalHeat;
    case 'trend':
    default:
      return MainlineFactorAxis.trend;
  }
}

String mainlineFactorAxisLabel(MainlineFactorAxis axis) {
  switch (axis) {
    case MainlineFactorAxis.trend:
      return '主线趋势';
    case MainlineFactorAxis.momentum:
      return '动量强度';
    case MainlineFactorAxis.pricePosition:
      return '价格位置';
    case MainlineFactorAxis.riskDefense:
      return '风险防守';
    case MainlineFactorAxis.holdingResonance:
      return '持仓共振';
    case MainlineFactorAxis.capitalHeat:
      return '资金热度';
  }
}

class MainlineFactorScore {
  const MainlineFactorScore({
    required this.axis,
    required this.score,
    required this.weight,
    this.evidence = '',
  });

  final MainlineFactorAxis axis;
  final double score;
  final double weight;
  final String evidence;

  String get label => mainlineFactorAxisLabel(axis);

  MainlineFactorScore copyWith({
    MainlineFactorAxis? axis,
    double? score,
    double? weight,
    String? evidence,
  }) {
    return MainlineFactorScore(
      axis: axis ?? this.axis,
      score: score ?? this.score,
      weight: weight ?? this.weight,
      evidence: evidence ?? this.evidence,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'axis': mainlineFactorAxisId(axis),
      'label': label,
      'score': _compactNumber(score, 2),
      'weight': _compactNumber(weight, 4),
      'evidence': evidence,
    };
  }

  factory MainlineFactorScore.fromJson(Map<String, dynamic> json) {
    return MainlineFactorScore(
      axis: mainlineFactorAxisFromId(json['axis']?.toString()),
      score: (tryParseNum(json['score']) ?? 0).clamp(0, 100).toDouble(),
      weight: (tryParseNum(json['weight']) ?? 0).clamp(0, 1).toDouble(),
      evidence: json['evidence']?.toString() ?? '',
    );
  }
}

class MainlineAgentVote {
  const MainlineAgentVote({
    required this.role,
    required this.stance,
    required this.score,
    required this.reason,
  });

  final String role;
  final String stance;
  final double score;
  final String reason;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'role': role,
      'stance': stance,
      'score': _compactNumber(score, 2),
      'reason': reason,
    };
  }

  factory MainlineAgentVote.fromJson(Map<String, dynamic> json) {
    return MainlineAgentVote(
      role: nonEmptyOrFallback(json['role']?.toString(), '规则角色'),
      stance: nonEmptyOrFallback(json['stance']?.toString(), '中性'),
      score: (tryParseNum(json['score']) ?? 50).clamp(0, 100).toDouble(),
      reason: nonEmptyOrFallback(json['reason']?.toString(), '暂无'),
    );
  }
}

class MainlineSwarmAnalysis {
  const MainlineSwarmAnalysis({
    required this.mode,
    this.engine = '规则蜂群',
    required this.generatedAtIso,
    required this.totalScore,
    required this.conclusion,
    required this.actionBias,
    required this.positionBias,
    required this.triggerCondition,
    required this.maxRisk,
    required this.evidenceChain,
    required this.confidence,
    this.deepAnalysis = '',
    this.factorInteraction = '',
    this.trendJudgment = '',
    this.factors = const <MainlineFactorScore>[],
    this.votes = const <MainlineAgentVote>[],
    this.sourceStatuses = const <SourceStatus>[],
  });

  final MainlineSwarmMode mode;
  final String engine;
  final String generatedAtIso;
  final double totalScore;
  final String conclusion;
  final String actionBias;
  final String positionBias;
  final String triggerCondition;
  final String maxRisk;
  final String evidenceChain;
  final double confidence;
  final String deepAnalysis;
  final String factorInteraction;
  final String trendJudgment;
  final List<MainlineFactorScore> factors;
  final List<MainlineAgentVote> votes;
  final List<SourceStatus> sourceStatuses;

  DateTime get generatedAt =>
      DateTime.tryParse(generatedAtIso) ?? DateTime.now();

  bool get isAiEnhanced => engine.contains('AI');

  MainlineSwarmAnalysis copyWith({
    MainlineSwarmMode? mode,
    String? engine,
    String? generatedAtIso,
    double? totalScore,
    String? conclusion,
    String? actionBias,
    String? positionBias,
    String? triggerCondition,
    String? maxRisk,
    String? evidenceChain,
    double? confidence,
    String? deepAnalysis,
    String? factorInteraction,
    String? trendJudgment,
    List<MainlineFactorScore>? factors,
    List<MainlineAgentVote>? votes,
    List<SourceStatus>? sourceStatuses,
  }) {
    return MainlineSwarmAnalysis(
      mode: mode ?? this.mode,
      engine: engine ?? this.engine,
      generatedAtIso: generatedAtIso ?? this.generatedAtIso,
      totalScore: totalScore ?? this.totalScore,
      conclusion: conclusion ?? this.conclusion,
      actionBias: actionBias ?? this.actionBias,
      positionBias: positionBias ?? this.positionBias,
      triggerCondition: triggerCondition ?? this.triggerCondition,
      maxRisk: maxRisk ?? this.maxRisk,
      evidenceChain: evidenceChain ?? this.evidenceChain,
      confidence: confidence ?? this.confidence,
      deepAnalysis: deepAnalysis ?? this.deepAnalysis,
      factorInteraction: factorInteraction ?? this.factorInteraction,
      trendJudgment: trendJudgment ?? this.trendJudgment,
      factors: factors ?? this.factors,
      votes: votes ?? this.votes,
      sourceStatuses: sourceStatuses ?? this.sourceStatuses,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'mode': mainlineSwarmModeId(mode),
      'engine': engine,
      'generatedAtIso': generatedAtIso,
      'totalScore': _compactNumber(totalScore, 2),
      'conclusion': conclusion,
      'actionBias': actionBias,
      'positionBias': positionBias,
      'triggerCondition': triggerCondition,
      'maxRisk': maxRisk,
      'evidenceChain': evidenceChain,
      'confidence': _compactNumber(confidence, 4),
      'deepAnalysis': deepAnalysis,
      'factorInteraction': factorInteraction,
      'trendJudgment': trendJudgment,
      'factors': factors.map((factor) => factor.toJson()).toList(),
      'votes': votes.map((vote) => vote.toJson()).toList(),
      'sourceStatuses': sourceStatuses
          .map((status) => status.toJson())
          .toList(),
    };
  }

  factory MainlineSwarmAnalysis.fromJson(Map<String, dynamic> json) {
    return MainlineSwarmAnalysis(
      mode: mainlineSwarmModeFromId(json['mode']?.toString()),
      engine: nonEmptyOrFallback(json['engine']?.toString(), '规则蜂群'),
      generatedAtIso:
          json['generatedAtIso']?.toString() ??
          DateTime.now().toIso8601String(),
      totalScore: (tryParseNum(json['totalScore']) ?? 0)
          .clamp(0, 100)
          .toDouble(),
      conclusion: nonEmptyOrFallback(json['conclusion']?.toString(), '中性'),
      actionBias: nonEmptyOrFallback(json['actionBias']?.toString(), '保持观察。'),
      positionBias: nonEmptyOrFallback(
        json['positionBias']?.toString(),
        '维持当前节奏。',
      ),
      triggerCondition: nonEmptyOrFallback(
        json['triggerCondition']?.toString(),
        '等待更多证据确认。',
      ),
      maxRisk: nonEmptyOrFallback(json['maxRisk']?.toString(), '样本或行情证据不足。'),
      evidenceChain: nonEmptyOrFallback(
        json['evidenceChain']?.toString(),
        '基于主线规则和公开行情材料。',
      ),
      confidence: (tryParseNum(json['confidence']) ?? 0.5)
          .clamp(0, 1)
          .toDouble(),
      deepAnalysis: json['deepAnalysis']?.toString() ?? '',
      factorInteraction: json['factorInteraction']?.toString() ?? '',
      trendJudgment: json['trendJudgment']?.toString() ?? '',
      factors: (json['factors'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) =>
                MainlineFactorScore.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
      votes: (json['votes'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) =>
                MainlineAgentVote.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
      sourceStatuses: (json['sourceStatuses'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) => SourceStatus.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toCompactPromptJson() {
    return <String, dynamic>{
      'mode': mainlineSwarmModeLabel(mode),
      'engine': engine,
      'totalScore': _compactNumber(totalScore, 2),
      'conclusion': conclusion,
      'actionBias': actionBias,
      'positionBias': positionBias,
      'triggerCondition': triggerCondition,
      'maxRisk': maxRisk,
      'evidenceChain': evidenceChain,
      'confidence': _compactNumber(confidence, 2),
      'deepAnalysis': deepAnalysis,
      'factorInteraction': factorInteraction,
      'trendJudgment': trendJudgment,
      'factors': factors.map((factor) => factor.toJson()).toList(),
      'votes': votes.map((vote) => vote.toJson()).toList(),
      'sourceStatuses': sourceStatuses.map(_compactSourceStatusJson).toList(),
    };
  }
}

class MainlineMarketContext {
  const MainlineMarketContext({
    this.summary = '',
    this.fundSnapshotDateLabel = '',
    this.marketSnapshotDateLabel = '',
    this.sectorName = '',
    this.sectorChangePct,
    this.sectorLeaderName = '',
    this.sectorLeaderChangePct,
    this.holdingSyncLabel = '',
    this.holdingSyncSummary = '',
    this.holdingSyncScore,
    this.overlapCount = 0,
    this.holdingFocusCount = 0,
    this.sectorLeaderCount = 0,
    this.marketStale = false,
  });

  final String summary;
  final String fundSnapshotDateLabel;
  final String marketSnapshotDateLabel;
  final String sectorName;
  final double? sectorChangePct;
  final String sectorLeaderName;
  final double? sectorLeaderChangePct;
  final String holdingSyncLabel;
  final String holdingSyncSummary;
  final double? holdingSyncScore;
  final int overlapCount;
  final int holdingFocusCount;
  final int sectorLeaderCount;
  final bool marketStale;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'summary': summary,
      'fundSnapshotDateLabel': fundSnapshotDateLabel,
      'marketSnapshotDateLabel': marketSnapshotDateLabel,
      'sectorName': sectorName,
      'sectorChangePct': sectorChangePct,
      'sectorLeaderName': sectorLeaderName,
      'sectorLeaderChangePct': sectorLeaderChangePct,
      'holdingSyncLabel': holdingSyncLabel,
      'holdingSyncSummary': holdingSyncSummary,
      'holdingSyncScore': holdingSyncScore,
      'overlapCount': overlapCount,
      'holdingFocusCount': holdingFocusCount,
      'sectorLeaderCount': sectorLeaderCount,
      'marketStale': marketStale,
    };
  }

  factory MainlineMarketContext.fromJson(Map<String, dynamic> json) {
    return MainlineMarketContext(
      summary: json['summary']?.toString() ?? '',
      fundSnapshotDateLabel: json['fundSnapshotDateLabel']?.toString() ?? '',
      marketSnapshotDateLabel:
          json['marketSnapshotDateLabel']?.toString() ?? '',
      sectorName: json['sectorName']?.toString() ?? '',
      sectorChangePct: tryParseNum(json['sectorChangePct']),
      sectorLeaderName: json['sectorLeaderName']?.toString() ?? '',
      sectorLeaderChangePct: tryParseNum(json['sectorLeaderChangePct']),
      holdingSyncLabel: json['holdingSyncLabel']?.toString() ?? '',
      holdingSyncSummary: json['holdingSyncSummary']?.toString() ?? '',
      holdingSyncScore: tryParseNum(json['holdingSyncScore']),
      overlapCount: intFromJson(json['overlapCount']),
      holdingFocusCount: intFromJson(json['holdingFocusCount']),
      sectorLeaderCount: intFromJson(json['sectorLeaderCount']),
      marketStale: json['marketStale'] == true,
    );
  }
}

class MainlineMarketInput {
  const MainlineMarketInput({
    this.sectorSnapshot,
    this.marketUpdatedAtIso = '',
    this.fundUpdatedAtIso = '',
    this.holdingQuotes = const <StockQuote>[],
    this.holdingFocusStocks = const <RepresentativeStock>[],
    this.sectorLeaderStocks = const <RepresentativeStock>[],
  });

  final SectorSnapshot? sectorSnapshot;
  final String marketUpdatedAtIso;
  final String fundUpdatedAtIso;
  final List<StockQuote> holdingQuotes;
  final List<RepresentativeStock> holdingFocusStocks;
  final List<RepresentativeStock> sectorLeaderStocks;

  DateTime? get marketUpdatedAt => marketUpdatedAtIso.trim().isEmpty
      ? null
      : DateTime.tryParse(marketUpdatedAtIso);

  DateTime? get fundUpdatedAt => fundUpdatedAtIso.trim().isEmpty
      ? null
      : DateTime.tryParse(fundUpdatedAtIso);

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'sectorSnapshot': sectorSnapshot?.toJson(),
      'marketUpdatedAtIso': marketUpdatedAtIso,
      'fundUpdatedAtIso': fundUpdatedAtIso,
      'holdingQuotes': holdingQuotes.map((quote) => quote.toJson()).toList(),
      'holdingFocusStocks': holdingFocusStocks
          .map((stock) => stock.toJson())
          .toList(),
      'sectorLeaderStocks': sectorLeaderStocks
          .map((stock) => stock.toJson())
          .toList(),
    };
  }
}

class MainlineChartPoint {
  const MainlineChartPoint({
    required this.date,
    required this.nav,
    required this.factor,
  });

  final String date;
  final double nav;
  final double factor;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'date': date, 'nav': nav, 'factor': factor};
  }

  factory MainlineChartPoint.fromJson(Map<String, dynamic> json) {
    return MainlineChartPoint(
      date: json['date']?.toString() ?? '',
      nav: tryParseNum(json['nav']) ?? 0,
      factor: tryParseNum(json['factor']) ?? 0,
    );
  }
}

class MainlineSignalCard {
  const MainlineSignalCard({
    required this.label,
    required this.title,
    required this.caption,
    required this.tone,
    this.score,
  });

  final String label;
  final String title;
  final String caption;
  final String tone;
  final double? score;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'label': label,
      'title': title,
      'caption': caption,
      'tone': tone,
      'score': score,
    };
  }

  factory MainlineSignalCard.fromJson(Map<String, dynamic> json) {
    return MainlineSignalCard(
      label: json['label']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      caption: json['caption']?.toString() ?? '',
      tone: json['tone']?.toString() ?? 'calm',
      score: tryParseNum(json['score']),
    );
  }
}

class MainlineTradeRecord {
  const MainlineTradeRecord({
    required this.strategyName,
    required this.status,
    required this.startDate,
    required this.endDate,
    required this.holdingDays,
    required this.returnPct,
    required this.open,
  });

  final String strategyName;
  final String status;
  final String startDate;
  final String endDate;
  final int holdingDays;
  final double returnPct;
  final bool open;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'strategyName': strategyName,
      'status': status,
      'startDate': startDate,
      'endDate': endDate,
      'holdingDays': holdingDays,
      'returnPct': returnPct,
      'open': open,
    };
  }

  factory MainlineTradeRecord.fromJson(Map<String, dynamic> json) {
    return MainlineTradeRecord(
      strategyName: json['strategyName']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      startDate: json['startDate']?.toString() ?? '',
      endDate: json['endDate']?.toString() ?? '',
      holdingDays: intFromJson(json['holdingDays']),
      returnPct: tryParseNum(json['returnPct']) ?? 0,
      open: json['open'] == true,
    );
  }
}

class MainlineBacktestSummary {
  const MainlineBacktestSummary({
    required this.name,
    required this.stance,
    required this.trades,
    this.openTrades = 0,
    required this.wins,
    required this.winRate,
    required this.avgReturn,
    required this.maxDrawdown,
    required this.avgHoldingDays,
    required this.tone,
    this.records = const <MainlineTradeRecord>[],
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
  final String tone;
  final List<MainlineTradeRecord> records;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'name': name,
      'stance': stance,
      'trades': trades,
      'openTrades': openTrades,
      'wins': wins,
      'winRate': winRate,
      'avgReturn': avgReturn,
      'maxDrawdown': maxDrawdown,
      'avgHoldingDays': avgHoldingDays,
      'tone': tone,
      'records': records.map((record) => record.toJson()).toList(),
    };
  }

  factory MainlineBacktestSummary.fromJson(Map<String, dynamic> json) {
    return MainlineBacktestSummary(
      name: json['name']?.toString() ?? '',
      stance: json['stance']?.toString() ?? '',
      trades: intFromJson(json['trades']),
      openTrades: intFromJson(json['openTrades']),
      wins: intFromJson(json['wins']),
      winRate: tryParseNum(json['winRate']) ?? 0,
      avgReturn: tryParseNum(json['avgReturn']) ?? 0,
      maxDrawdown: tryParseNum(json['maxDrawdown']) ?? 0,
      avgHoldingDays: intFromJson(json['avgHoldingDays']),
      tone: json['tone']?.toString() ?? 'calm',
      records: (json['records'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) =>
                MainlineTradeRecord.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
    );
  }
}

class MainlineCandidateFund {
  const MainlineCandidateFund({
    required this.code,
    required this.name,
    required this.tag,
    required this.signal,
    required this.score,
    required this.changePct,
    required this.tone,
  });

  final String code;
  final String name;
  final String tag;
  final String signal;
  final int score;
  final double? changePct;
  final String tone;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'tag': tag,
      'signal': signal,
      'score': score,
      'changePct': changePct,
      'tone': tone,
    };
  }

  factory MainlineCandidateFund.fromJson(Map<String, dynamic> json) {
    return MainlineCandidateFund(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      tag: json['tag']?.toString() ?? '',
      signal: json['signal']?.toString() ?? '',
      score: scoreFromJson(json['score']),
      changePct: tryParseNum(json['changePct']),
      tone: json['tone']?.toString() ?? 'calm',
    );
  }
}

class MainlineFundSignalSnapshot {
  const MainlineFundSignalSnapshot({
    required this.code,
    required this.name,
    required this.fundType,
    required this.capability,
    required this.status,
    this.marketState = MainlineMarketState.watch,
    required this.conclusion,
    required this.rationale,
    required this.navPointCount,
    this.latestNav,
    this.latestNavDate,
    this.latestChangePct,
    this.percentile250,
    this.momentum20,
    this.momentum60,
    this.volatility20,
    this.drawdown120,
    this.ma20,
    this.ma60,
    this.riskLabel = '未知',
    this.marketContext = const MainlineMarketContext(),
    this.signalCards = const <MainlineSignalCard>[],
    this.backtests = const <MainlineBacktestSummary>[],
    this.trades = const <MainlineTradeRecord>[],
    this.chartPoints = const <MainlineChartPoint>[],
  });

  final String code;
  final String name;
  final String fundType;
  final MainlineDataCapability capability;
  final MainlineSignalStatus status;
  final MainlineMarketState marketState;
  final String conclusion;
  final String rationale;
  final int navPointCount;
  final double? latestNav;
  final String? latestNavDate;
  final double? latestChangePct;
  final double? percentile250;
  final double? momentum20;
  final double? momentum60;
  final double? volatility20;
  final double? drawdown120;
  final double? ma20;
  final double? ma60;
  final String riskLabel;
  final MainlineMarketContext marketContext;
  final List<MainlineSignalCard> signalCards;
  final List<MainlineBacktestSummary> backtests;
  final List<MainlineTradeRecord> trades;
  final List<MainlineChartPoint> chartPoints;

  bool get hasFullSignal => capability == MainlineDataCapability.full;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'fundType': fundType,
      'capability': mainlineDataCapabilityId(capability),
      'status': mainlineSignalStatusId(status),
      'marketState': mainlineMarketStateId(marketState),
      'conclusion': conclusion,
      'rationale': rationale,
      'navPointCount': navPointCount,
      'latestNav': latestNav,
      'latestNavDate': latestNavDate,
      'latestChangePct': latestChangePct,
      'percentile250': percentile250,
      'momentum20': momentum20,
      'momentum60': momentum60,
      'volatility20': volatility20,
      'drawdown120': drawdown120,
      'ma20': ma20,
      'ma60': ma60,
      'riskLabel': riskLabel,
      'marketContext': marketContext.toJson(),
      'signalCards': signalCards.map((card) => card.toJson()).toList(),
      'backtests': backtests.map((summary) => summary.toJson()).toList(),
      'trades': trades.map((record) => record.toJson()).toList(),
      'chartPoints': chartPoints.map((point) => point.toJson()).toList(),
    };
  }

  factory MainlineFundSignalSnapshot.fromJson(Map<String, dynamic> json) {
    return MainlineFundSignalSnapshot(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      fundType: json['fundType']?.toString() ?? '',
      capability: mainlineDataCapabilityFromId(json['capability']?.toString()),
      status: mainlineSignalStatusFromId(json['status']?.toString()),
      marketState: mainlineMarketStateFromId(json['marketState']?.toString()),
      conclusion: json['conclusion']?.toString() ?? '',
      rationale: json['rationale']?.toString() ?? '',
      navPointCount: intFromJson(json['navPointCount']),
      latestNav: tryParseNum(json['latestNav']),
      latestNavDate: json['latestNavDate']?.toString(),
      latestChangePct: tryParseNum(json['latestChangePct']),
      percentile250: tryParseNum(json['percentile250']),
      momentum20: tryParseNum(json['momentum20']),
      momentum60: tryParseNum(json['momentum60']),
      volatility20: tryParseNum(json['volatility20']),
      drawdown120: tryParseNum(json['drawdown120']),
      ma20: tryParseNum(json['ma20']),
      ma60: tryParseNum(json['ma60']),
      riskLabel: json['riskLabel']?.toString() ?? '未知',
      marketContext: json['marketContext'] is Map
          ? MainlineMarketContext.fromJson(
              Map<String, dynamic>.from(json['marketContext'] as Map),
            )
          : const MainlineMarketContext(),
      signalCards: (json['signalCards'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) =>
                MainlineSignalCard.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
      backtests: (json['backtests'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) => MainlineBacktestSummary.fromJson(
              Map<String, dynamic>.from(entry),
            ),
          )
          .toList(),
      trades: (json['trades'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) =>
                MainlineTradeRecord.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
      chartPoints: (json['chartPoints'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) =>
                MainlineChartPoint.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toCompactPromptJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'fundType': fundType,
      'sample': <String, dynamic>{
        'capability': mainlineDataCapabilityLabel(capability),
        'navPointCount': navPointCount,
      },
      'ruleConclusion': <String, dynamic>{
        'status': mainlineSignalStatusLabel(status),
        'marketState': mainlineMarketStateLabel(marketState),
        'conclusion': conclusion,
        'rationale': rationale,
        'riskLabel': riskLabel,
      },
      'marketContext': marketContext.toJson(),
      'metrics': <String, dynamic>{
        'latestNav': _compactNumber(latestNav),
        'latestNavDate': latestNavDate,
        'latestChangePct': _compactNumber(latestChangePct, 2),
        'percentile250': _compactNumber(percentile250, 2),
        'momentum20': _compactNumber(momentum20, 2),
        'momentum60': _compactNumber(momentum60, 2),
        'volatility20': _compactNumber(volatility20, 2),
        'drawdown120': _compactNumber(drawdown120, 2),
        'ma20': _compactNumber(ma20),
        'ma60': _compactNumber(ma60),
      },
      'signals': signalCards.map((card) => card.toJson()).toList(),
      'backtests': backtests.map((summary) {
        return <String, dynamic>{
          'name': summary.name,
          'stance': summary.stance,
          'trades': summary.trades,
          'openTrades': summary.openTrades,
          'wins': summary.wins,
          'winRate': _compactNumber(summary.winRate, 2),
          'avgReturn': _compactNumber(summary.avgReturn, 2),
          'maxDrawdown': _compactNumber(summary.maxDrawdown, 2),
          'avgHoldingDays': summary.avgHoldingDays,
        };
      }).toList(),
      'recentTrades': trades.reversed.take(8).map((record) {
        return <String, dynamic>{
          'strategyName': record.strategyName,
          'status': record.status,
          'startDate': record.startDate,
          'endDate': record.endDate,
          'holdingDays': record.holdingDays,
          'returnPct': _compactNumber(record.returnPct, 2),
          'open': record.open,
        };
      }).toList(),
    };
  }
}

Map<String, dynamic> _compactFundNavSummary(List<FundNavPoint> history) {
  final ordered = history
      .where((point) => point.date.trim().isNotEmpty)
      .toList();
  final effective = ordered.isEmpty ? history : ordered;
  final first = effective.first;
  final latest = effective.last;
  final recent = effective.length <= 5
      ? effective
      : effective.sublist(effective.length - 5);
  double? returnPct;
  if (first.unitNav > 0) {
    returnPct = (latest.unitNav / first.unitNav - 1) * 100;
  }
  return <String, dynamic>{
    'count': history.length,
    'first': first.toJson(),
    'latest': latest.toJson(),
    'rangeReturnPct': _compactNumber(returnPct),
    'recent': recent.map((point) => point.toJson()).toList(),
  };
}

double? _compactNumber(double? value, [int fractionDigits = 4]) {
  if (value == null || !value.isFinite) {
    return null;
  }
  return double.parse(value.toStringAsFixed(fractionDigits));
}

String _compactPromptText(String value, [int maxLength = 180]) {
  final normalized = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (normalized.length <= maxLength) {
    return normalized;
  }
  return '${normalized.substring(0, maxLength)}...';
}

class StockTarget {
  const StockTarget({
    required this.code,
    required this.marketSymbol,
    required this.name,
    this.secId = '',
  });

  final String code;
  final String marketSymbol;
  final String name;
  final String secId;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'marketSymbol': marketSymbol,
      'name': name,
      'secId': secId,
    };
  }
}

const List<StockTarget> cpoCandidateTargets = <StockTarget>[
  StockTarget(code: '300308', marketSymbol: 'sz300308', name: '中际旭创'),
  StockTarget(code: '300502', marketSymbol: 'sz300502', name: '新易盛'),
  StockTarget(code: '300394', marketSymbol: 'sz300394', name: '天孚通信'),
  StockTarget(code: '002281', marketSymbol: 'sz002281', name: '光迅科技'),
  StockTarget(code: '603083', marketSymbol: 'sh603083', name: '剑桥科技'),
  StockTarget(code: '688498', marketSymbol: 'sh688498', name: '源杰科技'),
  StockTarget(code: '688313', marketSymbol: 'sh688313', name: '仕佳光子'),
  StockTarget(code: '300548', marketSymbol: 'sz300548', name: '博创科技'),
  StockTarget(code: '300570', marketSymbol: 'sz300570', name: '太辰光'),
  StockTarget(code: '300620', marketSymbol: 'sz300620', name: '光库科技'),
  StockTarget(code: '301205', marketSymbol: 'sz301205', name: '联特科技'),
  StockTarget(code: '688205', marketSymbol: 'sh688205', name: '德科立'),
  StockTarget(code: '000988', marketSymbol: 'sz000988', name: '华工科技'),
  StockTarget(code: '688195', marketSymbol: 'sh688195', name: '腾景科技'),
  StockTarget(code: '300757', marketSymbol: 'sz300757', name: '罗博特科'),
  StockTarget(code: '600584', marketSymbol: 'sh600584', name: '长电科技'),
];

const List<StockTarget> coreStockTargets = <StockTarget>[
  StockTarget(code: '300308', marketSymbol: 'sz300308', name: '中际旭创'),
  StockTarget(code: '300502', marketSymbol: 'sz300502', name: '新易盛'),
  StockTarget(code: '002281', marketSymbol: 'sz002281', name: '光迅科技'),
  StockTarget(code: '603083', marketSymbol: 'sh603083', name: '剑桥科技'),
  StockTarget(code: '688498', marketSymbol: 'sh688498', name: '源杰科技'),
  StockTarget(code: '600584', marketSymbol: 'sh600584', name: '长电科技'),
  StockTarget(code: '688313', marketSymbol: 'sh688313', name: '仕佳光子'),
];

const List<StockTarget> semiconductorCandidateTargets = <StockTarget>[
  StockTarget(code: '688981', marketSymbol: 'sh688981', name: '中芯国际'),
  StockTarget(code: '002371', marketSymbol: 'sz002371', name: '北方华创'),
  StockTarget(code: '688012', marketSymbol: 'sh688012', name: '中微公司'),
  StockTarget(code: '688041', marketSymbol: 'sh688041', name: '海光信息'),
  StockTarget(code: '688256', marketSymbol: 'sh688256', name: '寒武纪'),
  StockTarget(code: '688120', marketSymbol: 'sh688120', name: '华海清科'),
  StockTarget(code: '603501', marketSymbol: 'sh603501', name: '韦尔股份'),
  StockTarget(code: '603986', marketSymbol: 'sh603986', name: '兆易创新'),
  StockTarget(code: '600584', marketSymbol: 'sh600584', name: '长电科技'),
  StockTarget(code: '002156', marketSymbol: 'sz002156', name: '通富微电'),
  StockTarget(code: '688008', marketSymbol: 'sh688008', name: '澜起科技'),
  StockTarget(code: '688126', marketSymbol: 'sh688126', name: '沪硅产业'),
];

const List<StockTarget> semiconductorCoreStockTargets = <StockTarget>[
  StockTarget(code: '688981', marketSymbol: 'sh688981', name: '中芯国际'),
  StockTarget(code: '002371', marketSymbol: 'sz002371', name: '北方华创'),
  StockTarget(code: '688012', marketSymbol: 'sh688012', name: '中微公司'),
  StockTarget(code: '688041', marketSymbol: 'sh688041', name: '海光信息'),
  StockTarget(code: '688256', marketSymbol: 'sh688256', name: '寒武纪'),
  StockTarget(code: '600584', marketSymbol: 'sh600584', name: '长电科技'),
];

const List<StockTarget> commercialSpaceCandidateTargets = <StockTarget>[
  StockTarget(code: '600118', marketSymbol: 'sh600118', name: '中国卫星'),
  StockTarget(code: '601698', marketSymbol: 'sh601698', name: '中国卫通'),
  StockTarget(code: '600879', marketSymbol: 'sh600879', name: '航天电子'),
  StockTarget(code: '000901', marketSymbol: 'sz000901', name: '航天科技'),
  StockTarget(code: '688568', marketSymbol: 'sh688568', name: '中科星图'),
  StockTarget(code: '300762', marketSymbol: 'sz300762', name: '上海瀚讯'),
  StockTarget(code: '300053', marketSymbol: 'sz300053', name: '航宇微'),
  StockTarget(code: '300045', marketSymbol: 'sz300045', name: '华力创通'),
  StockTarget(code: '002151', marketSymbol: 'sz002151', name: '北斗星通'),
];

const List<StockTarget> commercialSpaceCoreStockTargets = <StockTarget>[
  StockTarget(code: '600118', marketSymbol: 'sh600118', name: '中国卫星'),
  StockTarget(code: '601698', marketSymbol: 'sh601698', name: '中国卫通'),
  StockTarget(code: '600879', marketSymbol: 'sh600879', name: '航天电子'),
  StockTarget(code: '000901', marketSymbol: 'sz000901', name: '航天科技'),
  StockTarget(code: '688568', marketSymbol: 'sh688568', name: '中科星图'),
];

const List<StockTarget> nasdaqCandidateTargets = <StockTarget>[
  StockTarget(
    code: 'NVDA',
    marketSymbol: 'usNVDA',
    name: '英伟达',
    secId: '105.NVDA',
  ),
  StockTarget(
    code: 'AAPL',
    marketSymbol: 'usAAPL',
    name: '苹果',
    secId: '105.AAPL',
  ),
  StockTarget(
    code: 'MSFT',
    marketSymbol: 'usMSFT',
    name: '微软',
    secId: '105.MSFT',
  ),
  StockTarget(
    code: 'AMZN',
    marketSymbol: 'usAMZN',
    name: '亚马逊',
    secId: '105.AMZN',
  ),
  StockTarget(
    code: 'TSLA',
    marketSymbol: 'usTSLA',
    name: '特斯拉',
    secId: '105.TSLA',
  ),
  StockTarget(
    code: 'META',
    marketSymbol: 'usMETA',
    name: 'Meta',
    secId: '105.META',
  ),
  StockTarget(
    code: 'WMT',
    marketSymbol: 'usWMT',
    name: '沃尔玛',
    secId: '105.WMT',
  ),
  StockTarget(
    code: 'GOOGL',
    marketSymbol: 'usGOOGL',
    name: '谷歌A',
    secId: '105.GOOGL',
  ),
  StockTarget(
    code: 'GOOG',
    marketSymbol: 'usGOOG',
    name: '谷歌C',
    secId: '105.GOOG',
  ),
  StockTarget(
    code: 'AVGO',
    marketSymbol: 'usAVGO',
    name: '博通',
    secId: '105.AVGO',
  ),
  StockTarget(
    code: 'NDX100',
    marketSymbol: 'usNDX',
    name: '纳斯达克100',
    secId: '100.NDX100',
  ),
];

const List<StockTarget> nasdaqCoreStockTargets = <StockTarget>[
  StockTarget(
    code: 'NDX100',
    marketSymbol: 'usNDX',
    name: '纳斯达克100',
    secId: '100.NDX100',
  ),
  StockTarget(
    code: 'NVDA',
    marketSymbol: 'usNVDA',
    name: '英伟达',
    secId: '105.NVDA',
  ),
  StockTarget(
    code: 'AAPL',
    marketSymbol: 'usAAPL',
    name: '苹果',
    secId: '105.AAPL',
  ),
  StockTarget(
    code: 'MSFT',
    marketSymbol: 'usMSFT',
    name: '微软',
    secId: '105.MSFT',
  ),
  StockTarget(
    code: 'AMZN',
    marketSymbol: 'usAMZN',
    name: '亚马逊',
    secId: '105.AMZN',
  ),
  StockTarget(
    code: 'META',
    marketSymbol: 'usMETA',
    name: 'Meta',
    secId: '105.META',
  ),
  StockTarget(
    code: 'GOOGL',
    marketSymbol: 'usGOOGL',
    name: '谷歌A',
    secId: '105.GOOGL',
  ),
  StockTarget(
    code: 'AVGO',
    marketSymbol: 'usAVGO',
    name: '博通',
    secId: '105.AVGO',
  ),
];

class SectorConfig {
  const SectorConfig({
    required this.sector,
    required this.name,
    required this.briefTitle,
    required this.subtitle,
    required this.updateBriefLabel,
    required this.updatingBriefLabel,
    required this.marketSectionLabel,
    required this.stockPageTitle,
    required this.focusStocksLabel,
    required this.defaultFunds,
    required this.candidateTargets,
    required this.coreTargets,
    required this.ecosystem,
    required this.themes,
    required this.highRelevanceKeywords,
    required this.mediumRelevanceKeywords,
    this.boardCode = '',
    this.indexTarget,
    this.usesUsTradingHours = false,
  });

  final InvestmentSector sector;
  final String name;
  final String briefTitle;
  final String subtitle;
  final String updateBriefLabel;
  final String updatingBriefLabel;
  final String marketSectionLabel;
  final String stockPageTitle;
  final String focusStocksLabel;
  final List<TrackedFund> defaultFunds;
  final List<StockTarget> candidateTargets;
  final List<StockTarget> coreTargets;
  final List<String> ecosystem;
  final List<String> themes;
  final List<String> highRelevanceKeywords;
  final List<String> mediumRelevanceKeywords;
  final String boardCode;
  final StockTarget? indexTarget;
  final bool usesUsTradingHours;

  String get id => investmentSectorId(sector);
  bool get hasBoard => boardCode.trim().isNotEmpty;

  Map<String, dynamic> toPromptJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'boardCode': boardCode,
      'indexTarget': indexTarget?.toJson(),
      'themes': themes,
      'ecosystem': ecosystem,
    };
  }
}

const SectorConfig kCpoSectorConfig = SectorConfig(
  sector: InvestmentSector.cpo,
  name: 'CPO',
  briefTitle: 'CPO 简报',
  subtitle: '聚焦 CPO 产业链、基金重仓与结构化判断',
  updateBriefLabel: '更新 CPO 简报',
  updatingBriefLabel: '正在更新 CPO',
  marketSectionLabel: '板块资金',
  stockPageTitle: '个股动态',
  focusStocksLabel: '重点跟踪标的',
  boardCode: 'BK1128',
  defaultFunds: <TrackedFund>[
    TrackedFund(code: '018957', name: '018957', isPriority: true),
  ],
  candidateTargets: cpoCandidateTargets,
  coreTargets: coreStockTargets,
  ecosystem: <String>['英伟达', '谷歌', '微软', '亚马逊', 'Meta', '腾讯', '阿里', '字节'],
  themes: <String>[
    '1.6T/3.2T 光模块',
    '硅光引擎',
    'CPO 交换机',
    'NPO/LPO',
    '光芯片',
    '先进封装',
    '测试环节',
  ],
  highRelevanceKeywords: <String>['光模块', '硅光', '光芯片', '光器件', '光通信', 'CPO'],
  mediumRelevanceKeywords: <String>['光子', '通信', '光电', '交换机'],
);

const SectorConfig kSemiconductorSectorConfig = SectorConfig(
  sector: InvestmentSector.semiconductor,
  name: '半导体',
  briefTitle: '半导体简报',
  subtitle: '设备/材料/设计/制造/封测',
  updateBriefLabel: '更新半导体简报',
  updatingBriefLabel: '正在更新半导体',
  marketSectionLabel: '半导体板块',
  stockPageTitle: '半导体动态',
  focusStocksLabel: '半导体重仓标的',
  boardCode: 'BK1036',
  defaultFunds: <TrackedFund>[],
  candidateTargets: semiconductorCandidateTargets,
  coreTargets: semiconductorCoreStockTargets,
  ecosystem: <String>['晶圆厂', '设备厂', '材料厂', 'EDA/IP', '先进封装', 'AI芯片', '国产替代'],
  themes: <String>[
    '半导体设备',
    '半导体材料',
    '数字芯片设计',
    '模拟芯片设计',
    '晶圆制造',
    '封装测试',
    '存储芯片',
  ],
  highRelevanceKeywords: <String>[
    '半导体',
    '芯片',
    '集成电路',
    '晶圆',
    '封测',
    '光刻',
    '刻蚀',
    '薄膜',
    'EDA',
    '存储',
  ],
  mediumRelevanceKeywords: <String>['电子', '材料', '设备', '封装', '国产替代', 'AI芯片'],
);

const SectorConfig kCommercialSpaceSectorConfig = SectorConfig(
  sector: InvestmentSector.commercialSpace,
  name: '商业航天',
  briefTitle: '商业航天简报',
  subtitle: '卫星互联网/商业火箭/遥感导航/地面终端',
  updateBriefLabel: '更新商业航天简报',
  updatingBriefLabel: '正在更新商业航天',
  marketSectionLabel: '商业航天板块',
  stockPageTitle: '商业航天动态',
  focusStocksLabel: '商业航天重仓标的',
  boardCode: 'BK0963',
  defaultFunds: <TrackedFund>[],
  candidateTargets: commercialSpaceCandidateTargets,
  coreTargets: commercialSpaceCoreStockTargets,
  ecosystem: <String>['低轨星座', '卫星互联网', '商业火箭', '遥感导航', '测控载荷', '地面终端', '军工电子'],
  themes: <String>[
    '低轨卫星组网',
    '卫星互联网',
    '商业火箭发射',
    '遥感与北斗导航',
    '测控与通信载荷',
    '地面终端',
    '航天材料与高可靠连接器',
  ],
  highRelevanceKeywords: <String>[
    '商业航天',
    '卫星互联网',
    '低轨',
    '卫星',
    '火箭',
    '发射',
    '星座',
    '北斗',
    '航天',
    '遥感',
    '测控',
    '通信载荷',
    '相控阵',
  ],
  mediumRelevanceKeywords: <String>[
    '军工',
    '空天',
    '导航',
    '雷达',
    '通信',
    '电子',
    '复合材料',
    '连接器',
    '高可靠',
  ],
);

const SectorConfig kNasdaqSectorConfig = SectorConfig(
  sector: InvestmentSector.nasdaq,
  name: '纳斯达克',
  briefTitle: '纳斯达克简报',
  subtitle: '纳指100/QDII估值/美股权重',
  updateBriefLabel: '更新纳斯达克简报',
  updatingBriefLabel: '正在更新纳斯达克',
  marketSectionLabel: '纳指快照',
  stockPageTitle: '美股动态',
  focusStocksLabel: '纳指与重仓美股',
  defaultFunds: <TrackedFund>[
    TrackedFund(code: '018044', name: '天弘纳斯达克100指数发起(QDII)C', isPriority: true),
  ],
  candidateTargets: nasdaqCandidateTargets,
  coreTargets: nasdaqCoreStockTargets,
  indexTarget: StockTarget(
    code: 'NDX100',
    marketSymbol: 'usNDX',
    name: '纳斯达克100',
    secId: '100.NDX100',
  ),
  usesUsTradingHours: true,
  ecosystem: <String>['纳斯达克100', '美元指数', '美债利率', 'AI资本开支', '大型科技股', 'QDII额度'],
  themes: <String>['AI芯片', '云计算', '消费电子', '广告平台', '电动车', '美债利率', '美元汇率'],
  highRelevanceKeywords: <String>[
    '英伟达',
    '苹果',
    '微软',
    '亚马逊',
    '特斯拉',
    'Meta',
    '谷歌',
    '博通',
    '纳斯达克',
  ],
  mediumRelevanceKeywords: <String>[
    '科技',
    'AI',
    '云',
    '芯片',
    '美股',
    'QDII',
    '美元',
    '利率',
  ],
);

const List<SectorConfig> kSectorConfigs = <SectorConfig>[
  kCpoSectorConfig,
  kSemiconductorSectorConfig,
  kCommercialSpaceSectorConfig,
  kNasdaqSectorConfig,
];

SectorConfig sectorConfigFor(InvestmentSector sector) {
  return kSectorConfigs.firstWhere((config) => config.sector == sector);
}

SectorConfig sectorConfigFromId(String? value) {
  return sectorConfigFor(investmentSectorFromId(value));
}

final Map<String, String> _stockNameByCode = <String, String>{
  for (final config in kSectorConfigs)
    for (final target in <StockTarget>[
      ...config.candidateTargets,
      ...config.coreTargets,
      if (config.indexTarget != null) config.indexTarget!,
    ])
      target.code: target.name,
};

String stockDisplayNameForCode(String code, {String? fallbackName}) {
  final normalizedCode = code.trim();
  final normalizedFallback = fallbackName?.trim() ?? '';
  if (normalizedCode.isEmpty) {
    return normalizedFallback;
  }
  if (normalizedFallback.isNotEmpty && normalizedFallback != normalizedCode) {
    return normalizedFallback;
  }
  return _stockNameByCode[normalizedCode] ??
      (normalizedFallback.isNotEmpty ? normalizedFallback : normalizedCode);
}

class RepresentativeStock {
  const RepresentativeStock({
    required this.code,
    required this.name,
    required this.marketSymbol,
    this.secId = '',
    required this.aggregateWeightPct,
    required this.weightedScore,
    required this.fundCount,
    required this.priorityFundCount,
    required this.reason,
    this.sourceFunds = const <String>[],
    this.holdingScore = 0,
    this.marketScore = 0,
    this.newsScore = 0,
    this.totalScore = 0,
    this.isHoldingFocus = false,
    this.isSectorLeader = false,
    this.relatedNewsTitles = const <String>[],
  });

  final String code;
  final String name;
  final String marketSymbol;
  final String secId;
  final double aggregateWeightPct;
  final double weightedScore;
  final int fundCount;
  final int priorityFundCount;
  final String reason;
  final List<String> sourceFunds;
  final double holdingScore;
  final double marketScore;
  final double newsScore;
  final double totalScore;
  final bool isHoldingFocus;
  final bool isSectorLeader;
  final List<String> relatedNewsTitles;

  bool get isOverlappedCore => isHoldingFocus && isSectorLeader;

  StockTarget toStockTarget() {
    return StockTarget(
      code: code,
      marketSymbol: marketSymbol,
      name: name,
      secId: secId,
    );
  }

  RepresentativeStock copyWith({
    String? code,
    String? name,
    String? marketSymbol,
    String? secId,
    double? aggregateWeightPct,
    double? weightedScore,
    int? fundCount,
    int? priorityFundCount,
    String? reason,
    List<String>? sourceFunds,
    double? holdingScore,
    double? marketScore,
    double? newsScore,
    double? totalScore,
    bool? isHoldingFocus,
    bool? isSectorLeader,
    List<String>? relatedNewsTitles,
  }) {
    return RepresentativeStock(
      code: code ?? this.code,
      name: name ?? this.name,
      marketSymbol: marketSymbol ?? this.marketSymbol,
      secId: secId ?? this.secId,
      aggregateWeightPct: aggregateWeightPct ?? this.aggregateWeightPct,
      weightedScore: weightedScore ?? this.weightedScore,
      fundCount: fundCount ?? this.fundCount,
      priorityFundCount: priorityFundCount ?? this.priorityFundCount,
      reason: reason ?? this.reason,
      sourceFunds: sourceFunds ?? this.sourceFunds,
      holdingScore: holdingScore ?? this.holdingScore,
      marketScore: marketScore ?? this.marketScore,
      newsScore: newsScore ?? this.newsScore,
      totalScore: totalScore ?? this.totalScore,
      isHoldingFocus: isHoldingFocus ?? this.isHoldingFocus,
      isSectorLeader: isSectorLeader ?? this.isSectorLeader,
      relatedNewsTitles: relatedNewsTitles ?? this.relatedNewsTitles,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'marketSymbol': marketSymbol,
      'secId': secId,
      'aggregateWeightPct': aggregateWeightPct,
      'weightedScore': weightedScore,
      'fundCount': fundCount,
      'priorityFundCount': priorityFundCount,
      'reason': reason,
      'sourceFunds': sourceFunds,
      'holdingScore': holdingScore,
      'marketScore': marketScore,
      'newsScore': newsScore,
      'totalScore': totalScore,
      'isHoldingFocus': isHoldingFocus,
      'isSectorLeader': isSectorLeader,
      'isOverlappedCore': isOverlappedCore,
      'relatedNewsTitles': relatedNewsTitles,
    };
  }

  factory RepresentativeStock.fromJson(Map<String, dynamic> json) {
    final code = json['code']?.toString().trim() ?? '';
    return RepresentativeStock(
      code: code,
      name: stockDisplayNameForCode(
        code,
        fallbackName: json['name']?.toString(),
      ),
      marketSymbol: json['marketSymbol']?.toString() ?? '',
      secId: json['secId']?.toString() ?? '',
      aggregateWeightPct: tryParseNum(json['aggregateWeightPct']) ?? 0,
      weightedScore: tryParseNum(json['weightedScore']) ?? 0,
      fundCount: intFromJson(json['fundCount']),
      priorityFundCount: intFromJson(json['priorityFundCount']),
      reason: json['reason']?.toString() ?? '',
      sourceFunds: stringListFromJson(json['sourceFunds']),
      holdingScore: tryParseNum(json['holdingScore']) ?? 0,
      marketScore: tryParseNum(json['marketScore']) ?? 0,
      newsScore: tryParseNum(json['newsScore']) ?? 0,
      totalScore: tryParseNum(json['totalScore']) ?? 0,
      isHoldingFocus: boolFromJson(json['isHoldingFocus']),
      isSectorLeader: boolFromJson(json['isSectorLeader']),
      relatedNewsTitles: stringListFromJson(json['relatedNewsTitles']),
    );
  }
}

class StockSelectionResult {
  const StockSelectionResult({
    this.holdingFocusStocks = const <RepresentativeStock>[],
    this.sectorLeaderStocks = const <RepresentativeStock>[],
    this.summary = '',
  });

  final List<RepresentativeStock> holdingFocusStocks;
  final List<RepresentativeStock> sectorLeaderStocks;
  final String summary;

  List<RepresentativeStock> get mergedStocks {
    final byCode = <String, RepresentativeStock>{};
    for (final stock in <RepresentativeStock>[
      ...holdingFocusStocks,
      ...sectorLeaderStocks,
    ]) {
      final existing = byCode[stock.code];
      byCode[stock.code] = existing == null
          ? stock
          : stock.copyWith(
              isHoldingFocus: existing.isHoldingFocus || stock.isHoldingFocus,
              isSectorLeader: existing.isSectorLeader || stock.isSectorLeader,
              totalScore: existing.totalScore > stock.totalScore
                  ? existing.totalScore
                  : stock.totalScore,
              marketScore: existing.marketScore > stock.marketScore
                  ? existing.marketScore
                  : stock.marketScore,
              newsScore: existing.newsScore > stock.newsScore
                  ? existing.newsScore
                  : stock.newsScore,
              relatedNewsTitles: <String>{
                ...existing.relatedNewsTitles,
                ...stock.relatedNewsTitles,
              }.toList(),
            );
    }
    return byCode.values.toList();
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'holdingFocusStocks': holdingFocusStocks
          .map((stock) => stock.toJson())
          .toList(),
      'sectorLeaderStocks': sectorLeaderStocks
          .map((stock) => stock.toJson())
          .toList(),
      'summary': summary,
    };
  }

  factory StockSelectionResult.fromJson(Map<String, dynamic> json) {
    return StockSelectionResult(
      holdingFocusStocks:
          (json['holdingFocusStocks'] as List<dynamic>? ?? <dynamic>[])
              .whereType<Map>()
              .map(
                (entry) => RepresentativeStock.fromJson(
                  Map<String, dynamic>.from(entry),
                ),
              )
              .where((stock) => stock.code.trim().isNotEmpty)
              .toList(),
      sectorLeaderStocks:
          (json['sectorLeaderStocks'] as List<dynamic>? ?? <dynamic>[])
              .whereType<Map>()
              .map(
                (entry) => RepresentativeStock.fromJson(
                  Map<String, dynamic>.from(entry),
                ),
              )
              .where((stock) => stock.code.trim().isNotEmpty)
              .toList(),
      summary: json['summary']?.toString() ?? '',
    );
  }
}

class StockQuote {
  const StockQuote({
    required this.code,
    required this.name,
    this.currentPrice,
    this.previousClose,
    this.changePct,
    this.changeAmount,
    this.tradeAmountYuan,
    this.quoteTime,
  });

  final String code;
  final String name;
  final double? currentPrice;
  final double? previousClose;
  final double? changePct;
  final double? changeAmount;
  final double? tradeAmountYuan;
  final String? quoteTime;

  StockQuote copyWith({
    String? code,
    String? name,
    double? currentPrice,
    double? previousClose,
    double? changePct,
    double? changeAmount,
    double? tradeAmountYuan,
    String? quoteTime,
  }) {
    return StockQuote(
      code: code ?? this.code,
      name: name ?? this.name,
      currentPrice: currentPrice ?? this.currentPrice,
      previousClose: previousClose ?? this.previousClose,
      changePct: changePct ?? this.changePct,
      changeAmount: changeAmount ?? this.changeAmount,
      tradeAmountYuan: tradeAmountYuan ?? this.tradeAmountYuan,
      quoteTime: quoteTime ?? this.quoteTime,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'currentPrice': currentPrice,
      'previousClose': previousClose,
      'changePct': changePct,
      'changeAmount': changeAmount,
      'tradeAmountYuan': tradeAmountYuan,
      'quoteTime': quoteTime,
    };
  }

  factory StockQuote.fromJson(Map<String, dynamic> json) {
    final code = json['code']?.toString().trim() ?? '';
    return StockQuote(
      code: code,
      name: stockDisplayNameForCode(
        code,
        fallbackName: json['name']?.toString(),
      ),
      currentPrice: tryParseNum(json['currentPrice']),
      previousClose: tryParseNum(json['previousClose']),
      changePct: tryParseNum(json['changePct']),
      changeAmount: tryParseNum(json['changeAmount']),
      tradeAmountYuan: tryParseNum(json['tradeAmountYuan']),
      quoteTime: json['quoteTime']?.toString(),
    );
  }
}

class NewsSignal {
  const NewsSignal({
    required this.title,
    required this.source,
    required this.publishedAt,
    required this.url,
    required this.credibility,
    required this.targetCode,
    required this.targetName,
    this.summary = '',
  });

  final String title;
  final String source;
  final String publishedAt;
  final String url;
  final String credibility;
  final String targetCode;
  final String targetName;
  final String summary;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'title': title,
      'source': source,
      'publishedAt': publishedAt,
      'url': url,
      'credibility': credibility,
      'targetCode': targetCode,
      'targetName': targetName,
      'summary': summary,
    };
  }

  factory NewsSignal.fromJson(Map<String, dynamic> json) {
    return NewsSignal(
      title: json['title']?.toString() ?? '',
      source: json['source']?.toString() ?? '',
      publishedAt: json['publishedAt']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      credibility: json['credibility']?.toString() ?? '',
      targetCode: json['targetCode']?.toString() ?? '',
      targetName: json['targetName']?.toString() ?? '',
      summary: json['summary']?.toString() ?? '',
    );
  }
}

class SectorSnapshot {
  const SectorSnapshot({
    required this.code,
    required this.name,
    this.changePct,
    this.changeAmount,
    this.turnoverAmountYuan,
    this.mainNetInflowYuan,
    this.upCount,
    this.downCount,
    this.leadingStockName,
    this.leadingStockCode,
    this.leadingStockMarket,
    this.leadingStockChangePct,
    this.amplitudePct,
    this.quoteTime,
  });

  final String code;
  final String name;
  final double? changePct;
  final double? changeAmount;
  final double? turnoverAmountYuan;
  final double? mainNetInflowYuan;
  final int? upCount;
  final int? downCount;
  final String? leadingStockName;
  final String? leadingStockCode;
  final int? leadingStockMarket;
  final double? leadingStockChangePct;
  final double? amplitudePct;
  final String? quoteTime;

  String get sourceUrl {
    if (code.startsWith('BK')) {
      return 'https://data.eastmoney.com/bkzj/$code.html';
    }
    return 'https://quote.eastmoney.com/unify/r/${leadingStockMarket ?? 0}.$code';
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'changePct': changePct,
      'changeAmount': changeAmount,
      'turnoverAmountYuan': turnoverAmountYuan,
      'mainNetInflowYuan': mainNetInflowYuan,
      'upCount': upCount,
      'downCount': downCount,
      'leadingStockName': leadingStockName,
      'leadingStockCode': leadingStockCode,
      'leadingStockMarket': leadingStockMarket,
      'leadingStockChangePct': leadingStockChangePct,
      'amplitudePct': amplitudePct,
      'quoteTime': quoteTime,
      'sourceUrl': sourceUrl,
    };
  }

  factory SectorSnapshot.fromJson(Map<String, dynamic> json) {
    return SectorSnapshot(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      changePct: tryParseNum(json['changePct']),
      changeAmount: tryParseNum(json['changeAmount']),
      turnoverAmountYuan: tryParseNum(json['turnoverAmountYuan']),
      mainNetInflowYuan: tryParseNum(json['mainNetInflowYuan']),
      upCount: tryParseInt(json['upCount']),
      downCount: tryParseInt(json['downCount']),
      leadingStockName: json['leadingStockName']?.toString(),
      leadingStockCode: json['leadingStockCode']?.toString(),
      leadingStockMarket: tryParseInt(json['leadingStockMarket']),
      leadingStockChangePct: tryParseNum(json['leadingStockChangePct']),
      amplitudePct: tryParseNum(json['amplitudePct']),
      quoteTime: json['quoteTime']?.toString(),
    );
  }
}

class StockMarketCache {
  const StockMarketCache({
    required this.updatedAtIso,
    this.sectorSnapshot,
    this.quotes = const <StockQuote>[],
    this.signals = const <NewsSignal>[],
    this.holdingFocusStocks = const <RepresentativeStock>[],
    this.sectorLeaderStocks = const <RepresentativeStock>[],
    this.stockSelectionSummary = '',
  });

  final String updatedAtIso;
  final SectorSnapshot? sectorSnapshot;
  final List<StockQuote> quotes;
  final List<NewsSignal> signals;
  final List<RepresentativeStock> holdingFocusStocks;
  final List<RepresentativeStock> sectorLeaderStocks;
  final String stockSelectionSummary;

  DateTime? get updatedAt => DateTime.tryParse(updatedAtIso);

  bool get hasData =>
      sectorSnapshot != null ||
      quotes.isNotEmpty ||
      signals.isNotEmpty ||
      holdingFocusStocks.isNotEmpty ||
      sectorLeaderStocks.isNotEmpty ||
      stockSelectionSummary.trim().isNotEmpty;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'updatedAtIso': updatedAtIso,
      'sectorSnapshot': sectorSnapshot?.toJson(),
      'quotes': quotes.map((quote) => quote.toJson()).toList(),
      'signals': signals.map((signal) => signal.toJson()).toList(),
      'holdingFocusStocks': holdingFocusStocks
          .map((stock) => stock.toJson())
          .toList(),
      'sectorLeaderStocks': sectorLeaderStocks
          .map((stock) => stock.toJson())
          .toList(),
      'stockSelectionSummary': stockSelectionSummary,
    };
  }

  factory StockMarketCache.fromJson(Map<String, dynamic> json) {
    return StockMarketCache(
      updatedAtIso: json['updatedAtIso']?.toString() ?? '',
      sectorSnapshot: json['sectorSnapshot'] is Map
          ? SectorSnapshot.fromJson(
              Map<String, dynamic>.from(json['sectorSnapshot'] as Map),
            )
          : null,
      quotes: (json['quotes'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((entry) => StockQuote.fromJson(Map<String, dynamic>.from(entry)))
          .where((quote) => quote.code.trim().isNotEmpty)
          .toList(),
      signals: (json['signals'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((entry) => NewsSignal.fromJson(Map<String, dynamic>.from(entry)))
          .where((signal) => signal.title.trim().isNotEmpty)
          .toList(),
      holdingFocusStocks:
          (json['holdingFocusStocks'] as List<dynamic>? ?? <dynamic>[])
              .whereType<Map>()
              .map(
                (entry) => RepresentativeStock.fromJson(
                  Map<String, dynamic>.from(entry),
                ),
              )
              .where((stock) => stock.code.trim().isNotEmpty)
              .toList(),
      sectorLeaderStocks:
          (json['sectorLeaderStocks'] as List<dynamic>? ?? <dynamic>[])
              .whereType<Map>()
              .map(
                (entry) => RepresentativeStock.fromJson(
                  Map<String, dynamic>.from(entry),
                ),
              )
              .where((stock) => stock.code.trim().isNotEmpty)
              .toList(),
      stockSelectionSummary: json['stockSelectionSummary']?.toString() ?? '',
    );
  }

  String encode() {
    return jsonEncode(toJson());
  }

  factory StockMarketCache.decode(String value) {
    return StockMarketCache.fromJson(jsonDecode(value) as Map<String, dynamic>);
  }
}

class CorePoint {
  const CorePoint({
    required this.judgement,
    required this.event,
    required this.logic,
    required this.sourceLabel,
    this.sourceUrl = '',
  });

  final String judgement;
  final String event;
  final String logic;
  final String sourceLabel;
  final String sourceUrl;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'judgement': judgement,
      'event': event,
      'logic': logic,
      'sourceLabel': sourceLabel,
      'sourceUrl': sourceUrl,
    };
  }

  factory CorePoint.fromJson(Map<String, dynamic> json) {
    return CorePoint(
      judgement: nonEmptyOrFallback(json['judgement']?.toString()),
      event: nonEmptyOrFallback(json['event']?.toString()),
      logic: nonEmptyOrFallback(json['logic']?.toString()),
      sourceLabel: nonEmptyOrFallback(json['sourceLabel']?.toString()),
      sourceUrl: json['sourceUrl']?.toString() ?? '',
    );
  }
}

class StockMove {
  const StockMove({
    required this.code,
    required this.name,
    required this.summary,
    required this.judgement,
  });

  final String code;
  final String name;
  final String summary;
  final String judgement;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'summary': summary,
      'judgement': judgement,
    };
  }

  factory StockMove.fromJson(Map<String, dynamic> json) {
    return StockMove(
      code: json['code']?.toString() ?? '',
      name: nonEmptyOrFallback(json['name']?.toString()),
      summary: nonEmptyOrFallback(json['summary']?.toString()),
      judgement: nonEmptyOrFallback(json['judgement']?.toString()),
    );
  }
}

class CompanyProgress {
  const CompanyProgress({
    this.performanceDelivery = '暂无',
    this.productIteration = '暂无',
    this.customerValidation = '暂无',
    this.massProduction = '暂无',
  });

  final String performanceDelivery;
  final String productIteration;
  final String customerValidation;
  final String massProduction;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'performanceDelivery': performanceDelivery,
      'productIteration': productIteration,
      'customerValidation': customerValidation,
      'massProduction': massProduction,
    };
  }

  factory CompanyProgress.fromJson(Map<String, dynamic> json) {
    return CompanyProgress(
      performanceDelivery: nonEmptyOrFallback(
        json['performanceDelivery']?.toString(),
      ),
      productIteration: nonEmptyOrFallback(
        json['productIteration']?.toString(),
      ),
      customerValidation: nonEmptyOrFallback(
        json['customerValidation']?.toString(),
      ),
      massProduction: nonEmptyOrFallback(json['massProduction']?.toString()),
    );
  }
}

class FundObservation {
  const FundObservation({
    required this.code,
    required this.name,
    required this.disclosedInfo,
    required this.impact,
    required this.rationale,
    required this.basis,
  });

  final String code;
  final String name;
  final String disclosedInfo;
  final String impact;
  final String rationale;
  final String basis;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'disclosedInfo': disclosedInfo,
      'impact': impact,
      'rationale': rationale,
      'basis': basis,
    };
  }

  factory FundObservation.fromJson(Map<String, dynamic> json) {
    return FundObservation(
      code: json['code']?.toString() ?? '',
      name: nonEmptyOrFallback(json['name']?.toString()),
      disclosedInfo: nonEmptyOrFallback(json['disclosedInfo']?.toString()),
      impact: nonEmptyOrFallback(json['impact']?.toString(), '中性'),
      rationale: nonEmptyOrFallback(json['rationale']?.toString()),
      basis: nonEmptyOrFallback(json['basis']?.toString()),
    );
  }
}

const List<String> kCommunityTopicLabels = <String>[
  '净值回撤',
  '经理/公司信任',
  '补仓/定投',
  '赎回/清仓',
  '估值/持仓',
  '同类比较',
  '平台/费率/体验',
  '宏观/行业',
  '其他',
];

const List<String> kCommunityBiasLabels = <String>[
  '亏损厌恶',
  '近因偏差',
  '锚定成本',
  '羊群效应',
  '过度外推',
  '确认偏误',
  '处置效应',
  '无明显偏差',
];

class FundForumReply {
  const FundForumReply({
    required this.replyId,
    required this.postId,
    required this.textSnippet,
    required this.authorHash,
    required this.publishedAt,
    this.likeCount = 0,
  });

  final String replyId;
  final String postId;
  final String textSnippet;
  final String authorHash;
  final String publishedAt;
  final int likeCount;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'replyId': replyId,
      'postId': postId,
      'textSnippet': textSnippet,
      'authorHash': authorHash,
      'publishedAt': publishedAt,
      'likeCount': likeCount,
    };
  }

  factory FundForumReply.fromJson(Map<String, dynamic> json) {
    return FundForumReply(
      replyId: json['replyId']?.toString() ?? '',
      postId: json['postId']?.toString() ?? '',
      textSnippet: json['textSnippet']?.toString() ?? '',
      authorHash: json['authorHash']?.toString() ?? '',
      publishedAt: json['publishedAt']?.toString() ?? '',
      likeCount: intFromJson(json['likeCount']),
    );
  }
}

class FundForumPost {
  const FundForumPost({
    required this.fundCode,
    required this.postId,
    required this.title,
    required this.textSnippet,
    required this.authorHash,
    required this.publishedAt,
    required this.lastUpdatedAt,
    required this.url,
    this.readCount = 0,
    this.commentCount = 0,
    this.replies = const <FundForumReply>[],
  });

  final String fundCode;
  final String postId;
  final String title;
  final String textSnippet;
  final String authorHash;
  final String publishedAt;
  final String lastUpdatedAt;
  final int readCount;
  final int commentCount;
  final String url;
  final List<FundForumReply> replies;

  FundForumPost copyWith({
    String? fundCode,
    String? postId,
    String? title,
    String? textSnippet,
    String? authorHash,
    String? publishedAt,
    String? lastUpdatedAt,
    int? readCount,
    int? commentCount,
    String? url,
    List<FundForumReply>? replies,
  }) {
    return FundForumPost(
      fundCode: fundCode ?? this.fundCode,
      postId: postId ?? this.postId,
      title: title ?? this.title,
      textSnippet: textSnippet ?? this.textSnippet,
      authorHash: authorHash ?? this.authorHash,
      publishedAt: publishedAt ?? this.publishedAt,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      readCount: readCount ?? this.readCount,
      commentCount: commentCount ?? this.commentCount,
      url: url ?? this.url,
      replies: replies ?? this.replies,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'fundCode': fundCode,
      'postId': postId,
      'title': title,
      'textSnippet': textSnippet,
      'authorHash': authorHash,
      'publishedAt': publishedAt,
      'lastUpdatedAt': lastUpdatedAt,
      'readCount': readCount,
      'commentCount': commentCount,
      'url': url,
      'replies': replies.map((reply) => reply.toJson()).toList(),
    };
  }

  factory FundForumPost.fromJson(Map<String, dynamic> json) {
    return FundForumPost(
      fundCode: json['fundCode']?.toString() ?? '',
      postId: json['postId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      textSnippet: json['textSnippet']?.toString() ?? '',
      authorHash: json['authorHash']?.toString() ?? '',
      publishedAt: json['publishedAt']?.toString() ?? '',
      lastUpdatedAt: json['lastUpdatedAt']?.toString() ?? '',
      readCount: intFromJson(json['readCount']),
      commentCount: intFromJson(json['commentCount']),
      url: json['url']?.toString() ?? '',
      replies: (json['replies'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) =>
                FundForumReply.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
    );
  }
}

class CommunityItemLabel {
  const CommunityItemLabel({
    required this.itemId,
    required this.sentiment,
    this.topics = const <String>[],
    this.cognitiveBiases = const <String>[],
    this.holdingAnxietyScore = 0,
    this.redemptionTendencyScore = 0,
  });

  final String itemId;
  final String sentiment;
  final List<String> topics;
  final List<String> cognitiveBiases;
  final int holdingAnxietyScore;
  final int redemptionTendencyScore;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'itemId': itemId,
      'sentiment': sentiment,
      'topics': topics,
      'cognitiveBiases': cognitiveBiases,
      'holdingAnxietyScore': holdingAnxietyScore,
      'redemptionTendencyScore': redemptionTendencyScore,
    };
  }

  factory CommunityItemLabel.fromJson(Map<String, dynamic> json) {
    return CommunityItemLabel(
      itemId: json['itemId']?.toString() ?? '',
      sentiment: nonEmptyOrFallback(json['sentiment']?.toString(), '中性'),
      topics: stringListFromJson(json['topics']),
      cognitiveBiases: stringListFromJson(json['cognitiveBiases']),
      holdingAnxietyScore: scoreFromJson(json['holdingAnxietyScore']),
      redemptionTendencyScore: scoreFromJson(json['redemptionTendencyScore']),
    );
  }
}

class CommunityHighlight {
  const CommunityHighlight({
    required this.text,
    required this.url,
    this.sentiment = '中性',
    this.heatScore = 0,
  });

  final String text;
  final String url;
  final String sentiment;
  final int heatScore;

  bool get hasData => text.trim().isNotEmpty && url.trim().isNotEmpty;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'text': text,
      'url': url,
      'sentiment': sentiment,
      'heatScore': heatScore,
    };
  }

  factory CommunityHighlight.fromJson(Map<String, dynamic> json) {
    return CommunityHighlight(
      text: json['text']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      sentiment: nonEmptyOrFallback(json['sentiment']?.toString(), '中性'),
      heatScore: intFromJson(json['heatScore']),
    );
  }
}

class FundCommunityInsight {
  const FundCommunityInsight({
    required this.fundCode,
    required this.fundName,
    this.postCount = 0,
    this.replyCount = 0,
    this.readCount = 0,
    this.overallSentiment = '中性',
    this.topTopics = const <String>[],
    this.topCognitiveBiases = const <String>[],
    this.holdingAnxietyScore = 0,
    this.redemptionTendencyScore = 0,
    this.positivePercentage = 0,
    this.negativePercentage = 0,
    this.positiveHighlight = const CommunityHighlight(text: '', url: ''),
    this.negativeHighlight = const CommunityHighlight(text: '', url: ''),
    this.summary = '暂无',
    this.representativeSamples = const <String>[],
  });

  final String fundCode;
  final String fundName;
  final int postCount;
  final int replyCount;
  final int readCount;
  final String overallSentiment;
  final List<String> topTopics;
  final List<String> topCognitiveBiases;
  final int holdingAnxietyScore;
  final int redemptionTendencyScore;
  final int positivePercentage;
  final int negativePercentage;
  final CommunityHighlight positiveHighlight;
  final CommunityHighlight negativeHighlight;
  final String summary;
  final List<String> representativeSamples;

  bool get hasData => postCount > 0 || replyCount > 0;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'fundCode': fundCode,
      'fundName': fundName,
      'postCount': postCount,
      'replyCount': replyCount,
      'readCount': readCount,
      'overallSentiment': overallSentiment,
      'topTopics': topTopics,
      'topCognitiveBiases': topCognitiveBiases,
      'holdingAnxietyScore': holdingAnxietyScore,
      'redemptionTendencyScore': redemptionTendencyScore,
      'positivePercentage': positivePercentage,
      'negativePercentage': negativePercentage,
      'positiveHighlight': positiveHighlight.toJson(),
      'negativeHighlight': negativeHighlight.toJson(),
      'summary': summary,
      'representativeSamples': representativeSamples,
    };
  }

  factory FundCommunityInsight.fromJson(Map<String, dynamic> json) {
    return FundCommunityInsight(
      fundCode: json['fundCode']?.toString() ?? '',
      fundName: json['fundName']?.toString() ?? '',
      postCount: intFromJson(json['postCount']),
      replyCount: intFromJson(json['replyCount']),
      readCount: intFromJson(json['readCount']),
      overallSentiment: nonEmptyOrFallback(
        json['overallSentiment']?.toString(),
        '中性',
      ),
      topTopics: stringListFromJson(json['topTopics']),
      topCognitiveBiases: stringListFromJson(json['topCognitiveBiases']),
      holdingAnxietyScore: scoreFromJson(json['holdingAnxietyScore']),
      redemptionTendencyScore: scoreFromJson(json['redemptionTendencyScore']),
      positivePercentage: scoreFromJson(json['positivePercentage']),
      negativePercentage: scoreFromJson(json['negativePercentage']),
      positiveHighlight: json['positiveHighlight'] is Map
          ? CommunityHighlight.fromJson(
              Map<String, dynamic>.from(json['positiveHighlight'] as Map),
            )
          : const CommunityHighlight(text: '', url: ''),
      negativeHighlight: json['negativeHighlight'] is Map
          ? CommunityHighlight.fromJson(
              Map<String, dynamic>.from(json['negativeHighlight'] as Map),
            )
          : const CommunityHighlight(text: '', url: ''),
      summary: nonEmptyOrFallback(json['summary']?.toString()),
      representativeSamples: stringListFromJson(json['representativeSamples']),
    );
  }
}

enum CommunityAnalysisStatusKind {
  skipped,
  unavailable,
  noSamples,
  ruleBased,
  aiEnhanced,
  fallback,
  failed,
}

String communityAnalysisStatusKindId(CommunityAnalysisStatusKind kind) {
  switch (kind) {
    case CommunityAnalysisStatusKind.skipped:
      return 'skipped';
    case CommunityAnalysisStatusKind.unavailable:
      return 'unavailable';
    case CommunityAnalysisStatusKind.noSamples:
      return 'noSamples';
    case CommunityAnalysisStatusKind.ruleBased:
      return 'ruleBased';
    case CommunityAnalysisStatusKind.aiEnhanced:
      return 'aiEnhanced';
    case CommunityAnalysisStatusKind.fallback:
      return 'fallback';
    case CommunityAnalysisStatusKind.failed:
      return 'failed';
  }
}

CommunityAnalysisStatusKind communityAnalysisStatusKindFromId(String? value) {
  switch (value) {
    case 'unavailable':
      return CommunityAnalysisStatusKind.unavailable;
    case 'noSamples':
      return CommunityAnalysisStatusKind.noSamples;
    case 'ruleBased':
      return CommunityAnalysisStatusKind.ruleBased;
    case 'aiEnhanced':
      return CommunityAnalysisStatusKind.aiEnhanced;
    case 'fallback':
      return CommunityAnalysisStatusKind.fallback;
    case 'failed':
      return CommunityAnalysisStatusKind.failed;
    case 'skipped':
    default:
      return CommunityAnalysisStatusKind.skipped;
  }
}

String communityAnalysisStatusLabel(CommunityAnalysisStatusKind kind) {
  switch (kind) {
    case CommunityAnalysisStatusKind.skipped:
      return '未触发';
    case CommunityAnalysisStatusKind.unavailable:
      return '不可用';
    case CommunityAnalysisStatusKind.noSamples:
      return '无有效样本';
    case CommunityAnalysisStatusKind.ruleBased:
      return '规则分析完成';
    case CommunityAnalysisStatusKind.aiEnhanced:
      return 'AI 打标完成';
    case CommunityAnalysisStatusKind.fallback:
      return '规则兜底';
    case CommunityAnalysisStatusKind.failed:
      return '分析失败';
  }
}

class CommunityAnalysisStatus {
  const CommunityAnalysisStatus({
    this.kind = CommunityAnalysisStatusKind.skipped,
    this.message = '社区情绪未触发。',
    this.fundCount = 0,
    this.postCount = 0,
    this.replyCount = 0,
  });

  final CommunityAnalysisStatusKind kind;
  final String message;
  final int fundCount;
  final int postCount;
  final int replyCount;

  bool get hasSamples => postCount > 0 || replyCount > 0;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'kind': communityAnalysisStatusKindId(kind),
      'message': message,
      'fundCount': fundCount,
      'postCount': postCount,
      'replyCount': replyCount,
    };
  }

  factory CommunityAnalysisStatus.fromJson(Map<String, dynamic> json) {
    return CommunityAnalysisStatus(
      kind: communityAnalysisStatusKindFromId(json['kind']?.toString()),
      message: nonEmptyOrFallback(json['message']?.toString(), '社区情绪未触发。'),
      fundCount: intFromJson(json['fundCount']),
      postCount: intFromJson(json['postCount']),
      replyCount: intFromJson(json['replyCount']),
    );
  }
}

enum AiAnalysisPhase {
  idle,
  collectingData,
  preparingPrompt,
  waitingForModel,
  webSearching,
  reasoning,
  streamingAnswer,
  finalizing,
  completed,
  failed,
}

class AiAnalysisProgress {
  const AiAnalysisProgress({
    required this.phase,
    required this.progress,
    required this.title,
    required this.detail,
    this.elapsedSeconds = 0,
  });

  const AiAnalysisProgress.idle()
    : phase = AiAnalysisPhase.idle,
      progress = 0,
      title = '未开始',
      detail = '',
      elapsedSeconds = 0;

  final AiAnalysisPhase phase;
  final double progress;
  final String title;
  final String detail;
  final int elapsedSeconds;

  bool get isActive =>
      phase != AiAnalysisPhase.idle &&
      phase != AiAnalysisPhase.completed &&
      phase != AiAnalysisPhase.failed;

  AiAnalysisProgress copyWith({
    AiAnalysisPhase? phase,
    double? progress,
    String? title,
    String? detail,
    int? elapsedSeconds,
  }) {
    return AiAnalysisProgress(
      phase: phase ?? this.phase,
      progress: progress ?? this.progress,
      title: title ?? this.title,
      detail: detail ?? this.detail,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
    );
  }
}

class CommunityLabelingResult {
  const CommunityLabelingResult({
    required this.insights,
    this.itemLabels = const <CommunityItemLabel>[],
  });

  final List<FundCommunityInsight> insights;
  final List<CommunityItemLabel> itemLabels;
}

class InvestmentOutlook {
  const InvestmentOutlook({
    this.shortTerm = '暂无',
    this.midTerm = '暂无',
    this.risks = '暂无',
  });

  final String shortTerm;
  final String midTerm;
  final String risks;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'shortTerm': shortTerm,
      'midTerm': midTerm,
      'risks': risks,
    };
  }

  factory InvestmentOutlook.fromJson(Map<String, dynamic> json) {
    return InvestmentOutlook(
      shortTerm: nonEmptyOrFallback(json['shortTerm']?.toString()),
      midTerm: nonEmptyOrFallback(json['midTerm']?.toString()),
      risks: nonEmptyOrFallback(json['risks']?.toString()),
    );
  }
}

class ActionDecision {
  const ActionDecision({
    this.sentiment,
    this.suggestedAction = '',
    this.positionBias = '',
    this.triggerCondition = '',
    this.evidenceChain = '',
    this.maxRisk = '',
  });

  final BriefSentiment? sentiment;
  final String suggestedAction;
  final String positionBias;
  final String triggerCondition;
  final String evidenceChain;
  final String maxRisk;

  bool get isEmpty =>
      sentiment == null &&
      suggestedAction.trim().isEmpty &&
      positionBias.trim().isEmpty &&
      triggerCondition.trim().isEmpty &&
      evidenceChain.trim().isEmpty &&
      maxRisk.trim().isEmpty;

  ActionDecision copyWith({
    BriefSentiment? sentiment,
    String? suggestedAction,
    String? positionBias,
    String? triggerCondition,
    String? evidenceChain,
    String? maxRisk,
  }) {
    return ActionDecision(
      sentiment: sentiment ?? this.sentiment,
      suggestedAction: suggestedAction ?? this.suggestedAction,
      positionBias: positionBias ?? this.positionBias,
      triggerCondition: triggerCondition ?? this.triggerCondition,
      evidenceChain: evidenceChain ?? this.evidenceChain,
      maxRisk: maxRisk ?? this.maxRisk,
    );
  }

  ActionDecision mergeFallback(ActionDecision fallback) {
    return ActionDecision(
      sentiment: sentiment ?? fallback.sentiment,
      suggestedAction: nonEmptyOrFallback(
        suggestedAction,
        fallback.suggestedAction,
      ),
      positionBias: nonEmptyOrFallback(positionBias, fallback.positionBias),
      triggerCondition: nonEmptyOrFallback(
        triggerCondition,
        fallback.triggerCondition,
      ),
      evidenceChain: nonEmptyOrFallback(evidenceChain, fallback.evidenceChain),
      maxRisk: nonEmptyOrFallback(maxRisk, fallback.maxRisk),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'sentiment': sentiment == null ? null : briefSentimentLabel(sentiment!),
      'suggestedAction': suggestedAction,
      'positionBias': positionBias,
      'triggerCondition': triggerCondition,
      'evidenceChain': evidenceChain,
      'maxRisk': maxRisk,
    };
  }

  factory ActionDecision.fromJson(Map<String, dynamic> json) {
    return ActionDecision(
      sentiment: _nullableBriefSentimentFromLabel(
        json['sentiment']?.toString(),
      ),
      suggestedAction: json['suggestedAction']?.toString() ?? '',
      positionBias: json['positionBias']?.toString() ?? '',
      triggerCondition: json['triggerCondition']?.toString() ?? '',
      evidenceChain: json['evidenceChain']?.toString() ?? '',
      maxRisk: json['maxRisk']?.toString() ?? '',
    );
  }

  factory ActionDecision.fromBrief({
    required BriefSentiment sentiment,
    required String coreReason,
    required String maxRisk,
  }) {
    final action = switch (sentiment) {
      BriefSentiment.bullish => '可小幅进攻，等待触发条件确认后再加大动作。',
      BriefSentiment.neutral => '以观察为主，暂不因为单日波动主动追涨杀跌。',
      BriefSentiment.cautious => '降低进攻性，优先控制回撤和验证负反馈是否扩大。',
    };
    final position = switch (sentiment) {
      BriefSentiment.bullish => '仓位倾向：轻度提高或维持偏进攻。',
      BriefSentiment.neutral => '仓位倾向：维持现有仓位，等待新证据。',
      BriefSentiment.cautious => '仓位倾向：偏防守，避免继续加码高波动方向。',
    };
    final trigger = switch (sentiment) {
      BriefSentiment.bullish => '若代表股继续放量走强且公告/新闻证据延续，可确认偏多。',
      BriefSentiment.neutral => '若持仓代表股与今日板块龙头重新共振，再考虑提高动作级别。',
      BriefSentiment.cautious => '若资金流出扩大或重仓代表股继续承压，应继续降低进攻性。',
    };
    return ActionDecision(
      sentiment: sentiment,
      suggestedAction: action,
      positionBias: position,
      triggerCondition: trigger,
      evidenceChain: coreReason,
      maxRisk: maxRisk,
    );
  }
}

class StructuredBriefAnalysis {
  const StructuredBriefAnalysis({
    this.majorUpdate,
    this.corePoints,
    this.marketOverview,
    this.stockMoves,
    this.companyProgress,
    this.policyIndustry,
    this.fundObservations,
    this.outlook,
    this.sentiment,
    this.coreReason,
    this.maxRisk,
    this.actionDecision,
    this.markdown = '',
  });

  final String? majorUpdate;
  final List<CorePoint>? corePoints;
  final String? marketOverview;
  final List<StockMove>? stockMoves;
  final CompanyProgress? companyProgress;
  final String? policyIndustry;
  final List<FundObservation>? fundObservations;
  final InvestmentOutlook? outlook;
  final BriefSentiment? sentiment;
  final String? coreReason;
  final String? maxRisk;
  final ActionDecision? actionDecision;
  final String markdown;

  bool get hasStructuredContent =>
      majorUpdate != null ||
      corePoints != null ||
      marketOverview != null ||
      stockMoves != null ||
      companyProgress != null ||
      policyIndustry != null ||
      fundObservations != null ||
      outlook != null ||
      sentiment != null ||
      coreReason != null ||
      maxRisk != null ||
      actionDecision != null;

  CpoBrief mergeInto(CpoBrief baseBrief, {required String originalText}) {
    final nextSentiment = sentiment ?? baseBrief.sentiment;
    final nextCoreReason = nonEmptyOrFallback(coreReason, baseBrief.coreReason);
    final nextMaxRisk = nonEmptyOrFallback(maxRisk, baseBrief.maxRisk);
    final fallbackDecision = ActionDecision.fromBrief(
      sentiment: nextSentiment,
      coreReason: nextCoreReason,
      maxRisk: nextMaxRisk,
    );
    final nextDecision = (actionDecision ?? const ActionDecision())
        .mergeFallback(fallbackDecision);
    final displayMarkdown = markdown.trim().isNotEmpty
        ? markdown.trim()
        : _structuredBriefMarkdown(this, baseBrief, originalText);
    return baseBrief.copyWith(
      majorUpdate: majorUpdate ?? baseBrief.majorUpdate,
      corePoints: corePoints ?? baseBrief.corePoints,
      marketOverview: marketOverview ?? baseBrief.marketOverview,
      stockMoves: stockMoves ?? baseBrief.stockMoves,
      companyProgress: companyProgress ?? baseBrief.companyProgress,
      policyIndustry: policyIndustry ?? baseBrief.policyIndustry,
      fundObservations: fundObservations ?? baseBrief.fundObservations,
      outlook: outlook ?? baseBrief.outlook,
      sentiment: nextSentiment,
      coreReason: nextCoreReason,
      maxRisk: nextMaxRisk,
      actionDecision: nextDecision,
      aiAnalysisMarkdown: displayMarkdown,
    );
  }

  factory StructuredBriefAnalysis.fromJson(Map<String, dynamic> json) {
    final source = json['brief'] is Map
        ? Map<String, dynamic>.from(json['brief'] as Map)
        : json;
    final actionJson =
        source['actionDecision'] ?? source['action'] ?? source['decision'];
    return StructuredBriefAnalysis(
      majorUpdate: _stringOrNull(source['majorUpdate']),
      corePoints: _corePointsFromJsonValue(source['corePoints']),
      marketOverview: _stringOrNull(
        source['marketOverview'] ?? source['market'],
      ),
      stockMoves: _stockMovesFromJsonValue(source['stockMoves']),
      companyProgress: source['companyProgress'] is Map
          ? CompanyProgress.fromJson(
              Map<String, dynamic>.from(source['companyProgress'] as Map),
            )
          : null,
      policyIndustry: _stringOrNull(source['policyIndustry']),
      fundObservations: _fundObservationsFromJsonValue(
        source['fundObservations'],
      ),
      outlook: source['outlook'] is Map
          ? InvestmentOutlook.fromJson(
              Map<String, dynamic>.from(source['outlook'] as Map),
            )
          : null,
      sentiment: _nullableBriefSentimentFromLabel(
        source['sentiment']?.toString() ??
            source['tradingConclusion']?.toString(),
      ),
      coreReason: _stringOrNull(source['coreReason']),
      maxRisk: _stringOrNull(source['maxRisk']),
      actionDecision: actionJson is Map
          ? ActionDecision.fromJson(Map<String, dynamic>.from(actionJson))
          : null,
      markdown:
          _stringOrNull(source['markdown'] ?? source['aiAnalysisMarkdown']) ??
          '',
    );
  }

  static StructuredBriefAnalysis? tryParse(String rawText) {
    final jsonText = _extractJsonObjectText(rawText);
    if (jsonText == null) {
      return null;
    }
    try {
      final decoded = jsonDecode(jsonText);
      if (decoded is! Map) {
        return null;
      }
      final analysis = StructuredBriefAnalysis.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      return analysis.hasStructuredContent ||
              analysis.markdown.trim().isNotEmpty
          ? analysis
          : null;
    } catch (_) {
      return null;
    }
  }
}

String? _stringOrNull(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

List<CorePoint>? _corePointsFromJsonValue(dynamic value) {
  final points = (value as List<dynamic>? ?? const <dynamic>[])
      .whereType<Map>()
      .map((entry) => CorePoint.fromJson(Map<String, dynamic>.from(entry)))
      .toList();
  return points.isEmpty ? null : points;
}

List<StockMove>? _stockMovesFromJsonValue(dynamic value) {
  final moves = (value as List<dynamic>? ?? const <dynamic>[])
      .whereType<Map>()
      .map((entry) => StockMove.fromJson(Map<String, dynamic>.from(entry)))
      .toList();
  return moves.isEmpty ? null : moves;
}

List<FundObservation>? _fundObservationsFromJsonValue(dynamic value) {
  final observations = (value as List<dynamic>? ?? const <dynamic>[])
      .whereType<Map>()
      .map(
        (entry) => FundObservation.fromJson(Map<String, dynamic>.from(entry)),
      )
      .toList();
  return observations.isEmpty ? null : observations;
}

String? _extractJsonObjectText(String rawText) {
  final trimmed = rawText.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  final fenced = RegExp(
    r'```(?:json)?\s*([\s\S]*?)\s*```',
    caseSensitive: false,
  ).firstMatch(trimmed);
  final source = fenced?.group(1)?.trim() ?? trimmed;
  final start = source.indexOf('{');
  if (start < 0) {
    return null;
  }
  var depth = 0;
  var inString = false;
  var escaped = false;
  for (var index = start; index < source.length; index += 1) {
    final unit = source.codeUnitAt(index);
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (unit == 0x5C) {
        escaped = true;
      } else if (unit == 0x22) {
        inString = false;
      }
      continue;
    }
    if (unit == 0x22) {
      inString = true;
      continue;
    }
    if (unit == 0x7B) {
      depth += 1;
    } else if (unit == 0x7D) {
      depth -= 1;
      if (depth == 0) {
        return source.substring(start, index + 1);
      }
    }
  }
  return null;
}

String _structuredBriefMarkdown(
  StructuredBriefAnalysis analysis,
  CpoBrief baseBrief,
  String originalText,
) {
  if (originalText.trim().startsWith('##')) {
    return originalText.trim();
  }
  final corePoints = analysis.corePoints ?? baseBrief.corePoints;
  final stockMoves = analysis.stockMoves ?? baseBrief.stockMoves;
  final company = analysis.companyProgress ?? baseBrief.companyProgress;
  final observations = analysis.fundObservations ?? baseBrief.fundObservations;
  final outlook = analysis.outlook ?? baseBrief.outlook;
  final decision =
      (analysis.actionDecision ?? baseBrief.effectiveActionDecision)
          .mergeFallback(
            ActionDecision.fromBrief(
              sentiment: analysis.sentiment ?? baseBrief.sentiment,
              coreReason: analysis.coreReason ?? baseBrief.coreReason,
              maxRisk: analysis.maxRisk ?? baseBrief.maxRisk,
            ),
          );
  return '''
## 【重大更新】
${analysis.majorUpdate ?? baseBrief.majorUpdate}

## 【核心要点】
${corePoints.map((point) => '- **${point.judgement}** ${point.event} ${point.logic} ${point.sourceLabel}'.trim()).join('\n')}

## 【市场行情与个股】
${analysis.marketOverview ?? baseBrief.marketOverview}
${stockMoves.map((item) => '- ${item.name}：${item.summary} ${item.judgement}'.trim()).join('\n')}

## 【公司与技术进展】
业绩兑现：${company.performanceDelivery}
产品迭代：${company.productIteration}
客户验证：${company.customerValidation}
量产突破：${company.massProduction}

## 【政策与行业动态】
${analysis.policyIndustry ?? baseBrief.policyIndustry}

## 【重点基金观察】
${observations.map((item) => '### ${item.code} ${item.name}\n1. 已披露信息：${item.disclosedInfo}\n2. 影响判断：${item.impact}，${item.rationale}\n3. 标注依据来源：${item.basis}').join('\n\n')}

## 【投资观察与风险提示】
短期催化：${outlook.shortTerm}
中期逻辑：${outlook.midTerm}
当前主要风险：${outlook.risks}

## 【交易结论】
交易结论：${briefSentimentLabel(decision.sentiment ?? baseBrief.sentiment)}
核心理由：${analysis.coreReason ?? baseBrief.coreReason}
最大风险：${analysis.maxRisk ?? baseBrief.maxRisk}
建议动作：${decision.suggestedAction}
仓位倾向：${decision.positionBias}
触发条件：${decision.triggerCondition}
证据链：${decision.evidenceChain}
'''
      .trim();
}

BriefSentiment? _nullableBriefSentimentFromLabel(String? value) {
  if (value == null || value.trim().isEmpty) {
    return null;
  }
  switch (value.trim()) {
    case '偏多':
      return BriefSentiment.bullish;
    case '偏谨慎':
      return BriefSentiment.cautious;
    case '中性':
      return BriefSentiment.neutral;
    default:
      return null;
  }
}

class CpoBrief {
  const CpoBrief({
    required this.engine,
    required this.generatedAtIso,
    required this.majorUpdate,
    required this.corePoints,
    required this.marketOverview,
    required this.stockMoves,
    required this.companyProgress,
    required this.policyIndustry,
    required this.fundObservations,
    required this.outlook,
    required this.sentiment,
    required this.coreReason,
    required this.maxRisk,
    this.communityInsights = const <FundCommunityInsight>[],
    this.communityStatus = const CommunityAnalysisStatus(),
    this.actionDecision = const ActionDecision(),
    this.aiAnalysisMarkdown = '',
    this.dataQuality = DataQuality.complete,
    this.sourceStatuses = const <SourceStatus>[],
    this.dataWarnings = const <DataWarning>[],
  });

  final String engine;
  final String generatedAtIso;
  final String majorUpdate;
  final List<CorePoint> corePoints;
  final String marketOverview;
  final List<StockMove> stockMoves;
  final CompanyProgress companyProgress;
  final String policyIndustry;
  final List<FundObservation> fundObservations;
  final InvestmentOutlook outlook;
  final BriefSentiment sentiment;
  final String coreReason;
  final String maxRisk;
  final List<FundCommunityInsight> communityInsights;
  final CommunityAnalysisStatus communityStatus;
  final ActionDecision actionDecision;
  final String aiAnalysisMarkdown;
  final DataQuality dataQuality;
  final List<SourceStatus> sourceStatuses;
  final List<DataWarning> dataWarnings;

  DateTime get generatedAt =>
      DateTime.tryParse(generatedAtIso) ?? DateTime.now();

  ActionDecision get effectiveActionDecision {
    final fallback = ActionDecision.fromBrief(
      sentiment: sentiment,
      coreReason: coreReason,
      maxRisk: maxRisk,
    );
    if (actionDecision.isEmpty) {
      return fallback;
    }
    return actionDecision.mergeFallback(fallback);
  }

  CpoBrief copyWith({
    String? engine,
    String? generatedAtIso,
    String? majorUpdate,
    List<CorePoint>? corePoints,
    String? marketOverview,
    List<StockMove>? stockMoves,
    CompanyProgress? companyProgress,
    String? policyIndustry,
    List<FundObservation>? fundObservations,
    InvestmentOutlook? outlook,
    BriefSentiment? sentiment,
    String? coreReason,
    String? maxRisk,
    List<FundCommunityInsight>? communityInsights,
    CommunityAnalysisStatus? communityStatus,
    ActionDecision? actionDecision,
    String? aiAnalysisMarkdown,
    DataQuality? dataQuality,
    List<SourceStatus>? sourceStatuses,
    List<DataWarning>? dataWarnings,
  }) {
    return CpoBrief(
      engine: engine ?? this.engine,
      generatedAtIso: generatedAtIso ?? this.generatedAtIso,
      majorUpdate: majorUpdate ?? this.majorUpdate,
      corePoints: corePoints ?? this.corePoints,
      marketOverview: marketOverview ?? this.marketOverview,
      stockMoves: stockMoves ?? this.stockMoves,
      companyProgress: companyProgress ?? this.companyProgress,
      policyIndustry: policyIndustry ?? this.policyIndustry,
      fundObservations: fundObservations ?? this.fundObservations,
      outlook: outlook ?? this.outlook,
      sentiment: sentiment ?? this.sentiment,
      coreReason: coreReason ?? this.coreReason,
      maxRisk: maxRisk ?? this.maxRisk,
      communityInsights: communityInsights ?? this.communityInsights,
      communityStatus: communityStatus ?? this.communityStatus,
      actionDecision: actionDecision ?? this.actionDecision,
      aiAnalysisMarkdown: aiAnalysisMarkdown ?? this.aiAnalysisMarkdown,
      dataQuality: dataQuality ?? this.dataQuality,
      sourceStatuses: sourceStatuses ?? this.sourceStatuses,
      dataWarnings: dataWarnings ?? this.dataWarnings,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'engine': engine,
      'generatedAtIso': generatedAtIso,
      'majorUpdate': majorUpdate,
      'corePoints': corePoints.map((point) => point.toJson()).toList(),
      'marketOverview': marketOverview,
      'stockMoves': stockMoves.map((item) => item.toJson()).toList(),
      'companyProgress': companyProgress.toJson(),
      'policyIndustry': policyIndustry,
      'fundObservations': fundObservations
          .map((item) => item.toJson())
          .toList(),
      'outlook': outlook.toJson(),
      'sentiment': briefSentimentLabel(sentiment),
      'coreReason': coreReason,
      'maxRisk': maxRisk,
      'communityInsights': communityInsights
          .map((insight) => insight.toJson())
          .toList(),
      'communityStatus': communityStatus.toJson(),
      'actionDecision': effectiveActionDecision.toJson(),
      'aiAnalysisMarkdown': aiAnalysisMarkdown,
      'dataQuality': dataQualityId(dataQuality),
      'sourceStatuses': sourceStatuses
          .map((status) => status.toJson())
          .toList(),
      'dataWarnings': dataWarnings.map((warning) => warning.toJson()).toList(),
    };
  }

  factory CpoBrief.fromJson(Map<String, dynamic> json) {
    return CpoBrief(
      engine: json['engine']?.toString() ?? '',
      generatedAtIso:
          json['generatedAtIso']?.toString() ??
          DateTime.now().toIso8601String(),
      majorUpdate: nonEmptyOrFallback(json['majorUpdate']?.toString()),
      corePoints: (json['corePoints'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((entry) => CorePoint.fromJson(Map<String, dynamic>.from(entry)))
          .toList(),
      marketOverview: nonEmptyOrFallback(json['marketOverview']?.toString()),
      stockMoves: (json['stockMoves'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((entry) => StockMove.fromJson(Map<String, dynamic>.from(entry)))
          .toList(),
      companyProgress: CompanyProgress.fromJson(
        (json['companyProgress'] as Map<String, dynamic>?) ??
            <String, dynamic>{},
      ),
      policyIndustry: nonEmptyOrFallback(json['policyIndustry']?.toString()),
      fundObservations:
          (json['fundObservations'] as List<dynamic>? ?? <dynamic>[])
              .whereType<Map>()
              .map(
                (entry) =>
                    FundObservation.fromJson(Map<String, dynamic>.from(entry)),
              )
              .toList(),
      outlook: InvestmentOutlook.fromJson(
        (json['outlook'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
      sentiment: briefSentimentFromLabel(json['sentiment']?.toString()),
      coreReason: nonEmptyOrFallback(json['coreReason']?.toString()),
      maxRisk: nonEmptyOrFallback(json['maxRisk']?.toString()),
      communityInsights:
          (json['communityInsights'] as List<dynamic>? ?? <dynamic>[])
              .whereType<Map>()
              .map(
                (entry) => FundCommunityInsight.fromJson(
                  Map<String, dynamic>.from(entry),
                ),
              )
              .toList(),
      communityStatus: json['communityStatus'] is Map
          ? CommunityAnalysisStatus.fromJson(
              Map<String, dynamic>.from(json['communityStatus'] as Map),
            )
          : const CommunityAnalysisStatus(),
      actionDecision: json['actionDecision'] is Map
          ? ActionDecision.fromJson(
              Map<String, dynamic>.from(json['actionDecision'] as Map),
            )
          : const ActionDecision(),
      aiAnalysisMarkdown: json['aiAnalysisMarkdown']?.toString() ?? '',
      dataQuality: json.containsKey('dataQuality')
          ? dataQualityFromId(json['dataQuality']?.toString())
          : DataQuality.complete,
      sourceStatuses: (json['sourceStatuses'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) => SourceStatus.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
      dataWarnings: (json['dataWarnings'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) => DataWarning.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
    );
  }

  String encode() {
    return jsonEncode(toJson());
  }

  factory CpoBrief.decode(String value) {
    return CpoBrief.fromJson(jsonDecode(value) as Map<String, dynamic>);
  }
}

typedef InvestmentBrief = CpoBrief;

class BriefBundle {
  const BriefBundle({
    required this.brief,
    required this.quotes,
    required this.signals,
    required this.fundSnapshots,
    this.sectorSnapshot,
    this.holdingFocusStocks = const <RepresentativeStock>[],
    this.sectorLeaderStocks = const <RepresentativeStock>[],
    this.stockSelectionSummary = '',
    this.communityInsights = const <FundCommunityInsight>[],
    this.communityStatus = const CommunityAnalysisStatus(),
    this.warnings = const <String>[],
    this.dataQuality = DataQuality.complete,
    this.sourceStatuses = const <SourceStatus>[],
    this.dataWarnings = const <DataWarning>[],
  });

  final InvestmentBrief brief;
  final List<StockQuote> quotes;
  final List<NewsSignal> signals;
  final Map<String, FundSnapshot> fundSnapshots;
  final SectorSnapshot? sectorSnapshot;
  final List<RepresentativeStock> holdingFocusStocks;
  final List<RepresentativeStock> sectorLeaderStocks;
  final String stockSelectionSummary;
  final List<FundCommunityInsight> communityInsights;
  final CommunityAnalysisStatus communityStatus;
  final List<String> warnings;
  final DataQuality dataQuality;
  final List<SourceStatus> sourceStatuses;
  final List<DataWarning> dataWarnings;
}

class BriefChatMessage {
  const BriefChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAtIso,
  });

  final String id;
  final String role;
  final String content;
  final String createdAtIso;

  bool get isUser => role == 'user';
  bool get isAssistant => role == 'assistant';

  DateTime get createdAt => DateTime.tryParse(createdAtIso) ?? DateTime.now();

  BriefChatMessage copyWith({
    String? id,
    String? role,
    String? content,
    String? createdAtIso,
  }) {
    return BriefChatMessage(
      id: id ?? this.id,
      role: role ?? this.role,
      content: content ?? this.content,
      createdAtIso: createdAtIso ?? this.createdAtIso,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'role': role,
      'content': content,
      'createdAtIso': createdAtIso,
    };
  }

  factory BriefChatMessage.fromJson(Map<String, dynamic> json) {
    final role = json['role']?.toString() == 'assistant' ? 'assistant' : 'user';
    return BriefChatMessage(
      id: json['id']?.toString() ?? '',
      role: role,
      content: json['content']?.toString() ?? '',
      createdAtIso:
          json['createdAtIso']?.toString() ?? DateTime.now().toIso8601String(),
    );
  }
}

class BriefChatSession {
  const BriefChatSession({
    this.id = '',
    required this.sector,
    this.briefGeneratedAtIso = '',
    this.briefAiMarkdown = '',
    this.messages = const <BriefChatMessage>[],
    this.updatedAtIso = '',
  });

  final String id;
  final InvestmentSector sector;
  final String briefGeneratedAtIso;
  final String briefAiMarkdown;
  final List<BriefChatMessage> messages;
  final String updatedAtIso;

  DateTime get briefGeneratedAt =>
      DateTime.tryParse(briefGeneratedAtIso) ?? DateTime.now();

  DateTime get updatedAt => DateTime.tryParse(updatedAtIso) ?? briefGeneratedAt;

  bool get hasAiMarkdown => briefAiMarkdown.trim().isNotEmpty;

  bool get hasMessages => messages.isNotEmpty;

  BriefChatSession copyWith({
    String? id,
    InvestmentSector? sector,
    String? briefGeneratedAtIso,
    String? briefAiMarkdown,
    List<BriefChatMessage>? messages,
    String? updatedAtIso,
  }) {
    return BriefChatSession(
      id: id ?? this.id,
      sector: sector ?? this.sector,
      briefGeneratedAtIso: briefGeneratedAtIso ?? this.briefGeneratedAtIso,
      briefAiMarkdown: briefAiMarkdown ?? this.briefAiMarkdown,
      messages: messages ?? this.messages,
      updatedAtIso: updatedAtIso ?? this.updatedAtIso,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'sector': investmentSectorId(sector),
      'briefGeneratedAtIso': briefGeneratedAtIso,
      'briefAiMarkdown': briefAiMarkdown,
      'messages': messages.map((message) => message.toJson()).toList(),
      'updatedAtIso': updatedAtIso,
    };
  }

  factory BriefChatSession.fromJson(Map<String, dynamic> json) {
    final sector = investmentSectorFromId(json['sector']?.toString());
    final generatedAt =
        json['briefGeneratedAtIso']?.toString() ??
        DateTime.now().toIso8601String();
    final id = json['id']?.toString() ?? 'brief_$generatedAt';
    return BriefChatSession(
      id: id,
      sector: sector,
      briefGeneratedAtIso: generatedAt,
      briefAiMarkdown: json['briefAiMarkdown']?.toString() ?? '',
      messages: (json['messages'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) =>
                BriefChatMessage.fromJson(Map<String, dynamic>.from(entry)),
          )
          .where((message) => message.id.trim().isNotEmpty)
          .toList(),
      updatedAtIso: json['updatedAtIso']?.toString() ?? generatedAt,
    );
  }
}

class BriefContext {
  const BriefContext({
    required this.generatedAt,
    required this.priorityFunds,
    required this.regularFunds,
    required this.quotes,
    required this.signals,
    this.sectorConfig = kCpoSectorConfig,
    this.representativeStocks = const <RepresentativeStock>[],
    this.holdingFocusStocks = const <RepresentativeStock>[],
    this.sectorLeaderStocks = const <RepresentativeStock>[],
    this.stockSelectionSummary = '',
    this.communityInsights = const <FundCommunityInsight>[],
    this.communityStatus = const CommunityAnalysisStatus(),
    this.sectorSnapshot,
    this.dataQuality = DataQuality.complete,
    this.sourceStatuses = const <SourceStatus>[],
    this.dataWarnings = const <DataWarning>[],
  });

  final DateTime generatedAt;
  final SectorConfig sectorConfig;
  final List<FundSnapshot> priorityFunds;
  final List<FundSnapshot> regularFunds;
  final List<StockQuote> quotes;
  final List<NewsSignal> signals;
  final List<RepresentativeStock> representativeStocks;
  final List<RepresentativeStock> holdingFocusStocks;
  final List<RepresentativeStock> sectorLeaderStocks;
  final String stockSelectionSummary;
  final List<FundCommunityInsight> communityInsights;
  final CommunityAnalysisStatus communityStatus;
  final SectorSnapshot? sectorSnapshot;
  final DataQuality dataQuality;
  final List<SourceStatus> sourceStatuses;
  final List<DataWarning> dataWarnings;

  Map<String, dynamic> toJson() {
    final quoteByCode = <String, StockQuote>{
      for (final quote in quotes) quote.code: quote,
    };
    final effectiveHoldingFocusStocks = holdingFocusStocks.isEmpty
        ? representativeStocks
        : holdingFocusStocks;
    return <String, dynamic>{
      'generatedAt': generatedAt.toIso8601String(),
      'sectorConfig': sectorConfig.toPromptJson(),
      'sector': sectorSnapshot?.toJson(),
      'stockSelectionSummary': stockSelectionSummary,
      'focusStocks': effectiveHoldingFocusStocks.map((stock) {
        return <String, dynamic>{
          ...stock.toJson(),
          'quote': quoteByCode[stock.code]?.toJson(),
        };
      }).toList(),
      'holdingFocusStocks': effectiveHoldingFocusStocks.map((stock) {
        return <String, dynamic>{
          ...stock.toJson(),
          'quote': quoteByCode[stock.code]?.toJson(),
        };
      }).toList(),
      'sectorLeaderStocks': sectorLeaderStocks.map((stock) {
        return <String, dynamic>{
          ...stock.toJson(),
          'quote': quoteByCode[stock.code]?.toJson(),
        };
      }).toList(),
      'coreStocks': quotes.map((quote) => quote.toJson()).toList(),
      'signals': signals.map((signal) => signal.toJson()).toList(),
      'priorityFunds': priorityFunds.map((fund) => fund.toJson()).toList(),
      'regularFunds': regularFunds.map((fund) => fund.toJson()).toList(),
      'communityInsights': communityInsights
          .map((insight) => insight.toJson())
          .toList(),
      'communityStatus': communityStatus.toJson(),
      'dataQuality': dataQualityId(dataQuality),
      'sourceStatuses': sourceStatuses
          .map((status) => status.toJson())
          .toList(),
      'dataWarnings': dataWarnings.map((warning) => warning.toJson()).toList(),
      'ecosystem': sectorConfig.ecosystem,
      'themes': sectorConfig.themes,
    };
  }

  String toPromptPayload() {
    return const JsonEncoder.withIndent('  ').convert(toJson());
  }

  Map<String, dynamic> toCompactPromptJson() {
    final quoteByCode = <String, StockQuote>{
      for (final quote in quotes) quote.code: quote,
    };
    final effectiveHoldingFocusStocks = holdingFocusStocks.isEmpty
        ? representativeStocks
        : holdingFocusStocks;
    return <String, dynamic>{
      'generatedAt': generatedAt.toIso8601String(),
      'sectorConfig': sectorConfig.toPromptJson(),
      'sector': sectorSnapshot?.toJson(),
      'stockSelectionSummary': _compactPromptText(stockSelectionSummary, 240),
      'focusStocks': effectiveHoldingFocusStocks
          .take(12)
          .map(
            (stock) =>
                _compactRepresentativeStockJson(stock, quoteByCode[stock.code]),
          )
          .toList(),
      'holdingFocusStocks': effectiveHoldingFocusStocks
          .take(12)
          .map(
            (stock) =>
                _compactRepresentativeStockJson(stock, quoteByCode[stock.code]),
          )
          .toList(),
      'sectorLeaderStocks': sectorLeaderStocks
          .take(12)
          .map(
            (stock) =>
                _compactRepresentativeStockJson(stock, quoteByCode[stock.code]),
          )
          .toList(),
      'coreStocks': quotes.take(20).map(_compactStockQuoteJson).toList(),
      'signals': signals.take(20).map(_compactNewsSignalJson).toList(),
      'priorityFunds': priorityFunds
          .map((fund) => fund.toCompactPromptJson())
          .toList(),
      'regularFunds': regularFunds
          .take(8)
          .map((fund) => fund.toCompactPromptJson())
          .toList(),
      'communityInsights': communityInsights
          .map(_compactCommunityInsightJson)
          .toList(),
      'communityStatus': communityStatus.toJson(),
      'dataQuality': dataQualityId(dataQuality),
      'sourceStatuses': sourceStatuses.map(_compactSourceStatusJson).toList(),
      'dataWarnings': dataWarnings.map(_compactDataWarningJson).toList(),
      'themes': sectorConfig.themes,
      'ecosystem': sectorConfig.ecosystem,
    };
  }

  String toCompactPromptPayload() {
    return const JsonEncoder.withIndent('  ').convert(toCompactPromptJson());
  }
}

Map<String, dynamic> _compactRepresentativeStockJson(
  RepresentativeStock stock,
  StockQuote? quote,
) {
  return <String, dynamic>{
    'code': stock.code,
    'name': stock.name,
    'marketSymbol': stock.marketSymbol,
    if (stock.secId.trim().isNotEmpty) 'secId': stock.secId,
    'aggregateWeightPct': _compactNumber(stock.aggregateWeightPct),
    'fundCount': stock.fundCount,
    'priorityFundCount': stock.priorityFundCount,
    'sourceFunds': stock.sourceFunds.take(5).toList(),
    'isHoldingFocus': stock.isHoldingFocus,
    'isSectorLeader': stock.isSectorLeader,
    'isOverlappedCore': stock.isOverlappedCore,
    'holdingScore': _compactNumber(stock.holdingScore),
    'marketScore': _compactNumber(stock.marketScore),
    'newsScore': _compactNumber(stock.newsScore),
    'totalScore': _compactNumber(stock.totalScore),
    'reason': _compactPromptText(stock.reason, 160),
    'quote': quote == null ? null : _compactStockQuoteJson(quote),
    'relatedNewsTitles': stock.relatedNewsTitles
        .take(3)
        .map((title) => _compactPromptText(title, 80))
        .toList(),
  };
}

Map<String, dynamic> _compactStockQuoteJson(StockQuote quote) {
  return <String, dynamic>{
    'code': quote.code,
    'name': quote.name,
    'currentPrice': _compactNumber(quote.currentPrice),
    'changePct': _compactNumber(quote.changePct),
    'changeAmount': _compactNumber(quote.changeAmount),
    'tradeAmountYuan': _compactNumber(quote.tradeAmountYuan, 0),
    'quoteTime': quote.quoteTime,
  };
}

Map<String, dynamic> _compactNewsSignalJson(NewsSignal signal) {
  return <String, dynamic>{
    'title': _compactPromptText(signal.title, 120),
    'source': signal.source,
    'publishedAt': signal.publishedAt,
    'url': signal.url,
    'credibility': signal.credibility,
    'targetCode': signal.targetCode,
    'targetName': signal.targetName,
    if (signal.summary.trim().isNotEmpty)
      'summary': _compactPromptText(signal.summary, 180),
  };
}

Map<String, dynamic> _compactCommunityInsightJson(
  FundCommunityInsight insight,
) {
  return <String, dynamic>{
    'fundCode': insight.fundCode,
    'fundName': insight.fundName,
    'postCount': insight.postCount,
    'replyCount': insight.replyCount,
    'readCount': insight.readCount,
    'overallSentiment': insight.overallSentiment,
    'topTopics': insight.topTopics.take(3).toList(),
    'topCognitiveBiases': insight.topCognitiveBiases.take(3).toList(),
    'holdingAnxietyScore': insight.holdingAnxietyScore,
    'redemptionTendencyScore': insight.redemptionTendencyScore,
    'positivePercentage': insight.positivePercentage,
    'negativePercentage': insight.negativePercentage,
    'summary': _compactPromptText(insight.summary, 180),
    if (insight.positiveHighlight.hasData)
      'positiveHighlight': insight.positiveHighlight.toJson(),
    if (insight.negativeHighlight.hasData)
      'negativeHighlight': insight.negativeHighlight.toJson(),
    'representativeSamples': insight.representativeSamples
        .take(2)
        .map((sample) => _compactPromptText(sample, 80))
        .toList(),
  };
}

Map<String, dynamic> _compactSourceStatusJson(SourceStatus status) {
  return <String, dynamic>{
    'id': status.id,
    'label': status.label,
    'quality': dataQualityId(status.quality),
    'message': _compactPromptText(status.message, 120),
    'details': status.details
        .take(3)
        .map((detail) => _compactPromptText(detail, 120))
        .toList(),
  };
}

Map<String, dynamic> _compactDataWarningJson(DataWarning warning) {
  return <String, dynamic>{
    'source': warning.source,
    'message': _compactPromptText(warning.message, 140),
    'quality': dataQualityId(warning.quality),
  };
}
