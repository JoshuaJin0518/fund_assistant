import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:fund_assistant/src/services.dart';

/// 主线基因（EWM 指数加权动量）校准与单元测试。
///
/// 锚点参考：016371（信澳业绩驱动混合C）2026-04-23 至 04-30 真实主线基因。
/// 完整校准需要真实历史净值数据（至少 45 个交易日），此处用合成数据验证算法性质。
void main() {
  // ── 合成数据场景：净值在 20 日内上涨约 12%，随后 5 日小幅回调 ──
  // 构造 45 天历史，其中：
  //   - 前 20 天：净值从 2.20 稳步升至 2.35（铺垫 20 日前的低起点）
  //   - 第 21-39 天：净值继续升至 ~2.63（近期高点）
  //   - 第 40-45 天：锚点期净值 2.6085 → 2.5271（小幅回调）
  List<double> buildCalibrationHistory() {
    final navs = <double>[];
    // 前 20 日（更早期）：从 2.20 到 ~2.35，温和上涨
    for (var i = 0; i < 20; i++) {
      navs.add(2.20 + i * 0.0075); // 2.20 → 2.3425
    }
    // 中间 20 日（主升段）：从 ~2.35 到 ~2.63
    for (var i = 0; i < 20; i++) {
      navs.add(navs.last + 0.014 + math.sin(i * 0.5) * 0.005);
    }
    // 锚点期（最后 6 日）：轻微回调
    navs.addAll([2.6085, 2.5468, 2.5499, 2.5026, 2.5155, 2.5271]);
    return navs;
  }

  test('主线基因 20日累积涨幅与锚点方向一致（近似校验）', () {
    final history = buildCalibrationHistory();
    // 锚点1（NAV 2.6085）：20 日前 NAV ≈ 2.34，累积涨幅 ≈ 11%
    // 锚点6（NAV 2.5271）：20 日前 NAV ≈ 2.48，累积涨幅 ≈ 1.5%
    // 因子应从高位衰减到低位
    final factors = <double>[];
    for (var i = history.length - 6; i < history.length; i++) {
      factors.add(
        MainlineSignalService.calcMainlineFactor(history.sublist(0, i + 1)),
      );
    }

    // ignore: avoid_print
    print('=== 主线基因校准（合成数据） ===');
    for (var i = 0; i < factors.length; i++) {
      // ignore: avoid_print
      print('锚点${i + 1}: 因子=${(factors[i] * 100).toStringAsFixed(2)}%');
    }

    // 第一锚点因子最高，最后锚点因子最低（净值回调导致因子衰减）
    expect(factors.first, greaterThan(factors.last));

    // 因子在合理区间内（-5%–18%）
    for (final factor in factors) {
      expect(factor, greaterThan(-0.05));
      expect(factor, lessThan(0.18));
    }
  });

  test('calcMainlineFactor 空列表或单点返回 0', () {
    expect(MainlineSignalService.calcMainlineFactor([]), 0.0);
    expect(MainlineSignalService.calcMainlineFactor([1.0]), 0.0);
  });

  test('calcMainlineFactor 全部相同净值返回 0', () {
    expect(
      MainlineSignalService.calcMainlineFactor([2.0, 2.0, 2.0, 2.0, 2.0]),
      0.0,
    );
  });

  test('calcMainlineFactor 单调上涨产生正因子', () {
    final up = <double>[1.0, 1.01, 1.02, 1.03, 1.04, 1.05, 1.06];
    final factor = MainlineSignalService.calcMainlineFactor(up);
    expect(factor, greaterThan(0));
  });

  test('calcMainlineFactor 单调下跌产生负因子', () {
    final down = <double>[1.06, 1.05, 1.04, 1.03, 1.02, 1.01, 1.0];
    final factor = MainlineSignalService.calcMainlineFactor(down);
    expect(factor, lessThan(0));
  });

  test('calcMainlineFactorSeries 返回与输入等长的序列', () {
    final navs = <double>[1.0, 1.02, 1.01, 1.03, 1.05, 1.04, 1.06];
    final series = MainlineSignalService.calcMainlineFactorSeries(navs);
    expect(series.length, navs.length);
    expect(series[0], 0.0);
    expect(
      series.last,
      closeTo(MainlineSignalService.calcMainlineFactor(navs), 1e-10),
    );
  });

  test('因子随净值下跌而衰减', () {
    final navs = <double>[
      1.00, 1.02, 1.05, 1.08, 1.10, 1.12, 1.15, 1.18, 1.20, 1.22,
      1.25, 1.28, 1.30, 1.32, 1.35, 1.38, 1.40, 1.42, 1.45, 1.48,
      1.50, 1.48, 1.46, 1.44, 1.42, 1.40, 1.38,
    ];
    final peakFactor = MainlineSignalService.calcMainlineFactor(
      navs.sublist(0, 22),
    );
    final decayedFactor = MainlineSignalService.calcMainlineFactor(navs);
    expect(decayedFactor, lessThan(peakFactor));
  });
}
