// 020470 真实历史回测：验证因子公式 + 左右侧策略信号
// ignore_for_file: avoid_print, unnecessary_string_interpolations

import 'dart:convert';
import 'dart:io' show File;

import 'package:flutter_test/flutter_test.dart';
import 'package:fund_assistant/src/models.dart';
import 'package:fund_assistant/src/services.dart';

List<FundNavPoint> _loadHistory() {
  final raw = File('test/nav_020470_raw.txt').readAsStringSync();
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
  test('020470 真实历史回测：因子公式 + 策略信号验证', () {
    final history = _loadHistory();
    print('\n=== 020470 真实历史回测 ===');
    print(
      '数据范围: ${history.first.date} → ${history.last.date} (${history.length}个交易日)',
    );

    final snapshot = FundSnapshot(
      code: '020470',
      name: '020470',
      type: '混合型',
      company: '',
      latestNav: history.last.unitNav,
      latestNavDate: history.last.date,
      navHistory: history,
    );

    final service = MainlineSignalService();
    final result = service.buildSnapshotFromHistory(snapshot);

    final navs = history.map((p) => p.unitNav).toList();
    final dates = history.map((p) => p.date).toList();
    final factors = <double>[];
    for (var i = 0; i < navs.length; i++) {
      factors.add(
        MainlineSignalService.calcMainlineFactor(navs.sublist(0, i + 1)),
      );
    }

    void printFactorAt(String date, String label) {
      final idx = dates.indexOf(date);
      if (idx < 0) {
        print('  $label $date: 无数据');
        return;
      }
      final f = factors[idx];
      final prevF = idx > 0 ? factors[idx - 1] : 0.0;
      print(
        '  $label $date: NAV=${navs[idx].toStringAsFixed(4)}  因子=${(f * 100).toStringAsFixed(2)}%  前日=${(prevF * 100).toStringAsFixed(2)}%',
      );
    }

    // 期末因子
    print(
      '期末净值: ${navs.last}  主线基因: ${(factors.last * 100).toStringAsFixed(2)}%\n',
    );

    // 回测结果
    for (final bt in result.backtests) {
      print('━━━ ${bt.name} ━━━');
      print('${bt.stance}');
      print(
        '总交易 ${bt.trades}笔 | 已完成 ${bt.trades - bt.openTrades}笔 | '
        '胜率 ${bt.winRate.toStringAsFixed(0)}% | 平均收益 ${bt.avgReturn.toStringAsFixed(1)}% | '
        '最大回撤 ${bt.maxDrawdown.toStringAsFixed(1)}% | 平均持仓 ${bt.avgHoldingDays}天',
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

    // 因子分析
    print('── 右侧真实交易因子分析 ──');
    const rightTrades = [
      ['2026-02-11', '2026-03-04'],
      ['2025-11-27', '2026-01-30'],
      ['2025-10-23', '2025-11-03'],
      ['2025-09-15', '2025-10-15'],
      ['2025-06-24', '2025-07-16'],
      ['2025-04-11', '2025-06-13'],
      ['2025-03-19', '2025-04-08'],
    ];
    final rightEntries = <double>[];
    for (final t in rightTrades) {
      printFactorAt(t[0], '买入');
      printFactorAt(t[1], '卖出');
      final ei = dates.indexOf(t[0]);
      if (ei >= 0) rightEntries.add(factors[ei]);
      print('');
    }
    if (rightEntries.isNotEmpty) {
      rightEntries.sort();
      print(
        '  右侧入场因子范围: ${(rightEntries.first * 100).toStringAsFixed(2)}% ~ ${(rightEntries.last * 100).toStringAsFixed(2)}%',
      );
    }

    print('\n── 左侧真实交易因子分析 ──');
    const leftTrades = [
      ['2026-03-16', '2026-04-14'],
      ['2025-11-25', '2025-12-16'],
      ['2025-09-08', '2025-09-16'],
      ['2025-04-09', '2025-07-31'],
      ['2025-03-17', '2025-04-08'],
    ];
    final leftEntries = <double>[];
    for (final t in leftTrades) {
      printFactorAt(t[0], '买入');
      printFactorAt(t[1], '卖出');
      final ei = dates.indexOf(t[0]);
      if (ei >= 0) leftEntries.add(factors[ei]);
      print('');
    }
    if (leftEntries.isNotEmpty) {
      leftEntries.sort();
      print(
        '  左侧入场因子范围: ${(leftEntries.first * 100).toStringAsFixed(2)}% ~ ${(leftEntries.last * 100).toStringAsFixed(2)}%',
      );
    }

    final rightSide = result.backtests.singleWhere(
      (summary) => summary.name == '右侧 · 乘胜追击',
    );
    final leftSide = result.backtests.singleWhere(
      (summary) => summary.name == '左侧 · 低估埋伏',
    );
    expect(rightSide.trades, 7);
    expect(rightSide.openTrades, 1);
    expect(rightSide.wins, 5);
    expect(rightSide.winRate.round(), 71);
    expect(leftSide.trades, 5);
    expect(leftSide.openTrades, 0);
    expect(leftSide.wins, 4);
    expect(leftSide.winRate.round(), 80);
    expect(
      rightSide.records
          .map(
            (record) =>
                '${record.startDate}→${record.endDate}:${record.holdingDays}:${record.returnPct.round()}:${record.status}',
          )
          .toList(),
      <String>[
        '2026-03-31→至今:30:35:持仓中',
        '2026-02-11→2026-03-04:21:0:已完成',
        '2025-11-27→2026-01-30:64:38:已完成',
        '2025-10-23→2025-11-03:11:1:已完成',
        '2025-09-15→2025-10-15:30:10:已完成',
        '2025-06-24→2025-07-16:22:1:已完成',
        '2025-04-11→2025-06-13:63:-7:已完成',
        '2025-03-19→2025-04-08:20:-9:已完成',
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
        '2026-03-16→2026-04-14:29:7',
        '2025-11-25→2025-12-16:21:9',
        '2025-09-08→2025-09-16:8:8',
        '2025-04-09→2025-07-31:113:11',
        '2025-03-17→2025-04-08:22:-10',
      ],
    );

    // 信号卡片
    print('\n── 信号卡片 ──');
    for (final card in result.signalCards) {
      print(
        '  ${card.label}: ${card.title} | ${card.caption} | tone=${card.tone} | score=${card.score?.toStringAsFixed(2)}',
      );
    }

    final totalTrades = result.backtests.fold<int>(
      0,
      (sum, bt) => sum + bt.trades,
    );
    print('\n总信号数: $totalTrades');
    expect(totalTrades, 12);
  });
}
