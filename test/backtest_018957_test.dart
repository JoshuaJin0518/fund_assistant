// 018957 真实历史回测：验证因子公式 + 左右侧策略信号
// ignore_for_file: avoid_print, unnecessary_string_interpolations

import 'dart:convert';
import 'dart:io' show File;

import 'package:flutter_test/flutter_test.dart';
import 'package:fund_assistant/src/models.dart';
import 'package:fund_assistant/src/services.dart';

List<FundNavPoint> _loadHistory() {
  final raw = File('test/nav_018957_raw.txt').readAsStringSync();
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
  test('018957 真实历史回测：因子公式 + 策略信号验证', () {
    final history = _loadHistory();
    print('\n=== 018957 真实历史回测 ===');
    print(
      '数据范围: ${history.first.date} → ${history.last.date} (${history.length}个交易日)',
    );

    final snapshot = FundSnapshot(
      code: '018957',
      name: '018957',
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
      ['2026-01-29', '2026-02-06'],
      ['2025-11-27', '2026-01-05'],
      ['2025-10-22', '2025-11-03'],
      ['2025-05-30', '2025-09-10'],
      ['2025-04-22', '2025-05-20'],
      ['2025-03-07', '2025-04-07'],
      ['2025-02-10', '2025-02-26'],
      ['2025-01-08', '2025-02-05'],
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
      ['2026-01-15', '2026-04-10'],
      ['2025-10-14', '2025-10-23'],
      ['2025-04-08', '2025-04-23'],
      ['2025-02-07', '2025-04-07'],
      ['2025-01-07', '2025-01-23'],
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
    expect(rightSide.trades, 8);
    expect(rightSide.wins, 5);
    expect(rightSide.winRate.round(), 63);
    expect(leftSide.trades, 5);
    expect(leftSide.wins, 4);
    expect(leftSide.winRate.round(), 80);
    expect(
      rightSide.records
          .map(
            (record) =>
                '${record.startDate}→${record.endDate}:${record.holdingDays}:${record.returnPct.round()}',
          )
          .toList(),
      <String>[
        '2026-01-29→2026-02-06:8:-2',
        '2025-11-27→2026-01-05:39:16',
        '2025-10-22→2025-11-03:12:2',
        '2025-05-30→2025-09-10:103:139',
        '2025-04-22→2025-05-20:28:7',
        '2025-03-07→2025-04-07:31:-19',
        '2025-02-10→2025-02-26:16:6',
        '2025-01-08→2025-02-05:28:-6',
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
        '2026-01-15→2026-04-10:85:20',
        '2025-10-14→2025-10-23:9:9',
        '2025-04-08→2025-04-23:15:14',
        '2025-02-07→2025-04-07:59:-22',
        '2025-01-07→2025-01-23:16:8',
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
    expect(totalTrades, 13);
  });
}
