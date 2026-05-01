part of '../../main.dart';

String _decimalText(double? value, {int digits = 4}) {
  if (value == null) {
    return '--';
  }
  return value.toStringAsFixed(digits);
}

String _currencyText(double? value, {bool signed = false}) {
  if (value == null) {
    return '--';
  }
  final prefix = signed
      ? value > 0
            ? '+'
            : value < 0
            ? '-'
            : ''
      : '';
  return '$prefix¥${value.abs().toStringAsFixed(2)}';
}

String _signedPercent(double? value) {
  if (value == null) {
    return '--';
  }
  final prefix = value >= 0 ? '+' : '';
  return '$prefix${value.toStringAsFixed(2)}%';
}

String _tradeAmountText(double? amountYuan) {
  if (amountYuan == null) {
    return '成交额 --';
  }
  return '成交额 ${(amountYuan / 100000000).toStringAsFixed(1)} 亿';
}

String _moneyAmountText(double? amountYuan, {bool signed = false}) {
  if (amountYuan == null) {
    return '--';
  }
  final prefix = signed && amountYuan >= 0 ? '+' : '';
  return '$prefix${(amountYuan / 100000000).toStringAsFixed(1)}亿';
}

String _shortDate(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    return raw;
  }
  return '${parsed.month}/${parsed.day}';
}

String _sortModeLabel(_FundCardSortMode mode) {
  switch (mode) {
    case _FundCardSortMode.custom:
      return '默认';
    case _FundCardSortMode.estimatedGain:
      return '估值涨幅';
    case _FundCardSortMode.holdingProfit:
      return '持有收益';
    case _FundCardSortMode.name:
      return '名称';
  }
}

String _friendlyRefreshTime(DateTime dateTime) {
  final hour = dateTime.hour.toString().padLeft(2, '0');
  final minute = dateTime.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

double? _latestFundChangePct(FundSnapshot? snapshot) {
  return snapshot?.estimatedChangePct ?? _latestNavChangePct(snapshot);
}

double? _holdingRealtimeChangePct(
  FundSnapshot? snapshot,
  Map<String, StockQuote> quoteByCode,
  Map<String, StockQuote> quoteByName,
) {
  final holdings = snapshot?.holdings ?? const <FundHolding>[];
  var weightedChange = 0.0;
  var weightTotal = 0.0;
  for (final holding in holdings) {
    final quote =
        quoteByCode[holding.stockCode] ?? quoteByName[holding.stockName];
    final changePct = quote?.changePct;
    final weightPct = holding.weightPct;
    if (changePct == null || weightPct == null || weightPct <= 0) {
      continue;
    }
    weightedChange += changePct * weightPct;
    weightTotal += weightPct;
  }
  if (weightTotal <= 0) {
    return null;
  }
  return weightedChange / weightTotal;
}

double? _latestNavChangePct(FundSnapshot? snapshot) {
  if (snapshot == null) {
    return null;
  }
  if (snapshot.navHistory.isEmpty) {
    return null;
  }
  final history = _ascendingNavHistory(snapshot.navHistory);
  for (final point in history.reversed) {
    if (point.changePct != null) {
      return point.changePct;
    }
  }
  return null;
}

List<FundNavPoint> _ascendingNavHistory(List<FundNavPoint> points) {
  final sorted = List<FundNavPoint>.from(points);
  sorted.sort((left, right) => left.date.compareTo(right.date));
  return sorted;
}

double? _historyReturn(List<FundNavPoint> points) {
  if (points.length < 2 || points.first.unitNav == 0) {
    return null;
  }
  return (points.last.unitNav / points.first.unitNav - 1) * 100;
}

List<FundNavPoint> _historyForRange(
  List<FundNavPoint> points,
  _FundTrendRange range,
) {
  if (points.length < 2 || range == _FundTrendRange.inception) {
    return points;
  }
  final lastDate = DateTime.tryParse(points.last.date);
  if (lastDate == null) {
    return points;
  }
  final threshold = switch (range) {
    _FundTrendRange.month1 => lastDate.subtract(const Duration(days: 30)),
    _FundTrendRange.month3 => lastDate.subtract(const Duration(days: 90)),
    _FundTrendRange.month6 => lastDate.subtract(const Duration(days: 180)),
    _FundTrendRange.year1 => lastDate.subtract(const Duration(days: 365)),
    _FundTrendRange.year3 => lastDate.subtract(const Duration(days: 365 * 3)),
    _FundTrendRange.inception => null,
  };
  if (threshold == null) {
    return points;
  }
  final filtered = points.where((point) {
    final date = DateTime.tryParse(point.date);
    return date != null && !date.isBefore(threshold);
  }).toList();
  return filtered.length >= 2 ? filtered : points;
}

String _trendRangeLabel(_FundTrendRange range) {
  switch (range) {
    case _FundTrendRange.month1:
      return '近1月';
    case _FundTrendRange.month3:
      return '近3月';
    case _FundTrendRange.month6:
      return '近6月';
    case _FundTrendRange.year1:
      return '近1年';
    case _FundTrendRange.year3:
      return '近3年';
    case _FundTrendRange.inception:
      return '成立来';
  }
}

_FundPositionMetrics _buildPositionMetrics(
  FundSnapshot? snapshot,
  FundPosition? position,
) {
  final shares = position?.shares;
  if (shares == null || shares <= 0) {
    return const _FundPositionMetrics();
  }
  final currentNav = snapshot?.estimatedNav ?? snapshot?.latestNav;
  final latestNav = snapshot?.latestNav;
  final marketValue = currentNav == null ? null : shares * currentNav;
  final dailyProfit = snapshot?.estimatedNav != null && latestNav != null
      ? shares * (snapshot!.estimatedNav! - latestNav)
      : null;
  final totalProfit = marketValue == null || position?.costBasis == null
      ? null
      : marketValue - position!.costBasis!;
  return _FundPositionMetrics(
    isConfigured: true,
    marketValue: marketValue,
    dailyProfit: dailyProfit,
    totalProfit: totalProfit,
  );
}

bool _isCnTradingSession(DateTime dateTime) {
  if (dateTime.weekday == DateTime.saturday ||
      dateTime.weekday == DateTime.sunday) {
    return false;
  }
  final minutes = dateTime.hour * 60 + dateTime.minute;
  final morningStart = 9 * 60 + 30;
  final morningEnd = 11 * 60 + 30;
  final afternoonStart = 13 * 60;
  final afternoonEnd = 15 * 60 + 5;
  return (minutes >= morningStart && minutes <= morningEnd) ||
      (minutes >= afternoonStart && minutes <= afternoonEnd);
}

bool _isUsTradingSessionInChinaTime(DateTime dateTime) {
  if (dateTime.weekday == DateTime.sunday) {
    return false;
  }
  final minutes = dateTime.hour * 60 + dateTime.minute;
  final eveningStart = 21 * 60 + 30;
  final morningEnd = 5 * 60 + 5;
  final isEveningSession =
      dateTime.weekday >= DateTime.monday &&
      dateTime.weekday <= DateTime.friday &&
      minutes >= eveningStart;
  final isMorningSession =
      dateTime.weekday >= DateTime.tuesday &&
      dateTime.weekday <= DateTime.saturday &&
      minutes <= morningEnd;
  return isEveningSession || isMorningSession;
}

bool _isSectorTradingSession(SectorConfig sectorConfig, DateTime dateTime) {
  if (sectorConfig.usesUsTradingHours) {
    return _isUsTradingSessionInChinaTime(dateTime);
  }
  return _isCnTradingSession(dateTime);
}

Future<void> _openSource(BuildContext context, String rawUrl) async {
  final url = rawUrl.trim();
  final uri = Uri.tryParse(url);
  if (uri != null &&
      await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    return;
  }
  if (!context.mounted) {
    return;
  }
  await _copyToClipboard(context, url);
}

Future<void> _copyToClipboard(BuildContext context, String value) async {
  if (value.trim().isEmpty) {
    return;
  }
  await Clipboard.setData(ClipboardData(text: value));
  if (!context.mounted) {
    return;
  }
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(const SnackBar(content: Text('已复制到剪贴板')));
}

Color _sentimentColor(BriefSentiment sentiment) {
  switch (sentiment) {
    case BriefSentiment.bullish:
      return const Color(0xFF0C7B53);
    case BriefSentiment.neutral:
      return _brandBlueDark;
    case BriefSentiment.cautious:
      return const Color(0xFFC2410C);
  }
}

Color _impactColor(String impact) {
  switch (impact) {
    case '受益':
      return const Color(0xFF0C7B53);
    case '承压':
      return const Color(0xFFC2410C);
    default:
      return _brandBlueDark;
  }
}

Color _communitySentimentColor(String sentiment) {
  switch (sentiment) {
    case '偏多':
      return const Color(0xFF0C7B53);
    case '偏谨慎':
      return const Color(0xFFC2410C);
    default:
      return _brandBlueDark;
  }
}

// ignore: unused_element
Color _changeColor(double? value) {
  if (value == null) {
    return const Color(0xFF111827);
  }
  if (value > 0) {
    return const Color(0xFFCC3D3D);
  }
  if (value < 0) {
    return const Color(0xFF18845B);
  }
  return const Color(0xFF111827);
}

Color _changeColorFor(BuildContext context, double? value) {
  final palette = _paletteOf(context);
  if (value == null || value == 0) {
    return palette.textPrimary;
  }
  return value > 0 ? palette.dangerText : palette.successText;
}

String _initialFromName(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    return '?';
  }
  return trimmed.substring(0, 1);
}
