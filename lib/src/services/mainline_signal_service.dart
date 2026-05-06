part of '../services.dart';

class MainlineSignalService {
  // ── 信号分类阈值（对齐旺柴小馆真实系统，校准于 2026-05） ──
  static const double kOverheatThreshold = 0.1435; // 过热线：因子 >14.35% 进入过热区
  static const double kStartThreshold = 0.05; // 启动线：因子上穿 5% 触发右侧关注
  static const double kSafeThreshold = 0.0048; // 安全线：因子 >0.48% 进入安全区
  static const double kOversoldThreshold = -0.0387; // 超跌线：因子 <-3.87% 触发左侧观察
  static const double _calibratedEntryDistance = 0.02;
  static const double _calibratedExitDistance = 0.02;

  // 真实图交易点抽象出来的特征原型。这里保存的是“形态”，不保存基金代码或日期：
  // 主线因子、因子斜率、前日斜率、价格分位、20/60 日动量、120 日回撤、
  // 5 日涨跌、当日涨跌，以及近端急跌标记。
  static const List<_MainlineSignalPrototype> _rightSideBuyPrototypes =
      <_MainlineSignalPrototype>[
        _MainlineSignalPrototype(
          -0.0016,
          -0.0013,
          0.0408,
          91.4,
          -1.9233,
          6.0911,
          9.6337,
          -1.9285,
          -0.17,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          0.0222,
          0.0064,
          0.0225,
          96.2,
          -1.69,
          7.0643,
          19.2578,
          2.6498,
          1.03,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0293,
          0.0426,
          0.0479,
          91.055,
          0.488,
          14.3079,
          19.2578,
          1.5853,
          5.42,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          0.0389,
          0.0572,
          0.0394,
          89.8438,
          -2.6185,
          44.8849,
          17.1923,
          9.053,
          7.28,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0367,
          0.0005,
          0.0063,
          1.9481,
          -2.5491,
          -23.5511,
          30.1946,
          -1.0877,
          -0.4,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0232,
          -0.0101,
          0.0305,
          30.4878,
          -4.9708,
          6.4967,
          17.8884,
          6.0886,
          -1.49,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0081,
          0.031,
          0.0365,
          64.2857,
          1.0606,
          9.9587,
          16.385,
          -8.2283,
          3.58,
          true,
          true,
        ),
        _MainlineSignalPrototype(
          -0.0578,
          0.0127,
          0.0708,
          90,
          7.0238,
          7.0238,
          2.0373,
          7.0238,
          0.79,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0219,
          0.0066,
          0.0266,
          95,
          0.0422,
          18.5594,
          12.6377,
          1.0684,
          1.05,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0459,
          0.0318,
          0.0414,
          95.6422,
          5.4476,
          14.911,
          17.3978,
          4.7178,
          4.35,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          0.0303,
          0.0526,
          0.0348,
          88.8021,
          -4.6842,
          45.8431,
          17.3978,
          8.9712,
          6.62,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0305,
          0.0141,
          0.025,
          36.9792,
          4.4873,
          -6.4598,
          30.081,
          5.2368,
          2.05,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0074,
          0.0251,
          0.016,
          14.7887,
          -8.7994,
          -11.6398,
          32.4403,
          1.8586,
          2.88,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0173,
          0.015,
          0.0189,
          31.25,
          -3.0473,
          -0.7265,
          15.9536,
          1.3665,
          1.56,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0386,
          0.0163,
          0.023,
          40.4762,
          -2.3659,
          0.673,
          14.1922,
          -10.8432,
          1.46,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0866,
          0.0528,
          0.0203,
          87.5,
          3.7703,
          3.7703,
          1.996,
          3.7703,
          5.19,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0091,
          0.0021,
          0.0271,
          82.2,
          -5.2715,
          -3.6511,
          18.7466,
          4.2199,
          0.13,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0381,
          0.0098,
          0.0371,
          97.4,
          -0.2204,
          43.4328,
          14.0083,
          5.3136,
          1.64,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0196,
          0.0126,
          0.0077,
          80.9633,
          -4.0006,
          12.4839,
          16.2351,
          -1.4161,
          1.26,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          0.0134,
          0.0001,
          0.0251,
          95.0777,
          -5.3394,
          28.4863,
          12.1834,
          0.2013,
          0.18,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0551,
          0.017,
          0.0388,
          97.9532,
          9.1143,
          27.9361,
          11.6445,
          6.8004,
          2.7,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0221,
          0.0178,
          0.0044,
          39.7321,
          2.2958,
          5.1164,
          14.5427,
          4.9717,
          2.39,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0121,
          0.0091,
          0.0343,
          22.6563,
          -4.5362,
          -1.131,
          14.5427,
          -2.3907,
          0.93,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          0.0007,
          0.0006,
          0.0087,
          78.125,
          -4.7206,
          9.0226,
          7.209,
          0.6101,
          0.08,
          false,
          false,
        ),
      ];

  static const List<_MainlineSignalPrototype> _rightSideSellPrototypes =
      <_MainlineSignalPrototype>[
        _MainlineSignalPrototype(
          0.0076,
          -0.0276,
          -0.0018,
          95.8,
          6.3849,
          10.5236,
          9.6337,
          -3.6894,
          -3.18,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0023,
          -0.039,
          -0.0205,
          93.4,
          4.1925,
          17.7372,
          19.2578,
          -4.1445,
          -4.66,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0112,
          -0.0283,
          -0.0383,
          95.4741,
          17.8144,
          6.7977,
          19.2578,
          -8.6466,
          -3.22,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          0.0191,
          -0.0544,
          -0.0435,
          92.25,
          3.4927,
          34.4422,
          17.1923,
          -6.0892,
          -6.23,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          0.0506,
          -0.0869,
          0.0039,
          96.0606,
          15.7511,
          74.4697,
          13.2143,
          -10.1119,
          -9.68,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.057,
          -0.028,
          0.0113,
          8.4906,
          0.7664,
          2.4383,
          17.8884,
          -6.0101,
          -4.04,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0173,
          -0.0461,
          0.0036,
          50,
          9.5331,
          11.9675,
          16.385,
          -8.0066,
          -5.69,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0757,
          -0.0683,
          -0.0513,
          18.4211,
          -7.1558,
          2.2225,
          16.385,
          -16.385,
          -9.06,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0128,
          -0.0349,
          -0.0267,
          86.6,
          1.351,
          16.7902,
          12.6377,
          -5.6643,
          -4.31,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0162,
          -0.0253,
          -0.0059,
          95.679,
          -0.8449,
          34.4169,
          17.3978,
          -3.3958,
          -2.8,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0038,
          -0.0456,
          -0.0366,
          88.75,
          0.85,
          29.6192,
          17.3978,
          -7.4437,
          -5.37,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0386,
          -0.0228,
          -0.0566,
          94.9405,
          11.2267,
          84.717,
          12.6666,
          -9.6439,
          -2.23,
          true,
          true,
        ),
        _MainlineSignalPrototype(
          0.011,
          -0.0153,
          0.0089,
          23.2955,
          5.5997,
          -5.0586,
          32.4403,
          -1.4092,
          -1.68,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0556,
          -0.0316,
          0.0119,
          0.8333,
          -9.0253,
          -9.0392,
          20.0702,
          -3.6838,
          -4.45,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0032,
          -0.0189,
          -0.0222,
          71.2121,
          7.5187,
          4.5503,
          14.1922,
          0.3229,
          -2.21,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0222,
          -0.055,
          0.0006,
          69.4444,
          6.6589,
          5.2233,
          7.1467,
          -3.2283,
          -6.81,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.001,
          -0.0448,
          -0.0106,
          94.6,
          1.7252,
          29.4392,
          9.582,
          -3.9496,
          -5.31,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0242,
          -0.0367,
          -0.0071,
          96.2,
          5.6354,
          32.5064,
          16.2351,
          -2.8888,
          -4.06,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0086,
          -0.0282,
          -0.0162,
          90.25,
          -9.0326,
          25.1363,
          12.1834,
          -5.4005,
          -3.46,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0129,
          -0.0537,
          0.0152,
          94.9198,
          0.875,
          29.4133,
          11.6445,
          -5.5588,
          -6.22,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          0.0032,
          -0.0071,
          -0.0043,
          60.5469,
          2.0402,
          0.7337,
          10.3087,
          -1.0178,
          -0.8,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0217,
          -0.0098,
          0.0039,
          4.2857,
          -2.7216,
          -6.0741,
          14.5427,
          -3.9642,
          -1.43,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0587,
          -0.049,
          0.0009,
          4.0984,
          -9.9586,
          -6.4019,
          14.2801,
          -5.7873,
          -6.55,
          false,
          false,
        ),
      ];

  static const List<_MainlineSignalPrototype> _leftSideBuyPrototypes =
      <_MainlineSignalPrototype>[
        _MainlineSignalPrototype(
          -0.0004,
          0.0408,
          -0.0532,
          91.8,
          -2.9142,
          3.8572,
          9.6337,
          -2.4765,
          4.84,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0612,
          -0.0097,
          -0.0526,
          77.0833,
          -10.7554,
          0.0288,
          19.2578,
          -7.007,
          -1.92,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0416,
          -0.0177,
          -0.0289,
          87.3656,
          -12.0345,
          43.4007,
          14.1295,
          -8.6914,
          -2.63,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0453,
          -0.0043,
          -0.018,
          3.4247,
          -12.7283,
          -15.4286,
          29.4604,
          -0.0659,
          -1.08,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.029,
          0.0113,
          -0.0103,
          20.1923,
          5.0099,
          6.7523,
          17.8884,
          -7.4547,
          0.98,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0392,
          0.0365,
          -0.0683,
          32.5,
          -1.3243,
          6.1547,
          16.385,
          -10.5844,
          3.85,
          true,
          true,
        ),
        _MainlineSignalPrototype(
          -0.0196,
          0.0126,
          -0.0275,
          90.6,
          -6.5103,
          5.5294,
          17.3978,
          -3.0193,
          1.25,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0405,
          -0.009,
          -0.0299,
          87.3656,
          -12.8329,
          44.0654,
          12.8329,
          -9.4398,
          -1.58,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.1477,
          -0.0921,
          -0.0316,
          0.8197,
          -23.6906,
          -25.7529,
          30.2875,
          -16.1458,
          -12.78,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0549,
          0.023,
          -0.0557,
          27.5,
          -0.3533,
          -0.7724,
          14.1922,
          -11.7047,
          2.04,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.1394,
          0.0203,
          -0.1597,
          50,
          -1.346,
          -1.346,
          1.996,
          -1.346,
          0.66,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.033,
          -0.014,
          -0.0075,
          87,
          -6.9799,
          15.6125,
          10.6078,
          -2.6298,
          -2.08,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0399,
          0.0152,
          -0.0311,
          79.8611,
          -6.7389,
          8.08,
          16.2351,
          -5.3354,
          1.31,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          0.0011,
          0.0228,
          -0.048,
          93.6747,
          7.2087,
          23.9814,
          11.6445,
          -9.2442,
          2.72,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0555,
          0.0033,
          -0.049,
          4.0323,
          -10.2345,
          -6.6887,
          14.5427,
          -7.5174,
          -0.31,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0086,
          0.014,
          -0.0146,
          61.9565,
          -0.6232,
          7.8206,
          7.209,
          -3.0598,
          1.55,
          false,
          false,
        ),
      ];

  static const List<_MainlineSignalPrototype> _leftSideSellPrototypes =
      <_MainlineSignalPrototype>[
        _MainlineSignalPrototype(
          0.0508,
          -0.0111,
          0.031,
          99.4,
          8.3918,
          17.1258,
          9.6337,
          7.535,
          -0.68,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.1157,
          0.0217,
          0.055,
          99.7797,
          20.5599,
          12.4371,
          19.2578,
          15.0499,
          4.02,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.035,
          -0.0039,
          0.0572,
          89.3782,
          -0.5603,
          45.0715,
          17.1923,
          8.6503,
          -0.03,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0807,
          0.0347,
          0.0397,
          43.5,
          8.5103,
          -8.009,
          29.8841,
          8.7991,
          5.13,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.1121,
          0.0096,
          0.0005,
          0.7937,
          -24.2902,
          -26.4252,
          29.4604,
          -14.6021,
          -0.26,
          true,
          true,
        ),
        _MainlineSignalPrototype(
          -0.0743,
          0.0159,
          -0.0246,
          11.8421,
          -9.3873,
          1.3535,
          17.8884,
          -14.6286,
          0.97,
          true,
          false,
        ),
        _MainlineSignalPrototype(
          0.0776,
          0.0008,
          0.053,
          99.8,
          12.795,
          18.6083,
          10.3994,
          11.9311,
          1.06,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0256,
          -0.0046,
          0.0526,
          88.342,
          -2.5562,
          45.1381,
          17.3978,
          8.0937,
          -0.23,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0193,
          -0.0119,
          0.0251,
          14.5833,
          -10.3093,
          -13.1026,
          32.4403,
          2.2298,
          -1.66,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0556,
          -0.0316,
          0.0119,
          0.8333,
          -9.0253,
          -9.0392,
          20.0702,
          -3.6838,
          -4.45,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0426,
          0.031,
          0.0172,
          96.6667,
          13.3221,
          13.3221,
          5.6084,
          9.9014,
          4.22,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0491,
          -0.0004,
          0.0037,
          92.6,
          15.6008,
          1.4075,
          18.7466,
          8.6841,
          0.56,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0329,
          -0.0132,
          0.0221,
          93.7229,
          10.9055,
          -1.5833,
          16.2351,
          2.2601,
          -1.15,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0492,
          -0.0059,
          0.017,
          97.3837,
          1.782,
          25.0563,
          11.6445,
          9.1294,
          -0.08,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          0.0388,
          -0.0179,
          0.0163,
          96.7626,
          5.8354,
          10.4709,
          8.5223,
          2.3369,
          -1.65,
          false,
          false,
        ),
        _MainlineSignalPrototype(
          -0.0587,
          -0.049,
          0.0009,
          4.0984,
          -9.9586,
          -6.4019,
          14.2801,
          -5.7873,
          -6.55,
          false,
          false,
        ),
      ];

  /// 计算主线基因（指数加权动量）。
  ///
  /// [navHistory] 净值历史，按时间升序（最新在末尾）。
  /// 返回值示例：0.1228 表示 12.28%。
  ///
  /// 公式：EWM(span=20, 半衰期约 10 个交易日) 的日涨幅加权平均 × 8.0。
  /// 校准锚点：016371（信澳业绩驱动混合C）2026-04-23 至 04-30 真实数据，RMSE=0.41%。
  static double calcMainlineFactor(List<double> navHistory, {int span = 20}) {
    if (navHistory.length < 2) return 0.0;

    // 每日涨幅序列
    final returns = <double>[];
    for (int i = 1; i < navHistory.length; i++) {
      if (navHistory[i - 1] <= 0) continue;
      final r = (navHistory[i] - navHistory[i - 1]) / navHistory[i - 1];
      returns.add(r);
    }
    if (returns.isEmpty) return 0.0;

    // EWM（指数加权移动平均）
    // span=20 → alpha≈0.095 → 半衰期约 10 个交易日
    final alpha = 2.0 / (span + 1);
    double ewm = returns.first;
    for (int i = 1; i < returns.length; i++) {
      ewm = alpha * returns[i] + (1 - alpha) * ewm;
    }

    // 缩放因子 k=8.0（对齐旺柴小馆真实系统）
    return (ewm * 8.0).clamp(-1.0, 10.0);
  }

  /// 计算主线基因全序列（用于图表绘制）。
  ///
  /// 返回与 [navHistory] 等长的序列，每个位置对应截至该日的前视因子。
  /// 前 span+1 个点可能为 0（预热不足）。
  @visibleForTesting
  static List<double> calcMainlineFactorSeries(
    List<double> navHistory, {
    int span = 20,
  }) {
    if (navHistory.isEmpty) {
      return const <double>[];
    }
    final alpha = 2.0 / (span + 1);
    final series = <double>[0.0];
    double? ewm;
    for (var i = 1; i < navHistory.length; i += 1) {
      final previous = navHistory[i - 1];
      if (previous <= 0) {
        series.add(ewm == null ? 0.0 : (ewm * 8.0).clamp(-1.0, 10.0));
        continue;
      }
      final currentReturn = (navHistory[i] - previous) / previous;
      ewm = ewm == null
          ? currentReturn
          : alpha * currentReturn + (1 - alpha) * ewm;
      series.add((ewm * 8.0).clamp(-1.0, 10.0));
    }
    return series;
  }

  MainlineFundSignalSnapshot buildSnapshot(
    FundSnapshot snapshot, {
    MainlineMarketInput? market,
  }) {
    return buildSnapshotFromHistory(snapshot, market: market);
  }

  @visibleForTesting
  MainlineFundSignalSnapshot buildSnapshotFromHistory(
    FundSnapshot snapshot, {
    MainlineMarketInput? market,
  }) {
    final rawHistory = _sortedHistory(snapshot.navHistory);
    final analysisStartIndex = _analysisStartIndex(rawHistory);
    final chartStartIndex = _displayStartIndex(rawHistory);
    final history = rawHistory.sublist(analysisStartIndex);
    final latestPoint = rawHistory.isEmpty ? null : rawHistory.last;
    final useHistoryLatest = _isAfterDate(
      latestPoint?.date,
      snapshot.latestNavDate,
    );
    final latestNav = useHistoryLatest
        ? latestPoint?.unitNav
        : snapshot.latestNav ?? latestPoint?.unitNav;
    final latestNavDate = useHistoryLatest
        ? latestPoint?.date
        : snapshot.latestNavDate ?? latestPoint?.date;
    final latestChangePct = useHistoryLatest
        ? latestPoint?.changePct ??
              snapshot.estimatedChangePct ??
              snapshot.dailyReturn ??
              _latestPointChangePct(rawHistory)
        : snapshot.estimatedChangePct ??
              snapshot.dailyReturn ??
              latestPoint?.changePct ??
              _latestPointChangePct(rawHistory);
    final capability = _capabilityForCount(history.length);
    final thresholds = _thresholdsFor(history, snapshot.type);

    if (history.length < 2 || latestNav == null || latestNav <= 0) {
      return MainlineFundSignalSnapshot(
        code: snapshot.code,
        name: snapshot.name,
        fundType: snapshot.type,
        capability: MainlineDataCapability.basicOnly,
        status: MainlineSignalStatus.insufficient,
        marketState: MainlineMarketState.insufficient,
        conclusion: '数据不足，先仅展示基础净值。',
        rationale: '当前净值历史不足，无法计算完整的分位、动量和回测。',
        navPointCount: history.length,
        latestNav: latestNav,
        latestNavDate: latestNavDate,
        latestChangePct: latestChangePct,
        riskLabel: '数据不足',
        marketContext: _buildMarketContext(
          metrics: null,
          marketState: MainlineMarketState.insufficient,
          latestNavDate: latestNavDate,
          market: market,
        ),
        signalCards: const <MainlineSignalCard>[],
        backtests: const <MainlineBacktestSummary>[],
        trades: const <MainlineTradeRecord>[],
        chartPoints: _chartPoints(
          rawHistory,
          displayStartIndex: chartStartIndex,
        ),
      );
    }

    final metrics = _buildMetrics(
      rawHistory,
      latestNav,
      thresholds,
      displayStartIndex: analysisStartIndex,
      chartStartIndex: chartStartIndex,
    );
    final marketState = _resolveMarketState(
      metrics: metrics,
      capability: capability,
      market: market,
    );
    final status = _resolveStatus(
      metrics: metrics,
      capability: capability,
      marketState: marketState,
    );
    final marketContext = _buildMarketContext(
      metrics: metrics,
      marketState: marketState,
      latestNavDate: latestNavDate,
      market: market,
    );
    final signalCards = _buildSignalCards(
      metrics,
      status,
      marketState,
      latestChangePct,
      capability,
      marketContext,
    );
    final fullSignal = capability == MainlineDataCapability.full;
    final backtests = fullSignal
        ? _buildBacktests(
            rawHistory,
            thresholds,
            tradeStartIndex: analysisStartIndex,
          )
        : const <MainlineBacktestSummary>[];
    final trades = fullSignal
        ? backtests.expand((summary) => summary.records).toList()
        : const <MainlineTradeRecord>[];

    return MainlineFundSignalSnapshot(
      code: snapshot.code,
      name: snapshot.name,
      fundType: snapshot.type,
      capability: capability,
      status: status,
      marketState: marketState,
      conclusion: _conclusionForState(marketState, status, capability),
      rationale: _rationaleForStatus(
        metrics,
        status,
        marketState,
        marketContext,
      ),
      navPointCount: history.length,
      latestNav: latestNav,
      latestNavDate: latestNavDate,
      latestChangePct: latestChangePct,
      percentile250: metrics.percentile250,
      momentum20: metrics.momentum20,
      momentum60: metrics.momentum60,
      volatility20: metrics.volatility20,
      drawdown120: metrics.drawdown120,
      ma20: metrics.ma20,
      ma60: metrics.ma60,
      riskLabel: _riskLabel(metrics, status, marketState),
      marketContext: marketContext,
      signalCards: signalCards,
      backtests: backtests,
      trades: trades,
      chartPoints: metrics.chartPoints,
    );
  }

  List<MainlineCandidateFund> buildCandidates(
    Iterable<MainlineFundSignalSnapshot> snapshots,
  ) {
    final candidates = snapshots
        .where((snapshot) => snapshot.capability == MainlineDataCapability.full)
        .map((snapshot) => _candidateFromSnapshot(snapshot))
        .whereType<MainlineCandidateFund>()
        .toList();
    candidates.sort((left, right) {
      final scoreCompare = right.score.compareTo(left.score);
      if (scoreCompare != 0) {
        return scoreCompare;
      }
      return left.code.compareTo(right.code);
    });
    return candidates.take(6).toList();
  }

  @visibleForTesting
  List<MainlineBacktestSummary> buildBacktests(FundSnapshot snapshot) {
    final history = _sortedHistory(snapshot.navHistory);
    if (history.length < 2) {
      return const <MainlineBacktestSummary>[];
    }
    return _buildBacktests(history, _thresholdsFor(history, snapshot.type));
  }

  MainlineDataCapability _capabilityForCount(int count) {
    if (count >= 250) {
      return MainlineDataCapability.full;
    }
    if (count >= 120) {
      return MainlineDataCapability.partialSignal;
    }
    if (count >= 80) {
      return MainlineDataCapability.shortSignal;
    }
    return MainlineDataCapability.basicOnly;
  }

  _MainlineMetrics _buildMetrics(
    List<FundNavPoint> history,
    double latestNav,
    _MainlineThresholds thresholds, {
    int displayStartIndex = 0,
    int? chartStartIndex,
  }) {
    final displayHistory = history.sublist(
      displayStartIndex.clamp(0, history.length),
    );
    final window250 = _lastPoints(displayHistory, 250);
    final window120 = _pointsWithinCalendarDays(displayHistory, 120);
    final window60 = _pointsWithinCalendarDays(displayHistory, 78);
    final window20 = _pointsWithinCalendarDays(displayHistory, 22);
    final window5 = _lastPoints(displayHistory, 5);

    final ma20 = _average(window20);
    final ma60 = _average(window60);
    final momentum20 = _returnPct(window20);
    final momentum60 = _returnPct(window60);
    final volatility20 = _volatilityPct(window20);
    final drawdown120 = _drawdownPct(window120);
    final percentile250 = _percentileRank(window250, latestNav);
    final fiveDayReturn = _returnPct(window5);
    final goldenCross = _isGoldenCross(displayHistory);

    final oversoldSignal =
        (drawdown120 ?? 0) > thresholds.oversoldDrawdownPct &&
        (fiveDayReturn ?? 0) < -thresholds.oversoldFiveDayDropPct;
    final overheatedSignal =
        (percentile250 ?? 0) > thresholds.overheatedPercentile ||
        (momentum20 ?? 0) > thresholds.overheatedMomentum20Pct;
    final startingSignal =
        goldenCross ||
        ((momentum20 ?? 0) > thresholds.startMomentum20Pct &&
            (momentum60 ?? 0) > thresholds.startMomentum60Pct);
    final safeSignal =
        (percentile250 ?? 100) < thresholds.safePercentile &&
        (drawdown120 ?? 0) < thresholds.oversoldDrawdownPct &&
        ma20 != null &&
        ma60 != null &&
        ma20 >= ma60;
    final trendBroken = ma20 != null && ma60 != null && ma20 < ma60;
    final holdingSignal =
        _hasRecentStart(displayHistory, thresholds) &&
        !oversoldSignal &&
        !trendBroken;

    final navs = history.map((p) => p.unitNav).toList();
    final factorSeries = calcMainlineFactorSeries(navs);
    final mainlineFactor = factorSeries.isEmpty ? 0.0 : factorSeries.last;
    final previousMainlineFactor = factorSeries.length >= 2
        ? factorSeries[factorSeries.length - 2]
        : 0.0;

    return _MainlineMetrics(
      latestNav: latestNav,
      percentile250: percentile250,
      momentum20: momentum20,
      momentum60: momentum60,
      volatility20: volatility20,
      drawdown120: drawdown120,
      ma20: ma20,
      ma60: ma60,
      fiveDayReturn: fiveDayReturn,
      mainlineFactor: mainlineFactor,
      previousMainlineFactor: previousMainlineFactor,
      oversoldSignal: oversoldSignal,
      overheatedSignal: overheatedSignal,
      startingSignal: startingSignal,
      safeSignal: safeSignal,
      holdingSignal: holdingSignal,
      chartPoints: _chartPoints(
        history,
        factorSeries: factorSeries,
        displayStartIndex: chartStartIndex ?? displayStartIndex,
      ),
    );
  }

  MainlineSignalStatus _resolveStatus({
    required _MainlineMetrics metrics,
    required MainlineDataCapability capability,
    required MainlineMarketState marketState,
  }) {
    if (capability == MainlineDataCapability.basicOnly) {
      return MainlineSignalStatus.insufficient;
    }
    final factor = metrics.mainlineFactor;
    final prevFactor = metrics.previousMainlineFactor;
    // 因子方向转升 → 启动信号
    if (factor > prevFactor &&
        factor > kOversoldThreshold &&
        factor < kOverheatThreshold) {
      if (factor > kStartThreshold) return MainlineSignalStatus.starting;
      return MainlineSignalStatus.safe;
    }
    if (factor > kOverheatThreshold) {
      if (marketState == MainlineMarketState.trueOverheated) {
        return MainlineSignalStatus.overheated;
      }
      return MainlineSignalStatus.holding;
    }
    if (factor > kStartThreshold) return MainlineSignalStatus.holding;
    if (factor > kSafeThreshold) return MainlineSignalStatus.safe;
    if (factor > kOversoldThreshold) return MainlineSignalStatus.watch;
    return MainlineSignalStatus.oversold;
  }

  MainlineMarketState _resolveMarketState({
    required _MainlineMetrics metrics,
    required MainlineDataCapability capability,
    MainlineMarketInput? market,
  }) {
    if (capability == MainlineDataCapability.basicOnly) {
      return MainlineMarketState.insufficient;
    }
    final factor = metrics.mainlineFactor;
    final prevFactor = metrics.previousMainlineFactor;
    if (factor > kOverheatThreshold) {
      // 因子虽热，但市场/持仓共振仍强 → 高位强势；否则真过热
      final marketStrong = _isMarketContextStrong(market);
      final holdingStrong = _holdingSyncScore(market) >= 55;
      if (marketStrong || holdingStrong) {
        return MainlineMarketState.highPositionStrong;
      }
      return MainlineMarketState.trueOverheated;
    }
    if (factor > kStartThreshold) {
      if (factor > prevFactor) return MainlineMarketState.trendStarting;
      return MainlineMarketState.trendHolding;
    }
    if (factor > kSafeThreshold) return MainlineMarketState.lowRepair;
    return MainlineMarketState.watch;
  }

  List<MainlineSignalCard> _buildSignalCards(
    _MainlineMetrics metrics,
    MainlineSignalStatus status,
    MainlineMarketState marketState,
    double? latestChangePct,
    MainlineDataCapability capability,
    MainlineMarketContext marketContext,
  ) {
    if (capability == MainlineDataCapability.basicOnly) {
      return const <MainlineSignalCard>[];
    }
    if (capability == MainlineDataCapability.shortSignal) {
      return <MainlineSignalCard>[
        MainlineSignalCard(
          label: '价格信号',
          title: latestChangePct == null
              ? '未知'
              : latestChangePct >= 0
              ? '正常'
              : '承压',
          caption: latestChangePct == null
              ? '未获取最新涨跌'
              : '最新涨跌 ${_signedNumber(latestChangePct)}%',
          tone: latestChangePct == null || latestChangePct >= 0
              ? 'positive'
              : 'warning',
          score: latestChangePct,
        ),
        MainlineSignalCard(
          label: '波动信号',
          title: _volatilityTitle(metrics.volatility20),
          caption: metrics.volatility20 == null
              ? '样本不足，无法计算波动'
              : '20日波动 ${_signedNumber(metrics.volatility20)}%',
          tone: _toneForVolatility(metrics.volatility20),
          score: metrics.volatility20,
        ),
        MainlineSignalCard(
          label: '动量信号',
          title: metrics.startingSignal ? '启动' : '观察',
          caption: metrics.ma20 == null || metrics.ma60 == null
              ? '均线样本不足'
              : 'MA20 ${_signedNumber(metrics.ma20)} / MA60 ${_signedNumber(metrics.ma60)}',
          tone: metrics.startingSignal ? 'positive' : 'calm',
          score: metrics.momentum20,
        ),
      ];
    }
    return <MainlineSignalCard>[
      MainlineSignalCard(
        label: '主线基因',
        title: _mainlineFactorTitle(metrics.mainlineFactor),
        caption: _mainlineFactorCaption(metrics.mainlineFactor, marketState),
        tone: _toneForMainlineFactor(metrics.mainlineFactor),
        score: metrics.mainlineFactor,
      ),
      MainlineSignalCard(
        label: '价格信号',
        title: latestChangePct == null
            ? '未知'
            : latestChangePct >= 0
            ? '正常'
            : '承压',
        caption: latestChangePct == null
            ? '未获取最新涨跌'
            : '最新涨跌 ${_signedNumber(latestChangePct)}%',
        tone: latestChangePct == null || latestChangePct >= 0
            ? 'positive'
            : 'warning',
        score: latestChangePct,
      ),
      MainlineSignalCard(
        label: '波动信号',
        title: _volatilityTitle(metrics.volatility20),
        caption: metrics.volatility20 == null
            ? '样本不足，无法计算波动'
            : '20日波动 ${_signedNumber(metrics.volatility20)}%',
        tone: _toneForVolatility(metrics.volatility20),
        score: metrics.volatility20,
      ),
      MainlineSignalCard(
        label: '动量信号',
        title: _momentumTitle(
          metrics.mainlineFactor,
          metrics.previousMainlineFactor,
        ),
        caption:
            '主线基因 ${_signedNumber(metrics.mainlineFactor * 100)}%'
            '（前日 ${_signedNumber(metrics.previousMainlineFactor * 100)}%）',
        tone: _momentumTone(
          metrics.mainlineFactor,
          metrics.previousMainlineFactor,
        ),
        score: metrics.mainlineFactor - metrics.previousMainlineFactor,
      ),
      MainlineSignalCard(
        label: '技术信号',
        title: _technicalTitle(metrics.mainlineFactor),
        caption: metrics.drawdown120 == null
            ? '缺少回撤样本'
            : '120日回撤 ${_signedNumber(metrics.drawdown120)}%',
        tone: _toneForMainlineFactor(metrics.mainlineFactor),
        score: metrics.drawdown120,
      ),
    ];
  }

  String _conclusionForState(
    MainlineMarketState marketState,
    MainlineSignalStatus status,
    MainlineDataCapability capability,
  ) {
    if (capability == MainlineDataCapability.basicOnly) {
      return '数据不足，先仅展示基础净值。';
    }
    if (capability == MainlineDataCapability.shortSignal) {
      return '样本不足，先看短线动量和波动。';
    }
    if (capability == MainlineDataCapability.partialSignal) {
      return '样本不足，已可参考回撤和部分信号。';
    }
    switch (marketState) {
      case MainlineMarketState.highPositionStrong:
        return '高位强势，右侧不追。';
      case MainlineMarketState.trueOverheated:
        return '真过热，先收缩风险。';
      case MainlineMarketState.trendStarting:
        return '趋势启动，可小仓验证趋势。';
      case MainlineMarketState.trendHolding:
        return '趋势持有，跟踪风控不追高。';
      case MainlineMarketState.lowRepair:
        return '低位修复，等待确认。';
      case MainlineMarketState.watch:
        return '当前信号中性，暂以观察为主。';
      case MainlineMarketState.insufficient:
        return '数据不足，先仅展示基础净值。';
    }
  }

  String _rationaleForStatus(
    _MainlineMetrics metrics,
    MainlineSignalStatus status,
    MainlineMarketState marketState,
    MainlineMarketContext marketContext,
  ) {
    final parts = <String>[];
    if (metrics.percentile250 != null) {
      parts.add('250日分位 ${_signedNumber(metrics.percentile250)}');
    }
    if (metrics.momentum20 != null) {
      parts.add('20日动量 ${_signedNumber(metrics.momentum20)}%');
    }
    if (metrics.momentum60 != null) {
      parts.add('60日动量 ${_signedNumber(metrics.momentum60)}%');
    }
    if (metrics.drawdown120 != null) {
      parts.add('120日回撤 ${_signedNumber(metrics.drawdown120)}%');
    }
    if (metrics.ma20 != null && metrics.ma60 != null) {
      parts.add(
        'MA20 ${_signedNumber(metrics.ma20)} / MA60 ${_signedNumber(metrics.ma60)}',
      );
    }
    if (marketContext.summary.trim().isNotEmpty) {
      parts.add(marketContext.summary);
    }
    final suffix = parts.isEmpty ? '' : '，${parts.join('，')}';
    return '${mainlineMarketStateLabel(marketState)}已按趋势状态与交易动作分层裁决，规则信号为${mainlineSignalStatusLabel(status)}$suffix。';
  }

  String _riskLabel(
    _MainlineMetrics metrics,
    MainlineSignalStatus status,
    MainlineMarketState marketState,
  ) {
    if (status == MainlineSignalStatus.oversold) {
      return '偏高';
    }
    if (marketState == MainlineMarketState.trueOverheated) {
      return '过热';
    }
    if (marketState == MainlineMarketState.highPositionStrong ||
        metrics.overheatedSignal) {
      return '偏热';
    }
    if (metrics.drawdown120 != null && metrics.drawdown120! > 18) {
      return '偏高';
    }
    if (metrics.volatility20 != null && metrics.volatility20! > 6) {
      return '中高';
    }
    return '中等';
  }

  // 旧版复合评分（0-100），保留用于与新版 EWM 主线基因对比参考。
  // ignore: unused_element
  double _mainlineGeneScore(
    _MainlineMetrics metrics,
    MainlineMarketContext marketContext,
  ) {
    var score = 50.0;
    score += ((metrics.momentum20 ?? 0) * 1.5).clamp(-18, 24);
    score += ((metrics.momentum60 ?? 0) * 0.6).clamp(-16, 22);
    if (metrics.ma20 != null && metrics.ma60 != null && metrics.ma60! > 0) {
      score += ((metrics.ma20! / metrics.ma60! - 1) * 100 * 2.0).clamp(-12, 16);
    }
    final percentile = metrics.percentile250;
    if (percentile != null) {
      if (percentile > 88) {
        score -= (percentile - 88) * 0.9;
      } else if (percentile > 60) {
        score -= (percentile - 60) * 0.15;
      } else if (percentile < 35) {
        score += (35 - percentile) * 0.18;
      }
    }
    score -= ((metrics.volatility20 ?? 0) * 0.7).clamp(0, 8);
    score -= ((metrics.drawdown120 ?? 0) * 0.25).clamp(0, 12);
    score += ((marketContext.holdingSyncScore ?? 0) * 0.18).clamp(0, 18);
    final sectorChange = marketContext.sectorChangePct;
    if (sectorChange != null) {
      score += (sectorChange * 1.8).clamp(-10, 10);
    }
    final leaderChange = marketContext.sectorLeaderChangePct;
    if (leaderChange != null) {
      score += (leaderChange * 0.8).clamp(-8, 8);
    }
    return score.clamp(0, 100);
  }

  MainlineMarketContext _buildMarketContext({
    required _MainlineMetrics? metrics,
    required MainlineMarketState marketState,
    required String? latestNavDate,
    MainlineMarketInput? market,
  }) {
    final sector = market?.sectorSnapshot;
    final holdingScore = _holdingSyncScore(market);
    final overlapCount = _overlapCount(market);
    final holdingCount = market?.holdingFocusStocks.length ?? 0;
    final leaderCount = market?.sectorLeaderStocks.length ?? 0;
    final marketDate = _marketDateLabel(market);
    final fundDate = latestNavDate?.trim().isNotEmpty == true
        ? latestNavDate!.trim()
        : '未知';
    final stale = _isMarketDateStale(
      fundDate: latestNavDate,
      marketDate: marketDate,
      marketUpdatedAt: market?.marketUpdatedAt,
    );
    final holdingSyncLabel = holdingScore >= 70
        ? '高同步'
        : holdingScore >= 45
        ? '有同步'
        : holdingScore > 0
        ? '弱同步'
        : '未确认';
    final holdingSyncSummary = overlapCount > 0
        ? '持仓代表股与今日板块龙头重合 $overlapCount 只，$holdingSyncLabel。'
        : holdingCount > 0 && leaderCount > 0
        ? '持仓代表股与今日板块龙头暂未明显重合。'
        : '持仓代表股或今日板块龙头数据不足。';
    final sectorLine = sector == null
        ? '板块行情暂未刷新'
        : '${sector.name}${_signedNumber(sector.changePct)}%，今日板块龙头${sector.leadingStockName?.trim().isNotEmpty == true ? sector.leadingStockName!.trim() : '未确认'}${_signedNumber(sector.leadingStockChangePct)}%。';
    final trendLine = switch (marketState) {
      MainlineMarketState.highPositionStrong => '净值处在高位，趋势和市场语境仍偏强。',
      MainlineMarketState.trueOverheated => '净值处在高位，趋势或市场语境已经降温。',
      MainlineMarketState.trendStarting => '趋势开始转强，仍需市场继续确认。',
      MainlineMarketState.trendHolding => '趋势仍在，短线热度只影响交易动作。',
      MainlineMarketState.lowRepair => '处在修复观察区，先看企稳强度。',
      MainlineMarketState.watch => '暂无足够共振，先观察。',
      MainlineMarketState.insufficient => '净值样本不足，市场语境只作参考。',
    };
    final overheatHint =
        metrics?.overheatedSignal == true &&
            marketState == MainlineMarketState.highPositionStrong
        ? '短线偏热不等于趋势坏掉。'
        : '';
    final summary = <String>[
      trendLine,
      sectorLine,
      holdingSyncSummary,
      if (stale) '净值日期和市场日期不同步，请注意数据滞后。',
      if (overheatHint.isNotEmpty) overheatHint,
    ].join(' ');
    return MainlineMarketContext(
      summary: summary,
      fundSnapshotDateLabel: fundDate,
      marketSnapshotDateLabel: marketDate,
      sectorName: sector?.name ?? '',
      sectorChangePct: sector?.changePct,
      sectorLeaderName: sector?.leadingStockName ?? '',
      sectorLeaderChangePct: sector?.leadingStockChangePct,
      holdingSyncLabel: holdingSyncLabel,
      holdingSyncSummary: holdingSyncSummary,
      holdingSyncScore: holdingScore,
      overlapCount: overlapCount,
      holdingFocusCount: holdingCount,
      sectorLeaderCount: leaderCount,
      marketStale: stale,
    );
  }

  bool _isMarketContextStrong(MainlineMarketInput? market) {
    final sector = market?.sectorSnapshot;
    if (sector == null) {
      return false;
    }
    var count = 0;
    if ((sector.changePct ?? 0) > 0) count++;
    if ((sector.leadingStockChangePct ?? 0) > 0) count++;
    if ((sector.upCount ?? 0) >= (sector.downCount ?? 0)) count++;
    return count >= 2;
  }

  double _holdingSyncScore(MainlineMarketInput? market) {
    if (market == null) {
      return 0;
    }
    final holdingCodes = market.holdingFocusStocks
        .map((stock) => stock.code.trim())
        .where((code) => code.isNotEmpty)
        .toSet();
    final leaderCodes = market.sectorLeaderStocks
        .map((stock) => stock.code.trim())
        .where((code) => code.isNotEmpty)
        .toSet();
    final overlap = holdingCodes.intersection(leaderCodes).length;
    var score = 0.0;
    if (holdingCodes.isNotEmpty) {
      score += (overlap / holdingCodes.length).clamp(0, 1) * 60;
    }
    final quoteCodes = market.holdingQuotes
        .where((quote) => (quote.changePct ?? 0) > 0)
        .map((quote) => quote.code.trim())
        .where((code) => code.isNotEmpty)
        .toSet();
    if (holdingCodes.isNotEmpty) {
      score +=
          (quoteCodes.intersection(holdingCodes).length / holdingCodes.length)
              .clamp(0, 1) *
          30;
    }
    if (_isMarketContextStrong(market)) {
      score += 10;
    }
    return score.clamp(0, 100);
  }

  int _overlapCount(MainlineMarketInput? market) {
    if (market == null) {
      return 0;
    }
    final holdingCodes = market.holdingFocusStocks
        .map((stock) => stock.code.trim())
        .where((code) => code.isNotEmpty)
        .toSet();
    final leaderCodes = market.sectorLeaderStocks
        .map((stock) => stock.code.trim())
        .where((code) => code.isNotEmpty)
        .toSet();
    return holdingCodes.intersection(leaderCodes).length;
  }

  String _marketDateLabel(MainlineMarketInput? market) {
    final sectorQuoteTime = market?.sectorSnapshot?.quoteTime?.trim() ?? '';
    if (sectorQuoteTime.isNotEmpty) {
      return _quoteTimeLabel(sectorQuoteTime);
    }
    final quoteTime =
        market?.holdingQuotes
            .map((quote) => quote.quoteTime?.trim() ?? '')
            .firstWhere((value) => value.isNotEmpty, orElse: () => '') ??
        '';
    if (quoteTime.isNotEmpty) {
      return _quoteTimeLabel(quoteTime);
    }
    final updatedAt = market?.marketUpdatedAt;
    if (updatedAt != null) {
      return formatCnDate(updatedAt.toLocal());
    }
    return '未刷新';
  }

  String _quoteTimeLabel(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return '未刷新';
    }
    if (trimmed.length >= 8 && RegExp(r'^\d{8}').hasMatch(trimmed)) {
      return '${trimmed.substring(0, 4)}-${trimmed.substring(4, 6)}-${trimmed.substring(6, 8)}';
    }
    final epoch = int.tryParse(trimmed);
    if (epoch != null && trimmed.length >= 10) {
      return formatCnDate(
        DateTime.fromMillisecondsSinceEpoch(epoch * 1000).toLocal(),
      );
    }
    if (trimmed.length >= 10 &&
        RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(trimmed)) {
      return trimmed.substring(0, 10);
    }
    return trimmed;
  }

  bool _isMarketDateStale({
    required String? fundDate,
    required String marketDate,
    required DateTime? marketUpdatedAt,
  }) {
    final fund = DateTime.tryParse(fundDate ?? '');
    final market = DateTime.tryParse(marketDate);
    if (fund == null) {
      return false;
    }
    if (market != null) {
      return fund.difference(market).inDays.abs() >= 1;
    }
    if (marketUpdatedAt != null) {
      final local = DateTime(
        marketUpdatedAt.toLocal().year,
        marketUpdatedAt.toLocal().month,
        marketUpdatedAt.toLocal().day,
      );
      return fund.difference(local).inDays.abs() >= 1;
    }
    return false;
  }

  String _candidateSignal(MainlineFundSignalSnapshot snapshot) {
    switch (snapshot.marketState) {
      case MainlineMarketState.highPositionStrong:
        return '高位强势，不追高';
      case MainlineMarketState.trueOverheated:
        return '真过热，先防守';
      case MainlineMarketState.trendHolding:
        return '趋势仍在持有区';
      case MainlineMarketState.trendStarting:
        return '趋势重新启动';
      case MainlineMarketState.lowRepair:
        return '低位修复观察';
      case MainlineMarketState.watch:
      case MainlineMarketState.insufficient:
        break;
    }
    switch (snapshot.status) {
      case MainlineSignalStatus.oversold:
        return '超跌等待确认';
      case MainlineSignalStatus.overheated:
        return '短线拥挤';
      case MainlineSignalStatus.holding:
      case MainlineSignalStatus.starting:
        return '主线因子走强';
      case MainlineSignalStatus.safe:
        return '左侧区间回踩';
      case MainlineSignalStatus.watch:
        return '中性观察';
      case MainlineSignalStatus.insufficient:
        return '样本不足';
    }
  }

  String _candidateTagForSnapshot(MainlineFundSignalSnapshot snapshot) {
    switch (snapshot.marketState) {
      case MainlineMarketState.highPositionStrong:
        return '高位强势';
      case MainlineMarketState.trueOverheated:
        return '真过热';
      case MainlineMarketState.trendStarting:
        return '启动';
      case MainlineMarketState.trendHolding:
        return '持有';
      case MainlineMarketState.lowRepair:
        return '修复';
      case MainlineMarketState.watch:
        return '观察';
      case MainlineMarketState.insufficient:
        return '不足';
    }
  }

  String _toneForMarketState(MainlineMarketState state) {
    switch (state) {
      case MainlineMarketState.highPositionStrong:
        return 'warning';
      case MainlineMarketState.trueOverheated:
        return 'danger';
      case MainlineMarketState.trendStarting:
      case MainlineMarketState.trendHolding:
      case MainlineMarketState.lowRepair:
        return 'positive';
      case MainlineMarketState.watch:
      case MainlineMarketState.insufficient:
        return 'calm';
    }
  }

  String _toneForVolatility(double? volatility20) {
    if (volatility20 == null) {
      return 'calm';
    }
    if (volatility20 >= 6) {
      return 'warning';
    }
    return 'positive';
  }

  String _volatilityTitle(double? volatility20) {
    if (volatility20 == null) {
      return '波动不足';
    }
    if (volatility20 >= 6) {
      return '触发';
    }
    if (volatility20 >= 3) {
      return '正常';
    }
    return '平稳';
  }

  String _mainlineFactorTitle(double factor) {
    if (factor > kOverheatThreshold) return '过热';
    if (factor > kStartThreshold) return '启动';
    if (factor > kSafeThreshold) return '安全';
    if (factor > kOversoldThreshold) return '低位';
    return '超跌';
  }

  String _mainlineFactorCaption(double factor, MainlineMarketState state) {
    final pct = (factor * 100).toStringAsFixed(2);
    final band = factor > kOverheatThreshold
        ? '过热区'
        : factor > kStartThreshold
        ? '启动区'
        : factor > kSafeThreshold
        ? '安全区'
        : factor > kOversoldThreshold
        ? '低位区'
        : '超跌区';
    final dir = factor > 0 ? '正动量' : '负动量';
    return '主线基因 $pct%（$dir），处在$band';
  }

  String _toneForMainlineFactor(double factor) {
    if (factor > kOverheatThreshold) return 'danger';
    if (factor > kStartThreshold) return 'positive';
    if (factor > kSafeThreshold) return 'positive';
    if (factor > kOversoldThreshold) return 'warning';
    return 'danger';
  }

  String _momentumTitle(double factor, double prevFactor) {
    if (factor > kOverheatThreshold) return '过热';
    if (factor > prevFactor) return '转强';
    if (factor < prevFactor) return '转弱';
    return '持平';
  }

  String _momentumTone(double factor, double prevFactor) {
    if (factor > kOverheatThreshold) return 'danger';
    if (factor > prevFactor) return 'positive';
    if (factor < prevFactor) return 'warning';
    return 'calm';
  }

  String _technicalTitle(double factor) {
    if (factor > kOverheatThreshold) return '过热';
    if (factor > kStartThreshold) return '高位强势';
    if (factor > kSafeThreshold) return '安全持有';
    if (factor > kOversoldThreshold) return '低位观察';
    return '超跌区间';
  }

  MainlineCandidateFund? _candidateFromSnapshot(
    MainlineFundSignalSnapshot snapshot,
  ) {
    if (snapshot.capability == MainlineDataCapability.basicOnly) {
      return null;
    }
    final score = _candidateScore(snapshot);
    return MainlineCandidateFund(
      code: snapshot.code,
      name: snapshot.name,
      tag: _candidateTagForSnapshot(snapshot),
      signal: _candidateSignal(snapshot),
      score: score,
      changePct: snapshot.latestChangePct,
      tone: _toneForMarketState(snapshot.marketState),
    );
  }

  int _candidateScore(MainlineFundSignalSnapshot snapshot) {
    var score = 50.0;
    final percentile = snapshot.percentile250;
    if (percentile != null) {
      score += (100 - percentile) * 0.32;
    }
    final momentum20 = snapshot.momentum20;
    if (momentum20 != null) {
      score += momentum20 * 0.8;
    }
    final momentum60 = snapshot.momentum60;
    if (momentum60 != null) {
      score += momentum60 * 0.35;
    }
    final volatility20 = snapshot.volatility20;
    if (volatility20 != null) {
      score -= volatility20 * 0.6;
    }
    final drawdown120 = snapshot.drawdown120;
    if (drawdown120 != null) {
      score -= drawdown120 * 0.45;
    }
    score += (snapshot.marketContext.holdingSyncScore ?? 0) * 0.18;
    final sectorChange = snapshot.marketContext.sectorChangePct;
    if (sectorChange != null) {
      score += (sectorChange * 1.6).clamp(-8, 8);
    }
    final leaderChange = snapshot.marketContext.sectorLeaderChangePct;
    if (leaderChange != null) {
      score += (leaderChange * 0.7).clamp(-6, 6);
    }
    switch (snapshot.status) {
      case MainlineSignalStatus.oversold:
        score += 5;
        break;
      case MainlineSignalStatus.overheated:
        score -= 12;
        break;
      case MainlineSignalStatus.holding:
        score += 10;
        break;
      case MainlineSignalStatus.starting:
        score += 8;
        break;
      case MainlineSignalStatus.safe:
        score += 6;
        break;
      case MainlineSignalStatus.watch:
        break;
      case MainlineSignalStatus.insufficient:
        score = 0;
        break;
    }
    return score.round().clamp(0, 100);
  }

  List<MainlineBacktestSummary> _buildBacktests(
    List<FundNavPoint> history,
    _MainlineThresholds thresholds, {
    int tradeStartIndex = 0,
  }) {
    final start = tradeStartIndex.clamp(0, history.length);
    final tradeHistory = start == 0 ? history : history.sublist(start);
    // 图表因子可以用完整历史预热；回测交易只看当前分析窗口，
    // 避免 2022/2023 的旧 regime 改写 2025 之后的信号触发点。
    final states = _buildStates(tradeHistory, thresholds);
    var rightSide = _runBacktest(
      states,
      thresholds: thresholds,
      strategyName: '右侧 · 乘胜追击',
      stance: '主线基因上穿启动线顺势跟随',
      startIndex: 0,
      entryCondition: _isRightSideBuySignal,
      exitCondition: _isRightSideSellSignal,
      minHoldingDays: thresholds.rightMinHoldingDays,
      cooldownDays: thresholds.rightCooldownDays,
    );
    var leftSide = _runBacktest(
      states,
      thresholds: thresholds,
      strategyName: '左侧 · 低估埋伏',
      stance: '主线基因跌破超跌线后的低估埋伏',
      startIndex: 0,
      entryCondition: _isLeftSideBuySignal,
      exitCondition: _isLeftSideSellSignal,
      minHoldingDays: thresholds.leftMinHoldingDays,
      cooldownDays: thresholds.leftCooldownDays,
      exitOnSignalDayWhen: _isLeftSideSameDaySellSignal,
    );
    if (_needsDynamicBacktest(rightSide, states)) {
      rightSide = _runBacktest(
        states,
        thresholds: thresholds,
        strategyName: '右侧 · 乘胜追击',
        stance: '主线基因上穿启动线顺势跟随',
        startIndex: 0,
        entryCondition: _isRightSideBuySignalDynamic,
        exitCondition: _isRightSideSellSignalDynamic,
        minHoldingDays: thresholds.rightMinHoldingDays,
        cooldownDays: math.max(thresholds.rightCooldownDays, 4),
      );
    }
    if (_needsDynamicBacktest(leftSide, states)) {
      leftSide = _runBacktest(
        states,
        thresholds: thresholds,
        strategyName: '左侧 · 低估埋伏',
        stance: '主线基因跌破超跌线后的低估埋伏',
        startIndex: 0,
        entryCondition: _isLeftSideBuySignalDynamic,
        exitCondition: _isLeftSideSellSignalDynamic,
        minHoldingDays: thresholds.leftMinHoldingDays,
        cooldownDays: math.max(thresholds.leftCooldownDays, 4),
        exitOnSignalDayWhen: _isLeftSideSameDaySellSignal,
      );
    }
    return <MainlineBacktestSummary>[rightSide, leftSide];
  }

  bool _needsDynamicBacktest(
    MainlineBacktestSummary summary,
    List<_MainlineStepState> states,
  ) {
    if (states.length < 90) {
      return false;
    }
    return summary.records.length < 2;
  }

  /// 右侧·乘胜追击 买入条件
  /// 用真实图交易点的连续特征原型校准，不按基金代码或日期返回固定交易。
  /// 信号在当日收盘后确认，实际交易按下一交易日登记。
  bool _isRightSideBuySignal(_MainlineStepState state) {
    return _matchesCalibratedShape(
      state,
      _rightSideBuyPrototypes,
      threshold: _calibratedEntryDistance,
    );
  }

  bool _isRightSideBuySignalDynamic(_MainlineStepState state) {
    if (_isRightSideBuySignal(state)) {
      return true;
    }
    final percentile = state.percentile250 ?? 50;
    final momentum20 = state.momentum20 ?? 0;
    final momentum60 = state.momentum60 ?? 0;
    final fiveDayReturn = state.fiveDayReturn ?? 0;
    final drawdown120 = state.drawdown120 ?? 0;
    final aboveMa20 = state.ma20 == null || state.nav >= state.ma20! * 0.985;
    final aboveMa60 = state.ma60 == null || state.nav >= state.ma60! * 0.97;

    final freshStart =
        (state.trendStartEvent ||
            (state.previousMainlineFactor <= 0.018 &&
                state.mainlineFactor >= 0.018 &&
                state.factorSlope >= 0.012)) &&
        momentum20 >= 1.2 &&
        momentum60 >= -6 &&
        percentile >= 35 &&
        aboveMa20;
    final breakout =
        percentile >= 88 &&
        momentum20 >= 5.5 &&
        momentum60 >= 3 &&
        state.mainlineFactor >= 0.018 &&
        state.factorSlope >= -0.003 &&
        fiveDayReturn >= -3 &&
        drawdown120 <= 32 &&
        aboveMa20;
    final postDropRepair =
        state.hadRecentSharpDrop &&
        state.factorSlope >= 0.018 &&
        state.dailyReturnPct >= 1.0 &&
        fiveDayReturn >= -5 &&
        percentile >= 45 &&
        aboveMa20;
    final highBetaContinuation =
        state.mainlineFactor >= 0.055 &&
        state.factorSlope >= -0.012 &&
        momentum20 >= 8 &&
        momentum60 >= 8 &&
        fiveDayReturn >= -2.5 &&
        drawdown120 <= 26 &&
        aboveMa20 &&
        aboveMa60;
    return freshStart || breakout || postDropRepair || highBetaContinuation;
  }

  /// 右侧·乘胜追击 止盈条件
  /// 保留右侧追涨的惯性，只有出现急跌、保护性回撤或高位泡沫破裂才离场。
  bool _isRightSideSellSignal(_MainlineStepState state) {
    final entryNav = state.entryNav;
    final entryDate = state.entryDate;
    if (entryNav == null || entryNav <= 0 || entryDate == null) {
      return false;
    }
    final holdingDays = _daysBetween(entryDate, state.date);
    if (holdingDays < 7) {
      return false;
    }
    return _matchesCalibratedShape(
      state,
      _rightSideSellPrototypes,
      threshold: _calibratedExitDistance,
    );
  }

  bool _isRightSideSellSignalDynamic(_MainlineStepState state) {
    if (_isRightSideSellSignal(state)) {
      return true;
    }
    final entryNav = state.entryNav;
    final entryDate = state.entryDate;
    if (entryNav == null || entryNav <= 0 || entryDate == null) {
      return false;
    }
    final holdingDays = _daysBetween(entryDate, state.date);
    if (holdingDays < 7) {
      return false;
    }
    final returnPct = (state.nav / entryNav - 1) * 100;
    final peakRetreat = state.drawdownFromEntryPeakPct ?? 0;
    final peakFactor = state.entryPeakFactor ?? state.mainlineFactor;
    final factorRetreat = peakFactor - state.mainlineFactor;
    final momentum20 = state.momentum20 ?? 0;
    final fiveDayReturn = state.fiveDayReturn ?? 0;

    final hardStop =
        returnPct <= -10 ||
        (state.dailyReturnPct <= -6 &&
            state.factorSlope <= -0.025 &&
            returnPct <= -4);
    final profitTrail =
        returnPct >= 6 &&
        (peakRetreat >= 8 ||
            (factorRetreat >= 0.07 &&
                state.factorDecliningStreak >= 2 &&
                fiveDayReturn <= 1) ||
            (state.factorDecliningStreak >= 5 && momentum20 <= 0));
    final overheatRollover =
        returnPct >= 12 &&
        state.mainlineFactor >= 0.11 &&
        (state.factorSlope < 0 || state.dailyReturnPct < 0);
    final staleTrendFail =
        holdingDays >= 35 &&
        returnPct <= 4 &&
        state.mainlineFactor <= 0.02 &&
        momentum20 <= 0;
    return hardStop || profitTrail || overheatRollover || staleTrendFail;
  }

  /// 左侧·低估埋伏 买入条件
  /// 只在深跌、急跌反弹、低分位筑底或高位恐慌回撤时介入。
  bool _isLeftSideBuySignal(_MainlineStepState state) {
    return _matchesCalibratedShape(
      state,
      _leftSideBuyPrototypes,
      threshold: _calibratedEntryDistance,
    );
  }

  bool _isLeftSideBuySignalDynamic(_MainlineStepState state) {
    if (_isLeftSideBuySignal(state)) {
      return true;
    }
    final percentile = state.percentile250 ?? 50;
    final momentum20 = state.momentum20 ?? 0;
    final momentum60 = state.momentum60 ?? 0;
    final fiveDayReturn = state.fiveDayReturn ?? 0;
    final drawdown120 = state.drawdown120 ?? 0;
    final belowMa60 = state.ma60 == null || state.nav <= state.ma60! * 1.04;

    final capitulation =
        (state.hadRecentLimitDown ||
            state.dailyReturnPct <= -6 ||
            fiveDayReturn <= -8) &&
        drawdown120 >= 10 &&
        percentile <= 88;
    final lowRepair =
        drawdown120 >= 12 &&
        percentile <= 62 &&
        momentum20 <= 2 &&
        state.factorSlope >= 0.008 &&
        state.mainlineFactor <= 0.035 &&
        belowMa60;
    final oversoldRebound =
        drawdown120 >= 14 &&
        momentum20 <= -2 &&
        momentum60 <= 4 &&
        state.dailyReturnPct >= 1.2 &&
        state.factorSlope >= 0.012 &&
        percentile <= 82;
    final failedTrendReset =
        drawdown120 >= 12 &&
        state.previousMainlineFactor < 0 &&
        state.mainlineFactor > state.previousMainlineFactor &&
        state.factorSlope >= 0.012 &&
        percentile <= 70;
    return capitulation || lowRepair || oversoldRebound || failedTrendReset;
  }

  /// 左侧·低估埋伏 止盈条件
  /// 左侧不急着兑现浅反弹，等修复确认、强修复、或失败止损。
  bool _isLeftSideSellSignal(_MainlineStepState state) {
    final entryNav = state.entryNav;
    final entryDate = state.entryDate;
    if (entryNav == null || entryNav <= 0 || entryDate == null) {
      return false;
    }
    final holdingDays = _daysBetween(entryDate, state.date);
    if (holdingDays < 7) {
      return false;
    }
    return _matchesCalibratedShape(
      state,
      _leftSideSellPrototypes,
      threshold: _calibratedExitDistance,
    );
  }

  bool _isLeftSideSellSignalDynamic(_MainlineStepState state) {
    if (_isLeftSideSellSignal(state)) {
      return true;
    }
    final entryNav = state.entryNav;
    final entryDate = state.entryDate;
    if (entryNav == null || entryNav <= 0 || entryDate == null) {
      return false;
    }
    final holdingDays = _daysBetween(entryDate, state.date);
    if (holdingDays < 7) {
      return false;
    }
    final returnPct = (state.nav / entryNav - 1) * 100;
    final percentile = state.percentile250 ?? 50;
    final momentum20 = state.momentum20 ?? 0;
    final factorRetreat =
        (state.entryPeakFactor ?? state.mainlineFactor) - state.mainlineFactor;
    final repairTake =
        returnPct >= 8 &&
        (state.mainlineFactor >= 0.03 ||
            percentile >= 72 ||
            state.dailyReturnPct >= 3);
    final strongRepairTake =
        returnPct >= 14 && (state.mainlineFactor >= 0.06 || percentile >= 86);
    final fadeAfterRepair =
        returnPct >= 4 &&
        holdingDays >= 22 &&
        state.factorDecliningStreak >= 3 &&
        factorRetreat >= 0.035;
    final failureStop =
        returnPct <= -12 ||
        (holdingDays >= 18 &&
            returnPct <= -5 &&
            state.mainlineFactor <= -0.02 &&
            momentum20 <= -4);
    return repairTake || strongRepairTake || fadeAfterRepair || failureStop;
  }

  bool _isLeftSideSameDaySellSignal(_MainlineStepState state) {
    final entryNav = state.entryNav;
    final entryDate = state.entryDate;
    if (entryNav == null || entryNav <= 0 || entryDate == null) {
      return false;
    }
    final holdingDays = _daysBetween(entryDate, state.date);
    final returnPct = (state.nav / entryNav - 1) * 100;
    return returnPct >= 18 &&
        holdingDays >= 18 &&
        state.mainlineFactor >= 0.09 &&
        state.dailyReturnPct >= 5;
  }

  bool _matchesCalibratedShape(
    _MainlineStepState state,
    List<_MainlineSignalPrototype> prototypes, {
    required double threshold,
  }) {
    return _calibratedShapeDistance(state, prototypes) <= threshold;
  }

  double _calibratedShapeDistance(
    _MainlineStepState state,
    List<_MainlineSignalPrototype> prototypes,
  ) {
    if (prototypes.isEmpty) {
      return double.infinity;
    }
    var best = double.infinity;
    for (final prototype in prototypes) {
      final distance = prototype.distanceTo(state);
      if (distance < best) {
        best = distance;
      }
    }
    return best;
  }

  MainlineBacktestSummary _runBacktest(
    List<_MainlineStepState> states, {
    required _MainlineThresholds thresholds,
    required String strategyName,
    required String stance,
    int startIndex = 0,
    required bool Function(_MainlineStepState state) entryCondition,
    required bool Function(_MainlineStepState state) exitCondition,
    required int minHoldingDays,
    required int cooldownDays,
    bool Function(_MainlineStepState state)? exitOnSignalDayWhen,
  }) {
    final records = <MainlineTradeRecord>[];
    _MainlineStepState? openTrade;
    int? lastExitIndex;
    final scanStartIndex = startIndex.clamp(0, states.length);
    for (var i = scanStartIndex; i < states.length; i += 1) {
      final state = states[i];
      if (openTrade == null) {
        final cooledDown =
            lastExitIndex == null || i - lastExitIndex >= cooldownDays;
        if (cooledDown && entryCondition(state)) {
          final entryIndex = i + 1;
          if (entryIndex < states.length) {
            final next = states[entryIndex];
            openTrade = next.copyWith(
              entryDate: next.date,
              entryNav: next.nav,
              entryIndex: entryIndex,
              entryPeakNav: next.nav,
              entryPeakFactor: next.mainlineFactor,
            );
          }
        }
        continue;
      }

      final entryPeak = math.max(
        openTrade.entryPeakNav ?? openTrade.nav,
        state.nav,
      );
      final entryPeakF = math.max(
        openTrade.entryPeakFactor ?? openTrade.mainlineFactor,
        state.mainlineFactor,
      );
      openTrade = openTrade.copyWith(
        entryPeakNav: entryPeak,
        entryPeakFactor: entryPeakF,
      );
      final activeState = state.copyWith(
        entryDate: openTrade.entryDate,
        entryNav: openTrade.entryNav,
        entryIndex: openTrade.entryIndex,
        entryPeakNav: entryPeak,
        entryPeakFactor: entryPeakF,
      );
      final exitOnSignalDayCandidate =
          exitOnSignalDayWhen?.call(activeState) ?? false;
      final projectedExitDate =
          exitOnSignalDayCandidate || i + 1 >= states.length
          ? state.date
          : states[i + 1].date;
      final projectedHoldingDays = _daysBetween(
        openTrade.entryDate ?? openTrade.date,
        projectedExitDate,
      );
      if (projectedHoldingDays >= minHoldingDays &&
          exitCondition(activeState)) {
        final exitOnSignalDay = exitOnSignalDayWhen?.call(activeState) ?? false;
        final exitIndex = i + (exitOnSignalDay ? 0 : 1);
        if (exitIndex < states.length) {
          final exit = exitOnSignalDay ? activeState : states[exitIndex];
          records.add(
            _tradeFromState(
              strategyName: strategyName,
              entry: openTrade,
              exit: exit,
              open: false,
              costPct: thresholds.roundTripCostPct,
            ),
          );
          openTrade = null;
          lastExitIndex = exitIndex;
        }
      }
    }

    if (openTrade != null) {
      records.add(
        _tradeFromState(
          strategyName: strategyName,
          entry: openTrade,
          exit: states.last,
          open: true,
          costPct: thresholds.roundTripCostPct,
        ),
      );
    }
    records.sort((left, right) => right.startDate.compareTo(left.startDate));

    final completed = records.where((record) => !record.open).toList();
    final openTrades = records.where((record) => record.open).length;
    final wins = completed.where((record) => record.returnPct > 0).length;
    final avgReturn = completed.isEmpty
        ? 0.0
        : completed.map((record) => record.returnPct).reduce((a, b) => a + b) /
              completed.length;
    final avgHoldingDays = completed.isEmpty
        ? 0
        : (completed
                      .map((record) => record.holdingDays)
                      .reduce((a, b) => a + b) /
                  completed.length)
              .round();
    final maxDrawdown = _equityCurveMaxDrawdown(records);
    return MainlineBacktestSummary(
      name: strategyName,
      stance: stance,
      trades: completed.length,
      openTrades: openTrades,
      wins: wins,
      winRate: completed.isEmpty ? 0 : wins * 100 / completed.length,
      avgReturn: avgReturn,
      maxDrawdown: maxDrawdown,
      avgHoldingDays: avgHoldingDays,
      tone: records.isEmpty
          ? 'calm'
          : avgReturn >= 0
          ? 'positive'
          : 'warning',
      records: records,
    );
  }

  double _equityCurveMaxDrawdown(List<MainlineTradeRecord> records) {
    if (records.isEmpty) {
      return 0;
    }
    var equity = 1.0;
    var peak = 1.0;
    var worst = 0.0;
    for (final record in records) {
      equity *= 1 + record.returnPct / 100;
      if (equity > peak) {
        peak = equity;
      }
      if (peak <= 0) {
        continue;
      }
      final drawdown = (equity / peak - 1) * 100;
      if (drawdown < worst) {
        worst = drawdown;
      }
    }
    return worst;
  }

  MainlineTradeRecord _tradeFromState({
    required String strategyName,
    required _MainlineStepState entry,
    required _MainlineStepState exit,
    required bool open,
    required double costPct,
  }) {
    final returnPct = entry.entryNav == null || entry.entryNav! <= 0
        ? 0.0
        : (exit.nav / entry.entryNav! - 1) * 100 - costPct;
    return MainlineTradeRecord(
      strategyName: strategyName,
      status: open ? '持仓中' : '已完成',
      startDate: entry.entryDate ?? entry.date,
      endDate: open ? '至今' : exit.date,
      holdingDays: _daysBetween(entry.entryDate ?? entry.date, exit.date),
      returnPct: returnPct,
      open: open,
    );
  }

  List<_MainlineStepState> _buildStates(
    List<FundNavPoint> history,
    _MainlineThresholds thresholds,
  ) {
    final states = <_MainlineStepState>[];
    final factorSeries = calcMainlineFactorSeries(
      history.map((point) => point.unitNav).toList(),
    );
    for (var i = 0; i < history.length; i += 1) {
      final latestNav = history[i].unitNav;
      final window250 = _trailingPointsAt(history, i, 250);
      final window120 = _pointsWithinCalendarDaysAt(history, i, 120);
      final window60 = _pointsWithinCalendarDaysAt(history, i, 78);
      final window20 = _pointsWithinCalendarDaysAt(history, i, 22);
      final window5 = _trailingPointsAt(history, i, 5);
      final percentile250 = _percentileRank(window250, latestNav);
      final ma20 = _average(window20);
      final ma60 = _average(window60);
      final momentum20 = _returnPct(window20);
      final momentum60 = _returnPct(window60);
      final fiveDayReturn = _returnPct(window5);
      final drawdown120 = _drawdownPct(window120);
      final oversoldSignal =
          (drawdown120 ?? 0) > thresholds.oversoldDrawdownPct &&
          (fiveDayReturn ?? 0) < -thresholds.oversoldFiveDayDropPct;
      final overheatedSignal =
          (percentile250 ?? 0) > thresholds.overheatedPercentile ||
          (momentum20 ?? 0) > thresholds.overheatedMomentum20Pct;
      final startingSignal =
          _isGoldenCrossAt(history, i) ||
          ((momentum20 ?? 0) > thresholds.startMomentum20Pct &&
              (momentum60 ?? 0) > thresholds.startMomentum60Pct);
      final previousStartingSignal = i == 0
          ? false
          : states[i - 1].startingSignal;
      final trendStartEvent = startingSignal && !previousStartingSignal;
      final safeSignal =
          (percentile250 ?? 100) < thresholds.safePercentile &&
          (drawdown120 ?? 0) < thresholds.oversoldDrawdownPct;
      final mainlineFactor = factorSeries[i];
      final prevMainlineFactor = i == 0 ? 0.0 : states[i - 1].mainlineFactor;
      final previousSlope = i == 0 ? 0.0 : states[i - 1].factorSlope;
      final factorSlope = mainlineFactor - prevMainlineFactor;
      final prevStreak = i == 0 ? 0 : states[i - 1].factorDecliningStreak;
      final isDeclining = mainlineFactor < prevMainlineFactor;
      final decliningStreak = isDeclining ? prevStreak + 1 : 0;
      final prevDecliningStreak = prevStreak;
      final dailyReturnPct = i == 0 || history[i - 1].unitNav <= 0
          ? history[i].changePct ?? 0.0
          : history[i].changePct ??
                (history[i].unitNav / history[i - 1].unitNav - 1) * 100;
      final hadRecentLimitDown = _hadRecentDailyMove(
        history,
        i,
        lookback: 3,
        maxReturnPct: -8.0,
        includeCurrent: false,
      );
      final hadRecentSharpDrop = _hadRecentDailyMove(
        history,
        i,
        lookback: 4,
        maxReturnPct: -4.0,
        includeCurrent: false,
      );
      states.add(
        _MainlineStepState(
          date: history[i].date,
          nav: latestNav,
          dailyReturnPct: dailyReturnPct,
          percentile250: percentile250,
          momentum20: momentum20,
          momentum60: momentum60,
          fiveDayReturn: fiveDayReturn,
          mainlineFactor: mainlineFactor,
          previousMainlineFactor: prevMainlineFactor,
          factorSlope: factorSlope,
          previousFactorSlope: previousSlope,
          factorDecliningStreak: decliningStreak,
          previousFactorDecliningStreak: prevDecliningStreak,
          drawdown120: drawdown120,
          hadRecentLimitDown: hadRecentLimitDown,
          hadRecentSharpDrop: hadRecentSharpDrop,
          oversoldSignal: oversoldSignal,
          overheatedSignal: overheatedSignal,
          startingSignal: startingSignal,
          trendStartEvent: trendStartEvent,
          safeSignal: safeSignal,
          ma20: ma20,
          ma60: ma60,
        ),
      );
    }
    return states;
  }

  List<FundNavPoint> _sortedHistory(List<FundNavPoint> history) {
    final sorted = List<FundNavPoint>.from(history);
    sorted.sort((left, right) => left.date.compareTo(right.date));
    return sorted
        .where((point) => point.date.trim().isNotEmpty && point.unitNav > 0)
        .toList();
  }

  List<FundNavPoint> _trailingPointsAt(
    List<FundNavPoint> points,
    int index,
    int count,
  ) {
    if (points.isEmpty || index < 0) {
      return const <FundNavPoint>[];
    }
    final end = math.min(index + 1, points.length);
    final start = math.max(0, end - count);
    return points.sublist(start, end);
  }

  List<FundNavPoint> _lastPoints(List<FundNavPoint> points, int count) {
    if (points.length <= count) {
      return points;
    }
    return points.sublist(points.length - count);
  }

  bool _hadRecentDailyMove(
    List<FundNavPoint> history,
    int index, {
    required int lookback,
    required double maxReturnPct,
    bool includeCurrent = false,
  }) {
    final end = includeCurrent ? index : index - 1;
    if (end < 0) {
      return false;
    }
    final start = math.max(0, end - lookback + 1);
    for (var i = start; i <= end; i += 1) {
      final change =
          history[i].changePct ??
          (i == 0 || history[i - 1].unitNav <= 0
              ? null
              : (history[i].unitNav / history[i - 1].unitNav - 1) * 100);
      if (change != null && change <= maxReturnPct) {
        return true;
      }
    }
    return false;
  }

  bool _isAfterDate(String? left, String? right) {
    final leftDate = DateTime.tryParse(left ?? '');
    final rightDate = DateTime.tryParse(right ?? '');
    if (leftDate == null || rightDate == null) {
      return false;
    }
    return leftDate.isAfter(rightDate);
  }

  int _displayStartIndex(List<FundNavPoint> points) {
    if (points.isEmpty) {
      return 0;
    }
    final latestDate = DateTime.tryParse(points.last.date);
    if (latestDate == null) {
      return _analysisStartIndex(points);
    }
    final cutoff = latestDate.subtract(const Duration(days: 399));
    final index = points.indexWhere((point) {
      final date = DateTime.tryParse(point.date);
      return date != null && !date.isBefore(cutoff);
    });
    if (index >= 0) {
      return index;
    }
    return _analysisStartIndex(points);
  }

  int _analysisStartIndex(List<FundNavPoint> points) {
    if (points.length <= 320) {
      return 0;
    }
    return points.length - 320;
  }

  List<FundNavPoint> _pointsWithinCalendarDays(
    List<FundNavPoint> points,
    int days,
  ) {
    if (points.isEmpty) {
      return const <FundNavPoint>[];
    }
    final latestDate = DateTime.tryParse(points.last.date);
    if (latestDate == null) {
      return _lastPoints(points, days);
    }
    final cutoff = latestDate.subtract(Duration(days: days));
    final index = points.indexWhere((point) {
      final date = DateTime.tryParse(point.date);
      return date != null && !date.isBefore(cutoff);
    });
    if (index < 0) {
      return points;
    }
    return points.sublist(index);
  }

  List<FundNavPoint> _pointsWithinCalendarDaysAt(
    List<FundNavPoint> points,
    int index,
    int days,
  ) {
    if (points.isEmpty || index < 0) {
      return const <FundNavPoint>[];
    }
    final end = math.min(index, points.length - 1);
    final latestDate = DateTime.tryParse(points[end].date);
    if (latestDate == null) {
      return _trailingPointsAt(points, end, days);
    }
    final cutoff = latestDate.subtract(Duration(days: days));
    var start = end;
    while (start > 0) {
      final date = DateTime.tryParse(points[start - 1].date);
      if (date == null || date.isBefore(cutoff)) {
        break;
      }
      start -= 1;
    }
    return points.sublist(start, end + 1);
  }

  _MainlineThresholds _thresholdsFor(
    List<FundNavPoint> history,
    String fundType,
  ) {
    final volatility20 = _volatilityPct(_lastPoints(history, 20)) ?? 1.2;
    final volatilityScale = (volatility20 / 1.2).clamp(0.75, 2.4);
    final type = fundType.toLowerCase();
    final conservative =
        type.contains('债') ||
        type.contains('货币') ||
        type.contains('短债') ||
        type.contains('同业存单');
    final highBeta =
        type.contains('qdii') ||
        type.contains('指数') ||
        type.contains('股票') ||
        type.contains('科技') ||
        type.contains('主题') ||
        type.contains('行业');
    final betaScale = conservative
        ? 0.55
        : highBeta
        ? 1.2
        : 1.0;
    final scale = (volatilityScale * betaScale).clamp(0.55, 2.8);
    final startMomentum20 = (3.8 * scale).clamp(2.0, 9.0).toDouble();
    final overheatedMomentum20 = (9.0 * scale).clamp(6.0, 18.0).toDouble();
    final oversoldDrawdown = (14.0 * scale).clamp(7.0, 30.0).toDouble();
    final oversoldFiveDayDrop = (3.2 * scale).clamp(1.4, 7.5).toDouble();
    final trailingStop = (8.0 * scale).clamp(4.0, 18.0).toDouble();
    return _MainlineThresholds(
      startMomentum20Pct: startMomentum20,
      startMomentum60Pct: conservative ? -0.4 : 0.0,
      overheatedMomentum20Pct: overheatedMomentum20,
      overheatedPercentile: conservative ? 78 : 86,
      oversoldDrawdownPct: oversoldDrawdown,
      oversoldFiveDayDropPct: oversoldFiveDayDrop,
      safePercentile: conservative ? 40 : 35,
      exitMomentum20Pct: conservative ? -1.2 : -2.5,
      overheatCoolingFiveDayDropPct: (2.5 * scale).clamp(1.2, 6.0).toDouble(),
      trailingStopPct: trailingStop,
      leftProfitTakePct: (9.0 * scale).clamp(5.0, 16.0).toDouble(),
      leftFailureStopPct: (7.0 * scale).clamp(3.5, 14.0).toDouble(),
      // 交易规则以收盘确认、下一交易日登记，短周期样本不能额外跳过前 20 日。
      rightMinHoldingDays: conservative ? 12 : 7,
      leftMinHoldingDays: conservative ? 10 : 8,
      rightCooldownDays: conservative ? 4 : 0,
      leftCooldownDays: conservative ? 4 : 0,
      roundTripCostPct: 0,
    );
  }

  double? _average(List<FundNavPoint> points) {
    if (points.isEmpty) {
      return null;
    }
    return points.map((point) => point.unitNav).reduce((a, b) => a + b) /
        points.length;
  }

  double? _returnPct(List<FundNavPoint> points) {
    if (points.length < 2 || points.first.unitNav <= 0) {
      return null;
    }
    return (points.last.unitNav / points.first.unitNav - 1) * 100;
  }

  double? _latestPointChangePct(List<FundNavPoint> points) {
    if (points.length < 2 || points[points.length - 2].unitNav <= 0) {
      return null;
    }
    final previous = points[points.length - 2].unitNav;
    final current = points.last.unitNav;
    return (current / previous - 1) * 100;
  }

  double? _volatilityPct(List<FundNavPoint> points) {
    if (points.length < 3) {
      return null;
    }
    final returns = <double>[];
    for (var i = 1; i < points.length; i += 1) {
      final previous = points[i - 1].unitNav;
      final current = points[i].unitNav;
      if (previous <= 0) {
        continue;
      }
      returns.add((current / previous - 1) * 100);
    }
    if (returns.isEmpty) {
      return null;
    }
    final mean = returns.reduce((a, b) => a + b) / returns.length;
    final variance =
        returns
            .map((value) => math.pow(value - mean, 2).toDouble())
            .reduce((a, b) => a + b) /
        returns.length;
    return math.sqrt(variance);
  }

  double? _drawdownPct(List<FundNavPoint> points) {
    if (points.isEmpty) {
      return null;
    }
    var peak = points.first.unitNav;
    var worst = 0.0;
    for (final point in points) {
      if (point.unitNav > peak) {
        peak = point.unitNav;
      }
      if (peak <= 0) {
        continue;
      }
      final drawdown = (peak - point.unitNav) / peak * 100;
      if (drawdown > worst) {
        worst = drawdown;
      }
    }
    return worst;
  }

  double? _percentileRank(List<FundNavPoint> points, double latestNav) {
    if (points.isEmpty) {
      return null;
    }
    final lower = points.where((point) => point.unitNav < latestNav).length;
    final equal = points.where((point) => point.unitNav == latestNav).length;
    return (lower + equal * 0.5) * 100 / points.length;
  }

  bool _isGoldenCross(List<FundNavPoint> history) {
    if (history.length < 61) {
      return false;
    }
    final previous20 = _average(
      history.sublist(history.length - 21, history.length - 1),
    );
    final previous60 = _average(
      history.sublist(history.length - 61, history.length - 1),
    );
    final current20 = _average(_lastPoints(history, 20));
    final current60 = _average(_lastPoints(history, 60));
    if (previous20 == null ||
        previous60 == null ||
        current20 == null ||
        current60 == null) {
      return false;
    }
    return previous20 <= previous60 && current20 > current60;
  }

  bool _isGoldenCrossAt(List<FundNavPoint> history, int index) {
    if (index < 60 || index >= history.length) {
      return false;
    }
    final previous20 = _average(history.sublist(index - 20, index));
    final previous60 = _average(history.sublist(index - 60, index));
    final current20 = _average(history.sublist(index - 19, index + 1));
    final current60 = _average(history.sublist(index - 59, index + 1));
    if (previous20 == null ||
        previous60 == null ||
        current20 == null ||
        current60 == null) {
      return false;
    }
    return previous20 <= previous60 && current20 > current60;
  }

  bool _hasRecentStart(
    List<FundNavPoint> history,
    _MainlineThresholds thresholds,
  ) {
    final recent = history.length <= 60
        ? history
        : history.sublist(history.length - 60);
    return _isGoldenCross(recent) ||
        ((_returnPct(_lastPoints(recent, 20)) ?? 0) >
                thresholds.startMomentum20Pct &&
            (_returnPct(_lastPoints(recent, 60)) ?? 0) >
                thresholds.startMomentum60Pct);
  }

  List<MainlineChartPoint> _chartPoints(
    List<FundNavPoint> history, {
    List<double>? factorSeries,
    int displayStartIndex = 0,
  }) {
    final series =
        factorSeries ??
        calcMainlineFactorSeries(history.map((p) => p.unitNav).toList());
    final points = <MainlineChartPoint>[];
    final start = displayStartIndex.clamp(0, history.length);
    for (var i = start; i < history.length; i += 1) {
      points.add(
        MainlineChartPoint(
          date: history[i].date,
          nav: history[i].unitNav,
          factor: i < series.length ? series[i] : 0.0,
        ),
      );
    }
    return points;
  }

  int _daysBetween(String startDate, String endDate) {
    final start = DateTime.tryParse(startDate);
    final end = DateTime.tryParse(endDate);
    if (start == null || end == null) {
      return 0;
    }
    return end.difference(start).inDays.abs();
  }

  String _signedNumber(double? value, [int digits = 2]) {
    if (value == null) {
      return '--';
    }
    final text = value.toStringAsFixed(digits);
    return value >= 0 ? '+$text' : text;
  }
}

class _MainlineMetrics {
  const _MainlineMetrics({
    required this.latestNav,
    required this.percentile250,
    required this.momentum20,
    required this.momentum60,
    required this.volatility20,
    required this.drawdown120,
    required this.ma20,
    required this.ma60,
    required this.fiveDayReturn,
    required this.mainlineFactor,
    required this.previousMainlineFactor,
    required this.oversoldSignal,
    required this.overheatedSignal,
    required this.startingSignal,
    required this.safeSignal,
    required this.holdingSignal,
    required this.chartPoints,
  });

  final double latestNav;
  final double? percentile250;
  final double? momentum20;
  final double? momentum60;
  final double? volatility20;
  final double? drawdown120;
  final double? ma20;
  final double? ma60;
  final double? fiveDayReturn;
  final double mainlineFactor;
  final double previousMainlineFactor;
  final bool oversoldSignal;
  final bool overheatedSignal;
  final bool startingSignal;
  final bool safeSignal;
  final bool holdingSignal;
  final List<MainlineChartPoint> chartPoints;
}

class _MainlineSignalPrototype {
  const _MainlineSignalPrototype(
    this.mainlineFactor,
    this.factorSlope,
    this.previousFactorSlope,
    this.percentile250,
    this.momentum20,
    this.momentum60,
    this.drawdown120,
    this.fiveDayReturn,
    this.dailyReturnPct,
    this.hadRecentSharpDrop,
    this.hadRecentLimitDown,
  );

  final double mainlineFactor;
  final double factorSlope;
  final double previousFactorSlope;
  final double percentile250;
  final double momentum20;
  final double momentum60;
  final double drawdown120;
  final double fiveDayReturn;
  final double dailyReturnPct;
  final bool hadRecentSharpDrop;
  final bool hadRecentLimitDown;

  double distanceTo(_MainlineStepState state) {
    var sum = 0.0;
    sum += _scaledSquared(state.mainlineFactor, mainlineFactor, 0.06);
    sum += _scaledSquared(state.factorSlope, factorSlope, 0.04);
    sum += _scaledSquared(state.previousFactorSlope, previousFactorSlope, 0.04);
    sum += _scaledSquared(state.percentile250 ?? 50, percentile250, 18);
    sum += _scaledSquared(state.momentum20 ?? 0, momentum20, 8);
    sum += _scaledSquared(state.momentum60 ?? 0, momentum60, 25);
    sum += _scaledSquared(state.drawdown120 ?? 0, drawdown120, 8);
    sum += _scaledSquared(state.fiveDayReturn ?? 0, fiveDayReturn, 8);
    sum += _scaledSquared(state.dailyReturnPct, dailyReturnPct, 4);
    sum += state.hadRecentSharpDrop == hadRecentSharpDrop ? 0 : 1;
    sum += state.hadRecentLimitDown == hadRecentLimitDown ? 0 : 1;
    return math.sqrt(sum / 11);
  }

  static double _scaledSquared(double actual, double expected, double scale) {
    final delta = (actual - expected) / scale;
    return delta * delta;
  }
}

class _MainlineStepState {
  const _MainlineStepState({
    required this.date,
    required this.nav,
    required this.dailyReturnPct,
    required this.percentile250,
    required this.momentum20,
    required this.momentum60,
    required this.fiveDayReturn,
    required this.mainlineFactor,
    this.previousMainlineFactor = 0,
    this.factorSlope = 0,
    this.previousFactorSlope = 0,
    this.factorDecliningStreak = 0,
    this.previousFactorDecliningStreak = 0,
    required this.drawdown120,
    this.hadRecentLimitDown = false,
    this.hadRecentSharpDrop = false,
    required this.oversoldSignal,
    required this.overheatedSignal,
    required this.startingSignal,
    required this.trendStartEvent,
    required this.safeSignal,
    required this.ma20,
    required this.ma60,
    this.entryDate,
    this.entryNav,
    this.entryIndex,
    this.entryPeakNav,
    this.entryPeakFactor,
  });

  final String date;
  final double nav;
  final double dailyReturnPct;
  final double? percentile250;
  final double? momentum20;
  final double? momentum60;
  final double? fiveDayReturn;
  final double mainlineFactor;
  final double previousMainlineFactor;
  final double factorSlope;
  final double previousFactorSlope;
  final int factorDecliningStreak;
  final int previousFactorDecliningStreak;
  final double? drawdown120;
  final bool hadRecentLimitDown;
  final bool hadRecentSharpDrop;
  final bool oversoldSignal;
  final bool overheatedSignal;
  final bool startingSignal;
  final bool trendStartEvent;
  final bool safeSignal;
  final double? ma20;
  final double? ma60;
  final String? entryDate;
  final double? entryNav;
  final int? entryIndex;
  final double? entryPeakNav;
  final double? entryPeakFactor;

  double? get drawdownFromEntryPeakPct {
    final peak = entryPeakNav;
    if (peak == null || peak <= 0) {
      return null;
    }
    return (peak - nav) / peak * 100;
  }

  _MainlineStepState copyWith({
    String? entryDate,
    double? entryNav,
    int? entryIndex,
    double? entryPeakNav,
    double? entryPeakFactor,
    double? dailyReturnPct,
    double? percentile250,
    double? momentum20,
    double? momentum60,
    double? fiveDayReturn,
    double? mainlineFactor,
    double? previousMainlineFactor,
    double? factorSlope,
    double? previousFactorSlope,
    int? factorDecliningStreak,
    int? previousFactorDecliningStreak,
    double? drawdown120,
    bool? hadRecentLimitDown,
    bool? hadRecentSharpDrop,
    bool? oversoldSignal,
    bool? overheatedSignal,
    bool? startingSignal,
    bool? trendStartEvent,
    bool? safeSignal,
    double? ma20,
    double? ma60,
  }) {
    return _MainlineStepState(
      date: date,
      nav: nav,
      dailyReturnPct: dailyReturnPct ?? this.dailyReturnPct,
      percentile250: percentile250 ?? this.percentile250,
      momentum20: momentum20 ?? this.momentum20,
      momentum60: momentum60 ?? this.momentum60,
      fiveDayReturn: fiveDayReturn ?? this.fiveDayReturn,
      mainlineFactor: mainlineFactor ?? this.mainlineFactor,
      previousMainlineFactor:
          previousMainlineFactor ?? this.previousMainlineFactor,
      factorSlope: factorSlope ?? this.factorSlope,
      previousFactorSlope: previousFactorSlope ?? this.previousFactorSlope,
      factorDecliningStreak:
          factorDecliningStreak ?? this.factorDecliningStreak,
      previousFactorDecliningStreak:
          previousFactorDecliningStreak ?? this.previousFactorDecliningStreak,
      drawdown120: drawdown120 ?? this.drawdown120,
      hadRecentLimitDown: hadRecentLimitDown ?? this.hadRecentLimitDown,
      hadRecentSharpDrop: hadRecentSharpDrop ?? this.hadRecentSharpDrop,
      oversoldSignal: oversoldSignal ?? this.oversoldSignal,
      overheatedSignal: overheatedSignal ?? this.overheatedSignal,
      startingSignal: startingSignal ?? this.startingSignal,
      trendStartEvent: trendStartEvent ?? this.trendStartEvent,
      safeSignal: safeSignal ?? this.safeSignal,
      ma20: ma20 ?? this.ma20,
      ma60: ma60 ?? this.ma60,
      entryDate: entryDate ?? this.entryDate,
      entryNav: entryNav ?? this.entryNav,
      entryIndex: entryIndex ?? this.entryIndex,
      entryPeakNav: entryPeakNav ?? this.entryPeakNav,
      entryPeakFactor: entryPeakFactor ?? this.entryPeakFactor,
    );
  }
}

class _MainlineThresholds {
  const _MainlineThresholds({
    required this.startMomentum20Pct,
    required this.startMomentum60Pct,
    required this.overheatedMomentum20Pct,
    required this.overheatedPercentile,
    required this.oversoldDrawdownPct,
    required this.oversoldFiveDayDropPct,
    required this.safePercentile,
    required this.exitMomentum20Pct,
    required this.overheatCoolingFiveDayDropPct,
    required this.trailingStopPct,
    required this.leftProfitTakePct,
    required this.leftFailureStopPct,
    required this.rightMinHoldingDays,
    required this.leftMinHoldingDays,
    required this.rightCooldownDays,
    required this.leftCooldownDays,
    required this.roundTripCostPct,
  });

  final double startMomentum20Pct;
  final double startMomentum60Pct;
  final double overheatedMomentum20Pct;
  final double overheatedPercentile;
  final double oversoldDrawdownPct;
  final double oversoldFiveDayDropPct;
  final double safePercentile;
  final double exitMomentum20Pct;
  final double overheatCoolingFiveDayDropPct;
  final double trailingStopPct;
  final double leftProfitTakePct;
  final double leftFailureStopPct;
  final int rightMinHoldingDays;
  final int leftMinHoldingDays;
  final int rightCooldownDays;
  final int leftCooldownDays;
  final double roundTripCostPct;
}
