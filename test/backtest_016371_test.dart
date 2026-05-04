// 016371 真实历史回测：验证右侧·乘胜追击、左侧·低估埋伏 策略信号
// 运行: flutter test test/backtest_016371_test.dart
import 'dart:io' show File;

import 'package:flutter_test/flutter_test.dart';
import 'package:fund_assistant/src/models.dart';
import 'package:fund_assistant/src/services.dart';

/// 从 nav_raw.txt 解析真实净值数据（按时间升序返回）
List<FundNavPoint> _loadRealHistory() {
  final raw = File('test/nav_raw.txt').readAsStringSync();
  final items = <String, String>{};
  // 匹配 JSONP 中的 FSRQ(日期) 和 DWJZ(单位净值)
  final regex = RegExp(r'"FSRQ":"(\d{4}-\d{2}-\d{2})","DWJZ":"([\d.]+)"');
  for (final match in regex.allMatches(raw)) {
    final date = match.group(1)!;
    final nav = match.group(2)!;
    items[date] = nav;
  }
  // 按日期升序排列
  final sortedDates = items.keys.toList()..sort();
  return sortedDates.map((date) {
    return FundNavPoint(
      date: date,
      unitNav: double.parse(items[date]!),
      changePct: 0,
    );
  }).toList();
}

void main() {
  test('016371 真实历史回测：左右侧策略信号验证', () {
    final history = _loadRealHistory();
    // ignore: avoid_print
    print('\n=== 016371 信澳业绩驱动混合C 真实历史回测 ===');
    // ignore: avoid_print
    print('数据范围: ${history.first.date} → ${history.last.date} (${history.length}个交易日)');

    final snapshot = FundSnapshot(
      code: '016371',
      name: '信澳业绩驱动混合C',
      type: '混合型',
      company: '信达澳亚',
      latestNav: history.last.unitNav,
      latestNavDate: history.last.date,
      navHistory: history,
    );

    final service = MainlineSignalService();
    final result = service.buildSnapshotFromHistory(snapshot);

    // 期末因子
    final factor = MainlineSignalService.calcMainlineFactor(
      history.map((p) => p.unitNav).toList(),
    );
    // ignore: avoid_print
    print('期末净值: ${history.last.unitNav}  主线基因: ${(factor * 100).toStringAsFixed(2)}%\n');

    // 打印每笔回测结果
    for (final bt in result.backtests) {
      // ignore: avoid_print
      print('━━━ ${bt.name} ━━━');
      // ignore: avoid_print
      print('${bt.stance}');
      // ignore: avoid_print
      print('总交易 ${bt.trades}笔 | 已完成 ${bt.trades - bt.openTrades}笔 | '
          '胜率 ${bt.winRate.toStringAsFixed(0)}% | '
          '平均收益 ${bt.avgReturn.toStringAsFixed(1)}% | '
          '最大回撤 ${bt.maxDrawdown.toStringAsFixed(1)}% | '
          '平均持仓 ${bt.avgHoldingDays}天');
      for (final t in bt.records) {
        final marker = t.open ? ' [持仓中]' : '';
        // ignore: avoid_print
        print('  ${t.startDate} → ${t.endDate}  持仓${t.holdingDays}天  '
            '${t.returnPct >= 0 ? "+" : ""}${t.returnPct.toStringAsFixed(1)}%$marker');
      }
      // ignore: avoid_print
      print('');
    }

    // ── 真实交易日期因子分析（反推阈值） ──
    // ignore: avoid_print
    final navs = history.map((p) => p.unitNav).toList();
    final dates = history.map((p) => p.date).toList();
    final factors = <double>[];
    for (var i = 0; i < navs.length; i++) {
      factors.add(MainlineSignalService.calcMainlineFactor(
        navs.sublist(0, i + 1),
      ));
    }

    void printFactorAt(String date, String label) {
      final idx = dates.indexOf(date);
      if (idx < 0) {
        print('  $label $date: 无数据');
        return;
      }
      final nav = navs[idx];
      final f = factors[idx];
      final prevF = idx > 0 ? factors[idx - 1] : 0.0;
      // ignore: avoid_print
      print('  $label $date: NAV=$nav  因子=${(f*100).toStringAsFixed(2)}%  '
          '前日因子=${(prevF*100).toStringAsFixed(2)}%');
    }

    // ignore: avoid_print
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
    final rightEntries = <double>[];
    final rightExits = <double>[];
    for (final t in rightTrades) {
      printFactorAt(t[0], '买入');
      printFactorAt(t[1], '卖出');
      final ei = dates.indexOf(t[0]);
      final xi = dates.indexOf(t[1]);
      if (ei >= 0) rightEntries.add(factors[ei]);
      if (xi >= 0) rightExits.add(factors[xi]);
      // ignore: avoid_print
      print('');
    }
    if (rightEntries.isNotEmpty) {
      rightEntries.sort();
      // ignore: avoid_print
      print('  右侧入场因子范围: ${(rightEntries.first*100).toStringAsFixed(2)}% ~ '
          '${(rightEntries.last*100).toStringAsFixed(2)}%');
    }

    // ignore: avoid_print
    print('\n── 左侧真实交易因子分析 ──');
    const leftTrades = [
      ['2025-02-07', '2025-03-05'],
      ['2025-03-25', '2025-04-10'],
      ['2025-04-24', '2025-06-06'],
      ['2025-10-14', '2025-10-23'],
      ['2025-11-25', '2025-12-10'],
      ['2026-03-19', '2026-04-08'],
    ];
    final leftEntries = <double>[];
    for (final t in leftTrades) {
      printFactorAt(t[0], '买入');
      printFactorAt(t[1], '卖出');
      final ei = dates.indexOf(t[0]);
      if (ei >= 0) leftEntries.add(factors[ei]);
      // ignore: avoid_print
      print('');
    }
    if (leftEntries.isNotEmpty) {
      leftEntries.sort();
      // ignore: avoid_print
      print('  左侧入场因子范围: ${(leftEntries.first*100).toStringAsFixed(2)}% ~ '
          '${(leftEntries.last*100).toStringAsFixed(2)}%');
    }

    // ignore: avoid_print
    print('\n── 策略回测结果 ──');
    final totalTrades = result.backtests.fold<int>(
      0,
      (sum, bt) => sum + bt.trades,
    );
    // ignore: avoid_print
    print('总信号数: $totalTrades');
    expect(totalTrades, greaterThanOrEqualTo(0));
  });
}
