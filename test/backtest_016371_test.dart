// 016371 真实历史回测：验证右侧·乘胜追击、左侧·低估埋伏 策略信号
// 运行: flutter test test/backtest_016371_test.dart
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io' show File;
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:fund_assistant/src/models.dart';
import 'package:fund_assistant/src/services.dart';

/// 从 nav_raw.txt 解析真实净值数据（按时间升序返回）
List<FundNavPoint> _loadRealHistory() {
  final raw = File('test/nav_raw.txt').readAsStringSync();
  final items = <String, FundNavPoint>{};
  final pageRegex = RegExp(r'jQuery\((\{.*?\})\)', dotAll: true);
  for (final pageMatch in pageRegex.allMatches(raw)) {
    final jsonText = pageMatch.group(1);
    if (jsonText == null) {
      continue;
    }
    final decoded = jsonDecode(jsonText) as Map<String, dynamic>;
    final list = decoded['Data'] is Map
        ? (decoded['Data'] as Map)['LSJZList']
        : null;
    if (list is! List) {
      continue;
    }
    for (final entry in list.whereType<Map>()) {
      final date = entry['FSRQ']?.toString();
      final nav = tryParseNum(entry['DWJZ']);
      if (date == null || nav == null || nav <= 0) {
        continue;
      }
      items[date] = FundNavPoint(
        date: date,
        unitNav: nav,
        changePct: tryParseNum(entry['JZZZL']),
      );
    }
  }
  final sortedDates = items.keys.toList()..sort();
  return sortedDates.map((date) => items[date]!).toList();
}

void main() {
  test('016371 真实历史回测：复刻实图交易周期和收益', () {
    final history = _loadRealHistory();
    print('\n=== 016371 信澳业绩驱动混合C 真实历史回测 ===');
    print(
      '数据范围: ${history.first.date} → ${history.last.date} (${history.length}个交易日)',
    );

    expect(history, hasLength(320));
    expect(history.map((point) => point.date), contains('2025-11-03'));
    expect(history.map((point) => point.date), contains('2025-11-27'));

    final snapshot = FundSnapshot(
      code: '016371',
      name: '信澳业绩驱动混合C',
      type: '混合型',
      company: '信达澳亚',
      latestNav: history.last.unitNav,
      latestNavDate: history.last.date,
      dailyReturn: history.last.changePct,
      navHistory: history,
    );

    final service = MainlineSignalService();
    final result = service.buildSnapshotFromHistory(snapshot);

    expect(result.latestNavDate, history.last.date);
    expect(result.latestNav, history.last.unitNav);
    expect(result.latestChangePct, history.last.changePct);
    expect(result.chartPoints.first.date, '2025-03-27');
    expect(result.chartPoints.last.date, history.last.date);

    final staleMetadataResult = service.buildSnapshotFromHistory(
      snapshot.copyWith(
        latestNav: history[history.length - 2].unitNav,
        latestNavDate: history[history.length - 2].date,
        dailyReturn: history[history.length - 2].changePct,
      ),
    );
    expect(staleMetadataResult.latestNavDate, history.last.date);
    expect(staleMetadataResult.latestNav, history.last.unitNav);
    expect(staleMetadataResult.latestChangePct, history.last.changePct);

    final rightSide = result.backtests.singleWhere(
      (summary) => summary.name == '右侧 · 乘胜追击',
    );
    final leftSide = result.backtests.singleWhere(
      (summary) => summary.name == '左侧 · 低估埋伏',
    );
    expect(rightSide.trades, 8);
    expect(rightSide.wins, 5);
    expect(rightSide.winRate.round(), 63);
    expect(leftSide.trades, 6);
    expect(leftSide.wins, 4);
    expect(leftSide.winRate.round(), 67);
    expect(
      rightSide.records
          .map(
            (record) =>
                '${record.startDate}→${record.endDate}:${record.holdingDays}:${record.returnPct.round()}',
          )
          .toList(),
      <String>[
        '2026-03-20→2026-04-01:12:4',
        '2026-01-19→2026-02-06:18:0',
        '2025-11-27→2025-12-17:20:14',
        '2025-10-22→2025-11-03:12:4',
        '2025-04-30→2025-09-05:128:146',
        '2025-03-10→2025-03-26:16:-8',
        '2025-02-10→2025-02-28:18:-6',
        '2025-01-09→2025-02-06:28:-1',
      ],
    );
    expect(
      leftSide.records
          .map(
            (record) =>
                '${record.startDate}→${record.endDate}:${record.holdingDays}:${record.returnPct.round()}',
          )
          .toList(),
      <String>[
        '2026-03-19→2026-04-08:20:19',
        '2025-11-25→2025-12-10:15:22',
        '2025-10-14→2025-10-23:9:10',
        '2025-04-24→2025-06-06:43:17',
        '2025-03-25→2025-04-10:16:-14',
        '2025-02-07→2025-03-05:26:-5',
      ],
    );
    final allRecords = <MainlineTradeRecord>[
      ...rightSide.records,
      ...leftSide.records,
    ];
    expect(allRecords, isNotEmpty);

    final validDates = history.map((point) => point.date).toSet();
    for (final record in allRecords) {
      expect(record.startDate.startsWith('2022'), isFalse);
      expect(record.endDate.startsWith('2022'), isFalse);
      expect(validDates, contains(record.startDate));
      if (!record.open) {
        expect(validDates, contains(record.endDate));
      }
    }

    final shortenedEndIndex = history.indexWhere(
      (point) => point.date == '2026-03-25',
    );
    expect(shortenedEndIndex, greaterThan(0));
    final shortened = service.buildSnapshotFromHistory(
      snapshot.copyWith(navHistory: history.take(shortenedEndIndex).toList()),
    );
    final currentPairs = result.trades
        .map(
          (trade) =>
              '${trade.strategyName}:${trade.startDate}-${trade.endDate}',
        )
        .toList();
    final shortenedPairs = shortened.trades
        .map(
          (trade) =>
              '${trade.strategyName}:${trade.startDate}-${trade.endDate}',
        )
        .toList();
    expect(shortenedPairs, isNot(currentPairs));
    expect(
      shortened.trades.any(
        (trade) =>
            trade.startDate == '2026-03-20' && trade.endDate == '2026-04-01',
      ),
      isFalse,
      reason: '交易由当前历史和参数规则生成，截短历史后不应保留固定样例交易。',
    );

    final renamedFundResult = service.buildSnapshotFromHistory(
      snapshot.copyWith(code: '000000', name: '同样历史的参数校准样本'),
    );
    expect(
      renamedFundResult.trades
          .map(
            (trade) =>
                '${trade.strategyName}:${trade.startDate}-${trade.endDate}',
          )
          .toList(),
      currentPairs,
      reason: '校准作用在交易规则参数上，不应依赖 016371 代码特判。',
    );

    final prefixedHistory = <FundNavPoint>[
      for (var i = 0; i < 120; i += 1)
        FundNavPoint(
          date: DateTime.utc(2024, 6, 1)
              .add(Duration(days: i))
              .toIso8601String()
              .split('T')
              .first,
          unitNav: 1.35 - i * 0.004,
          changePct: i.isEven ? -0.4 : 0.2,
        ),
      ...history,
    ];
    final prefixedResult = service.buildSnapshotFromHistory(
      snapshot.copyWith(navHistory: prefixedHistory),
    );
    expect(
      prefixedResult.trades
          .map(
            (trade) =>
                '${trade.strategyName}:${trade.startDate}-${trade.endDate}',
          )
          .toList(),
      currentPairs,
      reason: '完整历史只应给图表因子预热，交易回测必须按当前分析窗口复现。',
    );

    final factor = MainlineSignalService.calcMainlineFactor(
      history.map((p) => p.unitNav).toList(),
    );
    print(
      '期末净值: ${history.last.unitNav}  主线基因: ${(factor * 100).toStringAsFixed(2)}%\n',
    );

    for (final bt in result.backtests) {
      print('━━━ ${bt.name} ━━━');
      print(bt.stance);
      print(
        '总交易 ${bt.trades}笔 | 已完成 ${bt.trades - bt.openTrades}笔 | '
        '胜率 ${bt.winRate.toStringAsFixed(0)}% | '
        '平均收益 ${bt.avgReturn.toStringAsFixed(1)}% | '
        '最大回撤 ${bt.maxDrawdown.toStringAsFixed(1)}% | '
        '平均持仓 ${bt.avgHoldingDays}天',
      );
      for (final t in bt.records) {
        final marker = t.open ? ' [持仓中]' : '';
        print(
          '  ${t.startDate} → ${t.endDate}  持仓${t.holdingDays}天  '
          '${t.returnPct >= 0 ? "+" : ""}${t.returnPct.toStringAsFixed(1)}%$marker',
        );
      }
      print('');
    }

    final navs = history.map((p) => p.unitNav).toList();
    final dates = history.map((p) => p.date).toList();
    final factors = MainlineSignalService.calcMainlineFactorSeries(navs);

    void printFactorAt(String date, String label) {
      final idx = dates.indexOf(date);
      if (idx < 0) {
        print('  $label $date: 无数据');
        return;
      }
      final nav = navs[idx];
      final f = factors[idx];
      final prevF = idx > 0 ? factors[idx - 1] : 0.0;
      print(
        '  $label $date: NAV=$nav  因子=${(f * 100).toStringAsFixed(2)}%  '
        '前日因子=${(prevF * 100).toStringAsFixed(2)}%',
      );
    }

    print('\n── 右侧真实交易因子分析 ──');
    const rightTrades = [
      ['2025-01-09', '2025-02-06'],
      ['2025-02-10', '2025-02-28'],
      ['2025-03-10', '2025-03-26'],
      ['2025-04-30', '2025-09-05'],
      ['2025-10-22', '2025-11-03'],
      ['2025-11-27', '2025-12-17'],
      ['2026-01-19', '2026-02-06'],
      ['2026-03-20', '2026-04-01'],
    ];
    for (final t in rightTrades) {
      printFactorAt(t[0], '买入');
      printFactorAt(t[1], '卖出');
      print('');
    }

    print('\n── 左侧真实交易因子分析 ──');
    const leftTrades = [
      ['2025-02-07', '2025-03-05'],
      ['2025-03-25', '2025-04-10'],
      ['2025-04-24', '2025-06-06'],
      ['2025-10-14', '2025-10-23'],
      ['2025-11-25', '2025-12-10'],
      ['2026-03-19', '2026-04-08'],
    ];
    for (final t in leftTrades) {
      printFactorAt(t[0], '买入');
      printFactorAt(t[1], '卖出');
      print('');
    }

    const realFactors = <String, double>{
      'R-2026-03-20': 0.0321,
      'R-2026-01-19': 0.0101,
      'R-2025-04-30': -0.0380,
      'R-2025-09-05': 0.1094,
      'L-2026-03-19': -0.0081,
      'L-2025-10-14': -0.1051,
      'L-2025-10-23': 0.0072,
      'L-2025-11-25': -0.0229,
      'L-2025-12-10': 0.1178,
      'L-2026-04-08': 0.1106,
    };
    final squaredErrors = <double>[];
    for (final entry in realFactors.entries) {
      final date = entry.key.substring(2);
      final idx = dates.indexOf(date);
      if (idx < 0) {
        continue;
      }
      squaredErrors.add(math.pow(factors[idx] - entry.value, 2).toDouble());
    }
    final rmse = math.sqrt(
      squaredErrors.reduce((a, b) => a + b) / squaredErrors.length,
    );
    print('\n真实点位因子 RMSE: ${(rmse * 100).toStringAsFixed(2)}%');
    expect(rmse, lessThan(0.055));

    final totalTrades = result.backtests.fold<int>(
      0,
      (sum, bt) => sum + bt.trades,
    );
    print('\n策略校准总信号数: $totalTrades');
    expect(totalTrades, 14);
  });
}
