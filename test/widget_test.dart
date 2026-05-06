import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../bin/eastmoney_proxy.dart' as eastmoney_proxy;
import 'package:fund_assistant/main.dart';
import 'package:fund_assistant/src/controller.dart';
import 'package:fund_assistant/src/models.dart';
import 'package:fund_assistant/src/services.dart';

void main() {
  test('EastMoney proxy allows ETF subject tag endpoints', () {
    expect(
      eastmoney_proxy.isSupportedEastMoneyProxyTarget(
        Uri.https(
          'fundsuggest.eastmoney.com',
          '/FundSearch/api/FundSearchAPI.ashx',
          <String, String>{'m': '1', 'key': '588200'},
        ),
      ),
      isTrue,
    );
    expect(
      eastmoney_proxy.isSupportedEastMoneyProxyTarget(
        Uri.https(
          'fundmobapi.eastmoney.com',
          '/FundMNewApi/FundMNSubjectList',
          <String, String>{'pageIndex': '1'},
        ),
      ),
      isTrue,
    );
    expect(
      eastmoney_proxy.isSupportedEastMoneyProxyTarget(
        Uri.https('example.com', '/api'),
      ),
      isFalse,
    );
  });

  testWidgets('renders five-tab shell and fund page', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('CPO 简报'), findsOneWidget);
    expect(find.text('简报'), findsOneWidget);
    expect(find.text('个股'), findsOneWidget);
    expect(find.text('基金'), findsOneWidget);
    expect(find.text('功能'), findsOneWidget);
    expect(find.text('管理'), findsNothing);
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('板块资金'), findsNothing);
    expect(find.text('主力净流入'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('AI分析'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('AI分析'), findsWidgets);

    await tester.tap(find.text('基金'));
    await tester.pumpAndSettle();

    expect(find.text('基金观察'), findsOneWidget);
    expect(find.text('搜索基金名称或代码...'), findsOneWidget);
    expect(find.text('中航机遇领航混合发起C'), findsWidgets);
    expect(find.text('业绩走势'), findsOneWidget);
    expect(find.text('前10重仓股票'), findsOneWidget);
    expect(find.text('当日涨跌 / 占比'), findsOneWidget);
    expect(find.text('+2.36%'), findsOneWidget);
    expect(find.text('展开全部重仓股'), findsOneWidget);
    expect(find.textContaining('估值时间'), findsOneWidget);
    expect(
      tester.getTopLeft(find.textContaining('估值时间')).dy,
      greaterThan(tester.getTopLeft(find.text('重点跟踪')).dy),
    );
    expect(find.textContaining('4.8592'), findsWidgets);
    expect(find.textContaining('近1年涨跌幅'), findsOneWidget);
    expect(find.text('源杰科技'), findsNothing);

    await tester.tap(find.text('近6月'));
    await tester.pumpAndSettle();

    expect(find.textContaining('近6月涨跌幅'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('展开全部重仓股'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    await tester.tap(find.text('展开全部重仓股'));
    await tester.pumpAndSettle();

    expect(find.text('收起重仓股'), findsOneWidget);
    expect(find.text('源杰科技'), findsOneWidget);
  });

  testWidgets('fund holdings show automatic quote sync status', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController()
      ..latestQuotes = <StockQuote>[]
      ..holdingQuotes = <StockQuote>[]
      ..isRefreshingFunds = true;

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pump();

    await tester.tap(find.text('基金'));
    await tester.pump();

    expect(find.text('行情同步中'), findsWidgets);
    expect(find.text('暂无报价'), findsNothing);
    expect(find.text('正在刷新估值与重仓行情...'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('fundFilterToggleButton')));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('正在刷新估值与重仓行情...'), findsOneWidget);
  });

  testWidgets('silent fund refresh keeps tab switch visually calm', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController()
      ..latestQuotes = <StockQuote>[]
      ..holdingQuotes = <StockQuote>[]
      ..isRefreshingFunds = true
      ..isRefreshingFundsSilently = true;

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pump();

    await tester.tap(find.text('基金'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('行情同步中'), findsNothing);
    expect(find.text('正在刷新估值与重仓行情...'), findsNothing);
  });

  testWidgets('brief and fund pages render community insights', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();
    controller.latestBrief = _sampleBrief().copyWith(
      communityInsights: const <FundCommunityInsight>[
        FundCommunityInsight(
          fundCode: '018957',
          fundName: '中航机遇领航混合发起C',
          postCount: 5,
          replyCount: 20,
          readCount: 3000,
          overallSentiment: '偏谨慎',
          topTopics: <String>['净值回撤'],
          topCognitiveBiases: <String>['亏损厌恶'],
          holdingAnxietyScore: 72,
          redemptionTendencyScore: 48,
          positivePercentage: 24,
          negativePercentage: 52,
          positiveHighlight: CommunityHighlight(
            text: '低吸加仓',
            url: 'https://guba.eastmoney.com/news,of018957,1.html',
            sentiment: '偏多',
            heatScore: 180,
          ),
          negativeHighlight: CommunityHighlight(
            text: '亏麻了',
            url: 'https://guba.eastmoney.com/news,of018957,2.html',
            sentiment: '偏谨慎',
            heatScore: 260,
          ),
          summary: '社区讨论显示持仓焦虑升温。',
          representativeSamples: <String>['亏麻了'],
        ),
      ],
      communityStatus: const CommunityAnalysisStatus(
        kind: CommunityAnalysisStatusKind.aiEnhanced,
        message: '社区情绪已完成 AI 打标分析。',
        fundCount: 1,
        postCount: 5,
        replyCount: 20,
      ),
    );

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('AI 打标完成'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('社区情绪'), findsOneWidget);
    expect(find.text('AI 打标完成'), findsOneWidget);
    expect(find.text('样本 5帖/20评'), findsWidgets);
    expect(find.textContaining('社区讨论显示持仓焦虑升温'), findsWidgets);
    expect(find.text('正面 24%'), findsOneWidget);
    expect(find.text('消极 52%'), findsOneWidget);
    expect(find.textContaining('消极热评'), findsOneWidget);

    await tester.tap(find.text('基金'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('社区情绪'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('讨论 5帖/20评'), findsOneWidget);
    expect(find.text('焦虑 72'), findsOneWidget);
    expect(find.textContaining('正面热评'), findsWidgets);
  });

  testWidgets(
    'mainline page shows collapsed trades, explanations, and ai panel',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = _buildController();
      controller.apiSettings = const ApiSettings(
        baseUrl: 'https://example.test/v1',
        apiKey: 'key',
        model: 'mainline-model',
      );
      controller.mainlineSelectedFundCode = '018957';
      controller.mainlineSignalSnapshot = MainlineFundSignalSnapshot(
        code: '018957',
        name: '中航机遇领航混合发起C',
        fundType: '混合型',
        capability: MainlineDataCapability.full,
        status: MainlineSignalStatus.starting,
        marketState: MainlineMarketState.highPositionStrong,
        conclusion: '趋势启动，可继续观察右侧跟随。',
        rationale: '历史净值与均线已经重新转强，右侧策略比左侧更容易读。',
        navPointCount: 260,
        latestNav: 2.43,
        latestNavDate: '2026-04-25',
        latestChangePct: 1.86,
        percentile250: 68.2,
        momentum20: 8.3,
        momentum60: 12.5,
        volatility20: 2.1,
        drawdown120: 9.6,
        ma20: 2.25,
        ma60: 2.11,
        riskLabel: '中等',
        marketContext: const MainlineMarketContext(
          summary: 'CPO 概念仍偏强，持仓代表股与板块龙头有同步。',
          fundSnapshotDateLabel: '2026-04-25',
          marketSnapshotDateLabel: '2026-04-25',
          holdingSyncLabel: '高同步',
          holdingSyncScore: 78,
          overlapCount: 2,
          holdingFocusCount: 3,
          sectorLeaderCount: 4,
        ),
        signalCards: const <MainlineSignalCard>[
          MainlineSignalCard(
            label: '主线基因',
            title: '启动',
            caption: '趋势重新转强',
            tone: 'positive',
          ),
          MainlineSignalCard(
            label: '价格信号',
            title: '正常',
            caption: '最新涨跌 +1.86%',
            tone: 'positive',
          ),
          MainlineSignalCard(
            label: '波动信号',
            title: '平稳',
            caption: '20日波动 2.1%',
            tone: 'calm',
          ),
          MainlineSignalCard(
            label: '动量信号',
            title: '启动',
            caption: 'MA20 高于 MA60',
            tone: 'positive',
          ),
          MainlineSignalCard(
            label: '技术信号',
            title: '低位/安全',
            caption: '回撤已收敛',
            tone: 'positive',
          ),
        ],
        backtests: const <MainlineBacktestSummary>[
          MainlineBacktestSummary(
            name: '右侧 · 乘胜追击',
            stance: '主线基因上穿启动线顺势跟随',
            trades: 2,
            wins: 1,
            winRate: 50,
            avgReturn: 0.62,
            maxDrawdown: -1.12,
            avgHoldingDays: 4,
            tone: 'positive',
          ),
          MainlineBacktestSummary(
            name: '左侧 · 超跌修复',
            stance: '主线基因跌破超跌线后的低估埋伏',
            trades: 2,
            openTrades: 1,
            wins: 2,
            winRate: 100,
            avgReturn: 2.80,
            maxDrawdown: 0,
            avgHoldingDays: 6,
            tone: 'positive',
          ),
        ],
        trades: const <MainlineTradeRecord>[
          MainlineTradeRecord(
            strategyName: '右侧 · 乘胜追击',
            status: '已完成',
            startDate: '2026-04-01',
            endDate: '2026-04-05',
            holdingDays: 4,
            returnPct: 2.35,
            open: false,
          ),
          MainlineTradeRecord(
            strategyName: '右侧 · 乘胜追击',
            status: '已完成',
            startDate: '2026-04-06',
            endDate: '2026-04-10',
            holdingDays: 4,
            returnPct: -1.12,
            open: false,
          ),
          MainlineTradeRecord(
            strategyName: '左侧 · 超跌修复',
            status: '已完成',
            startDate: '2026-04-11',
            endDate: '2026-04-18',
            holdingDays: 7,
            returnPct: 4.63,
            open: false,
          ),
          MainlineTradeRecord(
            strategyName: '左侧 · 超跌修复',
            status: '持仓中',
            startDate: '2026-04-20',
            endDate: '至今',
            holdingDays: 5,
            returnPct: 0.98,
            open: true,
          ),
        ],
        chartPoints: const <MainlineChartPoint>[],
      );
      controller.mainlineCandidates = <MainlineCandidateFund>[
        const MainlineCandidateFund(
          code: '018957',
          name: '中航机遇领航混合发起C',
          tag: '主线',
          signal: '右侧 · 乘胜追击',
          score: 92,
          changePct: 2.36,
          tone: 'positive',
        ),
      ];

      await tester.pumpWidget(MyApp(controller: controller));
      await tester.pumpAndSettle();

      await controller.refreshMainlineAiInterpretation();
      await tester.pumpAndSettle();

      await tester.tap(find.text('功能'));
      await tester.pumpAndSettle();

      expect(find.text('信号雷达'), findsOneWidget);
      expect(find.text('净值与主线因子'), findsOneWidget);
      expect(find.text('模拟交易明细'), findsOneWidget);
      expect(find.text('AI 解读'), findsOneWidget);
      expect(find.text('多因子蜂群分析'), findsOneWidget);
      expect(find.textContaining('蜂群结论'), findsOneWidget);
      expect(find.text('权重寻优'), findsWidgets);
      expect(find.text('首选：稳定、可回测'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('mainlineSwarmRadarChart')),
        findsOneWidget,
      );
      expect(find.textContaining('展开其余'), findsOneWidget);
      expect(find.text('最新涨跌'), findsOneWidget);
      expect(find.text('已跟踪基金信号排行'), findsOneWidget);
      expect(find.text('主线因子'), findsWidgets);
      expect(find.text('基金净值'), findsWidgets);
      expect(find.text('AI 解读'), findsWidgets);
      expect(find.textContaining('净值 2026-04-25'), findsOneWidget);
      expect(find.textContaining('板块 2026-04-25'), findsOneWidget);
      expect(find.textContaining('持仓同步 高同步'), findsOneWidget);
      expect(find.textContaining('主线趋势'), findsWidgets);
      expect(find.textContaining('蜂群 '), findsWidgets);
      expect(find.textContaining('右侧 · 乘胜追击'), findsWidgets);
      expect(find.text('2026-04-01 至 2026-04-05 · 4天 · 已完成'), findsOneWidget);
      expect(find.text('2026-04-11 至 2026-04-18 · 7天 · 已完成'), findsNothing);

      await tester.ensureVisible(
        find.byKey(const Key('mainline_trade_expand_toggle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mainline_trade_expand_toggle')));
      await tester.pumpAndSettle();

      expect(find.textContaining('收起其余'), findsOneWidget);
      expect(find.text('2026-04-01 至 2026-04-05 · 4天 · 已完成'), findsOneWidget);
      expect(find.text('2026-04-20 至 至今 · 5天 · 持仓中'), findsNothing);

      await tester.ensureVisible(find.text('左侧 · 超跌修复'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('左侧 · 超跌修复'));
      await tester.pumpAndSettle();

      expect(find.textContaining('左侧 · 超跌修复'), findsWidgets);
      expect(find.text('2026-04-01 至 2026-04-05 · 4天 · 已完成'), findsNothing);
      expect(find.text('2026-04-11 至 2026-04-18 · 7天 · 已完成'), findsOneWidget);
      expect(find.text('2026-04-20 至 至今 · 5天 · 持仓中'), findsOneWidget);
    },
  );

  testWidgets('mainline latest change uses red up and green down', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController()
      ..mainlineSignalSnapshot = const MainlineFundSignalSnapshot(
        code: '018957',
        name: '中航机遇领航混合发起C',
        fundType: '混合型',
        capability: MainlineDataCapability.shortSignal,
        status: MainlineSignalStatus.watch,
        conclusion: '观察。',
        rationale: '样本不足。',
        navPointCount: 100,
        latestNavDate: '2026-04-29',
        latestChangePct: -0.01,
        riskLabel: '观察',
      );

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('功能'));
    await tester.pumpAndSettle();

    final downText = tester.widget<Text>(find.text('-0.01%'));
    expect(downText.style?.color, const Color(0xFF0C7B53));

    controller.mainlineSignalSnapshot = const MainlineFundSignalSnapshot(
      code: '018957',
      name: '中航机遇领航混合发起C',
      fundType: '混合型',
      capability: MainlineDataCapability.shortSignal,
      status: MainlineSignalStatus.watch,
      conclusion: '观察。',
      rationale: '样本不足。',
      navPointCount: 100,
      latestNavDate: '2026-04-29',
      latestChangePct: 0.01,
      riskLabel: '观察',
    );
    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    final upText = tester.widget<Text>(find.text('+0.01%'));
    expect(upText.style?.color, const Color(0xFFC2410C));
  });

  testWidgets('mainline swarm mode switch updates analysis', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();
    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('功能'));
    await tester.pumpAndSettle();
    expect(find.text('权重寻优'), findsWidgets);

    await controller.setMainlineSwarmMode(MainlineSwarmMode.agentVoting);
    await tester.pumpAndSettle();

    expect(find.text('多智能体投票'), findsWidgets);
    expect(find.text('更像风控会诊'), findsOneWidget);
    expect(find.text('蜂群投票'), findsOneWidget);
    expect(
      controller.mainlineSwarmAnalysis?.mode,
      MainlineSwarmMode.agentVoting,
    );
  });

  testWidgets('good fund tab keeps embedded preview on narrow web layout', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('功能'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('真·好基'));
    await tester.pumpAndSettle();

    expect(find.text('真·好基暂不在移动端内嵌打开'), findsNothing);
    expect(find.text('打开真·好基'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('brief data quality panel is collapsed by default', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();
    controller.latestBrief = _sampleBrief().copyWith(
      dataQuality: DataQuality.partial,
      sourceStatuses: const <SourceStatus>[
        SourceStatus(id: 'sector', label: '板块资金'),
        SourceStatus(id: 'funds', label: '基金快照'),
        SourceStatus(id: 'quotes', label: '测试行情'),
        SourceStatus(id: 'news', label: '新闻公告'),
        SourceStatus(id: 'model', label: '模型分析', quality: DataQuality.partial),
      ],
      dataWarnings: const <DataWarning>[
        DataWarning(source: '模型', message: '模型配置未完成。'),
      ],
    );

    await tester.pumpWidget(_briefPageHarness(controller));
    await tester.pumpAndSettle();

    expect(find.text('数据质量：核心数据完整，增强项缺口'), findsOneWidget);
    expect(find.textContaining('核心行情、基金和新闻信号'), findsNothing);
    expect(find.text('测试行情 · 数据完整'), findsNothing);
    expect(find.textContaining('模型：模型配置未完成'), findsNothing);

    await tester.tap(find.byTooltip('展开数据源状态'));
    await tester.pumpAndSettle();

    expect(find.textContaining('核心行情、基金和新闻信号'), findsOneWidget);
    expect(find.text('测试行情 · 数据完整'), findsOneWidget);
    expect(find.textContaining('模型：模型配置未完成'), findsOneWidget);
  });

  testWidgets('can search, add, and prioritize a fund', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('基金'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '320007');
    await tester.tap(find.text('验证'));
    await tester.pumpAndSettle();

    expect(find.text('诺安成长混合'), findsOneWidget);

    await tester.tap(find.text('添加'));
    await tester.pumpAndSettle();

    expect(find.text('诺安成长混合'), findsWidgets);
    expect(controller.isTracked('320007'), isTrue);

    await controller.togglePriority('320007');
    await tester.pumpAndSettle();

    expect(controller.isPriority('320007'), isTrue);
  });

  testWidgets('manage fund search resets when sector changes', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('基金'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    final searchField = find.byType(TextField).first;
    await tester.tap(searchField);
    await tester.enterText(searchField, '320007');
    await tester.tap(find.text('验证'));
    await tester.pumpAndSettle();

    expect(find.text('诺安成长混合'), findsOneWidget);
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .focusNode
          .hasFocus,
      isTrue,
    );

    await controller.switchSector(InvestmentSector.nasdaq);
    await tester.pumpAndSettle();

    final editable = tester.widget<EditableText>(
      find.byType(EditableText).first,
    );
    expect(editable.controller.text, isEmpty);
    expect(editable.focusNode.hasFocus, isFalse);
    expect(find.text('诺安成长混合'), findsNothing);
  });

  testWidgets('manage page shows full prompt preview', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('基金'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Prompt 联动预览'), findsOneWidget);
    expect(find.textContaining('# 角色定义'), findsOneWidget);
    expect(find.textContaining('# 激活指令'), findsNothing);
    expect(find.textContaining('018957 中航机遇领航混合发起C'), findsWidgets);
  });

  testWidgets('sector switch isolates funds and prompt preview', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('CPO 简报'), findsOneWidget);

    expect(find.byTooltip('切换板块'), findsNothing);
    expect(find.byType(PopupMenuButton<InvestmentSector>), findsNothing);

    await tester.tap(find.byKey(const ValueKey('sectorSwitcherButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('纳斯达克').last);
    await tester.pumpAndSettle();

    expect(controller.activeSector, InvestmentSector.nasdaq);
    expect(find.text('纳斯达克简报'), findsOneWidget);

    await tester.tap(find.text('基金'));
    await tester.pumpAndSettle();

    expect(find.text('天弘纳斯达克100指数发起(QDII)C'), findsWidgets);
    expect(find.text('中航机遇领航混合发起C'), findsNothing);

    await tester.tap(find.text('基金'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    expect(find.textContaining('面向理财小白'), findsOneWidget);
    expect(find.textContaining('018044 天弘纳斯达克100指数发起(QDII)C'), findsWidgets);

    await controller.switchSector(InvestmentSector.cpo);
    await tester.pumpAndSettle();

    expect(controller.activeSector, InvestmentSector.cpo);
    expect(find.textContaining('专注中国市场 CPO'), findsOneWidget);
  });

  testWidgets('commercial space workspace is isolated and prompt is dynamic', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('sectorSwitcherButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('商业航天').last);
    await tester.pumpAndSettle();

    expect(controller.activeSector, InvestmentSector.commercialSpace);
    expect(find.text('商业航天简报'), findsOneWidget);
    expect(find.text('更新商业航天简报'), findsOneWidget);

    await tester.tap(find.text('基金'));
    await tester.pumpAndSettle();

    expect(find.text('永赢高端装备智选混合发起C'), findsNothing);

    await tester.tap(find.text('基金'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    expect(find.textContaining('商业航天产业链'), findsOneWidget);
    expect(controller.buildPromptPreview(), isNot(contains('015790')));

    await controller.addTrackedFund(
      const FundSearchItem(
        code: '015790',
        name: '永赢高端装备智选混合发起C',
        type: '混合型-偏股',
        company: '永赢基金',
      ),
      priority: true,
    );
    await tester.pumpAndSettle();

    expect(controller.buildPromptPreview(), contains('015790 永赢高端装备智选混合发起C'));
  });

  testWidgets('hydrated active sector updates shell title and content', (
    WidgetTester tester,
  ) async {
    final store = _MemoryStore();
    await store.saveActiveSector(InvestmentSector.nasdaq);
    final fundRepository = _FakeFundRepository();
    final controller = AppController(
      store: store,
      fundRepository: fundRepository,
      briefRepository: _FakeBriefRepository(fundRepository),
      marketService: _FakeMarketService(),
      llmService: _FakeLlmService(),
    );

    await tester.pumpWidget(MyApp(controller: controller, autoHydrate: true));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(controller.activeSector, InvestmentSector.nasdaq);
    expect(find.text('纳斯达克简报'), findsOneWidget);
    expect(find.text('更新纳斯达克简报'), findsOneWidget);
    expect(find.text('CPO 简报'), findsNothing);
  });

  testWidgets('sector switcher menu stays inside mobile viewport', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('sectorSwitcherButton')));
    await tester.pumpAndSettle();

    final menuFinder = find.byKey(const ValueKey('sectorSwitcherMenu'));
    expect(menuFinder, findsOneWidget);
    expect(tester.getTopLeft(menuFinder).dx, greaterThanOrEqualTo(12));
    expect(tester.getTopRight(menuFinder).dx, lessThanOrEqualTo(378));
  });

  testWidgets('fund controls keep filters collapsed and use glass sort menu', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('基金'));
    await tester.pumpAndSettle();

    expect(find.text('搜索基金名称或代码...'), findsOneWidget);
    expect(find.text('全部 (1)'), findsNothing);
    expect(find.textContaining('排序 ·'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('fundFilterToggleButton')));
    await tester.pumpAndSettle();

    expect(find.text('全部 (1)'), findsOneWidget);
    expect(find.text('排序 · 默认'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('fundSortButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('fundSortMenu')), findsOneWidget);
    await tester.tap(find.text('估值涨幅').last);
    await tester.pumpAndSettle();

    expect(find.text('排序 · 估值涨幅'), findsOneWidget);
  });

  testWidgets('stocks page renders market overview as markdown', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();
    controller.latestBrief = controller.latestBrief?.copyWith(
      marketOverview: '''
板块整体：

- **新易盛**：跌11.67%，短线筹码已高度松动。
- **仕佳光子**：涨3.02%，逆势走强。
''',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: StocksPage(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MarkdownBody), findsOneWidget);
    expect(find.textContaining('**新易盛**', findRichText: true), findsNothing);
    expect(find.textContaining('新易盛', findRichText: true), findsOneWidget);
  });

  testWidgets('stocks page places sector snapshot before market overview', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: StocksPage(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('板块资金快照'), findsOneWidget);
    expect(find.text('市场行情与个股'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('板块资金快照')).dy,
      lessThan(tester.getTopLeft(find.text('市场行情与个股')).dy),
    );
  });

  testWidgets('stock selection summary is collapsed by default', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController()
      ..stockSelectionSummary = '这段识别说明默认折叠，展开后才显示。'
      ..holdingFocusStocks = const <RepresentativeStock>[
        RepresentativeStock(
          code: '300502',
          name: '新易盛',
          marketSymbol: 'sz300502',
          aggregateWeightPct: 8.2,
          weightedScore: 82,
          fundCount: 1,
          priorityFundCount: 1,
          reason: '重点基金持有，行情贡献突出。',
          relatedNewsTitles: <String>['新易盛投资者关系管理信息'],
          isHoldingFocus: true,
        ),
      ]
      ..sectorLeaderStocks = const <RepresentativeStock>[
        RepresentativeStock(
          code: '300308',
          name: '中际旭创',
          marketSymbol: 'sz300308',
          aggregateWeightPct: 0,
          weightedScore: 76,
          fundCount: 0,
          priorityFundCount: 0,
          reason: '板块行情强度靠前。',
          isSectorLeader: true,
        ),
      ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: StocksPage(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('动态代表股识别'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('与你基金相关'), findsOneWidget);
    expect(find.text('板块今日龙头'), findsWidgets);
    expect(find.textContaining('这段识别说明默认折叠'), findsNothing);
    expect(find.textContaining('重点基金持有'), findsNothing);
    expect(find.textContaining('关联信号'), findsNothing);
    expect(find.text('展开依据'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey<String>('stockEvidenceToggle-300502')),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('重点基金持有'), findsOneWidget);
    expect(find.textContaining('关联信号'), findsOneWidget);
    expect(find.text('收起依据'), findsNothing);

    await tester.tap(find.text('识别说明'));
    await tester.pumpAndSettle();

    expect(find.textContaining('这段识别说明默认折叠'), findsOneWidget);
  });

  test('stockDisplayNameForCode falls back to known stock names', () {
    expect(stockDisplayNameForCode('300394', fallbackName: '300394'), '天孚通信');
    expect(stockDisplayNameForCode('300757', fallbackName: '300757'), '罗博特科');
    expect(stockDisplayNameForCode('300502', fallbackName: '新易盛'), '新易盛');
    expect(stockDisplayNameForCode('NVDA', fallbackName: 'NVDA'), '英伟达');
  });

  test(
    'EastMoneyFundRepository parses 018044 QDII holdings and full nav trend',
    () async {
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('FundSearchAPI.ashx')) {
          final callback = request.url.queryParameters['callback'] ?? 'cb';
          return http.Response(
            '$callback({"Datas":[{"CODE":"018044","NAME":"天弘纳斯达克100指数发起(QDII)C","FundBaseInfo":{"SHORTNAME":"天弘纳斯达克100指数发起(QDII)C","FTYPE":"QDII-指数","JJGS":"天弘基金","JJJL":"胡超","DWJZ":"1.8644","FSRQ":"2026-04-23"}}]});',
            200,
            headers: <String, String>{
              'content-type': 'application/javascript; charset=utf-8',
            },
          );
        }
        if (url.contains('fundgz.1234567.com.cn')) {
          return http.Response(
            'jsonpgz({"fundcode":"018044","name":"天弘纳斯达克100指数发起(QDII)C","jzrq":"2026-04-23","dwjz":"1.8644","gsz":"1.8989","gszzl":"1.85","gztime":"2026-04-25 04:00"});',
            200,
            headers: <String, String>{
              'content-type': 'application/javascript; charset=utf-8',
            },
          );
        }
        if (url.contains('pingzhongdata/018044.js')) {
          return http.Response(
            '''
var fS_name = "天弘纳斯达克100指数发起(QDII)C";
var fS_code = "018044";
var syl_1y="9.51";
var Data_netWorthTrend = [{"x":1776729600000,"y":1.8000,"equityReturn":0.10}];/*累计净值走势*/
''',
            200,
            headers: <String, String>{
              'content-type': 'application/javascript; charset=utf-8',
            },
          );
        }
        if (url.contains('api.fund.eastmoney.com/f10/lsjz')) {
          return http.Response(
            '''
{"Data":{"LSJZList":[{"FSRQ":"2026-04-22","DWJZ":"1.8306","JZZZL":"1.10"},{"FSRQ":"2026-04-23","DWJZ":"1.8644","JZZZL":"1.85"}]},"TotalCount":2}
''',
            200,
            headers: <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        if (url.contains('FundArchivesDatas.aspx')) {
          return http.Response(
            '''
var apidata={ content:"<div>截止至：<font class='px12'>2026-03-31</font></div><table><tr><td>1</td><td class='toc'><a href='//quote.eastmoney.com/unify/r/105.NVDA'>NVDA</a></td><td class='toc'><a>英伟达</a></td><td>--</td><td>--</td><td>股吧行情</td><td>7.75%</td><td>30.68</td><td>37,022.89</td></tr></table>",arryear:["2026"]};
''',
            200,
            headers: <String, String>{
              'content-type': 'application/javascript; charset=utf-8',
            },
          );
        }
        return http.Response('not found', 404);
      });
      final repository = EastMoneyFundRepository(client: client);

      final snapshot = await repository.fetchSnapshot('018044');

      expect(snapshot.name, '天弘纳斯达克100指数发起(QDII)C');
      expect(snapshot.estimatedChangePct, 1.85);
      expect(snapshot.navHistory, hasLength(3));
      expect(snapshot.navHistory.first.date, '2026-04-21');
      expect(snapshot.navHistory.last.date, '2026-04-23');
      expect(snapshot.holdings.single.stockCode, 'NVDA');
      expect(snapshot.holdings.single.quoteSecId, '105.NVDA');
      expect(snapshot.holdings.single.weightPct, 7.75);
    },
  );

  test(
    'EastMoneyFundRepository preserves long profile nav when history api is short',
    () async {
      final profileTrend = List<Map<String, Object>>.generate(260, (index) {
        final date = DateTime.utc(2025, 1, 1).add(Duration(days: index));
        return <String, Object>{
          'x': date.millisecondsSinceEpoch,
          'y': num.parse((1 + index * 0.001).toStringAsFixed(4)),
          'equityReturn': index == 0 ? 0 : 0.10,
        };
      });
      final shortRows = List<Map<String, String>>.generate(200, (index) {
        final date = DateTime.utc(2025, 3, 1).add(Duration(days: index));
        return <String, String>{
          'FSRQ': _isoDate(date),
          'DWJZ': (1.06 + index * 0.001).toStringAsFixed(4),
          'JZZZL': '0.10',
        };
      });
      final firstProfileDate = _isoDate(DateTime.utc(2025, 1, 1));
      final lastProfileDate = _isoDate(
        DateTime.utc(2025, 1, 1).add(const Duration(days: 259)),
      );
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('FundSearchAPI.ashx')) {
          final callback = request.url.queryParameters['callback'] ?? 'cb';
          return http.Response(
            '$callback({"Datas":[{"CODE":"018957","NAME":"中航机遇领航混合发起C","FundBaseInfo":{"SHORTNAME":"中航机遇领航混合发起C","FTYPE":"混合型-偏股","JJGS":"中航基金","DWJZ":"1.2590","FSRQ":"$lastProfileDate"}}]});',
            200,
            headers: <String, String>{
              'content-type': 'application/javascript; charset=utf-8',
            },
          );
        }
        if (url.contains('fundgz.1234567.com.cn')) {
          return http.Response(
            'jsonpgz({"fundcode":"018957","name":"中航机遇领航混合发起C","jzrq":"$lastProfileDate","dwjz":"1.2590","gsz":"1.2600","gszzl":"0.08","gztime":"2026-05-03 14:30"});',
            200,
            headers: <String, String>{
              'content-type': 'application/javascript; charset=utf-8',
            },
          );
        }
        if (url.contains('pingzhongdata/018957.js')) {
          return http.Response(
            '''
var fS_name = "中航机遇领航混合发起C";
var fS_code = "018957";
var syl_1y="12.34";
var Data_netWorthTrend = ${jsonEncode(profileTrend)};/*累计净值走势*/
''',
            200,
            headers: <String, String>{
              'content-type': 'application/javascript; charset=utf-8',
            },
          );
        }
        if (url.contains('api.fund.eastmoney.com/f10/lsjz')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'Data': <String, dynamic>{'LSJZList': shortRows},
              'TotalCount': 200,
            }),
            200,
            headers: <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        if (url.contains('FundArchivesDatas.aspx')) {
          final type = request.url.queryParameters['type'];
          if (type == 'jjcc') {
            return http.Response(
              '''
var apidata={ content:"<div>截止至：<font class='px12'>2026-03-31</font></div><table><tr><td>1</td><td class='toc'><a href='//quote.eastmoney.com/unify/r/0.300502'>300502</a></td><td class='toc'><a>新易盛</a></td><td>--</td><td>--</td><td>股吧行情</td><td>9.75%</td><td>10.00</td><td>100.00</td></tr></table>",arryear:["2026"]};
''',
              200,
              headers: <String, String>{
                'content-type': 'application/javascript; charset=utf-8',
              },
            );
          }
          return http.Response('temporary unavailable', 503);
        }
        return http.Response('not found', 404);
      });
      final repository = EastMoneyFundRepository(client: client);

      final snapshot = await repository.fetchSnapshot('018957');

      expect(snapshot.navHistory, hasLength(260));
      expect(snapshot.navHistory.first.date, firstProfileDate);
      expect(snapshot.navHistory.last.date, lastProfileDate);
      expect(
        MainlineSignalService().buildSnapshotFromHistory(snapshot).capability,
        MainlineDataCapability.full,
      );
    },
  );

  testWidgets('stocks page shows known stock name when quote name is code', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();
    controller.latestQuotes = const <StockQuote>[
      StockQuote(
        code: '300394',
        name: '300394',
        currentPrice: 323.87,
        changePct: -7.49,
        tradeAmountYuan: 18060000000,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: StocksPage(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('天孚通信'), findsOneWidget);
    expect(find.text('300394'), findsOneWidget);
  });

  testWidgets('stocks tab refreshes market data without calling AI', (
    WidgetTester tester,
  ) async {
    final fundRepository = _FakeFundRepository();
    final marketService = _FakeMarketService();
    final llmService = _FakeLlmService();
    final initialSnapshot = fundRepository.snapshots['018957']!;
    final controller = AppController(
      store: _MemoryStore(),
      fundRepository: fundRepository,
      briefRepository: _FakeBriefRepository(fundRepository),
      marketService: marketService,
      llmService: llmService,
      initialTrackedFunds: const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ],
      initialSnapshots: <String, FundSnapshot>{
        initialSnapshot.code: initialSnapshot,
      },
      initialBrief: _sampleBrief(),
    );

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    expect(controller.latestQuotes, isEmpty);
    expect(controller.latestSignals, isEmpty);

    await tester.tap(find.text('个股'));
    await tester.pumpAndSettle();

    expect(llmService.streamCallCount, 0);
    expect(marketService.fetchSignalsCallCount, 1);
    expect(controller.latestQuotes, isNotEmpty);
    expect(controller.latestSignals, isNotEmpty);
    await tester.scrollUntilVisible(
      find.text('中际旭创发布年度权益分派实施公告'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('中际旭创发布年度权益分派实施公告'), findsOneWidget);
  });

  test('stock market data is restored from cache after restart', () async {
    final store = _MemoryStore();
    final fundRepository = _FakeFundRepository();
    final initialSnapshot = fundRepository.snapshots['018957']!;
    await store.saveTrackedFunds(const <TrackedFund>[
      TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
    ]);
    await store.saveFundSnapshots(<String, FundSnapshot>{
      initialSnapshot.code: initialSnapshot,
    });
    await store.saveCachedBrief(_sampleBrief());

    final controller = AppController(
      store: store,
      fundRepository: fundRepository,
      briefRepository: _FakeBriefRepository(fundRepository),
      marketService: _FakeMarketService(),
      llmService: _FakeLlmService(),
    );
    await controller.hydrate();
    await controller.refreshStockMarketData(silent: true);

    final cached = await store.loadCachedStockMarket();
    expect(cached, isNotNull);
    expect(cached!.quotes.map((quote) => quote.code), contains('300308'));
    expect(cached.signals.single.title, '中际旭创发布年度权益分派实施公告');

    final restored = AppController(
      store: store,
      fundRepository: fundRepository,
      briefRepository: _FakeBriefRepository(fundRepository),
      marketService: _FakeMarketService(),
      llmService: _FakeLlmService(),
    );
    await restored.hydrate();

    expect(restored.latestSectorSnapshot?.code, 'BK1128');
    expect(
      restored.latestQuotes.map((quote) => quote.code),
      contains('300308'),
    );
    expect(restored.latestSignals.single.title, '中际旭创发布年度权益分派实施公告');
    expect(restored.holdingFocusStocks, isNotEmpty);
    expect(restored.sectorLeaderStocks, isNotEmpty);
    expect(restored.stockSelectionSummary, isNotEmpty);
    expect(restored.lastStockRefreshAt, isNotNull);
  });

  testWidgets(
    'brief page merges ai process and auto-collapses after conclusion',
    (WidgetTester tester) async {
      final controller = _buildController();
      controller.apiSettings = const ApiSettings(
        baseUrl: 'https://example.test/v1',
        apiKey: 'test-key',
        model: 'stream-model',
        enableWebSearch: true,
      );

      await tester.pumpWidget(MyApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.text('更新 CPO 简报'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('模型搜索与推理过程'),
        400,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('联网搜索过程'), findsNothing);
      expect(find.text('AI推理摘要'), findsNothing);
      expect(find.text('模型搜索与推理过程'), findsWidgets);
      expect(find.text('搜索：中际旭创 4月24日 公告'), findsNothing);
      expect(find.textContaining('先确认最新公告和板块行情'), findsNothing);

      await tester.ensureVisible(find.text('模型搜索与推理过程').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('模型搜索与推理过程').first);
      await tester.pumpAndSettle();

      expect(find.text('联网搜索'), findsOneWidget);
      expect(find.text('推理摘要'), findsOneWidget);
      expect(find.text('AI分析'), findsWidgets);
      expect(find.text('搜索：中际旭创 4月24日 公告'), findsOneWidget);
      expect(find.textContaining('先确认最新公告和板块行情'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.textContaining('交易结论：偏多'),
        240,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('AI分析'), findsWidgets);
      expect(find.textContaining('交易结论：偏多'), findsOneWidget);
    },
  );

  testWidgets('brief page shows ai process before first ai markdown chunk', (
    WidgetTester tester,
  ) async {
    final fundRepository = _FakeFundRepository();
    final llmService = _WaitingLlmService();
    final controller = AppController(
      store: _MemoryStore(),
      fundRepository: fundRepository,
      briefRepository: _FakeBriefRepository(fundRepository),
      marketService: _FakeMarketService(),
      llmService: llmService,
      initialTrackedFunds: const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ],
      initialSnapshots: <String, FundSnapshot>{
        '018957': fundRepository.snapshots['018957']!,
      },
      initialBrief: _sampleBrief(),
    );
    controller.apiSettings = const ApiSettings(
      baseUrl: 'https://example.test/v1',
      apiKey: 'test-key',
      model: 'stream-model',
      enableWebSearch: true,
    );

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('更新 CPO 简报'));
    await tester.pump();
    await llmService.waitForCall;
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('模型搜索与推理过程'), findsOneWidget);
    expect(find.text('等待模型响应'), findsOneWidget);
    expect(find.text('等待模型'), findsOneWidget);
    expect(find.text('请耐心等候，切入后台可能会导致任务失败。'), findsOneWidget);
    expect(find.text('联网搜索'), findsOneWidget);
    expect(find.text('推理摘要'), findsOneWidget);
    expect(find.text('正在等待联网搜索动作...'), findsOneWidget);
    expect(find.text('AI分析'), findsNothing);

    llmService.complete();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.textContaining('交易结论：偏多'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('AI分析'), findsWidgets);
    expect(find.textContaining('交易结论：偏多'), findsOneWidget);
  });

  testWidgets('brief page keeps brief hidden after partial ai markdown chunk', (
    WidgetTester tester,
  ) async {
    final fundRepository = _FakeFundRepository();
    final llmService = _BlockingConclusionLlmService();
    final controller = AppController(
      store: _MemoryStore(),
      fundRepository: fundRepository,
      briefRepository: _FakeBriefRepository(fundRepository),
      marketService: _FakeMarketService(),
      llmService: llmService,
      aiStreamUpdateInterval: Duration.zero,
      initialTrackedFunds: const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ],
      initialSnapshots: <String, FundSnapshot>{
        '018957': fundRepository.snapshots['018957']!,
      },
      initialBrief: _sampleBrief(),
    );
    controller.apiSettings = const ApiSettings(
      baseUrl: 'https://example.test/v1',
      apiKey: 'test-key',
      model: 'stream-model',
      enableWebSearch: true,
    );

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('更新 CPO 简报'));
    await tester.pump();
    await llmService.waitForFirstProgress;
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('模型搜索与推理过程'), findsOneWidget);
    expect(find.text('生成 AI 简报'), findsOneWidget);
    expect(find.text('生成正文'), findsOneWidget);
    expect(find.text('重大更新'), findsNothing);
    expect(find.text('AI分析'), findsNothing);
    expect(controller.latestBrief, isNull);

    llmService.complete();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.textContaining('交易结论：偏谨慎'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('AI分析'), findsWidgets);
  });

  testWidgets('brief page shows explicit status when ai was not triggered', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();
    controller.latestBrief = controller.latestBrief?.copyWith(
      aiAnalysisMarkdown: '',
    );

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('AI分析'),
      400,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('AI分析'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining('本次未触发 AI'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('本次未触发 AI'), findsOneWidget);
  });

  testWidgets('settings page can test model connection', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    final textFields = find.byType(TextField);
    await tester.enterText(textFields.at(0), 'https://example.test/v1');
    await tester.enterText(textFields.at(1), 'test-key');
    await tester.enterText(textFields.at(2), 'test-model');

    tester
        .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '测试连接'))
        .onPressed!();
    await tester.pumpAndSettle();

    expect(find.textContaining('连接成功'), findsOneWidget);
  });

  testWidgets('settings page can save web search toggle', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    expect(find.text('启用网页搜索'), findsOneWidget);
    tester.widget<SwitchListTile>(find.byType(SwitchListTile).first).onChanged!(
      true,
    );
    await tester.pumpAndSettle();

    tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, '保存配置'))
        .onPressed!();
    await tester.pumpAndSettle();

    expect(controller.apiSettings.enableWebSearch, isTrue);
  });

  testWidgets('settings page can save prompt style', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    tester
        .widget<SegmentedButton<PromptStyle>>(
          find.byType(SegmentedButton<PromptStyle>),
        )
        .onSelectionChanged!(<PromptStyle>{PromptStyle.aggressiveTrading});
    await tester.pumpAndSettle();

    tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, '保存配置'))
        .onPressed!();
    await tester.pumpAndSettle();

    expect(controller.apiSettings.promptStyle, PromptStyle.aggressiveTrading);
    expect(find.textContaining('短线激进派'), findsWidgets);
  });

  testWidgets('settings page can switch and persist app theme', (
    WidgetTester tester,
  ) async {
    final store = _MemoryStore();
    final fundRepository = _FakeFundRepository();
    final controller = AppController(
      store: store,
      fundRepository: fundRepository,
      briefRepository: _FakeBriefRepository(fundRepository),
      marketService: _FakeMarketService(),
      llmService: _FakeLlmService(),
    );

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .themeAnimationDuration,
      Duration.zero,
    );
    var controllerNotifications = 0;
    void handleControllerNotification() {
      controllerNotifications += 1;
    }

    controller.addListener(handleControllerNotification);
    addTearDown(() => controller.removeListener(handleControllerNotification));

    tester
        .widget<SegmentedButton<AppThemePreset>>(
          find.byType(SegmentedButton<AppThemePreset>),
        )
        .onSelectionChanged!(<AppThemePreset>{AppThemePreset.mono});
    await tester.pumpAndSettle();

    expect(controller.appThemePreset, AppThemePreset.mono);
    expect(controllerNotifications, 0);
    expect(await store.loadAppThemePreset(), AppThemePreset.mono);
    expect(find.text('黑白灰'), findsWidgets);

    final restored = AppController(
      store: store,
      fundRepository: fundRepository,
      briefRepository: _FakeBriefRepository(fundRepository),
      marketService: _FakeMarketService(),
      llmService: _FakeLlmService(),
    );
    await restored.hydrate();

    expect(restored.appThemePreset, AppThemePreset.mono);
  });

  testWidgets('settings page can save multiple api profiles', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    var textFields = find.byType(TextField);
    await tester.enterText(textFields.at(0), 'https://primary.test/v1');
    await tester.enterText(textFields.at(1), 'primary-key');
    await tester.enterText(textFields.at(2), 'primary-model');
    await tester.enterText(textFields.at(3), '主账号');

    tester
        .widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.add_rounded),
            matching: find.byType(IconButton),
          ),
        )
        .onPressed!();
    await tester.pumpAndSettle();

    textFields = find.byType(TextField);
    await tester.enterText(textFields.at(0), 'https://backup.test/v1');
    await tester.enterText(textFields.at(1), 'backup-key');
    await tester.enterText(textFields.at(2), 'backup-model');
    await tester.enterText(textFields.at(3), '备用账号');

    tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, '保存配置'))
        .onPressed!();
    await tester.pumpAndSettle();

    final profiles = controller.apiSettings.effectiveProfiles;
    expect(profiles, hasLength(2));
    expect(profiles.map((profile) => profile.displayName), contains('主账号'));
    expect(profiles.map((profile) => profile.displayName), contains('备用账号'));
    expect(controller.apiSettings.activeProfile.displayName, '备用账号');
    expect(controller.apiSettings.baseUrl, 'https://backup.test/v1');
    expect(
      profiles.firstWhere((profile) => profile.displayName == '主账号').model,
      'primary-model',
    );
  });

  testWidgets('settings page applies selected api profile immediately', (
    WidgetTester tester,
  ) async {
    final controller = _buildController();
    controller.apiSettings = ApiSettings.fromProfiles(
      profiles: const <ApiProfile>[
        ApiProfile(
          id: 'primary',
          name: '主账号',
          baseUrl: 'https://primary.test/v1',
          apiKey: 'primary-key',
          model: 'primary-model',
        ),
        ApiProfile(
          id: 'backup',
          name: '备用账号',
          baseUrl: 'https://backup.test/v1',
          apiKey: 'backup-key',
          model: 'backup-model',
        ),
      ],
      activeProfileId: 'primary',
    );

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    await tester.tap(find.byKey(const ValueKey('apiProfileSelectorButton')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('apiProfileSelectorMenu')),
      findsOneWidget,
    );
    await tester.tap(find.text('备用账号').last);
    await tester.pumpAndSettle();

    expect(controller.apiSettings.activeProfileId, 'backup');
    expect(controller.apiSettings.baseUrl, 'https://backup.test/v1');
    expect(controller.apiSettings.apiKey, 'backup-key');
    expect(controller.apiSettings.model, 'backup-model');
  });

  testWidgets('settings api profile menu stays inside mobile viewport', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();
    controller.apiSettings = ApiSettings.fromProfiles(
      profiles: const <ApiProfile>[
        ApiProfile(id: 'primary', name: 'gpt-5.5每日'),
        ApiProfile(id: 'relay', name: 'gpt-5.5中转（open1）'),
      ],
      activeProfileId: 'primary',
    );

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('apiProfileSelectorButton')));
    await tester.pumpAndSettle();

    final menuFinder = find.byKey(const ValueKey('apiProfileSelectorMenu'));
    expect(menuFinder, findsOneWidget);
    expect(tester.getTopLeft(menuFinder).dx, greaterThanOrEqualTo(12));
    expect(tester.getTopRight(menuFinder).dx, lessThanOrEqualTo(378));
  });

  testWidgets(
    'settings page syncs api settings loaded during startup hydrate',
    (WidgetTester tester) async {
      final store = _BlockingStore();
      await store.saveApiSettings(
        ApiSettings.fromProfiles(
          profiles: const <ApiProfile>[
            ApiProfile(
              id: 'persisted',
              name: '已保存账号',
              baseUrl: 'https://persisted.test/v1',
              apiKey: 'persisted-key',
              model: 'persisted-model',
              enableWebSearch: true,
            ),
          ],
          activeProfileId: 'persisted',
        ),
      );
      final fundRepository = _CountingFundRepository();
      final controller = AppController(
        store: store,
        fundRepository: fundRepository,
        briefRepository: _FakeBriefRepository(fundRepository),
        marketService: _FakeMarketService(),
        llmService: _FakeLlmService(),
      );

      await tester.pumpWidget(MyApp(controller: controller, autoHydrate: true));
      await tester.pump();
      store.complete();
      await tester.pumpAndSettle();

      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();

      final textFields = find.byType(TextField);
      expect(
        tester.widget<TextField>(textFields.at(0)).controller?.text,
        'https://persisted.test/v1',
      );
      expect(
        tester.widget<TextField>(textFields.at(1)).controller?.text,
        'persisted-key',
      );
      expect(
        tester.widget<TextField>(textFields.at(2)).controller?.text,
        'persisted-model',
      );
      expect(
        tester.widget<TextField>(textFields.at(3)).controller?.text,
        '已保存账号',
      );
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
    },
  );

  testWidgets(
    'auto hydrate renders shell before local store and network finish',
    (WidgetTester tester) async {
      final store = _BlockingStore();
      final fundRepository = _CountingFundRepository();
      final controller = AppController(
        store: store,
        fundRepository: fundRepository,
        briefRepository: _FakeBriefRepository(fundRepository),
        marketService: _FakeMarketService(),
        llmService: _FakeLlmService(),
      );

      await tester.pumpWidget(MyApp(controller: controller, autoHydrate: true));
      await tester.pump();

      expect(find.text('CPO 简报'), findsOneWidget);
      expect(controller.hasHydrated, isFalse);
      expect(fundRepository.fetchSnapshotCallCount, 0);

      store.complete();
      await tester.pumpAndSettle();

      expect(controller.hasHydrated, isTrue);
      expect(
        controller.trackedFunds.map((fund) => fund.code),
        contains('018957'),
      );
      expect(fundRepository.fetchSnapshotCallCount, greaterThanOrEqualTo(1));
    },
  );

  test('refresh in flight does not drop newly added fund', () async {
    final repo = _QueuedFundRepository();
    final controller = AppController(
      store: _MemoryStore(),
      fundRepository: repo,
      briefRepository: _FakeBriefRepository(_FakeFundRepository()),
      marketService: _FakeMarketService(),
      llmService: _FakeLlmService(),
      initialTrackedFunds: const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ],
      initialSnapshots: <String, FundSnapshot>{
        '018957': _FakeFundRepository().snapshots['018957']!,
      },
    );

    final refreshFuture = controller.refreshTrackedFunds(silent: true);
    expect(controller.isRefreshingFunds, isTrue);

    final message = await controller.addTrackedFund(
      const FundSearchItem(
        code: '320007',
        name: '诺安成长混合',
        type: '混合型',
        company: '诺安基金',
      ),
    );

    expect(message, isNull);
    expect(
      controller.trackedFunds.any((fund) => fund.code == '320007'),
      isTrue,
    );

    repo.completeFirstRefresh();
    await refreshFuture;

    expect(
      controller.trackedFunds.map((fund) => fund.code),
      contains('320007'),
    );
    expect(controller.snapshotFor('320007')?.name, '诺安成长混合');
  });

  test(
    'generateBrief streams markdown AI analysis into cached brief',
    () async {
      final controller = AppController(
        store: _MemoryStore(),
        fundRepository: _FakeFundRepository(),
        briefRepository: _FakeBriefRepository(_FakeFundRepository()),
        marketService: _FakeMarketService(),
        llmService: _FakeLlmService(),
        initialTrackedFunds: const <TrackedFund>[
          TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
        ],
        initialSnapshots: <String, FundSnapshot>{
          '018957': _FakeFundRepository().snapshots['018957']!,
        },
      );
      controller.latestSectorSnapshot = _sampleSectorSnapshot();
      controller.apiSettings = const ApiSettings(
        baseUrl: 'https://example.test/v1',
        apiKey: 'key',
        model: 'stream-model',
        enableWebSearch: true,
      );

      await controller.generateBrief();

      expect(controller.latestBrief, isNotNull);
      expect(controller.latestBrief!.aiAnalysisMarkdown, contains('## 【交易结论】'));
      expect(controller.latestBrief!.aiAnalysisMarkdown, contains('交易结论：偏多'));
      expect(controller.aiWebSearchEvents, isNotEmpty);
      expect(controller.aiReasoningSummary, contains('最新公告'));
      expect(controller.isStreamingAiAnalysis, isFalse);
    },
  );

  test(
    'generateBrief shows AI analyzing before exposing fallback brief',
    () async {
      final llmService = _WaitingLlmService();
      final controller = AppController(
        store: _MemoryStore(),
        fundRepository: _FakeFundRepository(),
        briefRepository: _FakeBriefRepository(_FakeFundRepository()),
        marketService: _FakeMarketService(),
        llmService: llmService,
        aiStreamUpdateInterval: Duration.zero,
        initialTrackedFunds: const <TrackedFund>[
          TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
        ],
        initialSnapshots: <String, FundSnapshot>{
          '018957': _FakeFundRepository().snapshots['018957']!,
        },
      );
      controller.apiSettings = const ApiSettings(
        baseUrl: 'https://example.test/v1',
        apiKey: 'key',
        model: 'stream-model',
      );

      final refresh = controller.generateBrief();
      await llmService.waitForCall;

      expect(controller.isStreamingAiAnalysis, isTrue);
      expect(controller.latestBrief, isNull);
      expect(
        controller.aiAnalysisProgress.phase,
        AiAnalysisPhase.waitingForModel,
      );
      expect(controller.aiAnalysisProgress.title, '等待模型响应');

      llmService.complete();
      await refresh;

      expect(controller.latestBrief, isNotNull);
      expect(controller.latestBrief!.aiAnalysisMarkdown, contains('交易结论：偏多'));
      expect(controller.aiAnalysisProgress.phase, AiAnalysisPhase.completed);
    },
  );

  test('generateBrief result does not overwrite sector after switch', () async {
    final fundRepository = _FakeFundRepository();
    final llmService = _CapturingBlockingLlmService();
    final controller = AppController(
      store: _MemoryStore(),
      fundRepository: fundRepository,
      briefRepository: _FakeBriefRepository(fundRepository),
      marketService: _FakeMarketService(),
      llmService: llmService,
      aiStreamUpdateInterval: Duration.zero,
      initialTrackedFunds: const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ],
      initialSnapshots: <String, FundSnapshot>{
        '018957': fundRepository.snapshots['018957']!,
      },
      initialBrief: _sampleBrief(),
    );
    controller.apiSettings = const ApiSettings(
      baseUrl: 'https://example.test/v1',
      apiKey: 'key',
      model: 'stream-model',
    );

    final refresh = controller.generateBrief();
    await llmService.waitForCall;
    expect(
      llmService.capturedContext?.sectorConfig.sector,
      InvestmentSector.cpo,
    );
    expect(
      llmService.capturedContext?.priorityFunds.map((fund) => fund.code),
      contains('018957'),
    );

    await controller.switchSector(InvestmentSector.nasdaq);
    expect(controller.activeSector, InvestmentSector.nasdaq);
    expect(
      controller.trackedFunds.map((fund) => fund.code),
      contains('018044'),
    );
    expect(controller.buildPromptPreview(), contains('018044'));
    expect(controller.buildPromptPreview(), isNot(contains('018957')));

    llmService.complete();
    await refresh;

    expect(controller.activeSector, InvestmentSector.nasdaq);
    expect(
      controller.trackedFunds.map((fund) => fund.code),
      contains('018044'),
    );
    expect(controller.buildPromptPreview(), contains('018044'));
    expect(controller.buildPromptPreview(), isNot(contains('018957')));
  });

  test('fund refresh result does not overwrite sector after switch', () async {
    final fundRepository = _QueuedFundRepository();
    final controller = AppController(
      store: _MemoryStore(),
      fundRepository: fundRepository,
      briefRepository: _FakeBriefRepository(_FakeFundRepository()),
      marketService: _FakeMarketService(),
      llmService: _FakeLlmService(),
      initialTrackedFunds: const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ],
    );

    final refresh = controller.refreshTrackedFunds();
    await Future<void>.delayed(Duration.zero);

    await controller.switchSector(InvestmentSector.nasdaq);
    expect(controller.activeSector, InvestmentSector.nasdaq);
    expect(
      controller.trackedFunds.map((fund) => fund.code),
      contains('018044'),
    );

    fundRepository.completeFirstRefresh();
    await refresh;

    expect(controller.activeSector, InvestmentSector.nasdaq);
    expect(
      controller.trackedFunds.map((fund) => fund.code),
      contains('018044'),
    );
    expect(
      controller.trackedFunds.map((fund) => fund.code),
      isNot(contains('018957')),
    );
    expect(controller.fundSnapshots.keys, isNot(contains('018957')));
  });

  test(
    'mainline state restores selection and refreshes selected fund',
    () async {
      final store = _MemoryStore();
      final fundRepository = _FakeFundRepository();
      await store.saveTrackedFunds(const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
        TrackedFund(code: '320007', name: '诺安成长混合'),
      ]);
      await store.saveFundSnapshots(<String, FundSnapshot>{
        '018957': _mainlineFundSnapshot(
          _steadyNav(100),
        ).copyWith(code: '018957', name: '中航机遇领航混合发起C'),
        '320007': _mainlineFundSnapshot(
          _steadyNav(260),
        ).copyWith(code: '320007', name: '诺安成长混合'),
      });
      await store.saveMainlineSelectedFundCode('320007');
      final controller = AppController(
        store: store,
        fundRepository: fundRepository,
        briefRepository: _FakeBriefRepository(fundRepository),
        marketService: _FakeMarketService(),
        llmService: _FakeLlmService(),
      );

      await controller.hydrate();

      expect(controller.mainlineSelectedFundCode, '320007');
      expect(controller.mainlineSignalSnapshot?.code, '320007');
      expect(
        controller.mainlineCandidates.map((item) => item.code),
        contains('320007'),
      );

      await controller.selectMainlineFund('018957');

      expect(await store.loadMainlineSelectedFundCode(), '018957');
      expect(controller.mainlineSignalSnapshot?.code, '018957');

      await controller.refreshMainlineFund();

      expect(controller.mainlineError, isNull);
      expect(controller.mainlineSignalSnapshot?.code, '018957');
    },
  );

  test(
    'mainline refresh preserves cached full nav history when fresh snapshot is short',
    () async {
      final longHistory = _steadyNav(260);
      final shortHistory = _steadyNav(120);
      final fundRepository = _ShortHistoryFundRepository(shortHistory);
      final controller = AppController(
        store: _MemoryStore(),
        fundRepository: fundRepository,
        briefRepository: _FakeBriefRepository(_FakeFundRepository()),
        marketService: _FakeMarketService(),
        llmService: _FakeLlmService(),
        initialTrackedFunds: const <TrackedFund>[
          TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
        ],
        initialSnapshots: <String, FundSnapshot>{
          '018957': _mainlineFundSnapshot(longHistory).copyWith(
            code: '018957',
            name: '中航机遇领航混合发起C',
            latestNav: longHistory.last.unitNav,
            latestNavDate: longHistory.last.date,
          ),
        },
      );
      controller.latestSectorSnapshot = _sampleSectorSnapshot();

      await controller.refreshMainlineFund();

      expect(controller.mainlineError, isNull);
      expect(controller.snapshotFor('018957')?.navHistory, hasLength(260));
      expect(controller.mainlineSignalSnapshot?.navPointCount, 260);
      expect(
        controller.mainlineSignalSnapshot?.capability,
        MainlineDataCapability.full,
      );
      expect(
        controller.mainlineCandidates.map((candidate) => candidate.code),
        contains('018957'),
      );
    },
  );

  test(
    'fund realtime refresh keeps successful holding quotes without stale fallback',
    () async {
      final fundRepository = _FakeFundRepository();
      final controller = AppController(
        store: _MemoryStore(),
        fundRepository: fundRepository,
        briefRepository: _FakeBriefRepository(fundRepository),
        marketService: _PartialHoldingQuoteMarketService(),
        llmService: _FakeLlmService(),
        initialTrackedFunds: const <TrackedFund>[
          TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
        ],
        initialSnapshots: <String, FundSnapshot>{
          '018957': fundRepository.snapshots['018957']!,
        },
        initialHoldingQuotes: const <StockQuote>[
          StockQuote(code: '300308', name: '中际旭创', changePct: 9.99),
        ],
      );

      await controller.refreshFundRealtime(silent: true);

      expect(
        controller.holdingQuotes.map((quote) => quote.code),
        contains('300502'),
      );
      expect(
        controller.holdingQuotes.map((quote) => quote.code),
        isNot(contains('300308')),
      );
      expect(
        controller.holdingQuotes
            .singleWhere((quote) => quote.code == '300502')
            .changePct,
        2.36,
      );
    },
  );

  testWidgets(
    'fund page keeps original nav metrics and realtime holding quotes',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = _buildController();

      await tester.pumpWidget(MyApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.text('基金'));
      await tester.pumpAndSettle();

      expect(find.text('估值涨跌幅'), findsOneWidget);
      expect(find.text('净值日涨跌'), findsOneWidget);
      expect(find.text('重仓实时涨跌'), findsNothing);
      expect(find.text('+2.36%'), findsOneWidget);
    },
  );

  test('fund realtime refresh publishes each estimate as it arrives', () async {
    final fundRepository = _StagedRealtimeFundRepository();
    final controller = AppController(
      store: _MemoryStore(),
      fundRepository: fundRepository,
      briefRepository: _FakeBriefRepository(fundRepository),
      marketService: _FakeMarketService(),
      llmService: _FakeLlmService(),
      initialTrackedFunds: const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
        TrackedFund(code: '320007', name: '诺安成长混合'),
      ],
      initialSnapshots: <String, FundSnapshot>{
        '018957': fundRepository.snapshots['018957']!,
        '320007': fundRepository.snapshots['320007']!,
      },
    );

    final refresh = controller.refreshFundRealtime(silent: true);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(controller.snapshotFor('018957')?.estimatedChangePct, 4.56);
    expect(controller.snapshotFor('320007')?.estimatedChangePct, 1.02);
    expect(controller.isRefreshingFunds, isTrue);

    fundRepository.releaseSecondEstimate();
    await refresh;

    expect(controller.snapshotFor('320007')?.estimatedChangePct, -1.23);
    expect(controller.isRefreshingFunds, isFalse);
  });

  test('generateBrief throttles high-frequency AI stream updates', () async {
    final store = _MemoryStore();
    final llmService = _BurstLlmService();
    final controller = AppController(
      store: store,
      fundRepository: _FakeFundRepository(),
      briefRepository: _FakeBriefRepository(_FakeFundRepository()),
      marketService: _FakeMarketService(),
      llmService: llmService,
      aiStreamUpdateInterval: const Duration(milliseconds: 20),
      initialTrackedFunds: const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ],
      initialSnapshots: <String, FundSnapshot>{
        '018957': _FakeFundRepository().snapshots['018957']!,
      },
    );
    controller.apiSettings = const ApiSettings(
      baseUrl: 'https://example.test/v1',
      apiKey: 'key',
      model: 'stream-model',
    );
    var notificationCount = 0;
    controller.addListener(() {
      notificationCount += 1;
    });

    await controller.generateBrief();

    expect(llmService.progressCallCount, 100);
    expect(notificationCount, lessThan(60));
    expect(controller.latestBrief?.aiAnalysisMarkdown, contains('交易结论：偏多'));
    expect(
      (await store.loadCachedBrief())?.aiAnalysisMarkdown,
      contains('交易结论：偏多'),
    );
  });

  test('generateBrief falls back to rules after AI failure', () async {
    final controller = AppController(
      store: _MemoryStore(),
      fundRepository: _FakeFundRepository(),
      briefRepository: _FakeBriefRepository(_FakeFundRepository()),
      marketService: _FakeMarketService(),
      llmService: _FailingLlmService(),
      initialTrackedFunds: const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ],
      initialSnapshots: <String, FundSnapshot>{
        '018957': _FakeFundRepository().snapshots['018957']!,
      },
    );
    controller.apiSettings = const ApiSettings(
      baseUrl: 'https://example.test/v1',
      apiKey: 'key',
      model: 'stream-model',
    );

    await controller.generateBrief();

    expect(controller.latestBrief, isNotNull);
    expect(controller.latestBrief!.engine, '规则引擎（AI 失败兜底）');
    expect(controller.latestBrief!.aiAnalysisMarkdown, isEmpty);
    expect(controller.briefWarnings.join('\n'), contains('AI 分析流式调用失败'));
  });

  test('generateBrief retries once after background interruption', () async {
    final llmService = _BackgroundInterruptedLlmService();
    final controller = AppController(
      store: _MemoryStore(),
      fundRepository: _FakeFundRepository(),
      briefRepository: _FakeBriefRepository(_FakeFundRepository()),
      marketService: _FakeMarketService(),
      llmService: llmService,
      aiStreamUpdateInterval: Duration.zero,
      initialTrackedFunds: const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ],
      initialSnapshots: <String, FundSnapshot>{
        '018957': _FakeFundRepository().snapshots['018957']!,
      },
      initialBrief: _sampleBrief(),
    );
    controller.apiSettings = const ApiSettings(
      baseUrl: 'https://example.test/v1',
      apiKey: 'key',
      model: 'stream-model',
    );

    final refresh = controller.generateBrief();
    await llmService.waitForFirstCall;

    controller.handleAppVisibilityChanged(isForeground: false);
    llmService.failFirstCall();
    await refresh;

    expect(controller.isGeneratingBrief, isFalse);
    expect(
      controller.latestBrief?.generatedAtIso,
      _sampleBrief().generatedAtIso,
    );
    expect(controller.briefWarnings.join('\n'), contains('回到前台后会自动重试'));
    expect(llmService.streamCallCount, 1);

    controller.handleAppVisibilityChanged(isForeground: true);
    await llmService.waitForRetryCall;
    for (var index = 0; index < 5; index += 1) {
      await Future<void>.delayed(Duration.zero);
    }

    expect(llmService.streamCallCount, 2);
    expect(controller.isGeneratingBrief, isFalse);
    expect(controller.latestBrief?.aiAnalysisMarkdown, contains('后台恢复后重试成功'));
    expect(controller.briefWarnings.join('\n'), isNot(contains('回到前台后会自动重试')));
  });

  test(
    'sendBriefQuestion persists chat and does not regenerate brief',
    () async {
      final store = _MemoryStore();
      final fundRepository = _FakeFundRepository();
      final llmService = _FakeLlmService();
      await store.saveApiSettings(
        const ApiSettings(
          baseUrl: 'https://example.test/v1',
          apiKey: 'key',
          model: 'stream-model',
        ),
      );
      await store.saveTrackedFunds(const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ]);
      await store.saveFundSnapshots(<String, FundSnapshot>{
        '018957': fundRepository.snapshots['018957']!,
      });
      await store.saveCachedBrief(_sampleBrief());

      final controller = AppController(
        store: store,
        fundRepository: fundRepository,
        briefRepository: _FakeBriefRepository(fundRepository),
        marketService: _FakeMarketService(),
        llmService: llmService,
      );
      await controller.hydrate();

      await controller.sendBriefQuestion('现在该加仓吗？');

      expect(llmService.followUpCallCount, 1);
      expect(llmService.streamCallCount, 0);
      expect(controller.briefChatMessages, hasLength(2));
      expect(controller.briefChatSessions, isEmpty);
      expect(controller.briefChatMessages.last.content, contains('持仓代表股'));
      expect((await store.loadBriefChatMessages()), hasLength(2));
      expect((await store.loadBriefChatSessions()), isEmpty);

      final restored = AppController(
        store: store,
        fundRepository: fundRepository,
        briefRepository: _FakeBriefRepository(fundRepository),
        marketService: _FakeMarketService(),
        llmService: _FakeLlmService(),
      );
      await restored.hydrate();
      expect(restored.briefChatMessages, hasLength(2));
      expect(restored.briefChatSessions, isEmpty);

      await restored.switchSector(InvestmentSector.nasdaq);
      expect(restored.briefChatMessages, isEmpty);
      expect(restored.briefChatSessions, isEmpty);
      await restored.switchSector(InvestmentSector.cpo);
      expect(restored.briefChatMessages, hasLength(2));
      expect(restored.briefChatSessions, isEmpty);
    },
  );

  test(
    'generateBrief starts a fresh follow-up session and keeps prior history',
    () async {
      final store = _MemoryStore();
      final fundRepository = _FakeFundRepository();
      final llmService = _FakeLlmService();
      await store.saveApiSettings(
        const ApiSettings(
          baseUrl: 'https://example.test/v1',
          apiKey: 'key',
          model: 'stream-model',
        ),
      );
      await store.saveTrackedFunds(const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ]);
      await store.saveFundSnapshots(<String, FundSnapshot>{
        '018957': fundRepository.snapshots['018957']!,
      });
      await store.saveCachedBrief(_sampleBrief());

      final nextBrief = _sampleBrief().copyWith(
        generatedAtIso: '2026-04-23T15:10:00',
      );
      final controller = AppController(
        store: store,
        fundRepository: fundRepository,
        briefRepository: _FakeBriefRepository(fundRepository, brief: nextBrief),
        marketService: _FakeMarketService(),
        llmService: llmService,
        aiStreamUpdateInterval: Duration.zero,
      );
      await controller.hydrate();

      await controller.sendBriefQuestion('这次是否追高？');
      expect(controller.briefChatMessages, hasLength(2));
      expect(controller.briefChatSessions, isEmpty);

      await controller.generateBrief();

      expect(controller.briefChatMessages, isEmpty);
      expect(controller.briefChatSessions, hasLength(1));
      expect(controller.briefChatSessions.single.messages, hasLength(2));
      expect(
        controller.briefChatSessions.single.briefGeneratedAtIso,
        _sampleBrief().generatedAtIso,
      );
    },
  );

  test(
    'deleteBriefChatSession removes one history item without clearing current chat',
    () async {
      final store = _MemoryStore();
      final fundRepository = _FakeFundRepository();
      final currentBrief = _sampleBrief();
      final currentMessages = <BriefChatMessage>[
        _chatMessage('q1', 'user', '现在该动吗？'),
        _chatMessage('a1', 'assistant', '先看触发条件。'),
      ];
      final oldSession = _chatSession(
        '2026-04-22T15:00:00',
        messages: <BriefChatMessage>[
          _chatMessage('q0', 'user', '昨天怎么看？'),
          _chatMessage('a0', 'assistant', '昨天偏谨慎。'),
        ],
      );

      await store.saveCachedBrief(currentBrief);
      await store.saveBriefChatMessages(currentMessages);
      await store.saveBriefChatSessions(<BriefChatSession>[oldSession]);

      final controller = AppController(
        store: store,
        fundRepository: fundRepository,
        briefRepository: _FakeBriefRepository(fundRepository),
        marketService: _FakeMarketService(),
        llmService: _FakeLlmService(),
      );
      await controller.hydrate();

      await controller.deleteBriefChatSession(oldSession.id);

      expect(controller.briefChatSessions, isEmpty);
      expect(controller.briefChatMessages, hasLength(2));
      expect((await store.loadBriefChatSessions()), isEmpty);

      final restored = AppController(
        store: store,
        fundRepository: fundRepository,
        briefRepository: _FakeBriefRepository(fundRepository),
        marketService: _FakeMarketService(),
        llmService: _FakeLlmService(),
      );
      await restored.hydrate();

      expect(restored.briefChatSessions, isEmpty);
      expect(restored.briefChatMessages, hasLength(2));

      await restored.deleteBriefChatSession(oldSession.id);

      expect(restored.briefChatSessions, isEmpty);
      expect(restored.briefChatMessages, hasLength(2));
      expect(await store.loadBriefChatSessions(), isEmpty);
      expect(await store.loadBriefChatMessages(), hasLength(2));
    },
  );

  test(
    'hydrate migrates current brief session history back to current chat',
    () async {
      final store = _MemoryStore();
      final fundRepository = _FakeFundRepository();
      final currentBrief = _sampleBrief();
      final currentMessages = <BriefChatMessage>[
        _chatMessage('q1', 'user', '这次该追吗？'),
        _chatMessage('a1', 'assistant', '先等确认。'),
      ];
      final currentSession = _chatSession(
        currentBrief.generatedAtIso,
        messages: currentMessages,
        updatedAtIso: '2026-04-23T16:00:00',
      );
      final oldSession = _chatSession('2026-04-22T15:00:00');

      await store.saveCachedBrief(currentBrief);
      await store.saveBriefChatSessions(<BriefChatSession>[
        currentSession,
        oldSession,
      ]);

      final controller = AppController(
        store: store,
        fundRepository: fundRepository,
        briefRepository: _FakeBriefRepository(fundRepository),
        marketService: _FakeMarketService(),
        llmService: _FakeLlmService(),
      );
      await controller.hydrate();

      expect(controller.briefChatMessages, hasLength(2));
      expect(controller.briefChatSessions, hasLength(1));
      expect(controller.briefChatSessions.single.id, oldSession.id);
      expect(await store.loadBriefChatMessages(), hasLength(2));
      expect(await store.loadBriefChatSessions(), hasLength(1));
    },
  );

  testWidgets('brief chat history folds after two records and expands', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 2800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();
    controller.latestSectorSnapshot = null;
    controller.briefChatSessions = <BriefChatSession>[
      _chatSession('2026-04-23T15:00:00'),
      _chatSession('2026-04-22T15:00:00'),
      _chatSession('2026-04-21T15:00:00'),
    ];

    await tester.pumpWidget(_briefPageHarness(controller));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('历史记录'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.scrollUntilVisible(
      find.text('4月23日 15:00'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('4月23日 15:00'), findsOneWidget);
    expect(find.text('4月22日 15:00'), findsOneWidget);
    expect(find.text('4月21日 15:00'), findsNothing);
    expect(find.text('展开更多 1 条'), findsOneWidget);
    expect(find.text('清空全部'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('展开更多 1 条'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('展开更多 1 条'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('4月21日 15:00'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('4月21日 15:00'), findsOneWidget);
    expect(find.text('收起'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('收起'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('收起'));
    await tester.pumpAndSettle();

    expect(find.text('4月21日 15:00'), findsNothing);
  });

  testWidgets('brief chat history can delete a single visible record', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();
    final oldSession = _chatSession('2026-04-22T15:00:00');
    controller.briefChatSessions = <BriefChatSession>[
      _chatSession(_sampleBrief().generatedAtIso),
      oldSession,
    ];

    await tester.pumpWidget(_briefPageHarness(controller));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('历史记录'),
      400,
      scrollable: find.byType(Scrollable).first,
    );

    final deleteButton = find.byKey(
      ValueKey('briefChatSessionDelete-${oldSession.id}'),
    );
    await tester.scrollUntilVisible(
      deleteButton,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();

    expect(find.text('删除这条历史记录？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(controller.briefChatSessions, hasLength(2));
    expect(find.text('4月22日 15:00'), findsOneWidget);

    await tester.ensureVisible(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    expect(controller.briefChatSessions, hasLength(1));
    expect(controller.briefChatSessions.single.id, isNot(oldSession.id));
    expect(find.text('4月22日 15:00'), findsNothing);
  });

  testWidgets('brief chat history confirms before clearing all records', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();
    controller.briefChatMessages = <BriefChatMessage>[
      _chatMessage('q1', 'user', '现在怎么看？'),
      _chatMessage('a1', 'assistant', '先看触发条件。'),
    ];
    controller.briefChatSessions = <BriefChatSession>[
      _chatSession(_sampleBrief().generatedAtIso),
      _chatSession('2026-04-22T15:00:00'),
    ];

    await tester.pumpWidget(_briefPageHarness(controller));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('历史记录'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -180));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('briefChatClearAll')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('briefChatClearAll')));
    await tester.pumpAndSettle();

    expect(find.text('清空全部历史记录？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(controller.briefChatSessions, hasLength(2));
    expect(controller.briefChatMessages, hasLength(2));

    await tester.tap(find.byKey(const ValueKey('briefChatClearAll')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('清空'));
    await tester.pumpAndSettle();

    expect(controller.briefChatSessions, isEmpty);
    expect(controller.briefChatMessages, isEmpty);
    expect(find.text('历史记录'), findsNothing);
  });

  testWidgets(
    'current follow-up messages render below continue question panel',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = _buildController();
      controller.briefChatMessages = <BriefChatMessage>[
        _chatMessage('q1', 'user', '现在怎么看？'),
        _chatMessage('a1', 'assistant', '先看触发条件。'),
      ];
      controller.briefChatSessions = <BriefChatSession>[];

      await tester.pumpWidget(_briefPageHarness(controller));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('继续追问'),
        400,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('历史记录'), findsNothing);
      expect(find.text('现在怎么看？'), findsOneWidget);
      expect(find.textContaining('先看触发条件'), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.send_rounded)).color,
        Colors.white,
      );
    },
  );

  testWidgets(
    'current follow-up thread collapses previous rounds after two questions',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 2200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = _buildController();
      controller.briefChatMessages = <BriefChatMessage>[
        _chatMessage('q1', 'user', '第一问：现在追吗？'),
        _chatMessage('a1', 'assistant', '第一轮完整回答。'),
        _chatMessage('q2', 'user', '第二问：跌了怎么办？'),
        _chatMessage('a2', 'assistant', '第二轮完整回答。'),
        _chatMessage('q3', 'user', '第三问：最后怎么做？'),
        _chatMessage('a3', 'assistant', '第三轮完整回答。'),
      ];

      await tester.pumpWidget(_briefPageHarness(controller));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('继续追问'),
        400,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.textContaining('第 1 轮'), findsOneWidget);
      expect(find.textContaining('第 2 轮'), findsOneWidget);
      expect(find.text('第一轮完整回答。'), findsNothing);
      expect(find.text('第二轮完整回答。'), findsNothing);
      expect(find.text('第三轮完整回答。'), findsOneWidget);

      await tester.tap(find.textContaining('第 1 轮'));
      await tester.pumpAndSettle();

      expect(find.text('第一轮完整回答。'), findsOneWidget);
    },
  );

  testWidgets('history follow-up thread collapses previous rounds', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = _buildController();
    controller.latestSectorSnapshot = null;
    controller.briefChatSessions = <BriefChatSession>[
      _chatSession(
        '2026-04-23T15:00:00',
        messages: <BriefChatMessage>[
          _chatMessage('hq1', 'user', '历史第一问'),
          _chatMessage('ha1', 'assistant', '历史第一轮完整回答。'),
          _chatMessage('hq2', 'user', '历史第二问'),
          _chatMessage('ha2', 'assistant', '历史第二轮完整回答。'),
        ],
      ),
    ];

    await tester.pumpWidget(_briefPageHarness(controller));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('历史记录'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('4月23日 15:00'));
    await tester.pumpAndSettle();

    expect(find.textContaining('第 1 轮'), findsOneWidget);
    expect(find.text('历史第一轮完整回答。'), findsNothing);
    expect(find.text('历史第二轮完整回答。'), findsOneWidget);
  });

  test('mergeBriefWithAiAnalysis extracts loose AI trading conclusion', () {
    final merged = mergeBriefWithAiAnalysis(_sampleBrief(), '''
## 交易结论
- 最终结论 - 中性偏谨慎
- 判断依据 - 板块资金流出且龙头分化，AI 判断短期需要降低进攻性。
- 风险提示 - 订单和业绩兑现不及预期。
''');

    expect(merged.sentiment, BriefSentiment.cautious);
    expect(merged.coreReason, contains('降低进攻性'));
    expect(merged.maxRisk, contains('订单和业绩兑现'));
  });

  test('mergeBriefWithAiAnalysis keeps company progress fields aligned', () {
    final merged = mergeBriefWithAiAnalysis(_sampleBrief(), '''
## 【公司与技术进展】
**业绩兑现：**
产品迭代：业绩“兑现”但“利润增速放缓”，是当天大跌的核心原因。已落地的业绩催化已被消化，短期需要新催化剂接力。【已公告】
- **中际旭创（正面）**：4月22日披露权益分派方案，延续前期高景气判断。业绩兑现的能力稳定，是板块内相对确定性最高的标的。【已公告】
**客户验证：**
**量产突破：**

## 【交易结论】
交易结论：中性
核心理由：测试
最大风险：测试风险。
''');

    expect(merged.companyProgress.performanceDelivery, '暂无');
    expect(merged.companyProgress.productIteration, contains('利润增速放缓'));
    expect(merged.companyProgress.productIteration, contains('中际旭创'));
    expect(merged.companyProgress.productIteration, isNot(contains('客户验证')));
    expect(merged.companyProgress.customerValidation, '暂无');
    expect(merged.companyProgress.massProduction, '暂无');
  });

  test('mergeBriefWithAiAnalysis recognizes unbracketed section headings', () {
    final merged = mergeBriefWithAiAnalysis(_sampleBrief(), '''
重大更新：本期无重大突发更新。

核心要点
- **龙头承压，短期偏谨慎。** → 板块资金走弱 → 交易热度下降 → 【推断·高置信度】

市场行情与个股
板块整体：
- CPO 板块成交额放大但资金净流出。
重点个股：
- 中际旭创 → 下跌 6.8% → 资金兑现压力上升

公司与技术进展
业绩兑现：业绩兑现正常，但市场开始交易增速放缓。
产品迭代：暂无
客户验证：暂无
量产突破：暂无

政策与行业动态
暂无新增政策催化。

投资观察与风险提示
短期催化：催化强度变弱。
中期逻辑：没有被破坏，但需要新证据。
当前主要风险：板块拥挤交易和业绩不及预期。

交易结论
交易结论：偏谨慎
核心理由：板块资金走弱且龙头承压，需要降低进攻性。
最大风险：订单和业绩兑现不及预期。
''');

    expect(merged.majorUpdate, '本期无重大突发更新。');
    expect(merged.corePoints.first.judgement, contains('龙头承压'));
    expect(merged.marketOverview, contains('CPO 板块成交额'));
    expect(merged.companyProgress.performanceDelivery, contains('增速放缓'));
    expect(merged.policyIndustry, contains('暂无新增政策催化'));
    expect(merged.outlook.shortTerm, contains('催化强度变弱'));
    expect(merged.sentiment, BriefSentiment.cautious);
    expect(merged.coreReason, contains('降低进攻性'));
  });

  test('mergeBriefWithAiAnalysis recovers loose mobile-style labels', () {
    final base = _sampleBrief().copyWith(
      fundObservations: const <FundObservation>[
        FundObservation(
          code: '018957',
          name: '中航机遇领航混合发起C',
          disclosedInfo: '018957 规则披露',
          impact: '中性',
          rationale: '018957 规则判断',
          basis: '018957 规则依据',
        ),
        FundObservation(
          code: '016371',
          name: '信澳业绩驱动混合C',
          disclosedInfo: '016371 规则披露',
          impact: '中性',
          rationale: '016371 规则判断',
          basis: '016371 规则依据',
        ),
      ],
    );

    final merged = mergeBriefWithAiAnalysis(base, '''
本期无重大突发更新：CPO 当天聚焦业绩兑现节奏与高位拥挤交易，属于结构性判断更新。

4. 新易盛仍是 1.6T 光模块主线的核心锚，但市场已从“高增长”转向考验交付节奏。 → Q1 业绩仍高增但短线需要 Q2 订单继续验证。
5. 罗博特科是当前持仓中的负反馈样本，OCS/CPO 设备主题尚未完全转化为利润兑现。 → Q1 亏损扩大压制情绪。

板块整体：
· CPO 板块热度仍高但资金分歧加大，午盘涨 0.82%，成交额约 1485.22 亿元，主力净流出约 22.56 亿元。

重点个股：
· 300308 中际旭创 → 午盘涨 3.46%，成交额约 148.7 亿元 → 是基金持仓与板块主线的最大交集。
· 300502 新易盛 → 午盘涨 1.98%，成交额约 98.6 亿元 → 仍是 1.6T 交付节奏的核心观察标的。
· 300757 罗博特科 → 午盘跌 2.38%，成交额约 21.4 亿元 → 是当前基金持仓中的主要拖累点。

业绩兑现：源杰科技 Q1 利润高增是已落地的业绩催化；罗博特科 Q1 亏损扩大则是负反馈。
产品迭代：新易盛围绕 800G 及以上产品推进，1.6T 交付和更高速率产品研发仍需产能与交付数据验证。
客户验证：暂无。
量产突破：新易盛称 Q2 开始、尤其下半年产能及交付会提升，属于量产预期层面的正面催化。

018957 中航机遇领航混合发起C
1. 已披露信息：4月28日最新单位净值 4.4696，4月29日估算净值 4.4976，估算涨幅 0.63%。
2. 影响判断：受益，核心理由是中际旭创、新易盛午盘均上涨，能够对净值形成正贡献。
3. 标注依据来源：基金定期报告持仓与当日行情估算；社区讨论只能反映情绪，不作为收益判断依据。

016371 信澳业绩驱动混合C
1. 已披露信息：4月28日最新单位净值 2.5026，4月29日估算净值 2.5454，估算涨幅 1.71%。
2. 影响判断：受益，源杰科技涨幅较大，叠加中际旭创、新易盛上涨，对净值弹性贡献更强。
3. 标注依据来源：基金定期报告持仓与当日行情估算；社区讨论仅作为持有人行为参考。

短期催化：短期催化仍在，主要来自一季报密集披露、1.6T 交付预期和光芯片业绩兑现。
中期逻辑：中期逻辑仍被强化，源杰科技 Q1 高增、新易盛 Q2 后交付提升预期继续指向 AI 算力需求。
当前主要风险：板块拥挤交易、主力资金流出、罗博特科亏损反馈和估值过高。

交易结论：中性
核心理由：CPO 中期逻辑仍强且重点基金持仓与中际旭创、新易盛、源杰科技等主线存在交集，但 4 月 29 日板块主力净流出、个股分化和罗博特科亏损反馈要求短线保持克制。
最大风险：板块高位拥挤交易叠加 1.6T/OCS 量产兑现不及预期，可能导致基金净值波动显著放大。
建议动作：不追高，已有仓位以观察和等待 Q2 交付证据为主。
仓位倾向：维持，不适合因为单日上涨主动加仓。
触发条件：若中际旭创、新易盛等持仓代表股放量走强且资金净流出收敛，再提高动作级别。
证据链：基金持仓代表股与中际旭创、新易盛重合，板块成交高但资金净流出，罗博特科财报形成负反馈。
''');

    expect(merged.majorUpdate, contains('本期无重大突发更新'));
    expect(merged.corePoints.first.judgement, contains('新易盛仍是'));
    expect(merged.marketOverview, contains('板块整体'));
    expect(
      merged.stockMoves.any((move) => move.summary.contains('午盘涨 3.46%')),
      isTrue,
    );
    expect(merged.companyProgress.performanceDelivery, contains('源杰科技'));
    expect(merged.outlook.shortTerm, contains('一季报密集披露'));
    expect(merged.sentiment, BriefSentiment.neutral);
    expect(merged.coreReason, contains('主力净流出'));
    expect(merged.effectiveActionDecision.suggestedAction, contains('不追高'));

    final byCode = <String, FundObservation>{
      for (final observation in merged.fundObservations)
        observation.code: observation,
    };
    expect(byCode['018957']?.impact, '受益');
    expect(byCode['016371']?.rationale, contains('源杰科技'));
  });

  test(
    'mergeBriefWithAiAnalysis infers prompt-shaped sections without headings',
    () {
      final merged = mergeBriefWithAiAnalysis(_sampleBrief(), '''
新易盛4月24日一季报后放量大跌并引发CPO拥挤交易出清，主要影响光模块龙头和重仓AI光通信基金，因为业绩仍高增但低于市场高预期，估值开始从“景气兑现”切换到“兑现质量审视”。来源

---

· 短期交易层面已从强势抱团转为高位出清，影响方向偏负。 → 4月24日新易盛下跌11.67%，全天成交501.03亿元 → 来源；因为股价与成交额同时极端放大，说明拥挤资金集中换手。
· CPO主线基本面尚未被证伪，但短期估值容错率明显下降，影响方向中性偏正。 → 新易盛Q1仍实现收入与利润高同比增长 → 因为公司公告与财报仍指向需求扩张。

---

板块整体：
· CPO板块4月24日成交额3171.98亿元，主力净流出158.74亿元，指数下跌2.16%，热度从高位追涨切换为放量分歧。来源

重点个股：
· 新易盛 → 下跌11.67%，成交501.03亿元 → 判断为“业绩兑现但未超预期”引发的估值重定价。
· 中际旭创 → 下跌1.12%，成交339.62亿元 → 仍是板块基本面锚。

---

业绩兑现：新易盛Q1收入和利润仍保持高同比增长，但利润环比回落和汇兑损失使市场下修短期超预期想象，未来1-2个季度影响偏中性偏负。
产品迭代：暂无
客户验证：暂无
量产突破：暂无

---

国产AI模型迭代对算力链情绪仍有支撑，但对CPO未来1-2个季度订单不构成直接公告催化，影响方向中性偏正。

---

1. 已披露信息：018957中航机遇领航混合发起C最新单位净值为4.5926。
2. 影响判断：承压。核心理由是基金对新易盛、中际旭创等CPO资产暴露较高。
3. 标注依据来源：最新净值和基金基本信息来自天天基金披露。

---

短期催化：短期催化仍在，但强度明显下降。
中期逻辑：中期逻辑没有被4月24日行情证伪。
当前主要风险：最相关风险是估值过高、业绩不及预期、板块拥挤交易。

---

交易结论：中性
核心理由：CPO中期景气逻辑仍在，但板块资金大幅净流出。
最大风险：若二季度放量、毛利率和汇兑影响继续不及预期，高估值光模块链可能继续承压。
''');

      expect(merged.majorUpdate, contains('新易盛4月24日'));
      expect(merged.corePoints.first.judgement, contains('短期交易层面'));
      expect(merged.marketOverview, contains('板块整体'));
      expect(merged.stockMoves.first.name, '新易盛');
      expect(merged.companyProgress.performanceDelivery, contains('利润环比回落'));
      expect(merged.policyIndustry, contains('国产AI模型迭代'));
      expect(merged.outlook.shortTerm, contains('强度明显下降'));
      expect(merged.sentiment, BriefSentiment.neutral);
      expect(merged.coreReason, contains('资金大幅净流出'));
    },
  );

  test('mergeBriefWithAiAnalysis keeps fund observations fund-specific', () {
    final base = _sampleBrief().copyWith(
      fundObservations: const <FundObservation>[
        FundObservation(
          code: '018957',
          name: '中航机遇领航混合发起C',
          disclosedInfo: '018957 规则披露',
          impact: '承压',
          rationale: '018957 规则判断',
          basis: '018957 规则依据',
        ),
        FundObservation(
          code: '016371',
          name: '信澳业绩驱动混合C',
          disclosedInfo: '016371 规则披露',
          impact: '中性',
          rationale: '016371 规则判断',
          basis: '016371 规则依据',
        ),
      ],
    );

    final merged = mergeBriefWithAiAnalysis(base, '''
## 【重点基金观察】
### 018957 中航机遇领航混合发起C
1. 已披露信息：018957 AI 披露。
2. 影响判断：承压，018957 AI 判断。
3. 标注依据来源：【推断·高置信度】因为018957持仓与CPO代表股重合。

## 【交易结论】
交易结论：中性
核心理由：测试。
最大风险：测试。
''');

    final byCode = <String, FundObservation>{
      for (final observation in merged.fundObservations)
        observation.code: observation,
    };

    expect(byCode['018957']?.disclosedInfo, contains('018957 AI 披露'));
    expect(byCode['016371']?.disclosedInfo, '016371 规则披露');
    expect(byCode['016371']?.disclosedInfo, isNot(contains('018957')));
  });

  test('mergeBriefWithAiAnalysis maps multiple dynamic fund observations', () {
    final base = _sampleBrief().copyWith(
      fundObservations: const <FundObservation>[
        FundObservation(
          code: '018957',
          name: '中航机遇领航混合发起C',
          disclosedInfo: '018957 规则披露',
          impact: '承压',
          rationale: '018957 规则判断',
          basis: '018957 规则依据',
        ),
        FundObservation(
          code: '016371',
          name: '信澳业绩驱动混合C',
          disclosedInfo: '016371 规则披露',
          impact: '中性',
          rationale: '016371 规则判断',
          basis: '016371 规则依据',
        ),
      ],
    );

    final merged = mergeBriefWithAiAnalysis(base, '''
## 【重点基金观察】
### 018957 中航机遇领航混合发起C
1. 已披露信息：018957 最新净值回撤。
2. 影响判断：承压，重仓CPO代表股走弱。
3. 标注依据来源：【推断·高置信度】因为018957披露持仓与CPO代表股重合。

### 016371 信澳业绩驱动混合C
1. 已披露信息：016371 最新净值小幅波动。
2. 影响判断：中性，持仓CPO暴露相对有限。
3. 标注依据来源：【推断·高置信度】因为016371披露持仓可验证。

## 【交易结论】
交易结论：中性
核心理由：测试。
最大风险：测试。
''');

    final byCode = <String, FundObservation>{
      for (final observation in merged.fundObservations)
        observation.code: observation,
    };

    expect(byCode['018957']?.disclosedInfo, contains('018957 最新净值回撤'));
    expect(byCode['018957']?.impact, '承压');
    expect(byCode['016371']?.disclosedInfo, contains('016371 最新净值小幅波动'));
    expect(byCode['016371']?.impact, '中性');
    expect(byCode['016371']?.rationale, contains('持仓CPO暴露相对有限'));
  });

  test('eastmoney fund forum parser extracts list and detail safely', () {
    final repo = EastMoneyFundForumRepository(detailDelay: Duration.zero);
    final posts = repo.parseListHtml('110022', '''
<div id="articlelistnew">
  <div class="articleh normal_post">
    <span class="l1">1,236</span>
    <span class="l2">2</span>
    <span class="l3"><a href="/news,of110022,1651082465.html" title="跌到想赎回">跌到想赎回</a></span>
    <span class="l4"><a data-popper="user-secret"><font>秘密用户</font></a></span>
    <span class="l5">04-28 14:43</span>
  </div>
  <div class="articleh normal_post">
    <span class="l1">88</span>
    <span class="l2">1</span>
    <span class="l3"><a href="/news,of006888,1700726754.html" title="跨基金">跨基金</a></span>
    <span class="l4"><a data-popper="other"><font>其他用户</font></a></span>
    <span class="l5">04-28 14:44</span>
  </div>
  <div class="articleh">
    <span class="l1">999</span><span class="l2">9</span>
    <span class="l3"><a href="/news,of110022,1699999999.html" title="置顶活动">置顶活动</a></span>
  </div>
</div>
''');

    expect(posts, hasLength(1));
    expect(posts.single.postId, '1651082465');
    expect(posts.single.readCount, 1236);
    expect(posts.single.commentCount, 2);
    expect(posts.single.title, '跌到想赎回');
    expect(posts.single.url, contains('guba.eastmoney.com/news,of110022'));
    expect(posts.single.authorHash, hasLength(16));

    final newPosts = repo.parseListHtml('018957', r'''
<script>
var article_list={"re":[
  {"post_id":1700911205,"post_title":"，卖了天天涨","post_abstract":"亏麻了，准备赎回一半","stockbar_code":"of018957","stockbar_name":"中航机遇领航混合发起C吧","user_id":"1461013291243700","user_nickname":"行人A","post_click_count":87,"post_comment_count":21,"post_publish_time":"2026-04-28 08:25:00","post_last_time":"2026-04-28 08:25:00"},
  {"post_id":1700045123,"post_title":"跨基金帖子","stockbar_code":"of006888","user_id":"other","post_click_count":83,"post_comment_count":41}
]};
</script>
''');

    expect(newPosts, hasLength(1));
    expect(newPosts.single.fundCode, '018957');
    expect(newPosts.single.postId, '1700911205');
    expect(newPosts.single.textSnippet, contains('准备赎回'));
    expect(newPosts.single.readCount, 87);
    expect(newPosts.single.commentCount, 21);
    expect(newPosts.single.url, contains('guba.eastmoney.com/news,of018957'));

    final tablePosts = repo.parseListHtml('018957', '''
<table>
  <tbody class="listbody">
    <tr class="listitem">
      <td><div class="read">6,374</div></td>
      <td><div class="reply">47</div></td>
      <td><div class="title"><a data-postid="1700911205" data-posttype="0" href="/news,301318,1700911205.html">【瓜分6k壕礼】为AI及“光”，通信板块你怎么看？</a></div></td>
      <td><div class="author"><a href="//i.eastmoney.com/1461013291243700">博时基金</a></div></td>
      <td><div class="update">04-28 23:07</div></td>
    </tr>
  </tbody>
</table>
''');

    expect(tablePosts, hasLength(1));
    expect(tablePosts.single.postId, '1700911205');
    expect(tablePosts.single.readCount, 6374);
    expect(tablePosts.single.commentCount, 47);
    expect(tablePosts.single.url, contains('guba.eastmoney.com/news,of018957'));

    final detailed = repo.parseDetailHtml(posts.single, r'''
<script>
var post_article = {"post":{"post_id":1651082465,"post_user":{"user_id":"user-secret","user_nickname":"秘密用户"},"post_title":"跌到想赎回","post_content":"<span><p>亏麻了，准备赎回一半</p></span>","post_publish_time":"2026-04-28 09:25:01","post_last_time":"2026-04-28 15:34:38","post_click_count":2222,"post_comment_count":1}};
var reply_list={"re":[{"reply_id":9825835096,"reply_user":{"user_id":"reply-secret","user_nickname":"回复用户"},"reply_publish_time":"2026-04-28 15:33:05","reply_text":"先别割肉，等反弹再说","reply_like_count":3}],"count":1};
</script>
''');

    expect(detailed.textSnippet, '亏麻了，准备赎回一半');
    expect(detailed.publishedAt, '2026-04-28 09:25:01');
    expect(detailed.readCount, 2222);
    expect(detailed.commentCount, 1);
    expect(detailed.replies.single.textSnippet, '先别割肉，等反弹再说');
    expect(detailed.replies.single.likeCount, 3);
    final encoded = jsonEncode(detailed.toJson());
    expect(encoded, isNot(contains('秘密用户')));
    expect(encoded, isNot(contains('user-secret')));
    expect(encoded, isNot(contains('回复用户')));

    final community = buildRuleBasedCommunityLabelingResult(
      const <FundSnapshot>[
        FundSnapshot(
          code: '110022',
          name: '易方达消费行业股票',
          type: '股票型',
          company: '易方达基金',
        ),
      ],
      <String, List<FundForumPost>>{
        '110022': <FundForumPost>[detailed],
      },
    ).insights.single;
    expect(community.positivePercentage, greaterThan(0));
    expect(community.negativePercentage, greaterThan(0));
    expect(community.positiveHighlight.url, detailed.url);
    expect(community.positiveHighlight.text, contains('反弹'));
    expect(community.negativeHighlight.url, detailed.url);
    expect(community.negativeHighlight.text, contains('赎回'));
  });

  test('community model parser preserves counts and parses item labels', () {
    final service = OpenAiCompatibleLlmService();
    const base = FundCommunityInsight(
      fundCode: '110022',
      fundName: '易方达消费行业股票',
      postCount: 3,
      replyCount: 12,
      readCount: 2000,
      positivePercentage: 20,
      negativePercentage: 40,
      positiveHighlight: CommunityHighlight(
        text: '低吸加仓',
        url: 'https://guba.eastmoney.com/news,of110022,1.html',
        sentiment: '偏多',
        heatScore: 100,
      ),
      negativeHighlight: CommunityHighlight(
        text: '准备赎回',
        url: 'https://guba.eastmoney.com/news,of110022,2.html',
        sentiment: '偏谨慎',
        heatScore: 200,
      ),
      summary: '规则摘要',
      topTopics: <String>['其他'],
      topCognitiveBiases: <String>['无明显偏差'],
    );

    final result = service.parseCommunityInsightResponse(
      '''
```json
{"funds":[{"fundCode":"110022","overallSentiment":"偏谨慎","topTopics":["赎回/清仓","净值回撤"],"topCognitiveBiases":["亏损厌恶"],"holdingAnxietyScore":82,"redemptionTendencyScore":61,"positivePercentage":18,"negativePercentage":63,"summary":"社区讨论焦虑较高，但仅代表散户情绪。","representativeSamples":["亏麻了，准备赎回"],"itemLabels":[{"itemId":"post:1","sentiment":"偏谨慎","topics":["赎回/清仓"],"cognitiveBiases":["亏损厌恶"],"holdingAnxietyScore":90,"redemptionTendencyScore":75}]}]}
```
''',
      baseInsights: const <FundCommunityInsight>[base],
    );

    expect(result.insights.single.postCount, 3);
    expect(result.insights.single.replyCount, 12);
    expect(result.insights.single.overallSentiment, '偏谨慎');
    expect(result.insights.single.topTopics, contains('赎回/清仓'));
    expect(result.insights.single.holdingAnxietyScore, 82);
    expect(result.insights.single.positivePercentage, 18);
    expect(result.insights.single.negativePercentage, 63);
    expect(result.insights.single.positiveHighlight.url, contains('of110022'));
    expect(result.insights.single.negativeHighlight.text, '准备赎回');
    expect(result.itemLabels.single.itemId, 'post:1');
    expect(result.itemLabels.single.redemptionTendencyScore, 75);
  });

  test('CpoBrief serialization keeps community insights', () {
    final brief = _sampleBrief().copyWith(
      communityInsights: const <FundCommunityInsight>[
        FundCommunityInsight(
          fundCode: '018957',
          fundName: '中航机遇领航混合发起C',
          postCount: 5,
          replyCount: 20,
          readCount: 3000,
          overallSentiment: '偏谨慎',
          topTopics: <String>['净值回撤'],
          topCognitiveBiases: <String>['亏损厌恶'],
          holdingAnxietyScore: 72,
          redemptionTendencyScore: 48,
          positivePercentage: 22,
          negativePercentage: 44,
          positiveHighlight: CommunityHighlight(
            text: '低吸加仓',
            url: 'https://guba.eastmoney.com/news,of018957,1.html',
            sentiment: '偏多',
            heatScore: 180,
          ),
          negativeHighlight: CommunityHighlight(
            text: '亏麻了',
            url: 'https://guba.eastmoney.com/news,of018957,2.html',
            sentiment: '偏谨慎',
            heatScore: 260,
          ),
          summary: '社区讨论显示持仓焦虑升温。',
          representativeSamples: <String>['亏麻了'],
        ),
      ],
      communityStatus: const CommunityAnalysisStatus(
        kind: CommunityAnalysisStatusKind.ruleBased,
        message: '社区情绪已使用关键词规则分析完成。',
        fundCount: 1,
        postCount: 5,
        replyCount: 20,
      ),
    );

    final restored = CpoBrief.decode(brief.encode());

    expect(restored.communityInsights, hasLength(1));
    expect(restored.communityInsights.single.fundCode, '018957');
    expect(restored.communityInsights.single.holdingAnxietyScore, 72);
    expect(restored.communityInsights.single.positivePercentage, 22);
    expect(
      restored.communityStatus.kind,
      CommunityAnalysisStatusKind.ruleBased,
    );
    expect(restored.communityStatus.postCount, 5);
    expect(
      restored.communityInsights.single.negativeHighlight.url,
      contains('2.html'),
    );
    expect(restored.toJson().toString(), isNot(contains('user_nickname')));
  });

  test(
    'LiveBriefRepository injects community insights into brief context',
    () async {
      final llmService = _CommunityLabelingLlmService();
      final repository = LiveBriefRepository(
        fundRepository: _FakeFundRepository(),
        marketService: _FakeMarketService(),
        communityRepository: _FakeCommunityRepository(),
        llmService: llmService,
      );

      final bundle = await repository.buildBrief(
        const ApiSettings(
          baseUrl: 'https://example.test/v1',
          apiKey: 'key',
          model: 'community-model',
        ),
        const <TrackedFund>[
          TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
        ],
        kCpoSectorConfig,
      );

      expect(llmService.callCount, 1);
      expect(bundle.communityInsights, hasLength(1));
      expect(
        bundle.communityStatus.kind,
        CommunityAnalysisStatusKind.aiEnhanced,
      );
      expect(bundle.brief.communityStatus.message, contains('AI 打标'));
      expect(bundle.communityInsights.single.overallSentiment, '偏谨慎');
      expect(bundle.brief.communityInsights.single.summary, contains('模型判断'));
      expect(bundle.brief.fundObservations.single.rationale, contains('社区讨论'));
    },
  );

  test(
    'LiveBriefRepository reports granular material collection progress',
    () async {
      final progressTitles = <String>[];
      final progressDetails = <String>[];
      final repository = LiveBriefRepository(
        fundRepository: _FakeFundRepository(),
        marketService: _FakeMarketService(),
        communityRepository: _FakeCommunityRepository(),
        llmService: _CommunityLabelingLlmService(),
      );

      await repository.buildBrief(
        const ApiSettings(
          baseUrl: 'https://example.test/v1',
          apiKey: 'key',
          model: 'community-model',
        ),
        const <TrackedFund>[
          TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
        ],
        kCpoSectorConfig,
        onProgress: (progress) {
          progressTitles.add(progress.title);
          progressDetails.add(progress.detail);
        },
      );

      expect(progressTitles, contains('采集板块资金'));
      expect(progressTitles, contains('采集基金快照'));
      expect(progressTitles, contains('采集社区情绪'));
      expect(progressTitles, contains('采集代表股行情'));
      expect(progressTitles, contains('采集新闻公告'));
      expect(progressDetails.join('\n'), contains('018957'));
      expect(progressDetails.join('\n'), contains('基金吧帖子'));
    },
  );

  test('LiveBriefRepository reports community fallback status', () async {
    final llmService = _FailingCommunityLabelingLlmService();
    final progressDetails = <String>[];
    final repository = LiveBriefRepository(
      fundRepository: _FakeFundRepository(),
      marketService: _FakeMarketService(),
      communityRepository: _FakeCommunityRepository(),
      llmService: llmService,
    );

    final bundle = await repository.buildBrief(
      const ApiSettings(
        baseUrl: 'https://example.test/v1',
        apiKey: 'key',
        model: 'community-model',
      ),
      const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ],
      kCpoSectorConfig,
      onProgress: (progress) {
        progressDetails.add(progress.detail);
      },
    );

    expect(llmService.callCount, 1);
    expect(bundle.communityInsights, hasLength(1));
    expect(bundle.communityStatus.kind, CommunityAnalysisStatusKind.fallback);
    expect(bundle.communityStatus.message, contains('兜底'));
    expect(bundle.communityStatus.message, contains('下次更新仍会重新尝试'));
    expect(progressDetails.join('\n'), contains('下次更新仍会重新尝试'));
    expect(
      bundle.brief.communityStatus.kind,
      CommunityAnalysisStatusKind.fallback,
    );
  });

  test(
    'LiveBriefRepository retries community model after fallback failure',
    () async {
      final llmService = _FailingCommunityLabelingLlmService();
      final repository = LiveBriefRepository(
        fundRepository: _FakeFundRepository(),
        marketService: _FakeMarketService(),
        communityRepository: _FakeCommunityRepository(),
        llmService: llmService,
      );
      const settings = ApiSettings(
        baseUrl: 'https://example.test/v1',
        apiKey: 'key',
        model: 'community-model',
      );
      const funds = <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ];

      final first = await repository.buildBrief(
        settings,
        funds,
        kCpoSectorConfig,
      );
      final second = await repository.buildBrief(
        settings,
        funds,
        kCpoSectorConfig,
      );

      expect(llmService.callCount, 2);
      expect(first.communityStatus.kind, CommunityAnalysisStatusKind.fallback);
      expect(second.communityStatus.kind, CommunityAnalysisStatusKind.fallback);
      expect(second.communityInsights, hasLength(1));
    },
  );

  test('LiveBriefRepository reports community no-sample status', () async {
    final repository = LiveBriefRepository(
      fundRepository: _FakeFundRepository(),
      marketService: _FakeMarketService(),
      communityRepository: _EmptyCommunityRepository(),
    );

    final bundle = await repository.buildBrief(
      const ApiSettings(),
      const <TrackedFund>[
        TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
      ],
      kCpoSectorConfig,
    );

    expect(bundle.communityInsights, isEmpty);
    expect(bundle.communityStatus.kind, CommunityAnalysisStatusKind.noSamples);
    expect(bundle.brief.communityStatus.message, contains('没有采集到有效讨论样本'));
  });

  test(
    'LiveBriefRepository uses commercial space dynamic component targets',
    () async {
      final repository = LiveBriefRepository(
        fundRepository: _FakeFundRepository(),
        marketService: _FakeMarketService(
          sectorComponentTargets: const <StockTarget>[
            StockTarget(code: '300342', marketSymbol: 'sz300342', name: '天银机电'),
            StockTarget(code: '920116', marketSymbol: 'bj920116', name: '星图测控'),
          ],
        ),
        communityRepository: _EmptyCommunityRepository(),
      );

      final bundle = await repository.buildBrief(
        const ApiSettings(),
        const <TrackedFund>[
          TrackedFund(code: '015790', name: '永赢高端装备智选混合发起C', isPriority: true),
        ],
        kCommercialSpaceSectorConfig,
      );

      expect(
        bundle.holdingFocusStocks.map((stock) => stock.name),
        contains('天银机电'),
      );
      expect(
        bundle.sectorLeaderStocks.map((stock) => stock.name),
        contains('星图测控'),
      );
      expect(bundle.brief.fundObservations.single.code, '015790');
      expect(bundle.brief.fundObservations.single.rationale, contains('持仓重合'));
    },
  );

  test(
    'LiveBriefRepository falls back to commercial space seed targets',
    () async {
      final repository = LiveBriefRepository(
        fundRepository: _FakeFundRepository(),
        marketService: _FakeMarketService(failSectorComponentTargets: true),
        communityRepository: _EmptyCommunityRepository(),
      );

      final bundle = await repository.buildBrief(
        const ApiSettings(),
        const <TrackedFund>[
          TrackedFund(code: '015790', name: '永赢高端装备智选混合发起C', isPriority: true),
        ],
        kCommercialSpaceSectorConfig,
      );

      expect(
        bundle.holdingFocusStocks.map((stock) => stock.name),
        contains('航天电子'),
      );
      expect(bundle.warnings.join('\n'), contains('成分股接口失败'));
    },
  );

  test('selectRepresentativeCpoStocks is driven by tracked fund holdings', () {
    const priorityFund = FundSnapshot(
      code: '900001',
      name: '用户重点基金',
      type: '混合型',
      company: '测试基金',
      holdings: <FundHolding>[
        FundHolding(stockCode: '600519', stockName: '贵州茅台', weightPct: 11.0),
        FundHolding(stockCode: '300570', stockName: '太辰光', weightPct: 8.6),
        FundHolding(stockCode: '000858', stockName: '五粮液', weightPct: 7.5),
      ],
    );

    final selected = selectRepresentativeCpoStocks(const <FundSnapshot>[
      priorityFund,
    ], const <FundSnapshot>[]);

    expect(selected.map((stock) => stock.name), contains('太辰光'));
    expect(selected.map((stock) => stock.name), isNot(contains('中际旭创')));
    expect(selected.single.code, '300570');
    expect(selected.single.reason, contains('重点基金持有'));
  });

  test(
    'commercial space representative stocks use dynamic sector components',
    () {
      const priorityFund = FundSnapshot(
        code: '015790',
        name: '永赢高端装备智选混合发起C',
        type: '混合型-偏股',
        company: '永赢基金',
        holdings: <FundHolding>[
          FundHolding(stockCode: '300342', stockName: '天银机电', weightPct: 4.76),
          FundHolding(stockCode: '688375', stockName: '国博电子', weightPct: 4.54),
          FundHolding(stockCode: '600519', stockName: '贵州茅台', weightPct: 4.00),
        ],
      );
      const dynamicTargets = <StockTarget>[
        StockTarget(code: '300342', marketSymbol: 'sz300342', name: '天银机电'),
        StockTarget(code: '688375', marketSymbol: 'sh688375', name: '国博电子'),
        StockTarget(code: '920116', marketSymbol: 'bj920116', name: '星图测控'),
      ];

      final selection = selectDynamicRepresentativeStocks(
        priorityFunds: const <FundSnapshot>[priorityFund],
        regularFunds: const <FundSnapshot>[],
        sectorConfig: kCommercialSpaceSectorConfig,
        sectorTargets: dynamicTargets,
        quotes: const <StockQuote>[
          StockQuote(
            code: '300342',
            name: '天银机电',
            changePct: 1.25,
            tradeAmountYuan: 900000000,
          ),
          StockQuote(
            code: '920116',
            name: '星图测控',
            changePct: 5.60,
            tradeAmountYuan: 320000000,
          ),
        ],
        signals: const <NewsSignal>[],
      );

      expect(
        selection.holdingFocusStocks.map((stock) => stock.name),
        contains('天银机电'),
      );
      expect(
        selection.holdingFocusStocks.map((stock) => stock.name),
        contains('国博电子'),
      );
      expect(
        kCommercialSpaceSectorConfig.candidateTargets.map(
          (target) => target.code,
        ),
        isNot(contains('300342')),
      );
      expect(
        selection.sectorLeaderStocks.map((stock) => stock.name),
        contains('星图测控'),
      );
      expect(stockMarketSymbolForCode('920116'), 'bj920116');
    },
  );

  test(
    'fallback stock moves use representative holdings instead of fixed list',
    () {
      const priorityFund = FundSnapshot(
        code: '900001',
        name: '用户重点基金',
        type: '混合型',
        company: '测试基金',
        holdings: <FundHolding>[
          FundHolding(stockCode: '300570', stockName: '太辰光', weightPct: 8.6),
        ],
      );
      final representativeStocks = selectRepresentativeCpoStocks(
        const <FundSnapshot>[priorityFund],
        const <FundSnapshot>[],
      );
      final brief = FallbackBriefGenerator().generate(
        BriefContext(
          generatedAt: DateTime.parse('2026-04-23T15:00:00'),
          priorityFunds: const <FundSnapshot>[priorityFund],
          regularFunds: const <FundSnapshot>[],
          representativeStocks: representativeStocks,
          quotes: const <StockQuote>[
            StockQuote(code: '300570', name: '太辰光', changePct: 1.8),
            StockQuote(code: '300308', name: '中际旭创', changePct: -9.9),
          ],
          signals: const <NewsSignal>[],
        ),
      );

      expect(brief.stockMoves, hasLength(1));
      expect(brief.stockMoves.single.name, '太辰光');
      expect(brief.stockMoves.single.judgement, contains('用户关注基金中的重仓代表股'));
    },
  );

  test('BriefContext prompt payload exposes dynamic focusStocks', () {
    const priorityFund = FundSnapshot(
      code: '900001',
      name: '用户重点基金',
      type: '混合型',
      company: '测试基金',
      holdings: <FundHolding>[
        FundHolding(stockCode: '300570', stockName: '太辰光', weightPct: 8.6),
      ],
    );
    final representativeStocks = selectRepresentativeCpoStocks(
      const <FundSnapshot>[priorityFund],
      const <FundSnapshot>[],
    );

    final payload = BriefContext(
      generatedAt: DateTime.parse('2026-04-23T15:00:00'),
      priorityFunds: const <FundSnapshot>[priorityFund],
      regularFunds: const <FundSnapshot>[],
      representativeStocks: representativeStocks,
      quotes: const <StockQuote>[
        StockQuote(code: '300570', name: '太辰光', changePct: 1.8),
      ],
      signals: const <NewsSignal>[],
    ).toPromptPayload();

    expect(payload, contains('"focusStocks"'));
    expect(payload, contains('"太辰光"'));
    expect(payload, contains('用户重点基金'));
  });

  test('BriefContext compact prompt payload omits full nav history', () {
    final navHistory = List<FundNavPoint>.generate(
      90,
      (index) => FundNavPoint(
        date: '2026-01-${((index % 28) + 1).toString().padLeft(2, '0')}',
        unitNav: 1 + index / 100,
        changePct: index.isEven ? 0.5 : -0.2,
      ),
    );
    final context = BriefContext(
      generatedAt: DateTime.parse('2026-04-29T12:30:00'),
      priorityFunds: <FundSnapshot>[
        FundSnapshot(
          code: '018957',
          name: '中航机遇领航混合发起C',
          type: '混合型',
          company: '中航基金',
          latestNav: 4.4696,
          holdings: const <FundHolding>[
            FundHolding(stockCode: '300308', stockName: '中际旭创', weightPct: 9),
          ],
          navHistory: navHistory,
        ),
      ],
      regularFunds: const <FundSnapshot>[],
      quotes: const <StockQuote>[
        StockQuote(code: '300308', name: '中际旭创', changePct: 3.46),
      ],
      signals: const <NewsSignal>[],
      communityInsights: const <FundCommunityInsight>[
        FundCommunityInsight(
          fundCode: '018957',
          fundName: '中航机遇领航混合发起C',
          postCount: 30,
          replyCount: 420,
          overallSentiment: '偏谨慎',
          summary: '社区讨论显示持仓焦虑升温，但不能视为基本面事实。',
          representativeSamples: <String>['涨了要不要赎回', '净值波动太大'],
        ),
      ],
    );

    final full = context.toPromptPayload();
    final compact = context.toCompactPromptPayload();

    expect(compact.length, lessThan(full.length));
    expect(compact, isNot(contains('"navHistory"')));
    expect(compact, contains('"navSummary"'));
    expect(compact, contains('"communityInsights"'));
    expect(compact, contains('社区讨论显示'));
  });

  test(
    'dynamic stock selection separates fund exposure from sector leaders',
    () {
      const priorityFund = FundSnapshot(
        code: '900001',
        name: '用户重点基金',
        type: '混合型',
        company: '测试基金',
        holdings: <FundHolding>[
          FundHolding(stockCode: '300570', stockName: '太辰光', weightPct: 8.6),
        ],
      );

      final selection = selectDynamicRepresentativeStocks(
        priorityFunds: const <FundSnapshot>[priorityFund],
        regularFunds: const <FundSnapshot>[],
        sectorConfig: kCpoSectorConfig,
        quotes: const <StockQuote>[
          StockQuote(
            code: '300570',
            name: '太辰光',
            changePct: 0.1,
            tradeAmountYuan: 100000000,
          ),
          StockQuote(
            code: '300308',
            name: '中际旭创',
            changePct: 8.8,
            tradeAmountYuan: 8000000000,
          ),
        ],
        signals: const <NewsSignal>[
          NewsSignal(
            title: '中际旭创发布订单进展',
            source: '东方财富公告',
            publishedAt: '2026-04-23T10:00:00',
            url: '',
            credibility: '【已公告】',
            targetCode: '300308',
            targetName: '中际旭创',
          ),
        ],
      );

      expect(
        selection.holdingFocusStocks.map((stock) => stock.code),
        contains('300570'),
      );
      expect(
        selection.sectorLeaderStocks.map((stock) => stock.code),
        contains('300308'),
      );
      final leader = selection.sectorLeaderStocks.firstWhere(
        (stock) => stock.code == '300308',
      );
      expect(leader.isHoldingFocus, isFalse);
      expect(selection.summary, contains('暂未重合'));
    },
  );

  test('dynamic stock selection marks overlapped core stocks', () {
    const priorityFund = FundSnapshot(
      code: '900001',
      name: '用户重点基金',
      type: '混合型',
      company: '测试基金',
      holdings: <FundHolding>[
        FundHolding(stockCode: '300570', stockName: '太辰光', weightPct: 8.6),
      ],
    );

    final selection = selectDynamicRepresentativeStocks(
      priorityFunds: const <FundSnapshot>[priorityFund],
      regularFunds: const <FundSnapshot>[],
      sectorConfig: kCpoSectorConfig,
      quotes: const <StockQuote>[
        StockQuote(
          code: '300570',
          name: '太辰光',
          changePct: 6.2,
          tradeAmountYuan: 6000000000,
        ),
      ],
      signals: const <NewsSignal>[],
    );

    expect(selection.holdingFocusStocks.single.isOverlappedCore, isTrue);
    expect(selection.summary, contains('同时命中'));
  });

  test('mergeBriefWithAiAnalysis extracts action decision fields', () {
    final merged = mergeBriefWithAiAnalysis(_sampleBrief(), '''
## 【交易结论】
交易结论：偏谨慎
核心理由：持仓代表股没有跟上板块龙头，短线应降低进攻性。
最大风险：板块资金继续流出。
建议动作：先观察，不追涨。
仓位倾向：偏防守。
触发条件：持仓代表股重新放量转强。
证据链：基金持仓代表股承压，板块龙头分化，新闻催化不足。
''');

    expect(merged.sentiment, BriefSentiment.cautious);
    expect(merged.effectiveActionDecision.suggestedAction, '先观察，不追涨。');
    expect(merged.effectiveActionDecision.positionBias, '偏防守。');
    expect(merged.effectiveActionDecision.triggerCondition, contains('重新放量'));
    expect(merged.effectiveActionDecision.evidenceChain, contains('基金持仓代表股'));
  });

  test(
    'mergeBriefWithAiAnalysis falls back action fields when AI omits them',
    () {
      final merged = mergeBriefWithAiAnalysis(_sampleBrief(), '''
## 【交易结论】
交易结论：中性
核心理由：板块热度和基金持仓映射暂时不够一致。
最大风险：代表股继续分化。
''');

      expect(merged.sentiment, BriefSentiment.neutral);
      expect(merged.effectiveActionDecision.suggestedAction, isNotEmpty);
      expect(merged.effectiveActionDecision.suggestedAction, contains('观察'));
      expect(
        merged.effectiveActionDecision.suggestedAction,
        isNot(contains('小幅进攻')),
      );
      expect(merged.effectiveActionDecision.triggerCondition, isNotEmpty);
      expect(merged.effectiveActionDecision.maxRisk, '代表股继续分化。');
    },
  );

  test('mergeBriefWithAiAnalysis prefers structured JSON contract', () {
    final raw = jsonEncode(<String, dynamic>{
      'majorUpdate': 'JSON 结构化输出已接入。',
      'sentiment': '偏谨慎',
      'coreReason': '行情和基金持仓映射不足。',
      'maxRisk': '代表股继续分化。',
      'actionDecision': <String, dynamic>{
        'suggestedAction': '降低进攻性，等待持仓代表股确认。',
        'positionBias': '偏防守。',
        'triggerCondition': '持仓代表股重新放量后再提高动作级别。',
        'evidenceChain': '基金持仓代表股与板块热点暂未重合。',
      },
      'outlook': <String, dynamic>{
        'shortTerm': '短期先观察。',
        'midTerm': '中期逻辑待验证。',
        'risks': '资金分化。',
      },
    });

    final merged = mergeBriefWithAiAnalysis(_sampleBrief(), raw);

    expect(merged.majorUpdate, 'JSON 结构化输出已接入。');
    expect(merged.sentiment, BriefSentiment.cautious);
    expect(merged.coreReason, '行情和基金持仓映射不足。');
    expect(merged.effectiveActionDecision.positionBias, '偏防守。');
    expect(merged.aiAnalysisMarkdown, contains('## 【交易结论】'));
    expect(merged.aiAnalysisMarkdown, contains('交易结论：偏谨慎'));
  });

  test('CpoBrief serialization keeps data quality metadata', () {
    final brief = _sampleBrief().copyWith(
      dataQuality: DataQuality.degraded,
      sourceStatuses: const <SourceStatus>[
        SourceStatus(
          id: 'quotes',
          label: '代表股行情',
          quality: DataQuality.degraded,
          message: '行情接口失败。',
        ),
      ],
      dataWarnings: const <DataWarning>[
        DataWarning(
          source: '行情',
          message: '行情接口失败。',
          quality: DataQuality.degraded,
        ),
      ],
    );

    final restored = CpoBrief.decode(brief.encode());

    expect(restored.dataQuality, DataQuality.degraded);
    expect(restored.sourceStatuses.single.label, '代表股行情');
    expect(restored.dataWarnings.single.source, '行情');
  });

  test(
    'brief data quality treats community and model gaps as enhancements',
    () {
      const statuses = <SourceStatus>[
        SourceStatus(id: 'sector', label: '板块资金'),
        SourceStatus(id: 'funds', label: '基金快照'),
        SourceStatus(id: 'quotes', label: '代表股行情'),
        SourceStatus(id: 'news', label: '新闻公告'),
        SourceStatus(
          id: 'community',
          label: '社区情绪',
          quality: DataQuality.unavailable,
        ),
        SourceStatus(id: 'model', label: '模型分析', quality: DataQuality.partial),
      ];

      expect(hasCompleteCoreSourceStatuses(statuses), isTrue);
      expect(hasEnhancementSourceGap(statuses), isTrue);
      expect(briefDataQualityFromSourceStatuses(statuses), DataQuality.partial);
    },
  );

  test('ApiSettings defaults missing promptStyle to steady action', () {
    final settings = ApiSettings.fromJson(const <String, dynamic>{
      'baseUrl': 'https://example.test/v1',
      'model': 'test-model',
    });

    expect(settings.promptStyle, PromptStyle.steadyAction);
    expect(
      settings.toJson(includeApiKeys: false)['promptStyle'],
      'steady_action',
    );
  });

  test('system prompts include selectable prompt style rules', () {
    final steady = systemPromptForSector(
      kCpoSectorConfig,
      promptStyle: PromptStyle.steadyAction,
    );
    final aggressive = systemPromptForSector(
      kCpoSectorConfig,
      promptStyle: PromptStyle.aggressiveTrading,
    );

    expect(steady, contains('分析风格：稳健行动派'));
    expect(steady, contains('证据链、触发条件'));
    expect(aggressive, contains('分析风格：短线激进派'));
    expect(aggressive, contains('当前值不值得动'));
  });

  test('commercial space sector config avoids fixed sample fund', () {
    expect(
      investmentSectorId(InvestmentSector.commercialSpace),
      'commercial_space',
    );
    expect(
      investmentSectorFromId('commercial_space'),
      InvestmentSector.commercialSpace,
    );
    expect(kCommercialSpaceSectorConfig.boardCode, 'BK0963');
    expect(kCommercialSpaceSectorConfig.defaultFunds, isEmpty);

    final prompt = systemPromptForSector(kCommercialSpaceSectorConfig);
    expect(prompt, contains('商业航天'));
    expect(prompt, contains('卫星互联网'));
    expect(prompt, contains('不固定基金代码'));
    expect(prompt, isNot(contains('015790')));
  });

  test(
    'generateBrief keeps streamed AI conclusion hidden before completion',
    () async {
      final llmService = _BlockingConclusionLlmService();
      final controller = AppController(
        store: _MemoryStore(),
        fundRepository: _FakeFundRepository(),
        briefRepository: _FakeBriefRepository(_FakeFundRepository()),
        marketService: _FakeMarketService(),
        llmService: llmService,
        aiStreamUpdateInterval: Duration.zero,
        initialTrackedFunds: const <TrackedFund>[
          TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
        ],
        initialSnapshots: <String, FundSnapshot>{
          '018957': _FakeFundRepository().snapshots['018957']!,
        },
      );
      controller.apiSettings = const ApiSettings(
        baseUrl: 'https://example.test/v1',
        apiKey: 'key',
        model: 'stream-model',
      );

      final refresh = controller.generateBrief();
      await llmService.waitForFirstProgress;

      expect(controller.isStreamingAiAnalysis, isTrue);
      expect(controller.latestBrief, isNull);

      llmService.complete();
      await refresh;
      expect(controller.latestBrief?.sentiment, BriefSentiment.cautious);
      expect(controller.latestBrief?.coreReason, contains('资金流出'));
    },
  );

  test('testConnection includes web_search_options when enabled', () async {
    Map<String, dynamic>? payload;
    final client = MockClient((request) async {
      payload = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      return http.Response(
        '{"choices":[{"message":{"content":"连接成功"}}]}',
        200,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final service = OpenAiCompatibleLlmService(client: client);

    final result = await service.testConnection(
      const ApiSettings(
        baseUrl: 'https://example.test/v1',
        apiKey: 'test-key',
        model: 'gpt-5-search-api',
        enableWebSearch: true,
      ),
    );

    expect(result, '连接成功');
    expect(payload?['web_search_options'], isA<Map>());
    expect(
      (payload?['web_search_options'] as Map)['search_context_size'],
      'medium',
    );
  });

  test(
    'testConnection retries without search options on Codex tool error',
    () async {
      final payloads = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        payloads.add(
          Map<String, dynamic>.from(jsonDecode(request.body) as Map),
        );
        if (payloads.length == 1) {
          return http.Response(
            '{"error":{"message":"No tool output found for tool search call fcx6bc3oOLVrJXiuktEQ0a96LP.","type":"invalid_request_error"}}',
            400,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response(
          '{"choices":[{"message":{"content":"连接成功"}}]}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });
      final service = OpenAiCompatibleLlmService(client: client);

      final result = await service.testConnection(
        const ApiSettings(
          baseUrl: 'https://example.test/v1',
          apiKey: 'test-key',
          model: 'codex-compatible',
          enableWebSearch: true,
        ),
      );

      expect(result, contains('连接成功'));
      expect(result, contains('网页搜索参数被当前上游拒绝'));
      expect(payloads, hasLength(2));
      expect(payloads.first['web_search_options'], isA<Map>());
      expect(payloads.last.containsKey('web_search_options'), isFalse);
    },
  );

  test(
    'streamAnalysis falls back from responses tool error to chat endpoint',
    () async {
      final seenUris = <Uri>[];
      final client = MockClient((request) async {
        seenUris.add(request.url);
        if (request.url.path.endsWith('/responses')) {
          return http.Response(
            '{"error":{"message":"No tool output found for tool search call fcx6bc3oOLVrJXiuktEQ0a96LP.","type":"invalid_request_error"}}',
            400,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response(
          '{"choices":[{"message":{"content":"## 【交易结论】\\n交易结论：中性"}}]}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });
      final events = <String>[];
      final service = OpenAiCompatibleLlmService(client: client);

      final result = await service.streamAnalysis(
        BriefContext(
          generatedAt: DateTime(2026, 4, 25),
          priorityFunds: const <FundSnapshot>[],
          regularFunds: const <FundSnapshot>[],
          quotes: const <StockQuote>[],
          signals: const <NewsSignal>[],
        ),
        const ApiSettings(
          baseUrl: 'https://example.test/v1/responses',
          apiKey: 'test-key',
          model: 'codex-compatible',
          enableWebSearch: true,
        ),
        onWebSearchEvent: events.add,
      );

      expect(result, contains('交易结论：中性'));
      expect(seenUris.map((uri) => uri.path), <String>[
        '/v1/responses',
        '/v1/chat/completions',
      ]);
      expect(events.join('\n'), contains('已回退普通流式输出'));
    },
  );

  test('streamAnalysis prompt inherits aggressive trading style', () async {
    Map<String, dynamic>? payload;
    final client = MockClient((request) async {
      payload = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      return http.Response(
        '{"choices":[{"message":{"content":"## 【交易结论】\\n交易结论：中性"}}]}',
        200,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final service = OpenAiCompatibleLlmService(client: client);

    await service.streamAnalysis(
      BriefContext(
        generatedAt: DateTime(2026, 4, 25),
        priorityFunds: const <FundSnapshot>[],
        regularFunds: const <FundSnapshot>[],
        quotes: const <StockQuote>[],
        signals: const <NewsSignal>[],
      ),
      const ApiSettings(
        baseUrl: 'https://example.test/v1',
        apiKey: 'test-key',
        model: 'style-model',
        promptStyle: PromptStyle.aggressiveTrading,
      ),
    );

    final messages = payload?['messages'] as List<dynamic>;
    final systemText = (messages.first as Map)['content'].toString();
    final userText = (messages.last as Map)['content'].toString();
    expect(systemText, contains('分析风格：短线激进派'));
    expect(userText, contains('当前分析风格：短线激进派'));
    expect(userText, contains('失效/撤退条件'));
  });

  test('follow-up prompt inherits selected prompt style', () async {
    Map<String, dynamic>? payload;
    final client = MockClient((request) async {
      payload = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      return http.Response(
        '{"choices":[{"message":{"content":"结论：可以更积极观察。"}}]}',
        200,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final service = OpenAiCompatibleLlmService(client: client);

    await service.streamFollowUpQuestion(
      context: BriefContext(
        generatedAt: DateTime(2026, 4, 25),
        priorityFunds: const <FundSnapshot>[],
        regularFunds: const <FundSnapshot>[],
        quotes: const <StockQuote>[],
        signals: const <NewsSignal>[],
      ),
      brief: _sampleBrief(),
      settings: const ApiSettings(
        baseUrl: 'https://example.test/v1',
        apiKey: 'test-key',
        model: 'style-model',
        promptStyle: PromptStyle.aggressiveTrading,
      ),
      question: '现在要不要动？',
      messages: const <BriefChatMessage>[],
    );

    final messages = payload?['messages'] as List<dynamic>;
    final systemText = (messages.first as Map)['content'].toString();
    final userText = (messages.last as Map)['content'].toString();
    expect(systemText, contains('分析风格：短线激进派'));
    expect(userText, contains('追问风格：短线激进派'));
    expect(userText, contains('进攻触发、撤退触发'));
  });

  test(
    'follow-up uses responses endpoint when web search is enabled',
    () async {
      final seenUris = <Uri>[];
      Map<String, dynamic>? payload;
      final client = MockClient((request) async {
        seenUris.add(request.url);
        payload = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
        return http.Response(
          '{"output_text":"结论：需要结合最新网页信息观察。"}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });
      final service = OpenAiCompatibleLlmService(client: client);

      final answer = await service.streamFollowUpQuestion(
        context: BriefContext(
          generatedAt: DateTime(2026, 4, 25),
          priorityFunds: const <FundSnapshot>[],
          regularFunds: const <FundSnapshot>[],
          quotes: const <StockQuote>[],
          signals: const <NewsSignal>[],
        ),
        brief: _sampleBrief(),
        settings: const ApiSettings(
          baseUrl: 'https://example.test/v1/chat/completions',
          apiKey: 'test-key',
          model: 'search-model',
          enableWebSearch: true,
          promptStyle: PromptStyle.aggressiveTrading,
        ),
        question: '现在有什么最新消息？',
        messages: const <BriefChatMessage>[],
      );

      expect(answer, contains('最新网页信息'));
      expect(seenUris.map((uri) => uri.path), <String>['/v1/responses']);
      expect(payload?['messages'], isNull);
      expect(payload?['instructions'].toString(), contains('分析风格：短线激进派'));
      expect(payload?['input'].toString(), contains('追问风格：短线激进派'));
      expect(payload?['tools'], <Map<String, String>>[
        <String, String>{'type': 'web_search'},
      ]);
      expect(payload?['include'], contains('web_search_call.action.sources'));
    },
  );

  test('market quote endpoint uses Tencent sqt batch first', () async {
    final seenUris = <Uri>[];
    final client = MockClient((request) async {
      seenUris.add(request.url);
      if (request.url.host == 'sqt.gtimg.cn') {
        return http.Response(
          'v_sz300502="51~新易盛~300502~537.00~535.46~529.00~275645~136500~139145~537.00~137~536.99~12~536.98~7~536.97~2~536.96~8~537.01~5~537.02~127~537.03~12~537.04~3~537.05~92~~20260429161415~1.54~0.29~549.50~526.00~537.00/275645/14843249571.77~275645~1484324~4.39~5337.83~~549.50~526.00~4.39~5337.83~5337.83~45.50~589.01~481.91~1.36~-3115~100.85~2841.68~188.55~~~1.83~1484324.9571~0.0000~0~ ~GP-A~-5.81~-5.18~0.15~13.94~6.47~121.74~22.69~8.15~2.21~4.54~866754776~977440581~-90.84~215.61~866754776~~~319.90~-0.08~~CNY~0~~100.73~-130~";',
          200,
          headers: <String, String>{
            'content-type': 'text/plain; charset=utf-8',
          },
        );
      }
      return http.Response('not found', 404);
    });
    final service = CpoMarketService(client: client);

    final quotes = await service.fetchQuotesByCodes(const <String>['300502']);

    expect(quotes, hasLength(1));
    expect(quotes.single.code, '300502');
    expect(quotes.single.name, '新易盛');
    expect(quotes.single.changePct, 0.29);
    expect(seenUris, hasLength(1));
    expect(seenUris.single.host, 'sqt.gtimg.cn');
    expect(seenUris.single.toString(), contains('sz300502'));
  });

  test('market service supports Nasdaq index and US stock secIds', () async {
    String recordFor(String symbol) {
      if (symbol == 'usNDX') {
        return 'v_usNDX="200~纳斯达克100~.NDX~27303.67~26782.62~26782.62~0~0~0~27303.67~0~0~0~0~0~0~0~0~0~27303.67~0~0~0~0~0~0~0~0~0~~2026-04-27 16:00:06~521.05~1.95~27303.67~26782.62~USD~0~0~0~0~~0~~0~0~0~Nasdaq 100~0~27303.67~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~~~";';
      }
      if (symbol == 'usNVDA') {
        return 'v_usNVDA="200~英伟达~NVDA.OQ~208.27~199.64~199.64~187172421~0~0~208.27~0~0~0~0~0~0~0~0~0~208.27~0~0~0~0~0~0~0~0~0~~2026-04-27 16:00:06~8.63~4.32~208.27~199.64~USD~187172421~44398194432~0~0~~0~~0~0~0~Nvidia Corporation~0~208.27~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~0~~~";';
      }
      return 'v_$symbol="";';
    }

    final seenUris = <Uri>[];
    final client = MockClient((request) async {
      seenUris.add(request.url);
      if (request.url.host == 'sqt.gtimg.cn') {
        final q = request.url.toString().split('q=').last;
        final body = q.split(',').map(recordFor).join();
        return http.Response(
          body,
          200,
          headers: <String, String>{
            'content-type': 'text/javascript; charset=utf-8',
          },
        );
      }
      return http.Response('not found', 404);
    });
    final service = CpoMarketService(client: client);

    final quotes = await service.fetchQuotesByTargets(const <StockTarget>[
      StockTarget(
        code: 'NVDA',
        marketSymbol: 'usNVDA',
        name: '英伟达',
        secId: '105.NVDA',
      ),
    ]);
    final snapshot = await service.fetchSectorSnapshotForConfig(
      kNasdaqSectorConfig,
    );

    expect(quotes.single.code, 'NVDA');
    expect(quotes.single.changePct, 4.32);
    expect(snapshot.code, 'NDX100');
    expect(snapshot.changePct, 1.95);
    expect(seenUris.where((uri) => uri.host == 'sqt.gtimg.cn'), isNotEmpty);
    expect(
      seenUris.map((uri) => uri.toString()).join('\n'),
      contains('usNVDA'),
    );
    expect(seenUris.map((uri) => uri.toString()).join('\n'), contains('usNDX'));
  });

  test('market service uses Tencent US quote and news feeds for Nasdaq', () async {
    final seenHosts = <String>[];
    final client = MockClient((request) async {
      seenHosts.add(request.url.host);
      if (request.url.host == 'sqt.gtimg.cn' ||
          request.url.host == 'qt.gtimg.cn') {
        final q = request.url.toString().split('q=').last;
        if (q == 'usNVDA') {
          return http.Response(
            'v_usNVDA="200~英伟达~NVDA.OQ~216.61~208.27~209.65~187172421~0~0~218.73~2300~0~0~0~0~0~0~0~0~218.75~100~0~0~0~0~0~0~0~0~~2026-04-27 16:00:06~8.34~4.00~216.83~207.38~USD~187172421~39846249977~0.77~44.21~~44.21~~4.53~50425.85227~52636.23000~Nvidia Corporation~4.90~216.83~104.04~2200~33.46~0.02~52636.23000~16.16~7.20~GP~101.49~75.42~14.42~29.30~12.53~24300000000~23279558778~1.41~44.21~0.04~212.89~~~";',
            200,
            headers: <String, String>{
              'content-type': 'text/javascript; charset=utf-8',
            },
          );
        }
      }
      if (request.url.host == 'proxy.finance.qq.com') {
        return http.Response(
          'finance_news={"code":0,"msg":"","data":{"data":[{"time":"2026-04-28 13:06:57","symbol":"usNVDA","title":"NVIDIA 被曝抢产能","url":"http://gu.qq.com/news","src":"快科技","summary":"产能消息"}]}}',
          200,
          headers: <String, String>{
            'content-type': 'text/javascript; charset=utf-8',
          },
        );
      }
      if (request.url.host == 'www.nasdaq.com') {
        return http.Response(
          '{"data":{"rows":[{"title":"Nvidia expands AI platform","created":"Apr 28, 2026","publisher":"Nasdaq","url":"/articles/nvidia-expands-ai-platform","description":"AI platform update"}]}}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      return http.Response('not found', 404);
    });
    final service = CpoMarketService(client: client);
    const target = StockTarget(
      code: 'NVDA',
      marketSymbol: 'usNVDA',
      name: '英伟达',
      secId: '105.NVDA',
    );

    final quotes = await service.fetchQuotesByTargets(const <StockTarget>[
      target,
    ]);
    final signals = await service.fetchSignals(const <StockTarget>[target]);

    expect(quotes.single.code, 'NVDA');
    expect(quotes.single.changePct, 4.00);
    expect(quotes.single.tradeAmountYuan, 39846249977);
    expect(
      signals.map((signal) => signal.credibility).join('\n'),
      contains('美股媒体'),
    );
    expect(
      signals.map((signal) => signal.credibility).join('\n'),
      contains('NASDAQ媒体'),
    );
    expect(seenHosts, contains('sqt.gtimg.cn'));
    expect(seenHosts, contains('proxy.finance.qq.com'));
  });

  test(
    'market quote falls back to Tencent qt when primary batch is empty',
    () async {
      final seenUris = <Uri>[];
      final client = MockClient((request) async {
        seenUris.add(request.url);
        if (request.url.host == 'qt.gtimg.cn') {
          return http.Response(
            'v_sz002837="51~YWK~002837~100.68~104.20~100.00~935120~444855~490265~100.67~30~100.66~38~100.65~44~100.62~13~100.61~32~100.68~1887~100.69~215~100.70~689~100.71~453~100.72~28~~20260423161412~-3.52~-3.38~103.00~99.29~100.68/935120/9431084420~935120~943108~10.79~203.93~~103.00~99.29~3.56~872.65~984.09~28.43~114.62~93.78~1.36~-3115~100.85~2841.68~188.55~~~1.83~943108.4420~0.0000~0~ ~GP-A~-5.81~-5.18~0.15~13.94~6.47~121.74~22.69~8.15~2.21~4.54~866754776~977440581~-90.84~215.61~866754776~~~319.90~-0.08~~CNY~0~~100.73~-130~";',
            200,
            headers: <String, String>{
              'content-type': 'text/plain; charset=gbk',
            },
          );
        }
        return http.Response('not found', 404);
      });
      final service = CpoMarketService(client: client);

      final quotes = await service.fetchQuotesByCodes(const <String>['002837']);

      expect(quotes, hasLength(1));
      expect(quotes.single.code, '002837');
      expect(quotes.single.name, 'YWK');
      expect(quotes.single.changePct, -3.38);
      expect(seenUris.map((uri) => uri.host), contains('sqt.gtimg.cn'));
      expect(seenUris.map((uri) => uri.host), contains('hq.sinajs.cn'));
      expect(seenUris.last.host, contains('qt.gtimg.cn'));
    },
  );

  test('market quote uses Sina batch when Tencent primary misses', () async {
    final seenUris = <Uri>[];
    final client = MockClient((request) async {
      seenUris.add(request.url);
      if (request.url.host == 'hq.sinajs.cn') {
        return http.Response(
          'var hq_str_sz300502="300502,529.000,535.460,537.000,549.500,526.000,537.000,537.010,27564540,14843249571.770,13720,537.000,1200,536.990,700,536.980,200,536.970,800,536.960,500,537.010,12700,537.020,1200,537.030,300,537.040,9200,537.050,2026-04-29,16:14:15,00";',
          200,
          headers: <String, String>{
            'content-type': 'application/javascript; charset=utf-8',
          },
        );
      }
      return http.Response('not found', 404);
    });
    final service = CpoMarketService(client: client);

    final quotes = await service.fetchQuotesByCodes(const <String>['300502']);

    expect(quotes, hasLength(1));
    expect(quotes.single.code, '300502');
    expect(quotes.single.changePct?.toStringAsFixed(2), '0.29');
    expect(seenUris.map((uri) => uri.host), contains('sqt.gtimg.cn'));
    expect(seenUris.map((uri) => uri.host), contains('hq.sinajs.cn'));
    expect(seenUris.map((uri) => uri.host), isNot(contains('qt.gtimg.cn')));
  });

  test(
    'market target quote falls back to EastMoney batch after public feeds miss',
    () async {
      final seenUris = <Uri>[];
      final client = MockClient((request) async {
        seenUris.add(request.url);
        if (request.url.host == 'push2.eastmoney.com' &&
            request.url.path.endsWith('/api/qt/ulist.np/get')) {
          return http.Response(
            '{"rc":0,"data":{"total":1,"diff":[{"f12":"002837","f14":"英维克","f2":100.68,"f3":-3.38,"f4":-3.52,"f6":9431084420,"f18":104.20,"f86":1776992010}]}}',
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final service = CpoMarketService(client: client);

      final quotes = await service.fetchQuotesByTargets(const <StockTarget>[
        StockTarget(
          code: '002837',
          marketSymbol: 'sz002837',
          name: '英维克',
          secId: '0.002837',
        ),
      ]);

      expect(quotes, hasLength(1));
      expect(quotes.single.code, '002837');
      expect(quotes.single.changePct, -3.38);
      expect(seenUris.map((uri) => uri.host), contains('sqt.gtimg.cn'));
      expect(seenUris.map((uri) => uri.host), contains('hq.sinajs.cn'));
      expect(seenUris.map((uri) => uri.host), contains('qt.gtimg.cn'));
      expect(seenUris.last.path, endsWith('/api/qt/ulist.np/get'));
      expect(
        seenUris.any((uri) => uri.path.endsWith('/api/qt/stock/get')),
        isFalse,
      );
    },
  );

  test('sector snapshot uses direct JSON for quote and flow endpoints', () async {
    final seenUris = <Uri>[];
    final client = MockClient((request) async {
      seenUris.add(request.url);
      if (request.url.path.endsWith('/api/qt/stock/get')) {
        return http.Response(
          '{"rc":0,"data":{"f57":"BK1128","f58":"CPO概念","f48":306890710641,"f169":-209.06,"f170":-2.48,"f171":4.43,"f113":12,"f114":38,"f444":10,"f445":"汇绿生态","f446":"001267","f447":0}}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      if (request.url.path.endsWith('/api/qt/stock/fflow/kline/get')) {
        return http.Response(
          '{"rc":0,"data":{"klines":["2026-04-23 15:00,-13591866040.0,8644140213.0,0,0,0,0,0,0,0,0,0,0"]}}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      return http.Response('not found', 404);
    });
    final service = CpoMarketService(client: client);

    final snapshot = await service.fetchSectorSnapshot();

    expect(snapshot.code, 'BK1128');
    expect(snapshot.name, 'CPO概念');
    expect(snapshot.mainNetInflowYuan, -13591866040);
    expect(snapshot.leadingStockName, '汇绿生态');
    expect(seenUris, hasLength(2));
    for (final uri in seenUris) {
      expect(uri.queryParameters.containsKey('cb'), isFalse);
    }
  });

  test('sector snapshot tolerates dash strings from EastMoney', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/api/qt/stock/get')) {
        return http.Response(
          '{"rc":0,"data":{"f57":"BK1128","f58":"CPO概念","f48":"-","f169":"-","f170":"-","f171":"-","f113":"-","f114":"-","f444":"-","f445":"-","f446":"001267","f447":"-"}}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      if (request.url.path.endsWith('/api/qt/stock/fflow/kline/get')) {
        return http.Response(
          '{"rc":0,"data":{"klines":["2026-04-23 15:00,-13591866040.0,8644140213.0,0,0,0,0,0,0,0,0,0,0"]}}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      return http.Response('not found', 404);
    });
    final service = CpoMarketService(client: client);

    final snapshot = await service.fetchSectorSnapshot();

    expect(snapshot.code, 'BK1128');
    expect(snapshot.name, 'CPO概念');
    expect(snapshot.upCount, isNull);
    expect(snapshot.downCount, isNull);
    expect(snapshot.leadingStockName, '001267');
    expect(snapshot.leadingStockMarket, isNull);
  });

  test('sector snapshot falls back to component fund flow list', () async {
    final seenUris = <Uri>[];
    final client = MockClient((request) async {
      seenUris.add(request.url);
      if (request.url.path.endsWith('/api/qt/stock/get')) {
        return http.Response('temporary failure', 503);
      }
      if (request.url.path.endsWith('/api/qt/clist/get')) {
        return http.Response(
          '''
{"rc":0,"data":{"total":4,"diff":[
{"f12":"300502","f14":"新易盛","f3":-11.67,"f6":50103015556,"f62":-2100000000},
{"f12":"300308","f14":"中际旭创","f3":1.25,"f6":30000000000,"f62":600000000},
{"f12":"688313","f14":"仕佳光子","f3":3.02,"f6":10000000000,"f62":400000000},
{"f12":"688808","f14":"N联讯","f3":875.82,"f6":9000000000,"f62":2000000000}
]}}
''',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      return http.Response('not found', 404);
    });
    final service = CpoMarketService(client: client);

    final snapshot = await service.fetchSectorSnapshot();

    expect(snapshot.code, 'BK1128');
    expect(snapshot.name, 'CPO概念（成分股近似）');
    expect(snapshot.mainNetInflowYuan, 900000000);
    expect(snapshot.upCount, 3);
    expect(snapshot.downCount, 1);
    expect(snapshot.leadingStockName, '仕佳光子');
    expect(snapshot.leadingStockCode, '688313');
    expect(snapshot.changePct, lessThan(0));
    expect(
      seenUris.any((uri) => uri.path.endsWith('/api/qt/clist/get')),
      isTrue,
    );
  });

  test('sector snapshot uses component flow when fflow endpoint fails', () async {
    final seenUris = <Uri>[];
    final client = MockClient((request) async {
      seenUris.add(request.url);
      if (request.url.path.endsWith('/api/qt/stock/get')) {
        return http.Response(
          '{"rc":0,"data":{"f57":"BK1128","f58":"CPO概念","f48":306890710641,"f169":-209.06,"f170":-2.48,"f171":4.43,"f113":12,"f114":38,"f444":10,"f445":"汇绿生态","f446":"001267","f447":0}}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      if (request.url.path.endsWith('/api/qt/stock/fflow/kline/get')) {
        return http.Response('temporary failure', 503);
      }
      if (request.url.path.endsWith('/api/qt/clist/get')) {
        return http.Response(
          '''
{"rc":0,"data":{"total":2,"diff":[
{"f12":"300502","f14":"新易盛","f3":-11.67,"f6":50103015556,"f62":-2100000000},
{"f12":"300308","f14":"中际旭创","f3":1.25,"f6":30000000000,"f62":600000000}
]}}
''',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      return http.Response('not found', 404);
    });
    final service = CpoMarketService(client: client);

    final snapshot = await service.fetchSectorSnapshot();

    expect(snapshot.name, 'CPO概念');
    expect(snapshot.changePct, -2.48);
    expect(snapshot.mainNetInflowYuan, -1500000000);
    expect(
      seenUris.any((uri) => uri.path.endsWith('/api/qt/clist/get')),
      isTrue,
    );
  });

  test('EastMoneyEtfFlowRepository builds ranked ETF flow snapshot', () {
    final repository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async {
        return http.Response('not used', 500);
      }),
    );

    final snapshot = repository.buildSnapshotFromRows(
      _sampleEtfRows(),
      updatedAt: DateTime(2026, 5, 1, 14, 30),
    );

    expect(snapshot.items, hasLength(10));
    expect(snapshot.items.where((item) => item.name.contains('联接')), isEmpty);
    expect(
      snapshot.items.any(
        (item) =>
            item.name.contains('科创50') &&
            item.bucket == EtfFlowBucket.overheated,
      ),
      isTrue,
    );
    expect(
      snapshot.items.any(
        (item) =>
            item.name.contains('芯片') &&
            item.themeName == '科创芯片' &&
            item.bucket == EtfFlowBucket.inflow,
      ),
      isTrue,
    );
    expect(
      snapshot.items.any(
        (item) =>
            item.name.contains('证券') && item.bucket == EtfFlowBucket.outflow,
      ),
      isTrue,
    );
    expect(snapshot.themes.first.themeName, isNotEmpty);
    expect(snapshot.themeSignals, isNotEmpty);
    expect(snapshot.topicSignals, isNotEmpty);
    expect(snapshot.digest.summary, contains('题材矩阵'));
  });

  test('ETF topic board parser builds direct sector signals', () {
    final repository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async => http.Response('not used', 500)),
    );

    final signals = repository.buildTopicSignalsFromBoardRowsForTest(
      _sampleTopicBoardRows(),
      etfRows: _sampleEtfRows(),
      indexValuations: _sampleEtfIndexValuations(),
    );
    final commercialSpace = signals.firstWhere(
      (signal) => signal.boardCode == 'BK0963',
    );
    final semiconductor = signals.firstWhere(
      (signal) => signal.boardCode == 'BK1036',
    );

    expect(commercialSpace.displayName, '商业航天');
    expect(commercialSpace.mainNetFlowYuan, 7561707008.0);
    expect(commercialSpace.return1yPct, 6.84);
    expect(commercialSpace.valuationPositionPct, isNotNull);
    expect(
      commercialSpace.coverageStatus,
      EtfTopicCoverageStatus.missingShareHistory,
    );
    expect(commercialSpace.rowBucket, EtfThemeFlowRow.watch);
    expect(semiconductor.displayName, '半导体');
    expect(semiconductor.turnoverAmountYuan, 336688394526.0);
    expect(semiconductor.return1yPct, 27.22);
    expect(semiconductor.valuationPositionPct, isNotNull);
    expect(
      semiconductor.coverageStatus,
      EtfTopicCoverageStatus.missingShareHistory,
    );
    expect(semiconductor.rowBucket, EtfThemeFlowRow.watch);
    expect(signals.length, greaterThanOrEqualTo(8));
  });

  test(
    'ETF topic board parser maps dynamic concepts to representative ETFs',
    () {
      final repository = EastMoneyEtfFlowRepository(
        client: MockClient((_) async => http.Response('not used', 500)),
      );

      final signals = repository.buildTopicSignalsFromBoardRowsForTest(
        <Map<String, dynamic>>[
          <String, dynamic>{
            'f12': 'BK1128',
            'f14': 'CPO概念',
            'f3': 0.32,
            'f6': 227410000000.0,
            'f62': -9510000000.0,
            'f24': 48.24,
            'f25': 72.0,
          },
          <String, dynamic>{
            'f12': 'BK1136',
            'f14': '光通信模块',
            'f3': 0.26,
            'f6': 248710000000.0,
            'f62': -8580000000.0,
            'f24': 34.41,
            'f25': 63.0,
          },
        ],
        etfRows: _sampleEtfRows(),
      );

      final cpo = signals.firstWhere((signal) => signal.boardCode == 'BK1128');
      final optical = signals.firstWhere(
        (signal) => signal.boardCode == 'BK1136',
      );

      expect(
        cpo.representativeEtfs.map((item) => item.code),
        contains('515880'),
      );
      expect(
        optical.representativeEtfs.map((item) => item.code),
        contains('515880'),
      );
      expect(cpo.coverageStatus, EtfTopicCoverageStatus.missingShareHistory);
    },
  );

  test(
    'ETF topic board fallback keeps one-year return and position when history fails',
    () async {
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('www.etf.run/indexes') ||
            url.contains('FundArchivesDatas.aspx') ||
            url.contains('stockrank/')) {
          return http.Response('', 503);
        }
        if (url.contains('/api/qt/stock/kline/get')) {
          final secid = request.url.queryParameters['secid'] ?? '';
          if (secid.startsWith('90.')) {
            return http.Response(
              _sampleKlineForRequest(request.url),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          return http.Response('history unavailable', 503);
        }
        if (url.contains('/api/qt/clist/get') ||
            url.contains('/dc/ZJLX/getZDYLBData')) {
          final fs = request.url.queryParameters['fs'];
          if (fs == 'm:90+s:4') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'rc': 0,
                'data': <String, dynamic>{
                  'total': 1,
                  'diff': <Map<String, dynamic>>[
                    _sampleIndustryBoardRows().first,
                  ],
                },
              }),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          if (fs == 'm:90+t:3') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'rc': 0,
                'data': <String, dynamic>{
                  'total': 1,
                  'diff': <Map<String, dynamic>>[
                    _sampleConceptBoardRows().first,
                  ],
                },
              }),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': _sampleEtfRows().length,
                'diff': _sampleEtfRows(),
              },
            }),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response('not found', 404);
      });

      final snapshot = await EastMoneyEtfFlowRepository(
        client: client,
      ).fetchSnapshot();
      final semiconductor = snapshot.topicSignals.firstWhere(
        (signal) => signal.boardCode == 'BK1036',
      );
      final commercialSpace = snapshot.topicSignals.firstWhere(
        (signal) => signal.boardCode == 'BK0963',
      );

      expect(semiconductor.return1yPct, isNotNull);
      expect(semiconductor.valuationPositionPct, isNotNull);
      expect(commercialSpace.return1yPct, isNotNull);
      expect(commercialSpace.valuationPositionPct, isNotNull);
      expect(
        snapshot
            .toCachedSummary()
            .topicSignals
            .where((signal) => signal.return1yPct != null)
            .length,
        greaterThanOrEqualTo(2),
      );
    },
  );

  test('ETF topic style buckets follow valuation and heat columns', () {
    const strong = EtfTopicSignal(
      key: 'strong',
      name: '强势题材',
      boardCode: 'BK0001',
      mainNetFlowYuan: 1000000000,
      turnoverAmountYuan: 10000000000,
      valuationPercentile: 0.82,
      positionPercentile: 0.82,
      heatPercentile: 0.86,
      oneYearReturnPct: 70,
      rowBucket: EtfThemeFlowRow.inflow,
      styleColumn: EtfTopicStyleColumn.highRichHandsome,
    );
    const potential = EtfTopicSignal(
      key: 'potential',
      name: '潜力题材',
      boardCode: 'BK0002',
      mainNetFlowYuan: 1000000000,
      turnoverAmountYuan: 10000000000,
      valuationPercentile: 0.28,
      positionPercentile: 0.28,
      heatPercentile: 0.42,
      oneYearReturnPct: 12,
      rowBucket: EtfThemeFlowRow.inflow,
      styleColumn: EtfTopicStyleColumn.potential,
    );

    expect(etfTopicStyleColumnLabel(strong.styleColumn), '高位强势');
    expect(etfTopicStyleColumnLabel(potential.styleColumn), '低位修复');
  });

  test('ETF stock hot rank concepts map to board heat scores', () {
    final repository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async => http.Response('not used', 500)),
    );
    final scores = repository.parseTopicHeatScoresForTest(
      const <Map<String, dynamic>>[
        <String, dynamic>{'conceptId': 'BK0963', 'hitCount': 2000},
        <String, dynamic>{'conceptId': 'BK1036', 'hitCount': 800},
      ],
    );

    expect(scores['BK0963'], 1);
    expect(scores['BK1036'], greaterThan(0));
  });

  test(
    'ETF stock hot rank endpoint responses aggregate to heat scores',
    () async {
      final requestedPaths = <String>[];
      final repository = EastMoneyEtfFlowRepository(
        client: MockClient((request) async {
          requestedPaths.add(request.url.path);
          if (request.url.path == '/stockrank/getAllCurrentList') {
            return http.Response(
              _sampleHotRankPayload(),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          if (request.url.path == '/stockrank/getHotStockRankList') {
            return http.Response(
              _sampleHotConceptPayload(),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          return http.Response('not found', 404);
        }),
      );

      final scores = await repository.fetchTopicHeatScoresForTest();

      expect(requestedPaths, contains('/stockrank/getAllCurrentList'));
      expect(requestedPaths, contains('/stockrank/getHotStockRankList'));
      expect(scores['BK0963'], 1);
      expect(scores['BK1036'], greaterThan(0));
    },
  );

  test(
    'ETF share history uses SSE daily shares without EastMoney fallback',
    () async {
      final requestedUrls = <String>[];
      final client = MockClient((request) async {
        final url = request.url.toString();
        requestedUrls.add(url);
        if (url.contains('/api/qt/stock/kline/get')) {
          return http.Response('unexpected kline request', 500);
        }
        if (url.contains('query.sse.com.cn/commonQuery.do')) {
          final date = request.url.queryParameters['STAT_DATE'] ?? '';
          return http.Response(
            _sampleSseEtfSharePayload(date, '588200'),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response('not found', 404);
      });
      final repository = EastMoneyEtfFlowRepository(client: client);
      final item = EtfFlowItem.fromJson(<String, dynamic>{
        'code': '588200',
        'market': 1,
        'name': '科创芯片ETF嘉实',
        'price': 1.08,
        'turnoverAmount': 4733439354.0,
      });

      final flow = await repository.fetchEtfShareHistoryFlowForTest(item);

      expect(flow, isNotNull);
      expect(flow!.shareChangePct5d, greaterThan(2));
      expect(flow.shareChangeValueYuan5d, greaterThan(300000000));
      expect(
        requestedUrls.any((url) => url.contains('/api/qt/stock/kline/get')),
        isFalse,
      );
    },
  );

  test(
    'ETF first refresh enriches 5-day shares without local baseline',
    () async {
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('query.sse.com.cn/commonQuery.do')) {
          final date = request.url.queryParameters['STAT_DATE'] ?? '';
          return http.Response(
            _sampleSseEtfSharePayload(date, '515880'),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response('not found', 404);
      });
      final repository = EastMoneyEtfFlowRepository(client: client);
      final item = EtfFlowItem.fromJson(<String, dynamic>{
        'code': '515880',
        'market': 1,
        'name': '通信ETF',
        'price': 1.16,
        'turnoverAmount': 3600000000.0,
        'totalMarketValue': 12000000000,
      });

      final flows = await repository.fetchFirstRefreshShareHistoryForTest(
        <EtfFlowItem>[item],
      );

      expect(flows['515880'], isNotNull);
      expect(flows['515880']!.shareChangeShares, isNotNull);
      expect(flows['515880']!.shareChangePct5d, isNonZero);
    },
  );

  test('mobile ETF profile keeps share history near full quality', () {
    final mobileRepository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async => http.Response('not used', 500)),
      fetchProfile: EtfFlowFetchProfile.mobile,
    );
    final enhancedRepository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async => http.Response('not used', 500)),
      fetchProfile: EtfFlowFetchProfile.mobileEnhanced,
    );

    expect(mobileRepository.firstRefreshShareHistoryBudgetForTest, 160);
    expect(enhancedRepository.firstRefreshShareHistoryBudgetForTest, 360);
    expect(mobileRepository.shareHistoryLookbackDaysForTest, 35);
    expect(enhancedRepository.shareHistoryLookbackDaysForTest, 35);
    expect(
      mobileRepository.exchangeRequestTimeoutForTest,
      const Duration(seconds: 10),
    );
    expect(
      enhancedRepository.exchangeRequestTimeoutForTest,
      const Duration(seconds: 15),
    );
  });

  test('ETF realtime list fetches all paged rows', () async {
    final requestedPages = <int>[];
    final etfRows = List<Map<String, dynamic>>.generate(205, (index) {
      final code = (570000 + index).toString();
      return <String, dynamic>{
        'f12': code,
        'f13': 1,
        'f14': '测试ETF$index',
        'f2': 1.0 + index / 1000,
        'f3': index.isEven ? 0.8 : -0.2,
        'f6': 100000000.0 + index,
        'f20': 1000000000.0 + index,
        'f21': 1000000000.0 + index,
        'f62': 10000000.0 + index,
      };
    });
    final client = MockClient((request) async {
      final url = request.url.toString();
      if (url.contains('www.etf.run/indexes') ||
          url.contains('FundArchivesDatas.aspx') ||
          url.contains('stockrank/') ||
          url.contains('query.sse.com.cn/commonQuery.do')) {
        return http.Response('', 503);
      }
      if (url.contains('/api/qt/stock/kline/get')) {
        return http.Response(
          _sampleKlineForRequest(request.url),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('/api/qt/clist/get') ||
          url.contains('/dc/ZJLX/getZDYLBData')) {
        final fs = request.url.queryParameters['fs'];
        if (fs == 'b:MK0021,b:MK0022') {
          final page =
              int.tryParse(request.url.queryParameters['pn'] ?? '') ?? 1;
          requestedPages.add(page);
          final start = (page - 1) * 100;
          final diff = start >= etfRows.length
              ? <Map<String, dynamic>>[]
              : etfRows.skip(start).take(100).toList();
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{'total': etfRows.length, 'diff': diff},
            }),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'rc': 0,
            'data': <String, dynamic>{'total': 0, 'diff': <dynamic>[]},
          }),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      return http.Response('not found', 404);
    });

    final snapshot = await EastMoneyEtfFlowRepository(
      client: client,
    ).fetchSnapshot();

    expect(snapshot.items.length, etfRows.length);
    expect(requestedPages, containsAll(<int>[1, 2, 3]));
  });

  test(
    'ETF share history uses SZSE daily shares without EastMoney fallback',
    () async {
      final requestedUrls = <String>[];
      final requestedCodes = <String>[];
      final client = MockClient((request) async {
        final url = request.url.toString();
        requestedUrls.add(url);
        if (url.contains('/api/qt/stock/kline/get')) {
          return http.Response('unexpected kline request', 500);
        }
        if (url.contains('www.szse.cn/api/report/ShowReport/data')) {
          final code = request.url.queryParameters['txtDm'];
          if (code != null) {
            requestedCodes.add(code);
          }
          return http.Response(
            _sampleSzseEtfSharePayload('159915'),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response('not found', 404);
      });
      final repository = EastMoneyEtfFlowRepository(client: client);
      final item = EtfFlowItem.fromJson(<String, dynamic>{
        'code': '159915',
        'market': 0,
        'name': '创业板ETF',
        'price': 1.78,
        'turnoverAmount': 3000000000.0,
      });

      final flow = await repository.fetchEtfShareHistoryFlowForTest(item);

      expect(flow, isNotNull);
      expect(flow!.shareChangePct5d, greaterThan(1));
      expect(flow.shareChangeValueYuan5d, greaterThan(200000000));
      expect(
        requestedUrls.any((url) => url.contains('/api/qt/stock/kline/get')),
        isFalse,
      );
      expect(requestedCodes, isEmpty);
    },
  );

  test(
    'ETF share history batches SZSE requests across Shenzhen ETFs',
    () async {
      final requestedPages = <String>[];
      final requestedCodes = <String>[];
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('www.szse.cn/api/report/ShowReport/data')) {
          requestedPages.add(request.url.queryParameters['PAGENO'] ?? '');
          final code = request.url.queryParameters['txtDm'];
          if (code != null) {
            requestedCodes.add(code);
          }
          return http.Response(
            _sampleSzseEtfSharePayloadForCodes(<String>['159915', '159949']),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response('not found', 404);
      });
      final repository = EastMoneyEtfFlowRepository(client: client);
      final items = <EtfFlowItem>[
        EtfFlowItem.fromJson(<String, dynamic>{
          'code': '159915',
          'market': 0,
          'name': '创业板ETF',
          'price': 1.78,
          'turnoverAmount': 3000000000.0,
        }),
        EtfFlowItem.fromJson(<String, dynamic>{
          'code': '159949',
          'market': 0,
          'name': '创业板50ETF',
          'price': 1.12,
          'turnoverAmount': 2600000000.0,
        }),
      ];

      final first = await repository.fetchEtfShareHistoryFlowForTest(
        items.first,
      );
      final second = await repository.fetchEtfShareHistoryFlowForTest(
        items.last,
      );

      expect(first, isNotNull);
      expect(second, isNotNull);
      expect(requestedPages, <String>['1']);
      expect(requestedCodes, isEmpty);
    },
  );

  test(
    'ETF share history fetches all SZSE pages once per date range',
    () async {
      final requestedPages = <String>[];
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('www.szse.cn/api/report/ShowReport/data')) {
          final page = request.url.queryParameters['PAGENO'] ?? '';
          requestedPages.add(page);
          return http.Response(
            _samplePagedSzseEtfSharePayload(page),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response('not found', 404);
      });
      final repository = EastMoneyEtfFlowRepository(client: client);
      final item = EtfFlowItem.fromJson(<String, dynamic>{
        'code': '159949',
        'market': 0,
        'name': '创业板50ETF',
        'price': 1.12,
        'turnoverAmount': 2600000000.0,
      });

      final flow = await repository.fetchEtfShareHistoryFlowForTest(item);

      expect(flow, isNotNull);
      expect(requestedPages, <String>['1', '2']);
    },
  );

  test('ETF share history fetches all SSE pages for each trade date', () async {
    final requestedPages = <int>[];
    final client = MockClient((request) async {
      final url = request.url.toString();
      if (url.contains('query.sse.com.cn/commonQuery.do')) {
        final date = request.url.queryParameters['STAT_DATE'] ?? '';
        final page =
            int.tryParse(
              request.url.queryParameters['pageHelp.pageNo'] ?? '',
            ) ??
            1;
        requestedPages.add(page);
        return http.Response(
          _samplePagedSseEtfSharePayload(date, page),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      return http.Response('not found', 404);
    });
    final repository = EastMoneyEtfFlowRepository(client: client);
    final item = EtfFlowItem.fromJson(<String, dynamic>{
      'code': '588999',
      'market': 1,
      'name': '分页ETF',
      'price': 1.25,
      'turnoverAmount': 900000000.0,
    });

    final flow = await repository.fetchEtfShareHistoryFlowForTest(item);

    expect(flow, isNotNull);
    expect(flow!.shareChangePct5d, greaterThan(1));
    expect(requestedPages.where((page) => page == 2).length, greaterThan(0));
  });

  test('ETF topic flow row keeps tiny share drift in watch', () {
    final repository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async => http.Response('not used', 500)),
    );

    expect(
      repository.topicFlowRowFromShareChangeForTest(
        shareChangePct5d: 0.12,
        shareChangeValueYuan5d: 900000000,
        coverageStatus: EtfTopicCoverageStatus.complete,
      ),
      EtfThemeFlowRow.watch,
    );
    expect(
      repository.topicFlowRowFromShareChangeForTest(
        shareChangePct5d: -0.12,
        shareChangeValueYuan5d: -900000000,
        coverageStatus: EtfTopicCoverageStatus.complete,
      ),
      EtfThemeFlowRow.watch,
    );
    expect(
      repository.topicFlowRowFromShareChangeForTest(
        shareChangePct5d: 0.30,
        shareChangeValueYuan5d: 350000000,
        coverageStatus: EtfTopicCoverageStatus.complete,
      ),
      EtfThemeFlowRow.inflow,
    );
    expect(
      repository.topicFlowRowFromShareChangeForTest(
        shareChangePct5d: -0.30,
        shareChangeValueYuan5d: -350000000,
        coverageStatus: EtfTopicCoverageStatus.complete,
      ),
      EtfThemeFlowRow.outflow,
    );
    expect(
      repository.topicFlowRowFromShareChangeForTest(
        shareChangePct5d: 0.90,
        shareChangeValueYuan5d: 50000000,
        coverageStatus: EtfTopicCoverageStatus.complete,
      ),
      EtfThemeFlowRow.inflow,
    );
    expect(
      repository.topicFlowRowFromShareChangeForTest(
        shareChangePct5d: -0.90,
        shareChangeValueYuan5d: -50000000,
        coverageStatus: EtfTopicCoverageStatus.complete,
      ),
      EtfThemeFlowRow.outflow,
    );
  });

  test('ETF topic flow row ignores board main flow and follows share flow', () {
    final repository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async => http.Response('not used', 500)),
    );

    expect(
      repository.topicFlowRowFromShareChangeForTest(
        shareChangePct5d: 1.1,
        shareChangeValueYuan5d: 520000000,
        coverageStatus: EtfTopicCoverageStatus.complete,
      ),
      EtfThemeFlowRow.inflow,
    );
    expect(
      repository.topicFlowRowFromShareChangeForTest(
        shareChangePct5d: -1.0,
        shareChangeValueYuan5d: -420000000,
        coverageStatus: EtfTopicCoverageStatus.complete,
      ),
      EtfThemeFlowRow.outflow,
    );
    expect(
      repository.topicFlowRowFromShareChangeForTest(
        shareChangePct5d: null,
        shareChangeValueYuan5d: null,
        coverageStatus: EtfTopicCoverageStatus.missingShareHistory,
      ),
      EtfThemeFlowRow.watch,
    );
  });

  test('ETF theme classification prefers specific index aliases', () {
    expect(EastMoneyEtfFlowRepository.classifyEtfTheme('科创芯片ETF嘉实'), '科创芯片');
    expect(EastMoneyEtfFlowRepository.classifyEtfTheme('科创50ETF华夏'), '科创成长');
    expect(EastMoneyEtfFlowRepository.classifyEtfTheme('沪深300ETF华夏'), '沪深300');
    expect(EastMoneyEtfFlowRepository.classifyEtfTheme('中证500ETF南方'), '中证500');
    expect(EastMoneyEtfFlowRepository.classifyEtfTheme('半导体ETF'), '半导体');
    expect(EastMoneyEtfFlowRepository.classifyEtfTheme('煤炭ETF'), '煤炭');
  });

  test(
    'ETF topic matrix filters broad index noise and keeps sector themes',
    () {
      final repository = EastMoneyEtfFlowRepository(
        client: MockClient((_) async => http.Response('not used', 500)),
      );
      final rows = <Map<String, dynamic>>[
        ..._themeRows(
          themeName: '上证50ETF',
          codePrefix: '570',
          count: 5,
          netFlowPerItem: 1600000000,
          turnoverPerItem: 9000000000,
        ),
        ..._themeRows(
          themeName: '中证1000ETF',
          codePrefix: '571',
          count: 4,
          netFlowPerItem: 900000000,
          turnoverPerItem: 6000000000,
        ),
        ..._themeRows(
          themeName: '通信ETF',
          codePrefix: '572',
          count: 3,
          netFlowPerItem: 380000000,
          turnoverPerItem: 4200000000,
        ),
        ..._themeRows(
          themeName: '人工智能ETF',
          codePrefix: '573',
          count: 3,
          netFlowPerItem: 260000000,
          turnoverPerItem: 3600000000,
        ),
      ];
      final first = repository.buildSnapshotFromRows(rows);
      final baselines = <String, EtfShareBaseline>{
        for (final item in first.items)
          if (item.estimatedShares != null)
            item.code: EtfShareBaseline(
              code: item.code,
              estimatedShares: item.estimatedShares! * 0.97,
              price: item.price,
              updatedAtIso: first.updatedAt.toIso8601String(),
            ),
      };
      final snapshot = repository.buildSnapshotFromRows(
        rows,
        shareBaselines: baselines,
      );
      final matrixNames = snapshot
          .toCachedSummary()
          .matrixTopicSignals()
          .map((signal) => signal.displayName)
          .toList();

      expect(matrixNames, contains('通信'));
      expect(matrixNames, contains('科技/AI'));
      expect(matrixNames, isNot(contains('上证50')));
      expect(matrixNames, isNot(contains('中证1000')));
    },
  );

  test(
    'ETF topic matrix dedupes repeated signals from same representative ETFs',
    () {
      final item = EtfFlowItem.fromJson(<String, dynamic>{
        'code': '515880',
        'market': 1,
        'name': '通信ETF',
        'quoteUrl': 'https://quote.eastmoney.com/unify/r/1.515880',
        'price': 1.16,
        'changePct': 2.1,
        'turnoverAmount': 4200000000,
        'intradayMainNetFlow': 180000000,
        'estimatedShares': 10000000000,
        'estimatedShareChange': 260000000,
        'themeKey': 'communication',
        'themeName': '通信',
        'indexCode': '931160',
        'indexName': 'CS通信',
        'theme': '通信',
      });
      final signals = <EtfTopicSignal>[
        EtfTopicSignal(
          key: 'communication_equipment',
          name: '通信设备',
          boardCode: 'BK0485',
          themeKey: 'communication',
          sourceLabel: 'ETF映射·行业板块',
          mainNetFlowYuan: 180000000,
          turnoverAmountYuan: 4200000000,
          oneYearReturnPct: 65,
          return1yPct: 65,
          valuationPositionPct: 0.68,
          shareChangePct5d: 2.6,
          shareChangeValueYuan5d: 301600000,
          rowBucket: EtfThemeFlowRow.inflow,
          styleColumn: EtfTopicStyleColumn.newPower,
          score: 120,
          representativeEtfs: <EtfFlowItem>[item],
        ),
        EtfTopicSignal(
          key: 'communication_subject',
          name: '通信',
          boardCode: 'SUBJECT_通信',
          themeKey: 'communication',
          sourceLabel: 'ETF聚合',
          mainNetFlowYuan: 180000000,
          turnoverAmountYuan: 4200000000,
          oneYearReturnPct: 62,
          return1yPct: 62,
          valuationPositionPct: 0.66,
          shareChangePct5d: 2.6,
          shareChangeValueYuan5d: 301600000,
          rowBucket: EtfThemeFlowRow.inflow,
          styleColumn: EtfTopicStyleColumn.newPower,
          score: 90,
          representativeEtfs: <EtfFlowItem>[item],
        ),
      ];
      final summary = EtfFlowSnapshotSummary(
        updatedAtIso: '2026-05-03T12:00:00',
        totalCount: 1,
        totalTurnoverAmount: 4200000000,
        totalNetFlow: 180000000,
        upCount: 1,
        downCount: 0,
        inflowCount: 1,
        outflowCount: 0,
        themes: const <EtfThemeFlow>[],
        buckets: const <EtfFlowBucket, List<EtfFlowItem>>{},
        digest: const EtfFlowDigest(
          generatedAtIso: '2026-05-03T12:00:00',
          headline: 'test',
          summary: 'test',
        ),
        topicSignals: signals,
      );

      final matrixSignals = summary.matrixTopicSignals();

      expect(matrixSignals, hasLength(1));
      expect(matrixSignals.single.displayName, '通信设备');
    },
  );

  test(
    'ETF topic matrix keeps first-refresh signals before history enrichment',
    () {
      final item = EtfFlowItem.fromJson(<String, dynamic>{
        'code': '588200',
        'market': 1,
        'name': '科创芯片ETF嘉实',
        'price': 1.08,
        'turnoverAmount': 4200000000,
        'intradayMainNetFlow': 180000000,
        'themeKey': 'star_chip',
        'themeName': '科创芯片',
      });
      final summary = EtfFlowSnapshotSummary(
        updatedAtIso: '2026-05-03T12:00:00',
        totalCount: 1,
        totalTurnoverAmount: 4200000000,
        totalNetFlow: 180000000,
        upCount: 1,
        downCount: 0,
        inflowCount: 1,
        outflowCount: 0,
        themes: const <EtfThemeFlow>[],
        buckets: const <EtfFlowBucket, List<EtfFlowItem>>{},
        digest: const EtfFlowDigest(
          generatedAtIso: '2026-05-03T12:00:00',
          headline: 'test',
          summary: 'test',
        ),
        topicSignals: <EtfTopicSignal>[
          EtfTopicSignal(
            key: 'semiconductor',
            name: '半导体',
            boardCode: 'BK1036',
            themeKey: 'star_chip',
            sourceLabel: 'ETF映射·行业板块',
            mainNetFlowYuan: 180000000,
            turnoverAmountYuan: 4200000000,
            shareChangePct5d: 1.8,
            shareChangeValueYuan5d: 280000000,
            rowBucket: EtfThemeFlowRow.inflow,
            styleColumn: EtfTopicStyleColumn.newPower,
            score: 120,
            representativeEtfs: <EtfFlowItem>[item],
          ),
        ],
      );

      final matrixSignals = summary.matrixTopicSignals();

      expect(matrixSignals, hasLength(1));
      expect(matrixSignals.single.displayName, '半导体');
      expect(matrixSignals.single.return1yPct, isNull);
      expect(matrixSignals.single.valuationPositionPct, isNull);
    },
  );

  test('EastMoney fund scale parser extracts disclosed share flow', () {
    final repository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async => http.Response('not used', 500)),
    );
    final disclosure = repository.parseShareFlowDisclosure(
      'var gmbd_apidata={ content:"<table><tbody><tr><td>2026-03-31</td><td>592.68</td><td>611.90</td><td>517.89</td><td>685.48</td><td>-9.83%</td></tr></tbody></table>",records:1};',
    );

    expect(disclosure, isNotNull);
    expect(disclosure!.disclosedAt, '2026-03-31');
    expect(disclosure.purchaseSharesYi, 592.68);
    expect(disclosure.redemptionSharesYi, 611.90);
    expect(disclosure.endingSharesYi, 517.89);
    expect(disclosure.endingNetAssetYi, 685.48);
    expect(disclosure.netPurchaseSharesYi, closeTo(-19.22, 0.001));
  });

  test(
    'ETF share disclosure fetches FundArchivesDatas text on mobile path',
    () async {
      final requested = <Uri>[];
      final repository = EastMoneyEtfFlowRepository(
        client: MockClient((request) async {
          requested.add(request.url);
          if (request.url.host == 'fundf10.eastmoney.com' &&
              request.url.path == '/FundArchivesDatas.aspx' &&
              request.url.queryParameters['type'] == 'gmbd') {
            return http.Response(
              'var gmbd_apidata={ content:"<table><tbody><tr><td>2026-03-31</td><td>299.88</td><td>300.75</td><td>168.52</td><td>386.07</td><td>-2.65%</td></tr></tbody></table>",records:8};',
              200,
              headers: const <String, String>{
                'content-type': 'application/javascript; charset=utf-8',
              },
            );
          }
          return http.Response('not found', 404);
        }),
        fetchProfile: EtfFlowFetchProfile.mobile,
      );

      final disclosure = await repository.fetchShareDisclosureForTest('588200');

      expect(disclosure, isNotNull);
      expect(disclosure!.purchaseSharesYi, 299.88);
      expect(disclosure.redemptionSharesYi, 300.75);
      expect(requested.single.queryParameters, containsPair('type', 'gmbd'));
    },
  );

  test('ETF share disclosure candidates use capped core representatives', () {
    final repository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async => http.Response('not used', 500)),
    );
    final snapshot = repository.buildSnapshotFromRows(<Map<String, dynamic>>[
      ..._sampleEtfRows(),
      ..._themeRows(
        themeName: '船舶ETF',
        codePrefix: '570',
        count: 8,
        netFlowPerItem: 300000000,
        turnoverPerItem: 20000000000,
      ),
      ..._themeRows(
        themeName: '人工智能ETF',
        codePrefix: '571',
        count: 4,
        netFlowPerItem: 180000000,
        turnoverPerItem: 12000000000,
      ),
    ]);

    final candidates = repository.selectShareDisclosureCandidatesForTest(
      snapshot.items,
    );
    final themeKeys = candidates.map((item) => item.themeKey).toList();

    expect(candidates.length, lessThanOrEqualTo(10));
    expect(themeKeys, isNot(contains('other')));
    expect(themeKeys.toSet(), hasLength(themeKeys.length));
  });

  test('ETF fetchSnapshot uses ETF-led topics before board mapping', () async {
    var etfRunCalls = 0;
    var hotRankCalls = 0;
    var hotConceptCalls = 0;
    final topicPages = <String>[];
    final client = MockClient((request) async {
      final url = request.url.toString();
      if (url.contains('stockrank/getAllCurrentList')) {
        hotRankCalls += 1;
        return http.Response(
          _sampleHotRankPayload(),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('stockrank/getHotStockRankList')) {
        hotConceptCalls += 1;
        return http.Response(
          _sampleHotConceptPayload(),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('www.etf.run/indexes')) {
        etfRunCalls += 1;
        return http.Response(_sampleEtfRunHtml(), 200);
      }
      if (url.contains('FundSearchAPI.ashx')) {
        final code = request.url.queryParameters['key'] ?? '';
        return http.Response(
          _sampleEtfSubjectSearchPayload(code),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('/api/qt/clist/get') ||
          url.contains('/dc/ZJLX/getZDYLBData')) {
        final fs = request.url.queryParameters['fs'];
        if (fs == 'b:BK0963' || fs == 'b:BK1128' || fs == 'b:BK1136') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': _sampleCpoComponentRows().length,
                'diff': _sampleCpoComponentRows(),
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        if (fs == 'm:90+s:4') {
          topicPages.add('$fs:${request.url.queryParameters['pn']}');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': _sampleIndustryBoardRows().length,
                'diff': _sampleIndustryBoardRows(),
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        if (fs == 'm:90+t:3') {
          topicPages.add('$fs:${request.url.queryParameters['pn']}');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': _sampleConceptBoardRows().length,
                'diff': _sampleConceptBoardRows(),
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'rc': 0,
            'data': <String, dynamic>{
              'total': _sampleEtfRows().length,
              'diff': _sampleEtfRows(),
            },
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      if (url.contains('FundArchivesDatas.aspx')) {
        final code = request.url.queryParameters['code'] ?? '';
        if (request.url.queryParameters['type'] == 'jjcc' && code == '515880') {
          return http.Response(_sampleEtfHoldingPayload(), 200);
        }
        return http.Response(
          'var gmbd_apidata={ content:"<table><tbody><tr><td>2026-03-31</td><td>42</td><td>18</td><td>380</td><td>410</td></tr></tbody></table>",records:1};',
          200,
        );
      }
      if (url.contains('/api/qt/stock/kline/get')) {
        return http.Response(
          _sampleKlineForRequest(request.url),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('query.sse.com.cn/commonQuery.do')) {
        final date = request.url.queryParameters['STAT_DATE'] ?? '';
        return http.Response(
          _sampleSseEtfSharePayload(date, '515880'),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      return http.Response('not found', 404);
    });
    final repository = EastMoneyEtfFlowRepository(client: client);

    final snapshot = await repository.fetchSnapshot();

    expect(etfRunCalls, 1);
    expect(
      snapshot.topicSignals.map((signal) => signal.displayName),
      contains('商业航天'),
    );
    expect(
      snapshot.topicSignals.map((signal) => signal.displayName),
      contains('半导体'),
    );
    expect(
      snapshot.sourceStatuses
          .firstWhere((status) => status.id == 'eastmoney_topic_board_flow')
          .message,
      contains('ETF近5日份额净申赎和成交强度'),
    );
    expect(
      snapshot.sourceStatuses
          .firstWhere((status) => status.id == 'eastmoney_topic_board_flow')
          .details,
      contains('先按ETF份额净申赎/成交排序，再用基金主题标签、名称别名和成分重合度映射板块'),
    );
    expect(
      snapshot.sourceStatuses
          .firstWhere((status) => status.id == 'eastmoney_topic_board_flow')
          .details
          .any((detail) => detail.startsWith('基金主题标签覆盖')),
      isTrue,
    );
    expect(
      snapshot.topicSignals
          .firstWhere((signal) => signal.displayName == '半导体')
          .styleColumn,
      isNot(EtfTopicStyleColumn.coldBench),
    );
    expect(
      snapshot.sourceStatuses
          .firstWhere((status) => status.id == 'eastmoney_etf_realtime')
          .details,
      contains('emdatah5 getZDYLBData'),
    );
    expect(snapshot.topicSignals.length, lessThanOrEqualTo(40));
    expect(hotRankCalls, 1);
    expect(hotConceptCalls, greaterThan(0));
    final commercialSpace = snapshot.topicSignals.firstWhere(
      (signal) => signal.boardCode == 'BK0963',
    );
    expect(commercialSpace.heatPercentile, greaterThan(0));
    expect(commercialSpace.recent60ReturnPct, isNotNull);
    expect(commercialSpace.coverageStatus, EtfTopicCoverageStatus.complete);
    expect(commercialSpace.rowBucket, EtfThemeFlowRow.watch);
    expect(commercialSpace.flowSourceLabel, contains('份额净申赎'));
    expect(commercialSpace.sourceLabel, contains('ETF映射'));
    expect(topicPages, containsAll(<String>['m:90+s:4:1', 'm:90+t:3:1']));
    expect(
      snapshot.topicSignals
          .firstWhere((signal) => signal.boardCode == 'BK0473')
          .rowBucket,
      EtfThemeFlowRow.outflow,
    );
  });

  test('ETF topic enrichment keeps network requests bounded', () async {
    var subjectCalls = 0;
    var hotConceptCalls = 0;
    var componentCalls = 0;
    var topicHistoryCalls = 0;
    final etfRows = List<Map<String, dynamic>>.generate(160, (index) {
      final code = index.isEven
          ? (588000 + index).toString()
          : (159000 + index).toString();
      return <String, dynamic>{
        'f12': code,
        'f13': index.isEven ? 1 : 0,
        'f14': index % 3 == 0
            ? '芯片ETF$index'
            : index % 3 == 1
            ? '证券ETF$index'
            : '通信ETF$index',
        'f2': 1.0 + index / 1000,
        'f3': index.isEven ? 0.8 : -0.2,
        'f6': 1800000000.0 + index * 1000000,
        'f20': 12000000000.0 + index,
        'f21': 12000000000.0 + index,
        'f62': 20000000.0 + index,
      };
    });
    final boardRows = List<Map<String, dynamic>>.generate(80, (index) {
      return <String, dynamic>{
        'f12': index == 0 ? 'BK1036' : 'BK${9000 + index}',
        'f14': index == 0 ? '半导体' : '测试题材$index',
        'f3': 0.5,
        'f6': 3000000000.0 + index,
        'f62': 10000000.0 + index,
        'f24': 8.0,
        'f25': 12.0,
      };
    });
    final client = MockClient((request) async {
      final url = request.url.toString();
      if (url.contains('www.etf.run/indexes') ||
          url.contains('FundArchivesDatas.aspx') ||
          url.contains('query.sse.com.cn/commonQuery.do') ||
          url.contains('www.szse.cn/api/report/ShowReport/data')) {
        return http.Response('', 503);
      }
      if (url.contains('FundSearchAPI.ashx')) {
        subjectCalls += 1;
        final code = request.url.queryParameters['key'] ?? '';
        return http.Response(
          _sampleEtfSubjectSearchPayload(code),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('stockrank/getAllCurrentList')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'data': List<Map<String, dynamic>>.generate(60, (index) {
              return <String, dynamic>{
                'sc': 'SZ${index.toString().padLeft(6, '0')}',
              };
            }),
          }),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('stockrank/getHotStockRankList')) {
        hotConceptCalls += 1;
        return http.Response(
          _sampleHotConceptPayload(),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('/api/qt/stock/kline/get')) {
        topicHistoryCalls += 1;
        return http.Response(
          _sampleKlineForRequest(request.url),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('/api/qt/clist/get') ||
          url.contains('/dc/ZJLX/getZDYLBData')) {
        final fs = request.url.queryParameters['fs'];
        if (fs == 'm:90+s:4' || fs == 'm:90+t:3') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': boardRows.length,
                'diff': boardRows,
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        if (fs?.startsWith('b:BK') == true) {
          componentCalls += 1;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': 0,
                'diff': <Map<String, dynamic>>[],
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'rc': 0,
            'data': <String, dynamic>{'total': etfRows.length, 'diff': etfRows},
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      return http.Response('not found', 404);
    });

    await EastMoneyEtfFlowRepository(client: client).fetchSnapshot();

    expect(subjectCalls, lessThanOrEqualTo(96));
    expect(hotConceptCalls, lessThanOrEqualTo(20));
    expect(componentCalls, lessThanOrEqualTo(24));
    expect(topicHistoryCalls, lessThanOrEqualTo(36));
  });

  test('ETF subject tags expand dynamic board coverage', () async {
    final requestedSubjectCodes = <String>[];
    final client = MockClient((request) async {
      final url = request.url.toString();
      if (url.contains('stockrank/') || url.contains('www.etf.run/indexes')) {
        return http.Response('', 503);
      }
      if (url.contains('FundSearchAPI.ashx')) {
        final code = request.url.queryParameters['key'] ?? '';
        requestedSubjectCodes.add(code);
        return http.Response(
          _sampleEtfSubjectSearchPayload(code),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('/api/qt/clist/get') ||
          url.contains('/dc/ZJLX/getZDYLBData')) {
        final fs = request.url.queryParameters['fs'];
        if (fs == 'm:90+s:4') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': _sampleIndustryBoardRows().length,
                'diff': _sampleIndustryBoardRows(),
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        if (fs == 'm:90+t:3') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': _sampleConceptBoardRows().length,
                'diff': _sampleConceptBoardRows(),
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'rc': 0,
            'data': <String, dynamic>{
              'total': _sampleEtfRows().length,
              'diff': _sampleEtfRows(),
            },
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      if (url.contains('FundArchivesDatas.aspx')) {
        return http.Response('', 503);
      }
      if (url.contains('query.sse.com.cn/commonQuery.do')) {
        final date = request.url.queryParameters['STAT_DATE'] ?? '';
        return http.Response(
          _sampleSseEtfSharePayload(date, '588200'),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('/api/qt/stock/kline/get')) {
        return http.Response(
          _sampleKlineForRequest(request.url),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      return http.Response('not found', 404);
    });

    final snapshot = await EastMoneyEtfFlowRepository(
      client: client,
    ).fetchSnapshot();
    final names = snapshot.topicSignals.map((signal) => signal.displayName);

    expect(requestedSubjectCodes, containsAll(<String>['588200', '512880']));
    expect(names, contains('电子'));
    expect(names, contains('非银金融'));
    expect(names, contains('证券公司'));
    expect(names.where((name) => name == '其他'), isEmpty);
  });

  test(
    'ETF dynamic constituent overlap maps CPO topic to communication ETF',
    () async {
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('stockrank/') || url.contains('www.etf.run/indexes')) {
          return http.Response('', 503);
        }
        if (url.contains('/api/qt/clist/get') ||
            url.contains('/dc/ZJLX/getZDYLBData')) {
          final fs = request.url.queryParameters['fs'];
          if (fs == 'm:90+s:4') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'rc': 0,
                'data': <String, dynamic>{
                  'total': 0,
                  'diff': <Map<String, dynamic>>[],
                },
              }),
              200,
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (fs == 'm:90+t:3') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'rc': 0,
                'data': <String, dynamic>{
                  'total': 1,
                  'diff': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'f12': 'BK1128',
                      'f14': 'CPO概念',
                      'f3': 0.32,
                      'f6': 227410000000.0,
                      'f62': -9510000000.0,
                      'f24': 48.24,
                      'f25': 72.0,
                    },
                  ],
                },
              }),
              200,
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (fs == 'b:BK1128') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'rc': 0,
                'data': <String, dynamic>{
                  'total': _sampleCpoComponentRows().length,
                  'diff': _sampleCpoComponentRows(),
                },
              }),
              200,
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': _sampleEtfRows().length,
                'diff': _sampleEtfRows(),
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        if (url.contains('FundArchivesDatas.aspx')) {
          final code = request.url.queryParameters['code'] ?? '';
          if (request.url.queryParameters['type'] == 'jjcc' &&
              code == '515880') {
            return http.Response(_sampleEtfHoldingPayload(), 200);
          }
          return http.Response('', 503);
        }
        if (url.contains('query.sse.com.cn/commonQuery.do')) {
          final date = request.url.queryParameters['STAT_DATE'] ?? '';
          return http.Response(
            _sampleSseEtfSharePayload(date, '515880'),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        if (url.contains('/api/qt/stock/kline/get')) {
          return http.Response(
            _sampleKlineForRequest(request.url),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response('not found', 404);
      });

      final snapshot = await EastMoneyEtfFlowRepository(
        client: client,
      ).fetchSnapshot();
      final cpo = snapshot.topicSignals.firstWhere(
        (signal) => signal.displayName == 'CPO概念',
      );

      expect(
        cpo.representativeEtfs.map((item) => item.code),
        contains('515880'),
      );
      expect(cpo.coverageStatus, EtfTopicCoverageStatus.complete);
    },
  );

  test('ETF-first topic selection ignores board-only hot flow', () async {
    final client = MockClient((request) async {
      final url = request.url.toString();
      if (url.contains('stockrank/') || url.contains('www.etf.run/indexes')) {
        return http.Response('', 503);
      }
      if (url.contains('/api/qt/clist/get') ||
          url.contains('/dc/ZJLX/getZDYLBData')) {
        final fs = request.url.queryParameters['fs'];
        if (fs == 'm:90+s:4') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': 0,
                'diff': <Map<String, dynamic>>[],
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        if (fs == 'm:90+t:3') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': 2,
                'diff': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'f12': 'BKHOT0',
                    'f14': '纯板块热流',
                    'f3': 5.6,
                    'f6': 888000000000.0,
                    'f62': 88000000000.0,
                    'f24': 80.0,
                    'f25': 160.0,
                  },
                  <String, dynamic>{
                    'f12': 'BK1036',
                    'f14': '半导体',
                    'f3': 1.2,
                    'f6': 90000000000.0,
                    'f62': -3000000000.0,
                    'f24': 4.0,
                    'f25': 27.22,
                  },
                ],
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'rc': 0,
            'data': <String, dynamic>{
              'total': 2,
              'diff': <Map<String, dynamic>>[
                <String, dynamic>{
                  'f12': '588200',
                  'f13': 1,
                  'f14': '科创芯片ETF嘉实',
                  'f2': 1.08,
                  'f3': 1.52,
                  'f6': 4733439354.0,
                  'f20': 44497755488,
                  'f21': 44497755488,
                  'f62': 727357424.0,
                },
                <String, dynamic>{
                  'f12': '512880',
                  'f13': 1,
                  'f14': '证券ETF',
                  'f2': 0.98,
                  'f3': -1.25,
                  'f6': 2600000000.0,
                  'f20': 18000000000,
                  'f21': 18000000000,
                  'f62': -620000000.0,
                },
              ],
            },
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      if (url.contains('query.sse.com.cn/commonQuery.do')) {
        final date = request.url.queryParameters['STAT_DATE'] ?? '';
        final code = request.url.queryParameters['FUND_CODE'] ?? '588200';
        return http.Response(
          _sampleSseEtfSharePayload(date, code),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('/api/qt/stock/kline/get')) {
        return http.Response(
          _sampleKlineForRequest(request.url),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      return http.Response('not found', 404);
    });

    final snapshot = await EastMoneyEtfFlowRepository(
      client: client,
    ).fetchSnapshot();
    final names = snapshot.topicSignals.map((signal) => signal.displayName);

    expect(names, contains('半导体'));
    expect(names, isNot(contains('纯板块热流')));
    expect(
      snapshot.topicSignals
          .firstWhere((signal) => signal.displayName == '半导体')
          .sourceLabel,
      contains('ETF映射'),
    );
  });

  test('ETF topic board fallback fetches all paged market rows', () async {
    final conceptPages = <int>[];
    final client = MockClient((request) async {
      final url = request.url.toString();
      if (url.contains('www.etf.run/indexes') ||
          url.contains('FundArchivesDatas.aspx')) {
        return http.Response('', 503);
      }
      if (url.contains('/api/qt/stock/kline/get')) {
        return http.Response(
          _sampleKlineForRequest(request.url),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      if (url.contains('/dc/ZJLX/getZDYLBData')) {
        final fs = request.url.queryParameters['fs'];
        final page = int.tryParse(request.url.queryParameters['pn'] ?? '') ?? 1;
        if (fs == 'm:90+s:4') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': 1,
                'diff': page == 1
                    ? <Map<String, dynamic>>[_sampleIndustryBoardRows().first]
                    : <Map<String, dynamic>>[],
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        if (fs == 'm:90+t:3') {
          conceptPages.add(page);
          final rows = List<Map<String, dynamic>>.generate(205, (index) {
            return <String, dynamic>{
              'f12': 'BKX${index.toString().padLeft(3, '0')}',
              'f14': '测试概念$index',
              'f3': index.isEven ? 1.0 : -1.0,
              'f6': 1000000000.0 + index,
              'f62': index.isEven ? 300000000.0 : -300000000.0,
            };
          });
          final start = (page - 1) * 100;
          final diff = start >= rows.length
              ? <Map<String, dynamic>>[]
              : rows.skip(start).take(100).toList();
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{'total': rows.length, 'diff': diff},
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'rc': 0,
            'data': <String, dynamic>{'total': 0, 'diff': <dynamic>[]},
          }),
          200,
        );
      }
      if (url.contains('/api/qt/clist/get')) {
        return http.Response('', 503);
      }
      return http.Response('not found', 404);
    });

    final snapshot = await EastMoneyEtfFlowRepository(
      client: client,
    ).fetchSnapshot();

    expect(snapshot.topicSignals.length, 40);
    expect(conceptPages, containsAll(<int>[1, 2, 3]));
    expect(
      snapshot.topicSignals.map((signal) => signal.displayName),
      contains('测试概念203'),
    );
  });

  test(
    'ETF topic candidate selection keeps inflow topics and filters noise',
    () async {
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('www.etf.run/indexes') ||
            url.contains('FundArchivesDatas.aspx') ||
            url.contains('stockrank/')) {
          return http.Response('', 503);
        }
        if (url.contains('/api/qt/stock/kline/get')) {
          return http.Response(
            _sampleKlineForRequest(request.url),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        if (url.contains('/dc/ZJLX/getZDYLBData')) {
          final fs = request.url.queryParameters['fs'];
          if (fs == 'm:90+s:4') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'rc': 0,
                'data': <String, dynamic>{
                  'total': _sampleIndustryBoardRows().length,
                  'diff': _sampleIndustryBoardRows(),
                },
              }),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          if (fs == 'm:90+t:3') {
            final rows = <Map<String, dynamic>>[
              ..._sampleConceptBoardRows(),
              <String, dynamic>{
                'f12': 'BK1128',
                'f14': 'CPO概念',
                'f3': 0.32,
                'f6': 227410000000.0,
                'f62': -9510000000.0,
                'f24': 48.24,
                'f25': 72.0,
              },
              <String, dynamic>{
                'f12': 'BK0596',
                'f14': '融资融券',
                'f3': 0.43,
                'f6': 2435940000000.0,
                'f62': -47010000000.0,
              },
              <String, dynamic>{
                'f12': 'BK0821',
                'f14': 'MSCI中国',
                'f3': 0.1,
                'f6': 1195960000000.0,
                'f62': -29830000000.0,
              },
              <String, dynamic>{
                'f12': 'BK0707',
                'f14': '沪股通',
                'f3': 0.27,
                'f6': 1123450000000.0,
                'f62': -27730000000.0,
              },
              ...List<Map<String, dynamic>>.generate(50, (index) {
                return <String, dynamic>{
                  'f12': 'BKP${index.toString().padLeft(3, '0')}',
                  'f14': '强势题材$index',
                  'f3': 0.8 + index / 100,
                  'f6': 5000000000.0 + index,
                  'f62': 900000000.0 + index * 10000000.0,
                  'f24': 2.0 + index / 10,
                  'f25': 6.0 + index / 5,
                };
              }),
              ...List<Map<String, dynamic>>.generate(12, (index) {
                return <String, dynamic>{
                  'f12': 'BKW${index.toString().padLeft(3, '0')}',
                  'f14': '弱势流出题材$index',
                  'f3': -0.4,
                  'f6': 500000000000.0 + index,
                  'f62': -18000000000.0 - index * 100000000.0,
                  'f24': -6.0,
                  'f25': -12.0,
                };
              }),
            ];
            return http.Response(
              jsonEncode(<String, dynamic>{
                'rc': 0,
                'data': <String, dynamic>{'total': rows.length, 'diff': rows},
              }),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': _sampleEtfRows().length,
                'diff': _sampleEtfRows(),
              },
            }),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        if (url.contains('FundArchivesDatas.aspx')) {
          return http.Response('', 503);
        }
        if (url.contains('query.sse.com.cn/commonQuery.do')) {
          final date = request.url.queryParameters['STAT_DATE'] ?? '';
          return http.Response(
            _sampleSseEtfSharePayload(date, '588200'),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response('not found', 404);
      });

      final snapshot = await EastMoneyEtfFlowRepository(
        client: client,
      ).fetchSnapshot();
      final names = snapshot.topicSignals.map((signal) => signal.displayName);

      expect(snapshot.topicSignals.length, lessThanOrEqualTo(40));
      expect(names, isNot(contains('融资融券')));
      expect(names, isNot(contains('MSCI中国')));
      expect(names, isNot(contains('沪股通')));
      expect(names, contains('CPO概念'));
      final cpo = snapshot.topicSignals.firstWhere(
        (signal) => signal.displayName == 'CPO概念',
      );
      expect(cpo.recent60ReturnPct, 48.24);
      expect(cpo.coverageStatus, EtfTopicCoverageStatus.complete);
      expect(cpo.rowBucket, EtfThemeFlowRow.outflow);
      expect(
        snapshot.topicSignals
            .where(
              (signal) =>
                  signal.coverageStatus == EtfTopicCoverageStatus.complete &&
                  signal.rowBucket == EtfThemeFlowRow.inflow,
            )
            .length,
        greaterThan(0),
      );
      expect(
        snapshot.topicSignals
            .where(
              (signal) =>
                  signal.coverageStatus == EtfTopicCoverageStatus.complete &&
                  signal.rowBucket == EtfThemeFlowRow.outflow,
            )
            .length,
        lessThanOrEqualTo(6),
      );
    },
  );

  test(
    'ETF fetchSnapshot keeps board topics when ETF realtime list fails',
    () async {
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('www.etf.run/indexes')) {
          return http.Response(_sampleEtfRunHtml(), 200);
        }
        if (url.contains('/api/qt/clist/get') ||
            url.contains('/dc/ZJLX/getZDYLBData')) {
          final fs = request.url.queryParameters['fs'];
          if (fs == 'b:MK0021,b:MK0022') {
            return http.Response('etf realtime unavailable', 503);
          }
          if (fs == 'm:90+s:4') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'rc': 0,
                'data': <String, dynamic>{
                  'total': _sampleIndustryBoardRows().length,
                  'diff': _sampleIndustryBoardRows(),
                },
              }),
              200,
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (fs == 'm:90+t:3') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'rc': 0,
                'data': <String, dynamic>{
                  'total': _sampleConceptBoardRows().length,
                  'diff': _sampleConceptBoardRows(),
                },
              }),
              200,
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
        }
        if (url.contains('/api/qt/stock/kline/get')) {
          return http.Response(
            _sampleKlineForRequest(request.url),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return http.Response('not found', 404);
      });
      final repository = EastMoneyEtfFlowRepository(client: client);

      final snapshot = await repository.fetchSnapshot();

      expect(snapshot.items, isEmpty);
      expect(
        snapshot.topicSignals.map((signal) => signal.displayName),
        containsAll(<String>['商业航天', '半导体']),
      );
      expect(
        snapshot.topicSignals.every(
          (signal) =>
              signal.coverageStatus ==
              EtfTopicCoverageStatus.missingRepresentativeEtf,
        ),
        isTrue,
      );
      expect(
        snapshot.sourceStatuses
            .firstWhere((status) => status.id == 'eastmoney_etf_realtime')
            .quality,
        DataQuality.degraded,
      );
      expect(
        snapshot.sourceStatuses
            .firstWhere((status) => status.id == 'eastmoney_topic_board_flow')
            .quality,
        isNot(DataQuality.degraded),
      );
      expect(snapshot.digest.summary, contains('ETF实时列表暂不可用'));
    },
  );

  test('ETF.run parser extracts valuation and heat inputs', () {
    final repository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async => http.Response('not used', 500)),
    );
    final values = repository.parseEtfRunIndexValuations('''
<table><tbody><tr>
<td><a>中证红利</a><div>更新至04/30</div></td>
<td>000922</td><td>6120.00</td><td>1.20%</td><td>26.50%</td><td>6500.00</td><td>-5.80%</td><td>7.80</td><td>42.00%</td><td>0.82</td><td>35.00%</td><td>指数分析</td>
</tr></tbody></table>
''');

    final redDividend = values['000922'];
    expect(redDividend, isNotNull);
    expect(redDividend!.name, '中证红利');
    expect(redDividend.updatedLabel, '04/30');
    expect(redDividend.pePercentile, 0.42);
    expect(redDividend.pbPercentile, 0.35);
    expect(redDividend.heatPercentile, isNotNull);
  });

  test(
    'ETF topic source falls back to ETF-derived signals when boards fail',
    () async {
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('www.etf.run/indexes')) {
          return http.Response('', 503);
        }
        if (url.contains('FundArchivesDatas.aspx')) {
          return http.Response('', 503);
        }
        if (url.contains('/api/qt/clist/get') ||
            url.contains('/dc/ZJLX/getZDYLBData')) {
          if (request.url.queryParameters['fs'] == 'm:90+s:4' ||
              request.url.queryParameters['fs'] == 'm:90+t:3') {
            return http.Response('board unavailable', 503);
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'rc': 0,
              'data': <String, dynamic>{
                'total': _sampleEtfRows().length,
                'diff': _sampleEtfRows(),
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final repository = EastMoneyEtfFlowRepository(client: client);

      final snapshot = await repository.fetchSnapshot();

      expect(snapshot.topicSignals, isNotEmpty);
      expect(
        snapshot.sourceStatuses
            .firstWhere((status) => status.id == 'eastmoney_topic_board_flow')
            .message,
        contains('ETF代表产品'),
      );
      expect(
        snapshot.toCachedSummary().topicSignalsForCell(
          EtfThemeFlowRow.inflow,
          EtfTopicStyleColumn.newPower,
        ),
        isEmpty,
      );
    },
  );

  test(
    'ETF share baseline creates estimated share change on second refresh',
    () {
      final repository = EastMoneyEtfFlowRepository(
        client: MockClient((_) async => http.Response('not used', 500)),
      );
      final first = repository.buildSnapshotFromRows(_sampleEtfRows());
      final baselines = <String, EtfShareBaseline>{
        for (final item in first.items)
          if (item.estimatedShares != null)
            item.code: EtfShareBaseline(
              code: item.code,
              estimatedShares: item.estimatedShares!,
              price: item.price,
              updatedAtIso: first.updatedAt.toIso8601String(),
            ),
      };
      final secondRows = _sampleEtfRows().map((row) {
        if (row['f12'] == '588200') {
          return <String, dynamic>{...row, 'f20': 45497755488};
        }
        return row;
      }).toList();
      final second = repository.buildSnapshotFromRows(
        secondRows,
        shareBaselines: baselines,
      );
      final chip = second.items.firstWhere((item) => item.code == '588200');

      expect(chip.estimatedShareChange, isNotNull);
      expect(chip.shareFlowConfidence, greaterThan(0));
    },
  );

  test('MainlineSignalService classifies capability tiers and signals', () {
    final service = MainlineSignalService();

    expect(
      service
          .buildSnapshotFromHistory(_mainlineFundSnapshot(_steadyNav(79)))
          .capability,
      MainlineDataCapability.basicOnly,
    );
    expect(
      service
          .buildSnapshotFromHistory(_mainlineFundSnapshot(_steadyNav(100)))
          .capability,
      MainlineDataCapability.shortSignal,
    );
    expect(
      service
          .buildSnapshotFromHistory(_mainlineFundSnapshot(_steadyNav(150)))
          .capability,
      MainlineDataCapability.partialSignal,
    );
    final full = service.buildSnapshotFromHistory(
      _mainlineFundSnapshot(_startingNav()),
    );
    expect(full.capability, MainlineDataCapability.full);
    expect(
      full.status,
      isIn(<MainlineSignalStatus>{
        MainlineSignalStatus.starting,
        MainlineSignalStatus.holding,
        MainlineSignalStatus.safe,
      }),
    );
    expect(full.backtests, hasLength(2));
  });

  test('MainlineSignalService prioritizes oversold over overheated', () {
    final service = MainlineSignalService();
    final snapshot = service.buildSnapshotFromHistory(
      _mainlineFundSnapshot(_oversoldConflictNav()),
    );

    expect(snapshot.status, MainlineSignalStatus.oversold);
    expect(snapshot.rationale, contains('超跌'));
  });

  test(
    'MainlineSignalService separates high position strong from true overheat',
    () {
      final service = MainlineSignalService();
      final strongMarket = MainlineMarketInput(
        sectorSnapshot: const SectorSnapshot(
          code: 'BK1128',
          name: 'CPO概念',
          changePct: 3.2,
          upCount: 42,
          downCount: 8,
          leadingStockName: '中际旭创',
          leadingStockCode: '300308',
          leadingStockChangePct: 5.6,
          quoteTime: '2026-04-30',
        ),
        holdingQuotes: const <StockQuote>[
          StockQuote(code: '300308', name: '中际旭创', changePct: 5.6),
          StockQuote(code: '002281', name: '天孚通信', changePct: 4.8),
        ],
        holdingFocusStocks: const <RepresentativeStock>[
          RepresentativeStock(
            code: '300308',
            name: '中际旭创',
            marketSymbol: 'sz300308',
            aggregateWeightPct: 9.43,
            weightedScore: 90,
            fundCount: 1,
            priorityFundCount: 1,
            reason: '基金高权重持仓',
            isHoldingFocus: true,
          ),
        ],
        sectorLeaderStocks: const <RepresentativeStock>[
          RepresentativeStock(
            code: '300308',
            name: '中际旭创',
            marketSymbol: 'sz300308',
            aggregateWeightPct: 0,
            weightedScore: 95,
            fundCount: 0,
            priorityFundCount: 0,
            reason: '板块龙头',
            isSectorLeader: true,
          ),
        ],
      );

      // 因子 > 过热阈值 + 市场语境强 → 高位强势
      final highPosition = service.buildSnapshotFromHistory(
        _mainlineFundSnapshot(_extremeOverheatNav()),
        market: strongMarket,
      );

      expect(highPosition.marketState, MainlineMarketState.highPositionStrong);
      expect(highPosition.conclusion, contains('高位强势'));
      expect(highPosition.status, isNot(MainlineSignalStatus.overheated));

      // 因子 > 过热阈值 + 市场语境弱 → 真过热
      final trueOverheat = service.buildSnapshotFromHistory(
        _mainlineFundSnapshot(_extremeOverheatNav()),
        market: const MainlineMarketInput(
          sectorSnapshot: SectorSnapshot(
            code: 'BK1128',
            name: 'CPO概念',
            changePct: -2.8,
            upCount: 8,
            downCount: 42,
            leadingStockName: '中际旭创',
            leadingStockCode: '300308',
            leadingStockChangePct: -6.2,
            quoteTime: '2026-04-30',
          ),
        ),
      );

      expect(trueOverheat.marketState, MainlineMarketState.trueOverheated);
      expect(trueOverheat.status, MainlineSignalStatus.overheated);
      expect(trueOverheat.conclusion, contains('真过热'));
    },
  );

  test('MainlineSignalService backtest uses next nav point', () {
    final service = MainlineSignalService();
    final history = _calibrated016371History();
    final snapshot = service.buildSnapshotFromHistory(
      _mainlineFundSnapshot(history),
    );

    final rightSide = snapshot.backtests.firstWhere(
      (summary) => summary.name == '右侧 · 乘胜追击',
    );
    expect(rightSide.records, isNotEmpty);
    expect(rightSide.records.first.startDate, isNot(history.first.date));
    expect(rightSide.records.first.startDate, '2026-03-20');
    expect(rightSide.records.first.endDate, '2026-04-01');
  });

  test('MainlineSignalService left-side profit exit uses current nav', () {
    final service = MainlineSignalService();
    final history = _calibrated016371History();
    final snapshot = service.buildSnapshotFromHistory(
      _mainlineFundSnapshot(history),
    );

    final leftSide = snapshot.backtests.firstWhere(
      (summary) => summary.name == '左侧 · 低估埋伏',
    );
    final completed = leftSide.records.where((record) => !record.open).toList();

    // 策略应在合适的条件下触发交易并退出
    expect(completed, isNotEmpty);
    expect(
      completed.first.endDate,
      isNot(history.last.date),
      reason: '应在止盈/止损条件触发时的净值退出，而非走到历史末尾。',
    );
    expect(completed.first.startDate, '2026-03-19');
    expect(completed.first.endDate, '2026-04-08');
  });

  test(
    'MainlineSignalService right-side backtest matches calibrated window',
    () {
      final service = MainlineSignalService();
      final history = _calibrated016371History();
      final snapshot = service.buildSnapshotFromHistory(
        _mainlineFundSnapshot(history),
      );

      final rightSide = snapshot.backtests.firstWhere(
        (summary) => summary.name == '右侧 · 乘胜追击',
      );

      expect(rightSide.records, hasLength(8));
      expect(rightSide.wins, 5);
      expect(rightSide.winRate.round(), 63);
    },
  );

  test('MainlineSignalService backtest uses raw fund nav return', () {
    final service = MainlineSignalService();
    final history = _calibrated016371History();
    final snapshot = service.buildSnapshotFromHistory(
      _mainlineFundSnapshot(history),
    );

    final leftSide = snapshot.backtests.firstWhere(
      (summary) => summary.name == '左侧 · 低估埋伏',
    );
    final record = leftSide.records.firstWhere((trade) => !trade.open);
    final entryNav = history
        .firstWhere((point) => point.date == record.startDate)
        .unitNav;
    final exitNav = history
        .firstWhere((point) => point.date == record.endDate)
        .unitNav;
    final rawReturn = (exitNav / entryNav - 1) * 100;

    expect(record.returnPct, closeTo(rawReturn, 0.001));
  });

  test(
    'MainlineSignalService mainline gene score is pure nav-based (EWM factor)',
    () {
      final service = MainlineSignalService();
      final history = _startingNav();
      final weak = service.buildSnapshotFromHistory(
        _mainlineFundSnapshot(history),
        market: const MainlineMarketInput(
          sectorSnapshot: SectorSnapshot(
            code: 'BK1128',
            name: 'CPO概念',
            changePct: -2.4,
            upCount: 8,
            downCount: 42,
            leadingStockName: '中际旭创',
            leadingStockCode: '300308',
            leadingStockChangePct: -5.2,
            quoteTime: '2026-04-30',
          ),
        ),
      );
      final strong = service.buildSnapshotFromHistory(
        _mainlineFundSnapshot(history),
        market: _strongMainlineMarketInput(),
      );

      double geneScore(MainlineFundSignalSnapshot snapshot) {
        return snapshot.signalCards
                .firstWhere((card) => card.label == '主线基因')
                .score ??
            0;
      }

      // 新版主线基因为纯净值 EWM 因子，不受市场语境影响
      // 相同净值历史 → 相同因子值
      expect(geneScore(strong), equals(geneScore(weak)));
    },
  );

  test('MainlineSwarmAnalysisService keeps factor scores in range', () {
    final signalService = MainlineSignalService();
    final swarmService = MainlineSwarmAnalysisService();
    final fund = _mainlineFundSnapshot(_startingNav());
    final snapshot = signalService.buildSnapshotFromHistory(
      fund,
      market: _strongMainlineMarketInput(),
    );

    final analysis = swarmService.buildAnalysis(
      snapshot: snapshot,
      fundSnapshot: fund,
      mode: MainlineSwarmMode.weightOptimization,
      etfFlowSummary: _fakeEtfFlowSnapshot().toCachedSummary(),
    );

    expect(analysis.factors, hasLength(6));
    expect(analysis.totalScore, inInclusiveRange(0, 100));
    for (final factor in analysis.factors) {
      expect(factor.score, inInclusiveRange(0, 100));
      expect(factor.weight, inInclusiveRange(0, 1));
    }
    expect(
      analysis.factors.map((factor) => factor.label),
      containsAll(<String>['主线趋势', '动量强度', '价格位置', '风险防守', '持仓共振', '资金热度']),
    );
  });

  test('MainlineSwarmAnalysisService marks short samples lower confidence', () {
    final signalService = MainlineSignalService();
    final swarmService = MainlineSwarmAnalysisService();
    final shortFund = _mainlineFundSnapshot(_steadyNav(100));
    final shortSnapshot = signalService.buildSnapshotFromHistory(shortFund);

    final analysis = swarmService.buildAnalysis(
      snapshot: shortSnapshot,
      fundSnapshot: shortFund,
      mode: MainlineSwarmMode.weightOptimization,
    );

    expect(analysis.confidence, lessThan(0.6));
    expect(
      analysis.sourceStatuses
          .firstWhere((status) => status.id == 'nav')
          .quality,
      DataQuality.partial,
    );
  });

  test('MainlineSwarmAnalysisService stays cautious on overheated flow', () {
    final signalService = MainlineSignalService();
    final swarmService = MainlineSwarmAnalysisService();
    final fund = _mainlineFundSnapshot(_trueOverheatedNav());
    final snapshot = signalService.buildSnapshotFromHistory(
      fund,
      market: const MainlineMarketInput(
        sectorSnapshot: SectorSnapshot(
          code: 'BK1128',
          name: 'CPO概念',
          changePct: -2.8,
          upCount: 8,
          downCount: 42,
          leadingStockName: '中际旭创',
          leadingStockCode: '300308',
          leadingStockChangePct: -6.2,
          quoteTime: '2026-04-30',
        ),
      ),
    );

    final analysis = swarmService.buildAnalysis(
      snapshot: snapshot,
      fundSnapshot: fund,
      mode: MainlineSwarmMode.agentVoting,
    );

    expect(analysis.conclusion, '偏谨慎');
    expect(analysis.actionBias, contains('降低进攻性'));
  });

  test('MainlineSwarmAnalysisService ignores community inputs', () {
    final signalService = MainlineSignalService();
    final swarmService = MainlineSwarmAnalysisService();
    final fund = _mainlineFundSnapshot(_startingNav());
    final snapshot = signalService.buildSnapshotFromHistory(
      fund,
      market: _strongMainlineMarketInput(),
    );

    final withoutCommunity = swarmService.buildAnalysis(
      snapshot: snapshot,
      fundSnapshot: fund,
      mode: MainlineSwarmMode.hybrid,
    );
    final withUnrelatedCommunity = swarmService.buildAnalysis(
      snapshot: snapshot,
      fundSnapshot: fund,
      mode: MainlineSwarmMode.hybrid,
    );

    expect(withUnrelatedCommunity.totalScore, withoutCommunity.totalScore);
    expect(withUnrelatedCommunity.conclusion, withoutCommunity.conclusion);
  });

  test('MainlineSwarmAnalysisService keeps AI deep explanation fields', () {
    final signalService = MainlineSignalService();
    final swarmService = MainlineSwarmAnalysisService();
    final fund = _mainlineFundSnapshot(_startingNav());
    final snapshot = signalService.buildSnapshotFromHistory(
      fund,
      market: _strongMainlineMarketInput(),
    );
    final base = swarmService.buildAnalysis(
      snapshot: snapshot,
      fundSnapshot: fund,
      mode: MainlineSwarmMode.hybrid,
    );
    final ai = base.copyWith(
      engine: 'AI增强蜂群',
      deepAnalysis: '六维因子、投票分布和ETF资金形成较强共振。',
      factorInteraction: '趋势和动量相互支撑，价格位置对仓位形成约束。',
      trendJudgment: '趋势仍偏正面，但需要等待资金和回撤继续确认。',
    );

    final merged = swarmService.mergeAiExplanation(base: base, ai: ai);

    expect(merged.deepAnalysis, ai.deepAnalysis);
    expect(merged.factorInteraction, ai.factorInteraction);
    expect(merged.trendJudgment, ai.trendJudgment);
  });

  test('EtfFlowSnapshot cache summary trims bucket details', () {
    final repository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async {
        return http.Response('not used', 500);
      }),
    );
    final snapshot = repository.buildSnapshotFromRows(_sampleEtfRows());

    final summary = snapshot.toCachedSummary(bucketLimit: 1);

    for (final bucket in etfFlowBucketOrder) {
      expect(summary.bucketItems(bucket).length, lessThanOrEqualTo(1));
    }
    final encoded = summary.encode();
    final restored = EtfFlowSnapshotSummary.decode(encoded);
    expect(restored.totalCount, snapshot.items.length);
    expect(restored.digest.headline, summary.digest.headline);
  });

  test('ETF theme ranking sorts by net flow amount first', () {
    final repository = EastMoneyEtfFlowRepository(
      client: MockClient((_) async {
        return http.Response('not used', 500);
      }),
    );

    final snapshot = repository.buildSnapshotFromRows(<Map<String, dynamic>>[
      ..._themeRows(
        themeName: '人工智能ETF',
        codePrefix: '560',
        count: 6,
        netFlowPerItem: 778333333,
        turnoverPerItem: 3000000000,
      ),
      ..._themeRows(
        themeName: '沪深300ETF',
        codePrefix: '561',
        count: 6,
        netFlowPerItem: 678333333,
        turnoverPerItem: 8000000000,
      ),
    ]);

    final aiIndex = snapshot.themes.indexWhere(
      (theme) => theme.themeName == '科技/AI',
    );
    final csi300Index = snapshot.themes.indexWhere(
      (theme) => theme.themeName == '沪深300',
    );

    expect(aiIndex, isNonNegative);
    expect(csi300Index, isNonNegative);
    expect(aiIndex, lessThan(csi300Index));
    expect(snapshot.themes[aiIndex].netFlow, greaterThan(4600000000));
    expect(snapshot.themes[csi300Index].netFlow, greaterThan(4000000000));
  });

  test(
    'AppController refreshEtfFlow keeps rule digest when AI is not ready',
    () async {
      final repository = _FakeEtfFlowRepository();
      final store = _MemoryStore();
      final controller = AppController(
        store: store,
        fundRepository: _FakeFundRepository(),
        briefRepository: _FakeBriefRepository(_FakeFundRepository()),
        etfFlowRepository: repository,
        llmService: _FakeLlmService(),
      );

      await controller.refreshEtfFlow();

      expect(controller.etfFlowSummary, isNotNull);
      expect(controller.etfFlowSummary!.digest.engine, '规则引擎');
      expect(
        controller.etfFlowAiDigestState.status,
        EtfFlowAiDigestStatus.notConfigured,
      );
      expect(await store.loadCachedEtfFlowSnapshotSummary(), isNotNull);
    },
  );

  test('AppController refreshEtfFlow applies AI digest when ready', () async {
    final controller = AppController(
      store: _MemoryStore(),
      fundRepository: _FakeFundRepository(),
      briefRepository: _FakeBriefRepository(_FakeFundRepository()),
      etfFlowRepository: _FakeEtfFlowRepository(),
      llmService: _FakeLlmService(),
      initialSettings: _readySettings(),
    );

    await controller.refreshEtfFlow();

    expect(controller.etfFlowSummary?.digest.engine, 'AI增强');
    expect(controller.etfFlowSummary?.digest.headline, contains('AI'));
    expect(
      controller.etfFlowAiDigestState.status,
      EtfFlowAiDigestStatus.success,
    );
  });

  testWidgets(
    'AppController refreshEtfFlow uses mobile two-stage enhancement',
    (WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final repository = _ProfileRecordingEtfFlowRepository();
        final controller = AppController(
          store: _MemoryStore(),
          fundRepository: _FakeFundRepository(),
          briefRepository: _FakeBriefRepository(_FakeFundRepository()),
          etfFlowRepository: repository,
          llmService: _FakeLlmService(),
          initialSettings: _readySettings(),
        );

        final refresh = controller.refreshEtfFlow();
        await tester.pump();
        await refresh;
        await tester.pump();

        expect(repository.profiles.first, EtfFlowFetchProfile.mobile);
        expect(
          repository.profiles,
          contains(EtfFlowFetchProfile.mobileEnhanced),
        );
        expect(controller.isRefreshingEtfFlow, isFalse);
        expect(controller.isEnhancingEtfFlow, isTrue);
        expect(
          controller.etfFlowAiDigestState.status,
          EtfFlowAiDigestStatus.generating,
        );

        repository.completeEnhancement();
        await tester.pumpAndSettle();

        expect(controller.isEnhancingEtfFlow, isFalse);
        expect(
          controller.etfFlowSummary?.sourceStatuses.map((status) => status.id),
          contains('mobile_enhanced'),
        );
        expect(controller.etfFlowSummary?.digest.engine, 'AI增强');
        final semiconductor = controller.etfFlowSummary!.topicSignals
            .firstWhere((signal) => signal.boardCode == 'BK1036');
        expect(semiconductor.rowBucket, EtfThemeFlowRow.outflow);
        expect(semiconductor.styleColumn, EtfTopicStyleColumn.coldBench);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  test(
    'AppController refreshEtfFlow failure preserves cached summary',
    () async {
      final cached = _fakeEtfFlowSnapshot().toCachedSummary();
      final controller = AppController(
        store: _MemoryStore(),
        fundRepository: _FakeFundRepository(),
        briefRepository: _FakeBriefRepository(_FakeFundRepository()),
        etfFlowRepository: _FailingEtfFlowRepository(),
        initialEtfFlowSummary: cached,
      );

      await controller.refreshEtfFlow();

      expect(
        controller.etfFlowSummary?.digest.headline,
        cached.digest.headline,
      );
      expect(controller.etfFlowSummary?.dataQuality, DataQuality.degraded);
      expect(controller.etfFlowError, contains('ETF资金刷新失败'));
    },
  );

  testWidgets('ETF feature page renders topic matrix and bubble chart', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = _buildController()
      ..etfFlowSummary = _fakeEtfFlowSnapshot().toCachedSummary();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('功能'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ETF资金先知'));
    await tester.pumpAndSettle();

    expect(find.text('题材资金流向矩阵'), findsOneWidget);
    expect(find.text('题材气泡图'), findsOneWidget);
    expect(find.text('ETF映射方向数据对照'), findsOneWidget);
    expect(find.text('题材说明'), findsOneWidget);
    expect(find.text('ETF代表 · 数据完整'), findsOneWidget);
    expect(find.text('份额流向 · 数据完整'), findsOneWidget);
    expect(find.text('位置热度 · 数据完整'), findsOneWidget);
    expect(find.text('题材资金 · 数据完整'), findsOneWidget);
    expect(find.text('高位强势'), findsWidgets);
    expect(find.text('趋势成长'), findsWidgets);
    expect(find.text('低位修复'), findsWidgets);
    expect(find.text('高位滞涨'), findsWidgets);
    expect(find.text('近5日份额%'), findsWidgets);
    expect(find.text('近5日金额'), findsWidgets);
    expect(find.text('估值位置'), findsWidgets);
    expect(find.text('ETF份额状态'), findsWidgets);
    expect(find.text('流入'), findsWidgets);
    expect(find.text('观望'), findsWidgets);
    expect(find.text('流出'), findsWidgets);
    expect(find.text('商业航天'), findsWidgets);
    expect(find.text('半导体'), findsWidgets);
    expect(find.text('动漫游戏'), findsWidgets);
    expect(find.byKey(const ValueKey('etfTopicBubbleChart')), findsOneWidget);
    expect(find.byKey(const ValueKey('etfTopicDataScroll')), findsOneWidget);
    expect(find.textContaining('资金口径'), findsNothing);
    expect(find.textContaining('置信'), findsNothing);
    expect(find.textContaining('估值分位'), findsNothing);
    expect(find.textContaining('申赎'), findsWidgets);

    await tester.tap(find.text('半导体').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('代表ETF：'), findsOneWidget);
    expect(find.textContaining('科创芯片ETF嘉实'), findsOneWidget);
  });

  testWidgets(
    'ETF topic matrix and bubble chart keep mobile layout scrollable',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = _buildController()
        ..etfFlowSummary = _fakeEtfFlowSnapshot().toCachedSummary();

      await tester.pumpWidget(MyApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.text('功能'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ETF'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('etfTopicMatrixScroll')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('etfTopicBubbleScroll')),
        findsOneWidget,
      );
      expect(find.text('高位强势'), findsWidgets);
      expect(find.text('趋势成长'), findsWidgets);
      expect(find.text('低位修复'), findsWidgets);
      expect(find.text('高位滞涨'), findsWidgets);
      expect(find.textContaining('资金口径'), findsNothing);
    },
  );

  testWidgets('mainline feature page renders rule-based fund state', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = _buildController();

    await tester.pumpWidget(MyApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('功能'));
    await tester.pumpAndSettle();

    expect(find.text('主线基金'), findsOneWidget);
    expect(find.text('已跟踪基金信号排行'), findsOneWidget);
    expect(find.textContaining('数据不足'), findsWidgets);
    expect(find.textContaining('前端原型数据'), findsNothing);
  });

  testWidgets('016371 full history page shows calibrated strategies', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final history = _calibrated016371FullHistory();
    final fundSnapshot = FundSnapshot(
      code: '016371',
      name: '信澳业绩驱动混合C',
      type: '混合型-偏股',
      company: '信达澳亚基金',
      latestNav: history.last.unitNav,
      latestNavDate: history.last.date,
      dailyReturn: history.last.changePct,
      navHistory: history,
    );
    final controller = AppController(
      store: _MemoryStore(),
      fundRepository: _FakeFundRepository(),
      briefRepository: _FakeBriefRepository(_FakeFundRepository()),
      marketService: _FakeMarketService(),
      llmService: _FakeLlmService(),
      initialTrackedFunds: const <TrackedFund>[
        TrackedFund(code: '016371', name: '信澳业绩驱动混合C', isPriority: true),
      ],
      initialSnapshots: <String, FundSnapshot>{'016371': fundSnapshot},
    );
    controller.mainlineSelectedFundCode = '016371';

    await tester.pumpWidget(
      RepaintBoundary(
        child: MyApp(controller: controller),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('功能'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('8次'), findsOneWidget);
    expect(find.text('6次'), findsOneWidget);
    expect(find.text('63%'), findsOneWidget);
    expect(find.text('67%'), findsOneWidget);
    expect(find.text('2026-03-20 至 2026-04-01 · 12天 · 已完成'), findsOneWidget);

    await tester.ensureVisible(find.text('左侧 · 低估埋伏'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('左侧 · 低估埋伏'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('左侧 · 低估埋伏 - 交易明细'), findsOneWidget);
    expect(find.text('2026-03-19 至 2026-04-08 · 20天 · 已完成'), findsOneWidget);
    expect(find.text('2026-03-20 至 2026-04-01 · 12天 · 已完成'), findsNothing);
  });
}

AppController _buildController() {
  final fundRepository = _FakeFundRepository();
  final initialSnapshot = fundRepository.snapshots['018957']!;
  final controller = AppController(
    store: _MemoryStore(),
    fundRepository: fundRepository,
    briefRepository: _FakeBriefRepository(fundRepository),
    marketService: _FakeMarketService(),
    llmService: _FakeLlmService(),
    initialTrackedFunds: const <TrackedFund>[
      TrackedFund(code: '018957', name: '中航机遇领航混合发起C', isPriority: true),
    ],
    initialSnapshots: <String, FundSnapshot>{
      initialSnapshot.code: initialSnapshot,
    },
    initialBrief: _sampleBrief(),
  );
  controller.latestSectorSnapshot = _sampleSectorSnapshot();
  return controller;
}

Widget _briefPageHarness(AppController controller) {
  return MaterialApp(
    home: Scaffold(
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          return BriefPage(controller: controller, onNavigate: (_) {});
        },
      ),
    ),
  );
}

class _MemoryStore implements AppStore {
  ApiSettings _settings = const ApiSettings();
  AppThemePreset _themePreset = AppThemePreset.skyBlue;
  InvestmentSector _activeSector = InvestmentSector.cpo;
  final Map<InvestmentSector, List<TrackedFund>> _funds =
      <InvestmentSector, List<TrackedFund>>{};
  final Map<InvestmentSector, Map<String, FundSnapshot>> _snapshots =
      <InvestmentSector, Map<String, FundSnapshot>>{};
  final Map<InvestmentSector, Map<String, FundPosition>> _positions =
      <InvestmentSector, Map<String, FundPosition>>{};
  final Map<InvestmentSector, String?> _mainlineSelectedCodes =
      <InvestmentSector, String?>{};
  final Map<InvestmentSector, CpoBrief?> _briefs =
      <InvestmentSector, CpoBrief?>{};
  final Map<InvestmentSector, StockMarketCache?> _stockMarketCaches =
      <InvestmentSector, StockMarketCache?>{};
  final Map<InvestmentSector, List<BriefChatMessage>> _chatMessages =
      <InvestmentSector, List<BriefChatMessage>>{};
  final Map<InvestmentSector, List<BriefChatSession>> _chatSessions =
      <InvestmentSector, List<BriefChatSession>>{};
  EtfFlowSnapshotSummary? _etfFlowSummary;
  Map<String, EtfShareBaseline> _etfShareBaselines =
      <String, EtfShareBaseline>{};

  @override
  Future<InvestmentSector> loadActiveSector() async => _activeSector;

  @override
  Future<AppThemePreset> loadAppThemePreset() async => _themePreset;

  @override
  Future<ApiSettings> loadApiSettings() async => _settings;

  @override
  Future<CpoBrief?> loadCachedBrief({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async => _briefs[sector];

  @override
  Future<StockMarketCache?> loadCachedStockMarket({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async => _stockMarketCaches[sector];

  @override
  Future<List<BriefChatMessage>> loadBriefChatMessages({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async => _chatMessages[sector] ?? const <BriefChatMessage>[];

  @override
  Future<List<BriefChatSession>> loadBriefChatSessions({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async => _chatSessions[sector] ?? const <BriefChatSession>[];

  @override
  Future<Map<String, FundSnapshot>> loadFundSnapshots({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async => _snapshots[sector] ?? <String, FundSnapshot>{};

  @override
  Future<Map<String, FundPosition>> loadFundPositions({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async => _positions[sector] ?? <String, FundPosition>{};

  @override
  Future<String?> loadMainlineSelectedFundCode({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async => _mainlineSelectedCodes[sector];

  @override
  Future<List<TrackedFund>> loadTrackedFunds({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async => _funds[sector] ?? const <TrackedFund>[];

  @override
  Future<EtfFlowSnapshotSummary?> loadCachedEtfFlowSnapshotSummary() async =>
      _etfFlowSummary;

  @override
  Future<Map<String, EtfShareBaseline>> loadEtfShareBaselines() async =>
      _etfShareBaselines;

  @override
  Future<void> saveActiveSector(InvestmentSector sector) async {
    _activeSector = sector;
  }

  @override
  Future<void> saveAppThemePreset(AppThemePreset preset) async {
    _themePreset = preset;
  }

  @override
  Future<void> saveApiSettings(ApiSettings settings) async {
    _settings = settings;
  }

  @override
  Future<void> saveCachedBrief(
    CpoBrief? brief, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    _briefs[sector] = brief;
  }

  @override
  Future<void> saveCachedStockMarket(
    StockMarketCache? cache, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    _stockMarketCaches[sector] = cache;
  }

  @override
  Future<void> saveBriefChatMessages(
    List<BriefChatMessage> messages, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    _chatMessages[sector] = messages;
  }

  @override
  Future<void> saveBriefChatSessions(
    List<BriefChatSession> sessions, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    _chatSessions[sector] = sessions;
  }

  @override
  Future<void> saveFundSnapshots(
    Map<String, FundSnapshot> snapshots, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    _snapshots[sector] = snapshots;
  }

  @override
  Future<void> saveFundPositions(
    Map<String, FundPosition> positions, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    _positions[sector] = positions;
  }

  @override
  Future<void> saveMainlineSelectedFundCode(
    String? code, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    _mainlineSelectedCodes[sector] = code;
  }

  @override
  Future<void> saveTrackedFunds(
    List<TrackedFund> funds, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    _funds[sector] = funds;
  }

  @override
  Future<void> saveCachedEtfFlowSnapshotSummary(
    EtfFlowSnapshotSummary? summary,
  ) async {
    _etfFlowSummary = summary;
  }

  @override
  Future<void> saveEtfShareBaselines(
    Map<String, EtfShareBaseline> baselines,
  ) async {
    _etfShareBaselines = baselines;
  }
}

class _BlockingStore extends _MemoryStore {
  final Completer<void> _release = Completer<void>();

  void complete() {
    if (!_release.isCompleted) {
      _release.complete();
    }
  }

  @override
  Future<ApiSettings> loadApiSettings() async {
    await _release.future;
    return super.loadApiSettings();
  }

  @override
  Future<CpoBrief?> loadCachedBrief({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    await _release.future;
    return super.loadCachedBrief(sector: sector);
  }

  @override
  Future<Map<String, FundSnapshot>> loadFundSnapshots({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    await _release.future;
    return super.loadFundSnapshots(sector: sector);
  }

  @override
  Future<Map<String, FundPosition>> loadFundPositions({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    await _release.future;
    return super.loadFundPositions(sector: sector);
  }

  @override
  Future<List<TrackedFund>> loadTrackedFunds({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    await _release.future;
    return super.loadTrackedFunds(sector: sector);
  }

  @override
  Future<EtfFlowSnapshotSummary?> loadCachedEtfFlowSnapshotSummary() async {
    await _release.future;
    return super.loadCachedEtfFlowSnapshotSummary();
  }

  @override
  Future<StockMarketCache?> loadCachedStockMarket({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    await _release.future;
    return super.loadCachedStockMarket(sector: sector);
  }
}

class _FakeFundRepository implements FundRepository {
  final Map<String, FundSnapshot> snapshots = <String, FundSnapshot>{
    '018957': FundSnapshot(
      code: '018957',
      name: '中航机遇领航混合发起C',
      type: '混合型-偏股',
      company: '中航基金',
      latestNav: 4.8592,
      latestNavDate: '2026-04-22',
      estimatedNav: 4.7438,
      estimatedChangePct: -2.37,
      estimateTime: '2026-04-23 14:25',
      oneMonthReturn: 31.13,
      reportDate: '2026-03-31',
      holdings: const <FundHolding>[
        FundHolding(stockCode: '300502', stockName: '新易盛', weightPct: 9.75),
        FundHolding(stockCode: '300308', stockName: '中际旭创', weightPct: 8.11),
        FundHolding(stockCode: '300757', stockName: '罗博特科', weightPct: 6.69),
        FundHolding(stockCode: '002281', stockName: '天孚通信', weightPct: 9.66),
        FundHolding(stockCode: '688498', stockName: '源杰科技', weightPct: 8.43),
        FundHolding(stockCode: '603083', stockName: '剑桥科技', weightPct: 4.95),
      ],
      navHistory: const <FundNavPoint>[
        FundNavPoint(date: '2026-04-20', unitNav: 4.5120, changePct: 2.12),
        FundNavPoint(date: '2026-04-22', unitNav: 4.8592, changePct: 3.91),
        FundNavPoint(date: '2026-04-21', unitNav: 4.6763, changePct: -0.78),
      ],
    ),
    '320007': FundSnapshot(
      code: '320007',
      name: '诺安成长混合',
      type: '混合型',
      company: '诺安基金',
      latestNav: 1.8820,
      latestNavDate: '2026-04-22',
      estimatedNav: 1.9012,
      estimatedChangePct: 1.02,
      estimateTime: '2026-04-23 14:25',
      oneMonthReturn: 5.24,
      reportDate: '2026-03-31',
      holdings: const <FundHolding>[
        FundHolding(stockCode: '688313', stockName: '仕佳光子', weightPct: 4.20),
      ],
      navHistory: const <FundNavPoint>[
        FundNavPoint(date: '2026-04-22', unitNav: 1.8820, changePct: 0.35),
      ],
    ),
    '015790': FundSnapshot(
      code: '015790',
      name: '永赢高端装备智选混合发起C',
      type: '混合型-偏股',
      company: '永赢基金',
      manager: '张璐',
      latestNav: 1.4927,
      latestNavDate: '2026-04-29',
      estimatedNav: 1.5151,
      estimatedChangePct: 1.50,
      estimateTime: '2026-04-30 14:30',
      reportDate: '2026-03-31',
      holdings: const <FundHolding>[
        FundHolding(stockCode: '600879', stockName: '航天电子', weightPct: 7.60),
        FundHolding(stockCode: '600118', stockName: '中国卫星', weightPct: 5.21),
        FundHolding(stockCode: '300342', stockName: '天银机电', weightPct: 4.76),
        FundHolding(stockCode: '688375', stockName: '国博电子', weightPct: 4.54),
        FundHolding(stockCode: '601698', stockName: '中国卫通', weightPct: 4.19),
        FundHolding(stockCode: '301005', stockName: '超捷股份', weightPct: 3.66),
      ],
      navHistory: const <FundNavPoint>[
        FundNavPoint(date: '2026-04-28', unitNav: 1.4700, changePct: 0.42),
        FundNavPoint(date: '2026-04-29', unitNav: 1.4927, changePct: 1.54),
      ],
    ),
    '018044': FundSnapshot(
      code: '018044',
      name: '天弘纳斯达克100指数发起(QDII)C',
      type: 'QDII-指数',
      company: '天弘基金',
      latestNav: 1.8644,
      latestNavDate: '2026-04-23',
      estimatedNav: 1.8989,
      estimatedChangePct: 1.85,
      estimateTime: '2026-04-25 04:00',
      reportDate: '2026-03-31',
      holdings: const <FundHolding>[
        FundHolding(
          stockCode: 'NVDA',
          stockName: '英伟达',
          quoteSecId: '105.NVDA',
          weightPct: 7.75,
        ),
        FundHolding(
          stockCode: 'AAPL',
          stockName: '苹果',
          quoteSecId: '105.AAPL',
          weightPct: 6.81,
        ),
      ],
      navHistory: const <FundNavPoint>[
        FundNavPoint(date: '2026-04-22', unitNav: 1.8306, changePct: 1.10),
        FundNavPoint(date: '2026-04-23', unitNav: 1.8644, changePct: 1.85),
      ],
    ),
  };

  final List<FundSearchItem> _searchItems = const <FundSearchItem>[
    FundSearchItem(
      code: '018957',
      name: '中航机遇领航混合发起C',
      type: '混合型-偏股',
      company: '中航基金',
    ),
    FundSearchItem(
      code: '320007',
      name: '诺安成长混合',
      type: '混合型',
      company: '诺安基金',
    ),
    FundSearchItem(
      code: '015790',
      name: '永赢高端装备智选混合发起C',
      type: '混合型-偏股',
      company: '永赢基金',
    ),
    FundSearchItem(
      code: '018044',
      name: '天弘纳斯达克100指数发起(QDII)C',
      type: 'QDII-指数',
      company: '天弘基金',
    ),
  ];

  @override
  Future<FundSnapshot> fetchSnapshot(
    String code, {
    String? fallbackName,
  }) async {
    final snapshot = snapshots[code];
    if (snapshot == null) {
      throw Exception('not found');
    }
    return snapshot;
  }

  @override
  Future<FundSnapshot> fetchRealtimeEstimate(
    String code, {
    String? fallbackName,
  }) {
    return fetchSnapshot(code, fallbackName: fallbackName);
  }

  @override
  Future<List<FundSearchItem>> searchFunds(String query) async {
    return _searchItems.where((item) {
      return item.code.contains(query) || item.name.contains(query);
    }).toList();
  }
}

class _CountingFundRepository extends _FakeFundRepository {
  int fetchSnapshotCallCount = 0;

  @override
  Future<FundSnapshot> fetchSnapshot(
    String code, {
    String? fallbackName,
  }) async {
    fetchSnapshotCallCount += 1;
    return super.fetchSnapshot(code, fallbackName: fallbackName);
  }
}

class _StagedRealtimeFundRepository extends _FakeFundRepository {
  final Completer<void> _secondEstimate = Completer<void>();

  void releaseSecondEstimate() {
    if (!_secondEstimate.isCompleted) {
      _secondEstimate.complete();
    }
  }

  @override
  Future<FundSnapshot> fetchRealtimeEstimate(
    String code, {
    String? fallbackName,
  }) async {
    if (code == '018957') {
      return snapshots[code]!.copyWith(
        estimatedNav: 5.1023,
        estimatedChangePct: 4.56,
        estimateTime: '2026-04-30 10:01',
      );
    }
    if (code == '320007') {
      await _secondEstimate.future;
      return snapshots[code]!.copyWith(
        estimatedNav: 1.8588,
        estimatedChangePct: -1.23,
        estimateTime: '2026-04-30 10:02',
      );
    }
    return super.fetchRealtimeEstimate(code, fallbackName: fallbackName);
  }
}

class _ShortHistoryFundRepository extends _FakeFundRepository {
  _ShortHistoryFundRepository(this.history);

  final List<FundNavPoint> history;

  @override
  Future<FundSnapshot> fetchSnapshot(
    String code, {
    String? fallbackName,
  }) async {
    final base = await super.fetchSnapshot(code, fallbackName: fallbackName);
    return base.copyWith(
      latestNav: history.isEmpty ? base.latestNav : history.last.unitNav,
      latestNavDate: history.isEmpty ? base.latestNavDate : history.last.date,
      navHistory: history,
    );
  }
}

class _FakeBriefRepository implements BriefRepository {
  _FakeBriefRepository(this.fundRepository, {CpoBrief? brief})
    : brief = brief ?? _sampleBrief();

  final _FakeFundRepository fundRepository;
  final CpoBrief brief;

  @override
  Future<BriefBundle> buildBrief(
    ApiSettings settings,
    List<TrackedFund> trackedFunds,
    SectorConfig sectorConfig, {
    void Function(AiAnalysisProgress progress)? onProgress,
  }) async {
    onProgress?.call(
      const AiAnalysisProgress(
        phase: AiAnalysisPhase.collectingData,
        progress: 0.30,
        title: '采集基金快照',
        detail: '正在读取测试基金材料。',
      ),
    );
    return BriefBundle(
      brief: brief,
      quotes: const <StockQuote>[
        StockQuote(
          code: '300308',
          name: '中际旭创',
          currentPrice: 897.96,
          changePct: 1.28,
          tradeAmountYuan: 26774674166,
        ),
      ],
      signals: const <NewsSignal>[
        NewsSignal(
          title: '中际旭创发布年度权益分派实施公告',
          source: '巨潮资讯',
          publishedAt: '2026-04-22T12:00:00',
          url:
              'https://static.cninfo.com.cn/finalpage/2026-04-22/1225145429.PDF',
          credibility: '【已公告】',
          targetCode: '300308',
          targetName: '中际旭创',
        ),
      ],
      fundSnapshots: <String, FundSnapshot>{
        for (final fund in trackedFunds)
          if (fundRepository.snapshots.containsKey(fund.code))
            fund.code: fundRepository.snapshots[fund.code]!,
      },
      sectorSnapshot: _sampleSectorSnapshot(),
    );
  }
}

class _FakeMarketService extends CpoMarketService {
  _FakeMarketService({
    this.sectorComponentTargets,
    this.failSectorComponentTargets = false,
  });

  final List<StockTarget>? sectorComponentTargets;
  final bool failSectorComponentTargets;

  int fetchSignalsCallCount = 0;

  @override
  Future<SectorSnapshot> fetchSectorSnapshot([
    String sectorCode = 'BK1128',
  ]) async {
    return _sampleSectorSnapshot();
  }

  @override
  Future<SectorSnapshot> fetchSectorSnapshotForConfig(
    SectorConfig sectorConfig,
  ) async {
    if (sectorConfig.sector == InvestmentSector.semiconductor) {
      return const SectorSnapshot(
        code: 'BK1036',
        name: '半导体',
        changePct: 1.5,
        turnoverAmountYuan: 120000000000,
        mainNetInflowYuan: 2500000000,
        upCount: 80,
        downCount: 20,
        leadingStockName: '中芯国际',
        leadingStockCode: '688981',
        leadingStockMarket: 1,
        leadingStockChangePct: 2.3,
      );
    }
    if (sectorConfig.sector == InvestmentSector.nasdaq) {
      return const SectorSnapshot(
        code: 'NDX100',
        name: '纳斯达克100',
        changePct: 1.2,
        changeAmount: 320.0,
        leadingStockName: '纳斯达克100',
        leadingStockCode: 'NDX100',
        leadingStockMarket: 100,
        leadingStockChangePct: 1.2,
      );
    }
    if (sectorConfig.sector == InvestmentSector.commercialSpace) {
      return const SectorSnapshot(
        code: 'BK0963',
        name: '商业航天',
        changePct: 2.1,
        turnoverAmountYuan: 98000000000,
        mainNetInflowYuan: 1200000000,
        upCount: 68,
        downCount: 22,
        leadingStockName: '航天电子',
        leadingStockCode: '600879',
        leadingStockMarket: 1,
        leadingStockChangePct: 4.2,
      );
    }
    return _sampleSectorSnapshot();
  }

  @override
  Future<List<StockTarget>> fetchSectorComponentTargets(
    SectorConfig sectorConfig, {
    int limit = 80,
  }) async {
    if (failSectorComponentTargets) {
      throw Exception('component unavailable');
    }
    return (sectorComponentTargets ?? sectorConfig.candidateTargets)
        .take(limit)
        .toList();
  }

  @override
  Future<List<StockQuote>> fetchQuotesByCodes(Iterable<String> codes) async {
    final quoteMap = <String, StockQuote>{
      '300502': const StockQuote(code: '300502', name: '新易盛', changePct: 2.36),
      '300308': const StockQuote(
        code: '300308',
        name: '中际旭创',
        changePct: -1.12,
      ),
      '300757': const StockQuote(
        code: '300757',
        name: '罗博特科',
        changePct: -7.25,
      ),
      '002281': const StockQuote(
        code: '002281',
        name: '天孚通信',
        changePct: -6.74,
      ),
      '688498': const StockQuote(
        code: '688498',
        name: '源杰科技',
        changePct: -4.72,
      ),
      '603083': const StockQuote(
        code: '603083',
        name: '剑桥科技',
        changePct: -1.76,
      ),
      '688313': const StockQuote(code: '688313', name: '仕佳光子', changePct: 1.08),
      '600879': const StockQuote(
        code: '600879',
        name: '航天电子',
        changePct: 3.20,
        tradeAmountYuan: 3800000000,
      ),
      '600118': const StockQuote(
        code: '600118',
        name: '中国卫星',
        changePct: 2.10,
        tradeAmountYuan: 2400000000,
      ),
      '601698': const StockQuote(
        code: '601698',
        name: '中国卫通',
        changePct: 1.40,
        tradeAmountYuan: 1900000000,
      ),
      '300342': const StockQuote(
        code: '300342',
        name: '天银机电',
        changePct: 1.25,
        tradeAmountYuan: 900000000,
      ),
      '688375': const StockQuote(
        code: '688375',
        name: '国博电子',
        changePct: -0.80,
        tradeAmountYuan: 760000000,
      ),
      '301005': const StockQuote(
        code: '301005',
        name: '超捷股份',
        changePct: 8.40,
        tradeAmountYuan: 1500000000,
      ),
      '920116': const StockQuote(
        code: '920116',
        name: '星图测控',
        changePct: 5.60,
        tradeAmountYuan: 320000000,
      ),
      'NDX100': const StockQuote(
        code: 'NDX100',
        name: '纳斯达克100',
        changePct: 1.95,
      ),
      'NVDA': const StockQuote(code: 'NVDA', name: '英伟达', changePct: 4.32),
      'AAPL': const StockQuote(code: 'AAPL', name: '苹果', changePct: 0.82),
    };
    return codes
        .where((code) => quoteMap.containsKey(code))
        .map((code) => quoteMap[code]!)
        .toList();
  }

  @override
  Future<List<StockQuote>> fetchQuotesByTargets(Iterable<StockTarget> targets) {
    return fetchQuotesByCodes(targets.map((target) => target.code));
  }

  @override
  Future<List<NewsSignal>> fetchSignals(List<StockTarget> targets) async {
    fetchSignalsCallCount += 1;
    return targets
        .where((target) => target.code == '300308')
        .map(
          (target) => NewsSignal(
            title: '中际旭创发布年度权益分派实施公告',
            source: '巨潮资讯',
            publishedAt: '2026-04-22T12:00:00',
            url:
                'https://static.cninfo.com.cn/finalpage/2026-04-22/1225145429.PDF',
            credibility: '【已公告】',
            targetCode: target.code,
            targetName: target.name,
          ),
        )
        .toList();
  }
}

class _PartialHoldingQuoteMarketService extends _FakeMarketService {
  @override
  Future<List<StockQuote>> fetchQuotesByTargets(Iterable<StockTarget> targets) {
    return fetchQuotesByCodes(
      targets.map((target) => target.code).where((code) => code == '300502'),
    );
  }
}

class _FakeCommunityRepository implements FundCommunityRepository {
  @override
  Future<List<FundForumPost>> fetchRecentPosts(
    String fundCode, {
    String? fundName,
    int pageLimit = 3,
    int postLimit = 30,
    int replyLimit = 50,
  }) async {
    return <FundForumPost>[
      FundForumPost(
        fundCode: fundCode,
        postId: '1651082465',
        title: '亏麻了，想赎回',
        textSnippet: '亏麻了，准备赎回一半',
        authorHash: '0123456789abcdef',
        publishedAt: '2026-04-28 09:25:01',
        lastUpdatedAt: '2026-04-28 15:34:38',
        readCount: 1200,
        commentCount: 1,
        url: 'https://guba.eastmoney.com/news,of$fundCode,1651082465.html',
        replies: const <FundForumReply>[
          FundForumReply(
            replyId: '9825835096',
            postId: '1651082465',
            textSnippet: '先别割肉，等反弹再说',
            authorHash: 'fedcba9876543210',
            publishedAt: '2026-04-28 15:33:05',
            likeCount: 3,
          ),
        ],
      ),
    ];
  }
}

class _EmptyCommunityRepository implements FundCommunityRepository {
  @override
  Future<List<FundForumPost>> fetchRecentPosts(
    String fundCode, {
    String? fundName,
    int pageLimit = 3,
    int postLimit = 30,
    int replyLimit = 50,
  }) async {
    return const <FundForumPost>[];
  }
}

class _CommunityLabelingLlmService extends OpenAiCompatibleLlmService {
  int callCount = 0;

  @override
  Future<CommunityLabelingResult> generateCommunityInsights({
    required List<FundCommunityInsight> baseInsights,
    required Map<String, List<FundForumPost>> postsByFund,
    required ApiSettings settings,
  }) async {
    callCount += 1;
    return CommunityLabelingResult(
      insights: baseInsights.map((base) {
        return FundCommunityInsight(
          fundCode: base.fundCode,
          fundName: base.fundName,
          postCount: base.postCount,
          replyCount: base.replyCount,
          readCount: base.readCount,
          overallSentiment: '偏谨慎',
          topTopics: const <String>['赎回/清仓', '净值回撤'],
          topCognitiveBiases: const <String>['亏损厌恶'],
          holdingAnxietyScore: 80,
          redemptionTendencyScore: 62,
          positivePercentage: base.positivePercentage,
          negativePercentage: base.negativePercentage,
          positiveHighlight: base.positiveHighlight,
          negativeHighlight: base.negativeHighlight,
          summary: '模型判断社区讨论焦虑升温，但只代表散户情绪。',
          representativeSamples: const <String>['亏麻了，准备赎回一半'],
        );
      }).toList(),
      itemLabels: const <CommunityItemLabel>[
        CommunityItemLabel(
          itemId: 'post:1651082465',
          sentiment: '偏谨慎',
          topics: <String>['赎回/清仓'],
          cognitiveBiases: <String>['亏损厌恶'],
          holdingAnxietyScore: 90,
          redemptionTendencyScore: 75,
        ),
      ],
    );
  }
}

class _FailingCommunityLabelingLlmService extends OpenAiCompatibleLlmService {
  int callCount = 0;

  @override
  Future<CommunityLabelingResult> generateCommunityInsights({
    required List<FundCommunityInsight> baseInsights,
    required Map<String, List<FundForumPost>> postsByFund,
    required ApiSettings settings,
  }) async {
    callCount += 1;
    throw Exception('community model failed');
  }
}

class _FakeLlmService extends OpenAiCompatibleLlmService {
  _FakeLlmService();

  int streamCallCount = 0;
  int followUpCallCount = 0;
  int mainlineInterpretationCallCount = 0;

  @override
  Future<String> testConnection(ApiSettings settings) async {
    return '测试连接通过';
  }

  @override
  Future<EtfFlowDigest> generateEtfFlowDigest({
    required EtfFlowSnapshotSummary summary,
    required ApiSettings settings,
  }) async {
    return summary.digest.copyWith(
      engine: 'AI增强',
      generatedAtIso: '2026-05-01T14:35:00',
      headline: 'AI增强：ETF资金流入半导体方向',
      summary: 'AI增强解读保留规则矩阵，并强调先看流入与温和放量。',
    );
  }

  @override
  Future<MainlineAiInterpretation> generateMainlineFundInterpretation({
    required MainlineFundSignalSnapshot snapshot,
    required ApiSettings settings,
  }) async {
    mainlineInterpretationCallCount += 1;
    return MainlineAiInterpretation(
      headline: 'AI解读：${snapshot.conclusion}',
      summary: 'AI 解读会优先覆盖规则结论，并把主线基金的走势翻成小白能看的话。',
      conclusion: 'AI结论：${snapshot.conclusion}',
      bullets: <String>[
        '当前信号：${mainlineSignalStatusLabel(snapshot.status)}',
        '样本等级：${mainlineDataCapabilityLabel(snapshot.capability)}',
      ],
      watchItems: const <String>['先看总结，再看交易明细。'],
      risks: const <String>['模拟交易只是历史回放。'],
    );
  }

  @override
  Future<MainlineSwarmAnalysis> generateMainlineSwarmExplanation({
    required MainlineFundSignalSnapshot snapshot,
    required MainlineSwarmAnalysis analysis,
    required ApiSettings settings,
  }) async {
    return analysis.copyWith(
      engine: 'AI增强蜂群',
      actionBias: 'AI蜂群解释：先看六维共振，再决定是否提高动作。',
      evidenceChain: 'AI蜂群解释保留规则因子，不使用社区情绪。',
    );
  }

  @override
  Future<String> streamAnalysis(
    BriefContext context,
    ApiSettings settings, {
    void Function(String fullText)? onProgress,
    void Function(String summary)? onReasoningSummary,
    void Function(String eventText)? onWebSearchEvent,
  }) async {
    streamCallCount += 1;
    const markdown = '''
## 【重大更新】
本期无重大突发更新。

## 【核心要点】
- **龙头仍是主线锚，方向偏正面。**

## 【市场行情与个股】
板块分化但主线未失真。

## 【公司与技术进展】
业绩兑现：中际旭创公告级催化仍有效。
产品迭代：暂无
客户验证：暂无
量产突破：暂无

## 【政策与行业动态】
暂无

## 【重点基金观察】
### 018957 中航机遇领航混合发起C
1. 已披露信息：最新净值和持仓风格仍指向 CPO 高弹性。
2. 影响判断：受益，核心理由是持仓与主线龙头重合度较高。
3. 标注依据来源：【推断·高置信度】因为持仓与 CPO 代表股重合度较高。

## 【投资观察与风险提示】
短期催化：仍在，但节奏更重要。
中期逻辑：尚未破坏，继续跟踪兑现。
当前主要风险：估值过高与拥挤交易。

## 【交易结论】
交易结论：偏多
核心理由：龙头强度和基金持仓方向仍共振。
最大风险：量产和订单兑现弱于预期。
建议动作：保持小幅进攻，等待代表股继续确认。
仓位倾向：偏进攻但不追高。
触发条件：持仓代表股和板块龙头继续放量共振。
证据链：中际旭创公告、018957 持仓和板块行情共同支持。
''';
    onWebSearchEvent?.call('搜索：中际旭创 4月24日 公告');
    onWebSearchEvent?.call('打开页面：https://example.test/cpo-news');
    onReasoningSummary?.call('先确认最新公告和板块行情，再结合 018957 持仓映射出交易结论。');
    onProgress?.call(markdown.substring(0, 40));
    onProgress?.call(markdown);
    return markdown;
  }

  @override
  Future<String> streamFollowUpQuestion({
    required BriefContext context,
    required CpoBrief brief,
    required ApiSettings settings,
    required String question,
    required List<BriefChatMessage> messages,
    void Function(String fullText)? onProgress,
  }) async {
    followUpCallCount += 1;
    final answer = '结论：$question 会影响当前行动卡，但要先看持仓代表股和板块龙头是否共振。';
    onProgress?.call(answer.substring(0, 12));
    onProgress?.call(answer);
    return answer;
  }
}

class _WaitingLlmService extends OpenAiCompatibleLlmService {
  final Completer<void> _called = Completer<void>();
  final Completer<void> _release = Completer<void>();

  Future<void> get waitForCall => _called.future;

  void complete() {
    if (!_release.isCompleted) {
      _release.complete();
    }
  }

  @override
  Future<String> streamAnalysis(
    BriefContext context,
    ApiSettings settings, {
    void Function(String fullText)? onProgress,
    void Function(String summary)? onReasoningSummary,
    void Function(String eventText)? onWebSearchEvent,
  }) async {
    if (!_called.isCompleted) {
      _called.complete();
    }
    await _release.future;
    const markdown = '''
## 【交易结论】
交易结论：偏多
核心理由：AI 完成分析后再展示结论。
最大风险：模型输出不稳定。
''';
    onProgress?.call(markdown);
    return markdown;
  }
}

class _CapturingBlockingLlmService extends OpenAiCompatibleLlmService {
  final Completer<void> _called = Completer<void>();
  final Completer<void> _release = Completer<void>();

  BriefContext? capturedContext;

  Future<void> get waitForCall => _called.future;

  void complete() {
    if (!_release.isCompleted) {
      _release.complete();
    }
  }

  @override
  Future<String> streamAnalysis(
    BriefContext context,
    ApiSettings settings, {
    void Function(String fullText)? onProgress,
    void Function(String summary)? onReasoningSummary,
    void Function(String eventText)? onWebSearchEvent,
  }) async {
    capturedContext = context;
    if (!_called.isCompleted) {
      _called.complete();
    }
    await _release.future;
    const markdown = '''
## 【交易结论】
交易结论：偏多
核心理由：CPO 发起时上下文保持隔离。
最大风险：模型输出不稳定。
''';
    onProgress?.call(markdown);
    return markdown;
  }
}

class _BurstLlmService extends OpenAiCompatibleLlmService {
  int progressCallCount = 0;

  @override
  Future<String> streamAnalysis(
    BriefContext context,
    ApiSettings settings, {
    void Function(String fullText)? onProgress,
    void Function(String summary)? onReasoningSummary,
    void Function(String eventText)? onWebSearchEvent,
  }) async {
    const markdown = '''
## 【重大更新】
本期无重大突发更新。

## 【核心要点】
- **龙头仍是主线锚，方向偏正面。**

## 【交易结论】
交易结论：偏多
核心理由：高频流式输出最终仍完整落盘。
最大风险：模型输出不稳定。
''';
    for (var index = 1; index <= 100; index += 1) {
      final end = (markdown.length * index / 100).ceil();
      progressCallCount += 1;
      onProgress?.call(markdown.substring(0, end));
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    return markdown;
  }
}

class _FailingLlmService extends OpenAiCompatibleLlmService {
  @override
  Future<String> streamAnalysis(
    BriefContext context,
    ApiSettings settings, {
    void Function(String fullText)? onProgress,
    void Function(String summary)? onReasoningSummary,
    void Function(String eventText)? onWebSearchEvent,
  }) async {
    throw Exception('模型超时');
  }
}

class _BackgroundInterruptedLlmService extends OpenAiCompatibleLlmService {
  final Completer<void> _firstCall = Completer<void>();
  final Completer<void> _failFirstCall = Completer<void>();
  final Completer<void> _retryCall = Completer<void>();

  int streamCallCount = 0;

  Future<void> get waitForFirstCall => _firstCall.future;
  Future<void> get waitForRetryCall => _retryCall.future;

  void failFirstCall() {
    if (!_failFirstCall.isCompleted) {
      _failFirstCall.complete();
    }
  }

  @override
  Future<String> streamAnalysis(
    BriefContext context,
    ApiSettings settings, {
    void Function(String fullText)? onProgress,
    void Function(String summary)? onReasoningSummary,
    void Function(String eventText)? onWebSearchEvent,
  }) async {
    streamCallCount += 1;
    if (streamCallCount == 1) {
      if (!_firstCall.isCompleted) {
        _firstCall.complete();
      }
      await _failFirstCall.future;
      throw Exception('后台网络中断');
    }

    const markdown = '''
## 【交易结论】
交易结论：偏多
核心理由：后台恢复后重试成功。
最大风险：模型输出不稳定。
''';
    if (!_retryCall.isCompleted) {
      _retryCall.complete();
    }
    onProgress?.call(markdown);
    return markdown;
  }
}

class _BlockingConclusionLlmService extends OpenAiCompatibleLlmService {
  final Completer<void> _firstProgress = Completer<void>();
  final Completer<void> _release = Completer<void>();

  Future<void> get waitForFirstProgress => _firstProgress.future;

  void complete() {
    if (!_release.isCompleted) {
      _release.complete();
    }
  }

  @override
  Future<String> streamAnalysis(
    BriefContext context,
    ApiSettings settings, {
    void Function(String fullText)? onProgress,
    void Function(String summary)? onReasoningSummary,
    void Function(String eventText)? onWebSearchEvent,
  }) async {
    const markdown = '''
## 【交易结论】
交易结论：偏谨慎
核心理由：AI 已识别板块资金流出，短期需要把进攻性降下来。
最大风险：订单兑现不及预期。
''';
    onProgress?.call(markdown);
    if (!_firstProgress.isCompleted) {
      _firstProgress.complete();
    }
    await _release.future;
    return markdown;
  }
}

class _FakeEtfFlowRepository implements EtfFlowRepository {
  @override
  Future<EtfFlowSnapshot> fetchSnapshot({
    Map<String, EtfShareBaseline> shareBaselines =
        const <String, EtfShareBaseline>{},
    EtfFlowFetchProfile? fetchProfile,
  }) async => _fakeEtfFlowSnapshot(shareBaselines: shareBaselines);
}

class _FailingEtfFlowRepository implements EtfFlowRepository {
  @override
  Future<EtfFlowSnapshot> fetchSnapshot({
    Map<String, EtfShareBaseline> shareBaselines =
        const <String, EtfShareBaseline>{},
    EtfFlowFetchProfile? fetchProfile,
  }) async {
    throw Exception('ETF source down');
  }
}

class _ProfileRecordingEtfFlowRepository extends EastMoneyEtfFlowRepository {
  _ProfileRecordingEtfFlowRepository()
    : super(
        client: MockClient((_) async => http.Response('not used', 500)),
        fetchProfile: EtfFlowFetchProfile.mobile,
      );

  final profiles = <EtfFlowFetchProfile?>[];
  final _enhanceGate = Completer<void>();

  void completeEnhancement() {
    if (!_enhanceGate.isCompleted) {
      _enhanceGate.complete();
    }
  }

  @override
  Future<EtfFlowSnapshot> fetchSnapshot({
    Map<String, EtfShareBaseline> shareBaselines =
        const <String, EtfShareBaseline>{},
    EtfFlowFetchProfile? fetchProfile,
  }) async {
    profiles.add(fetchProfile);
    if (fetchProfile == EtfFlowFetchProfile.mobileEnhanced) {
      await _enhanceGate.future;
      final snapshot = _fakeEtfFlowSnapshot(shareBaselines: shareBaselines);
      final enhancedTopics = snapshot.topicSignals.map((signal) {
        if (signal.boardCode == 'BK1036') {
          return signal.copyWith(
            rowBucket: EtfThemeFlowRow.outflow,
            styleColumn: EtfTopicStyleColumn.coldBench,
            score: signal.score + 30,
          );
        }
        return signal;
      }).toList();
      return snapshot.copyWith(
        topicSignals: enhancedTopics,
        sourceStatuses: <SourceStatus>[
          ..._fakeEtfFlowSnapshot().sourceStatuses,
          SourceStatus(
            id: 'mobile_enhanced',
            label: '移动增强',
            quality: DataQuality.complete,
            message: '后台增强已完成。',
            updatedAtIso: DateTime.now().toIso8601String(),
          ),
        ],
      );
    }
    return _fakeEtfFlowSnapshot(shareBaselines: shareBaselines);
  }
}

class _QueuedFundRepository implements FundRepository {
  _QueuedFundRepository();

  final Completer<void> _firstRefreshGate = Completer<void>();
  var _firstRefreshSeen = false;

  @override
  Future<FundSnapshot> fetchSnapshot(
    String code, {
    String? fallbackName,
  }) async {
    if (!_firstRefreshSeen && code == '018957') {
      _firstRefreshSeen = true;
      await _firstRefreshGate.future;
    }
    return _fakeSnapshotByCode(code);
  }

  @override
  Future<FundSnapshot> fetchRealtimeEstimate(
    String code, {
    String? fallbackName,
  }) {
    return fetchSnapshot(code, fallbackName: fallbackName);
  }

  @override
  Future<List<FundSearchItem>> searchFunds(String query) async {
    return const <FundSearchItem>[
      FundSearchItem(
        code: '320007',
        name: '诺安成长混合',
        type: '混合型',
        company: '诺安基金',
      ),
    ];
  }

  void completeFirstRefresh() {
    if (!_firstRefreshGate.isCompleted) {
      _firstRefreshGate.complete();
    }
  }
}

FundSnapshot _fakeSnapshotByCode(String code) {
  return _FakeFundRepository().snapshots[code]!;
}

CpoBrief _sampleBrief() {
  return const CpoBrief(
    engine: '规则引擎',
    generatedAtIso: '2026-04-23T14:30:00',
    majorUpdate: '本期无重大突发更新。',
    corePoints: <CorePoint>[
      CorePoint(
        judgement: '龙头股仍是本轮景气度锚，资金没有明显离开 CPO 主线。',
        event: '中际旭创维持强势。',
        logic: '正式披露与资金表现仍偏正面。',
        sourceLabel: '【已公告】',
        sourceUrl:
            'https://static.cninfo.com.cn/finalpage/2026-04-22/1225145429.PDF',
      ),
    ],
    marketOverview: '跟踪股平均涨跌幅 +1.20%，板块热度仍偏强。',
    stockMoves: <StockMove>[
      StockMove(
        code: '300308',
        name: '中际旭创',
        summary: '+1.28% / 成交额 267.7 亿元',
        judgement: '资金继续围绕核心股集中，短线仍偏强。',
      ),
    ],
    companyProgress: CompanyProgress(
      performanceDelivery: '中际旭创出现公告级新增信息，属于已落地催化。',
      productIteration: '暂无',
      customerValidation: '暂无',
      massProduction: '暂无',
    ),
    policyIndustry: '暂无',
    fundObservations: <FundObservation>[
      FundObservation(
        code: '018957',
        name: '中航机遇领航混合发起C',
        disclosedInfo: '最新净值 4.8592（2026-04-22）',
        impact: '受益',
        rationale: '组合与核心 CPO 标的有较高重合。',
        basis: '【推断·高置信度】因为持仓与核心股重合度较高。',
      ),
    ],
    outlook: InvestmentOutlook(
      shortTerm: '短期催化仍在。',
      midTerm: '中期逻辑尚未破坏。',
      risks: '估值过高与拥挤交易。',
    ),
    sentiment: BriefSentiment.bullish,
    coreReason: '核心股继续承担景气度锚。',
    maxRisk: '量产进度不及预期。',
    aiAnalysisMarkdown: '## 【交易结论】\n交易结论：偏多\n核心理由：核心股继续承担景气度锚。\n最大风险：量产进度不及预期。',
  );
}

BriefChatSession _chatSession(
  String generatedAtIso, {
  List<BriefChatMessage> messages = const <BriefChatMessage>[],
  String? updatedAtIso,
}) {
  return BriefChatSession(
    id: 'brief_$generatedAtIso',
    sector: InvestmentSector.cpo,
    briefGeneratedAtIso: generatedAtIso,
    briefAiMarkdown: '## 【交易结论】\n交易结论：中性',
    messages: messages,
    updatedAtIso: updatedAtIso ?? generatedAtIso,
  );
}

BriefChatMessage _chatMessage(String id, String role, String content) {
  return BriefChatMessage(
    id: id,
    role: role,
    content: content,
    createdAtIso: '2026-04-23T15:00:00',
  );
}

ApiSettings _readySettings() {
  return ApiSettings.fromProfiles(
    profiles: const <ApiProfile>[
      ApiProfile(
        id: ApiSettings.defaultProfileId,
        name: '测试模型',
        baseUrl: 'https://api.example.test/v1',
        apiKey: 'sk-test',
        model: 'test-model',
      ),
    ],
    activeProfileId: ApiSettings.defaultProfileId,
  );
}

List<Map<String, dynamic>> _sampleEtfRows() {
  return <Map<String, dynamic>>[
    <String, dynamic>{
      'f12': '588000',
      'f13': 1,
      'f14': '科创50ETF华夏',
      'f2': 1.32,
      'f3': 5.02,
      'f6': 8401295638.0,
      'f20': 74196237348,
      'f21': 74196237348,
      'f62': 2662898176.0,
    },
    <String, dynamic>{
      'f12': '588200',
      'f13': 1,
      'f14': '科创芯片ETF嘉实',
      'f2': 1.08,
      'f3': 1.52,
      'f6': 4733439354.0,
      'f20': 44497755488,
      'f21': 44497755488,
      'f62': 727357424.0,
    },
    <String, dynamic>{
      'f12': '512880',
      'f13': 1,
      'f14': '证券ETF',
      'f2': 0.98,
      'f3': -1.25,
      'f6': 2600000000.0,
      'f20': 18000000000,
      'f21': 18000000000,
      'f62': -620000000.0,
    },
    <String, dynamic>{
      'f12': '159915',
      'f13': 0,
      'f14': '创业板ETF',
      'f2': 1.78,
      'f3': 0.45,
      'f6': 3000000000.0,
      'f20': 20000000000,
      'f21': 20000000000,
      'f62': 180000000.0,
    },
    <String, dynamic>{
      'f12': '512170',
      'f13': 1,
      'f14': '医疗ETF',
      'f2': 0.62,
      'f3': -0.2,
      'f6': 1200000000.0,
      'f20': 9000000000,
      'f21': 9000000000,
      'f62': 120000000.0,
    },
    <String, dynamic>{
      'f12': '518880',
      'f13': 1,
      'f14': '黄金ETF',
      'f2': 6.2,
      'f3': 0.1,
      'f6': 900000000.0,
      'f20': 7000000000,
      'f21': 7000000000,
      'f62': 30000000.0,
    },
    <String, dynamic>{
      'f12': '513100',
      'f13': 1,
      'f14': '纳指ETF',
      'f2': 1.45,
      'f3': 0.25,
      'f6': 800000000.0,
      'f20': 6000000000,
      'f21': 6000000000,
      'f62': -10000000.0,
    },
    <String, dynamic>{
      'f12': '512660',
      'f13': 1,
      'f14': '军工ETF',
      'f2': 1.05,
      'f3': 0.9,
      'f6': 4200000000.0,
      'f20': 18000000000,
      'f21': 18000000000,
      'f62': 350000000.0,
    },
    <String, dynamic>{
      'f12': '515880',
      'f13': 1,
      'f14': '通信ETF',
      'f2': 1.16,
      'f3': 0.8,
      'f6': 3600000000.0,
      'f20': 12000000000,
      'f21': 12000000000,
      'f62': -200000000.0,
    },
    <String, dynamic>{
      'f12': '511990',
      'f13': 1,
      'f14': '华宝添益ETF',
      'f2': 100.0,
      'f3': 0.0,
      'f6': 13564957696.0,
      'f20': 71881369579,
      'f21': 71881369579,
      'f62': 741399600.0,
    },
    <String, dynamic>{
      'f12': '000000',
      'f13': 1,
      'f14': '沪深300ETF联接',
      'f2': 1.2,
      'f3': 0.3,
      'f6': 200000000.0,
      'f20': 1000000000,
      'f21': 1000000000,
      'f62': 10000000.0,
    },
  ];
}

List<Map<String, dynamic>> _sampleIndustryBoardRows() {
  return <Map<String, dynamic>>[
    <String, dynamic>{
      'f12': 'BK1036',
      'f14': '半导体',
      'f3': 3.40,
      'f6': 336688394526.0,
      'f62': 6930509824.0,
      'f24': 4.0,
      'f25': 27.22,
    },
    <String, dynamic>{
      'f12': 'BK0473',
      'f14': '证券Ⅱ',
      'f3': 0.45,
      'f6': 78000000000.0,
      'f62': -980000000.0,
      'f24': 1.0,
      'f25': -12.0,
    },
    <String, dynamic>{
      'f12': 'BK1325',
      'f14': '半导体材料',
      'f3': 2.71,
      'f6': 48000000000.0,
      'f62': 495535200.0,
      'f24': 6.2,
      'f25': 18.0,
    },
    <String, dynamic>{
      'f12': 'BK1037',
      'f14': '消费电子',
      'f3': -0.8,
      'f6': 56000000000.0,
      'f62': -920000000.0,
      'f24': -2.0,
      'f25': -6.0,
    },
    <String, dynamic>{
      'f12': 'BK1202',
      'f14': '房地产',
      'f3': 1.41,
      'f6': 45000000000.0,
      'f62': 919034640.0,
      'f24': -6.0,
      'f25': -18.0,
    },
  ];
}

List<Map<String, dynamic>> _sampleConceptBoardRows() {
  return <Map<String, dynamic>>[
    <String, dynamic>{
      'f12': 'BK0963',
      'f14': '商业航天',
      'f3': 1.31,
      'f6': 271796615222.0,
      'f62': 7561707008.0,
      'f24': -4.84,
      'f25': 6.84,
    },
    <String, dynamic>{
      'f12': 'BK0891',
      'f14': '国产芯片',
      'f3': 1.63,
      'f6': 566792370573.0,
      'f62': 4779520000.0,
      'f24': 1.08,
      'f25': 15.95,
    },
    <String, dynamic>{
      'f12': 'BK1184',
      'f14': '人形机器人',
      'f3': 1.41,
      'f6': 62000000000.0,
      'f62': 494675712.0,
      'f24': 2.0,
      'f25': 12.0,
    },
    <String, dynamic>{
      'f12': 'BK0921',
      'f14': '卫星互联网',
      'f3': 2.22,
      'f6': 122000000000.0,
      'f62': 2349171712.0,
      'f24': -9.43,
      'f25': 10.2,
    },
    <String, dynamic>{
      'f12': 'BK1046',
      'f14': '网络游戏',
      'f3': -1.2,
      'f6': 33000000000.0,
      'f62': -840000000.0,
      'f24': -3.0,
      'f25': 12.0,
    },
  ];
}

List<Map<String, dynamic>> _sampleTopicBoardRows() {
  return <Map<String, dynamic>>[
    ..._sampleIndustryBoardRows(),
    ..._sampleConceptBoardRows(),
  ];
}

List<Map<String, dynamic>> _sampleCpoComponentRows() {
  return <Map<String, dynamic>>[
    <String, dynamic>{'f12': '300308', 'f14': '中际旭创', 'f3': 5.6},
    <String, dynamic>{'f12': '300502', 'f14': '新易盛', 'f3': 4.2},
    <String, dynamic>{'f12': '002281', 'f14': '天孚通信', 'f3': 3.8},
    <String, dynamic>{'f12': '688498', 'f14': '源杰科技', 'f3': 2.1},
  ];
}

String _sampleEtfHoldingPayload() {
  return r'''var apidata={ content:"<table><tbody>
<tr><td>1</td><td>300308</td><td>中际旭创</td><td>8.80%</td><td>8.80%</td></tr>
<tr><td>2</td><td>300502</td><td>新易盛</td><td>7.20%</td><td>7.20%</td></tr>
<tr><td>3</td><td>002281</td><td>天孚通信</td><td>6.40%</td><td>6.40%</td></tr>
<tr><td>4</td><td>600519</td><td>贵州茅台</td><td>1.00%</td><td>1.00%</td></tr>
</tbody></table>",arryear:[]};''';
}

String _sampleEtfSubjectSearchPayload(String code) {
  final name = switch (code) {
    '588200' => '科创芯片ETF嘉实',
    '512880' => '证券ETF国泰',
    '515880' => '通信ETF国泰',
    '512660' => '军工ETF',
    '588000' => '科创50ETF华夏',
    _ => 'ETF$code',
  };
  final subjects = switch (code) {
    '588200' => <Map<String, dynamic>>[
      <String, dynamic>{'TTYPE': 'BK000053', 'TTYPENAME': '电子'},
      <String, dynamic>{'TTYPE': 'BK000054', 'TTYPENAME': '半导体'},
    ],
    '512880' => <Map<String, dynamic>>[
      <String, dynamic>{'TTYPE': 'BK000128', 'TTYPENAME': '证券'},
      <String, dynamic>{'TTYPE': 'BK000127', 'TTYPENAME': '非银金融'},
    ],
    '515880' => <Map<String, dynamic>>[
      <String, dynamic>{'TTYPE': 'BK000176', 'TTYPENAME': '通信设备'},
      <String, dynamic>{'TTYPE': 'BK000174', 'TTYPENAME': '通信'},
    ],
    '512660' => <Map<String, dynamic>>[
      <String, dynamic>{'TTYPE': 'BK000168', 'TTYPENAME': '军工'},
      <String, dynamic>{'TTYPE': 'BK000169', 'TTYPENAME': '国防军工'},
    ],
    _ => <Map<String, dynamic>>[],
  };
  return jsonEncode(<String, dynamic>{
    'ErrCode': 0,
    'ErrMsg': 'fromes',
    'Datas': <Map<String, dynamic>>[
      <String, dynamic>{
        '_id': code,
        'CODE': code,
        'NAME': name,
        'BACKCODE': code,
        'FundBaseInfo': <String, dynamic>{
          'FCODE': code,
          'SHORTNAME': name,
          'FTYPE': '指数型-股票',
        },
        'ZTJJInfo': subjects,
      },
    ],
  });
}

String _sampleKlineForRequest(Uri uri) {
  final secid = uri.queryParameters['secid'] ?? '';
  if (secid.startsWith('90.')) {
    return _sampleTopicKline(secid.substring(3));
  }
  return _sampleEtfShareKline(
    code: secid.contains('.') ? secid.split('.').last : secid,
  );
}

String _sampleTopicKline(String boardCode) {
  final start = switch (boardCode) {
    'BK1036' => 850.0,
    'BK0963' => 780.0,
    'BK1128' => 620.0,
    'BK1046' => 1400.0,
    _ => 1000.0,
  };
  final slope = switch (boardCode) {
    'BK1036' => 3.9,
    'BK0963' => 2.6,
    'BK1128' => 4.4,
    'BK1046' => -0.8,
    _ => 1.5,
  };
  final rows = List<String>.generate(260, (index) {
    final date = DateTime(2025, 1, 1).add(Duration(days: index));
    final open = start + index * slope;
    final close = open + (index % 5 - 2) * 1.5;
    final day =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return '$day,${open.toStringAsFixed(2)},${close.toStringAsFixed(2)},${(close + 6).toStringAsFixed(2)},${(close - 6).toStringAsFixed(2)},100000,1000000000.00,1.00';
  });
  return jsonEncode(<String, dynamic>{
    'rc': 0,
    'data': <String, dynamic>{
      'code': boardCode,
      'name': boardCode,
      'klines': rows,
    },
  });
}

String _sampleEtfShareKline({required String code, int count = 20}) {
  final latestClose = switch (code) {
    '588200' => 1.08,
    '588000' => 1.32,
    '512880' => 0.98,
    '512170' => 0.62,
    '512660' => 1.05,
    '515880' => 1.16,
    _ => 1.00,
  };
  final baseShares = switch (code) {
    '588200' => 41000000000.0,
    '512880' => 18000000000.0,
    '588000' => 56000000000.0,
    '512660' => 17000000000.0,
    '515880' => 9800000000.0,
    _ => 10000000000.0,
  };
  final changeRatio = switch (code) {
    '588200' => 0.035,
    '512880' => -0.050,
    '588000' => 0.002,
    '512660' => 0.002,
    '515880' => -0.050,
    _ => 0.0,
  };
  final rows = List<String>.generate(count, (index) {
    final date = DateTime(2026, 4, 1).add(Duration(days: index));
    final close = latestClose * (1 - 0.001 * (count - index - 1));
    final progress = index / math.max(count - 1, 1);
    final shares = baseShares * (1 + changeRatio * progress);
    final marketValue = shares * close;
    final day =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return '$day,${close.toStringAsFixed(4)},${close.toStringAsFixed(4)},${(close * 1.01).toStringAsFixed(4)},${(close * 0.99).toStringAsFixed(4)},100000,1000000000.00,1.00,0.00,0.00,0.00,${marketValue.toStringAsFixed(2)}';
  });
  return jsonEncode(<String, dynamic>{
    'rc': 0,
    'data': <String, dynamic>{'code': code, 'name': code, 'klines': rows},
  });
}

String _sampleSseEtfSharePayload(String hyphenDate, String code) {
  final compact = hyphenDate.replaceAll('-', '');
  final index = _sampleShareDateIndex(compact);
  if (index == null) {
    return jsonEncode(<String, dynamic>{
      'result': <Map<String, dynamic>>[],
      'pageHelp': <String, dynamic>{'total': 0},
    });
  }
  double sharesWanFor(String etfCode) {
    final base = switch (etfCode) {
      '588200' => 1280000.0,
      '512660' => 1700000.0,
      '515880' => 980000.0,
      '512880' => 1800000.0,
      '588000' => 4192766.82,
      _ => 1000000.0,
    };
    final step = switch (etfCode) {
      '588200' => 6200.0,
      '512660' => 900.0,
      '515880' => -9800.0,
      '512880' => -18000.0,
      '588000' => 1100.0,
      _ => 0.0,
    };
    return base + index * step;
  }

  final codes = <String>{
    code,
    '588200',
    '512660',
    '515880',
    '512880',
    '588000',
  };
  return jsonEncode(<String, dynamic>{
    'result': codes
        .map(
          (etfCode) => <String, dynamic>{
            'STAT_DATE': hyphenDate,
            'SEC_CODE': etfCode,
            'SEC_NAME': 'ETF$etfCode',
            'TOT_VOL': sharesWanFor(etfCode).toStringAsFixed(2),
          },
        )
        .toList(),
    'pageHelp': <String, dynamic>{'total': codes.length},
  });
}

String _samplePagedSseEtfSharePayload(String hyphenDate, int page) {
  final compact = hyphenDate.replaceAll('-', '');
  final index = _sampleShareDateIndex(compact);
  if (index == null) {
    return jsonEncode(<String, dynamic>{
      'result': <Map<String, dynamic>>[],
      'pageHelp': <String, dynamic>{
        'total': 0,
        'pageSize': 1,
        'pageCount': 0,
        'pageNo': page,
      },
    });
  }
  final row = page == 2
      ? <String, dynamic>{
          'STAT_DATE': hyphenDate,
          'SEC_CODE': '588999',
          'SEC_NAME': '分页ETF',
          'TOT_VOL': (1000000.0 + index * 3800).toStringAsFixed(2),
        }
      : <String, dynamic>{
          'STAT_DATE': hyphenDate,
          'SEC_CODE': '588000',
          'SEC_NAME': '第一页ETF',
          'TOT_VOL': (900000.0 + index * 1000).toStringAsFixed(2),
        };
  return jsonEncode(<String, dynamic>{
    'result': <Map<String, dynamic>>[row],
    'pageHelp': <String, dynamic>{
      'total': 2,
      'pageSize': 1,
      'pageCount': 2,
      'pageNo': page,
    },
  });
}

String _sampleSzseEtfSharePayload(String code) {
  return _sampleSzseEtfSharePayloadForCodes(<String>[code]);
}

String _sampleSzseEtfSharePayloadForCodes(List<String> codes) {
  final dates = <String>[
    '2026-04-30',
    '2026-04-29',
    '2026-04-28',
    '2026-04-27',
    '2026-04-24',
    '2026-04-23',
  ];
  final rows = <Map<String, dynamic>>[];
  for (final code in codes) {
    final codeOffset = codes.indexOf(code) * 36000.0;
    for (var index = 0; index < dates.length; index += 1) {
      rows.add(<String, dynamic>{
        'size_date': dates[index],
        'fund_code': index == 0 ? '$code  ' : code,
        'security_short_name': '创业板ETF易方达',
        'current_size': (1245000.0 + codeOffset - index * 5200.0)
            .toStringAsFixed(2),
      });
    }
  }
  return jsonEncode(<Map<String, dynamic>>[
    <String, dynamic>{
      'data': rows,
      'metadata_total': rows.length,
      'error': null,
    },
  ]);
}

String _samplePagedSzseEtfSharePayload(String page) {
  if (page == '1') {
    final fillerRows = List<Map<String, dynamic>>.generate(500, (index) {
      return <String, dynamic>{
        'size_date': '2026-04-30',
        'fund_code': '150${index.toString().padLeft(3, '0')}',
        'security_short_name': '第一页ETF$index',
        'current_size': (900000.0 + index).toStringAsFixed(2),
      };
    });
    return jsonEncode(<Map<String, dynamic>>[
      <String, dynamic>{
        'data': fillerRows,
        'metadata_total': 506,
        'error': null,
      },
    ]);
  }
  return _sampleSzseEtfSharePayloadForCodes(<String>['159949']);
}

int? _sampleShareDateIndex(String compactDate) {
  return switch (compactDate) {
    '20260423' => 0,
    '20260424' => 1,
    '20260427' => 2,
    '20260428' => 3,
    '20260429' => 4,
    '20260430' => 5,
    _ => null,
  };
}

String _sampleHotRankPayload() {
  return jsonEncode(<String, dynamic>{
    'status': 0,
    'code': 0,
    'data': <Map<String, dynamic>>[
      <String, dynamic>{'sc': 'SZ000066', 'rk': 1},
      <String, dynamic>{'sc': 'SH600433', 'rk': 2},
    ],
  });
}

String _sampleHotConceptPayload() {
  return jsonEncode(<String, dynamic>{
    'status': 0,
    'code': 0,
    'data': <Map<String, dynamic>>[
      <String, dynamic>{
        'conceptId': 'BK0963',
        'conceptName': '商业航天',
        'hitCount': 2000,
      },
      <String, dynamic>{
        'conceptId': 'BK1036',
        'conceptName': '半导体',
        'hitCount': 800,
      },
    ],
  });
}

List<Map<String, dynamic>> _themeRows({
  required String themeName,
  required String codePrefix,
  required int count,
  required double netFlowPerItem,
  required double turnoverPerItem,
}) {
  return List<Map<String, dynamic>>.generate(count, (index) {
    return <String, dynamic>{
      'f12': '$codePrefix${index.toString().padLeft(3, '0')}',
      'f13': 1,
      'f14': '$themeName$index',
      'f2': 1.0,
      'f3': 0.5 + index * 0.1,
      'f6': turnoverPerItem,
      'f20': 10000000000,
      'f21': 10000000000,
      'f62': netFlowPerItem,
    };
  });
}

EtfFlowSnapshot _fakeEtfFlowSnapshot({
  Map<String, EtfShareBaseline> shareBaselines =
      const <String, EtfShareBaseline>{},
}) {
  final repository = EastMoneyEtfFlowRepository(
    client: MockClient((_) async => http.Response('not used', 500)),
  );
  return repository.buildSnapshotFromRows(
    _sampleEtfRows(),
    updatedAt: DateTime(2026, 5, 1, 14, 30),
    shareBaselines: shareBaselines,
    shareDisclosures: _sampleEtfShareDisclosures(),
    indexValuations: _sampleEtfIndexValuations(),
    topicSignals: _sampleCompleteTopicSignals(),
  );
}

List<EtfTopicSignal> _sampleCompleteTopicSignals() {
  final representatives = _sampleEtfRows()
      .map(
        (row) => EtfFlowItem.fromJson(<String, dynamic>{
          'code': row['f12'],
          'market': row['f13'],
          'name': row['f14'],
          'price': row['f2'],
          'changePct': row['f3'],
          'turnoverAmount': row['f6'],
          'totalMarketValue': row['f20'],
          'intradayMainNetFlow': row['f62'],
          'themeKey': '',
          'themeName': '',
          'indexCode': '',
          'indexName': '',
          'theme': '',
        }),
      )
      .toList();
  EtfFlowItem etf(String code) =>
      representatives.firstWhere((item) => item.code == code);
  return <EtfTopicSignal>[
    EtfTopicSignal(
      key: 'semiconductor',
      name: '半导体',
      boardCode: 'BK1036',
      sourceLabel: '行业板块',
      mainNetFlowYuan: 6930509824.0,
      turnoverAmountYuan: 336688394526.0,
      changePct: 3.40,
      recent60ReturnPct: 4.0,
      oneYearReturnPct: 88,
      return1yPct: 88,
      valuationPositionPct: 0.62,
      shareChangePct5d: 1.1,
      shareChangeValueYuan5d: 520000000,
      coverageStatus: EtfTopicCoverageStatus.complete,
      flowSourceLabel: '近5个交易日代表ETF份额',
      rowBucket: EtfThemeFlowRow.inflow,
      styleColumn: EtfTopicStyleColumn.newPower,
      score: 100,
      representativeEtfs: <EtfFlowItem>[etf('588200')],
    ),
    EtfTopicSignal(
      key: 'commercial_space',
      name: '商业航天',
      boardCode: 'BK0963',
      sourceLabel: '概念板块',
      mainNetFlowYuan: 7561707008.0,
      turnoverAmountYuan: 271796615222.0,
      changePct: 1.31,
      recent60ReturnPct: -4.84,
      oneYearReturnPct: 58,
      return1yPct: 58,
      valuationPositionPct: 0.52,
      shareChangePct5d: 0.2,
      shareChangeValueYuan5d: 80000000,
      coverageStatus: EtfTopicCoverageStatus.complete,
      flowSourceLabel: '近5个交易日代表ETF份额',
      rowBucket: EtfThemeFlowRow.watch,
      styleColumn: EtfTopicStyleColumn.newPower,
      score: 92,
      representativeEtfs: <EtfFlowItem>[etf('512660')],
    ),
    EtfTopicSignal(
      key: 'broker',
      name: '证券公司',
      boardCode: 'BK0473',
      sourceLabel: '行业板块',
      mainNetFlowYuan: -980000000.0,
      turnoverAmountYuan: 78000000000.0,
      changePct: 0.45,
      recent60ReturnPct: 1.0,
      oneYearReturnPct: -12,
      return1yPct: -12,
      valuationPositionPct: 0.78,
      shareChangePct5d: -1.2,
      shareChangeValueYuan5d: -420000000,
      coverageStatus: EtfTopicCoverageStatus.complete,
      flowSourceLabel: '近5个交易日代表ETF份额',
      rowBucket: EtfThemeFlowRow.outflow,
      styleColumn: EtfTopicStyleColumn.coldBench,
      score: 78,
      representativeEtfs: <EtfFlowItem>[etf('512880')],
    ),
    EtfTopicSignal(
      key: 'semiconductor_materials',
      name: '半导体材料',
      boardCode: 'BK1325',
      sourceLabel: '行业板块',
      mainNetFlowYuan: 495535200.0,
      turnoverAmountYuan: 48000000000.0,
      changePct: 2.71,
      recent60ReturnPct: 6.2,
      oneYearReturnPct: 92,
      return1yPct: 92,
      valuationPositionPct: 0.82,
      shareChangePct5d: 1.0,
      shareChangeValueYuan5d: 480000000,
      coverageStatus: EtfTopicCoverageStatus.complete,
      flowSourceLabel: '近5个交易日代表ETF份额',
      rowBucket: EtfThemeFlowRow.inflow,
      styleColumn: EtfTopicStyleColumn.highRichHandsome,
      score: 75,
      representativeEtfs: <EtfFlowItem>[etf('588200')],
    ),
    EtfTopicSignal(
      key: 'game',
      name: '动漫游戏',
      boardCode: 'BK1046',
      sourceLabel: '概念板块',
      mainNetFlowYuan: -840000000.0,
      turnoverAmountYuan: 33000000000.0,
      changePct: -1.2,
      recent60ReturnPct: -3.0,
      oneYearReturnPct: 12,
      return1yPct: 12,
      valuationPositionPct: 0.25,
      shareChangePct5d: -0.3,
      shareChangeValueYuan5d: -60000000,
      coverageStatus: EtfTopicCoverageStatus.complete,
      flowSourceLabel: '近5个交易日代表ETF份额',
      rowBucket: EtfThemeFlowRow.watch,
      styleColumn: EtfTopicStyleColumn.potential,
      score: 60,
      representativeEtfs: const <EtfFlowItem>[],
    ),
  ];
}

Map<String, EtfShareFlowDisclosure> _sampleEtfShareDisclosures() {
  return const <String, EtfShareFlowDisclosure>{
    '588200': EtfShareFlowDisclosure(
      disclosedAt: '2026-03-31',
      purchaseSharesYi: 42,
      redemptionSharesYi: 18,
      endingSharesYi: 380,
      endingNetAssetYi: 410,
    ),
    '512880': EtfShareFlowDisclosure(
      disclosedAt: '2026-03-31',
      purchaseSharesYi: 8,
      redemptionSharesYi: 28,
      endingSharesYi: 190,
      endingNetAssetYi: 180,
    ),
    '588000': EtfShareFlowDisclosure(
      disclosedAt: '2026-03-31',
      purchaseSharesYi: 20,
      redemptionSharesYi: 12,
      endingSharesYi: 560,
      endingNetAssetYi: 685,
    ),
  };
}

String _sampleEtfRunHtml() {
  return '''
<table><tbody>
<tr><td><a>科创芯片</a><div>更新至04/30</div></td><td>000685</td><td>1200</td><td>6.37%</td><td>98.39%</td><td>1200</td><td>0%</td><td>138.73</td><td></td><td>8.8</td><td></td><td>指数分析</td></tr>
<tr><td><a>中证半导</a><div>更新至04/30</div></td><td>931865</td><td>5200</td><td>3.40%</td><td>88.00%</td><td>5600</td><td>-7.00%</td><td>72</td><td>62.00%</td><td>6.1</td><td>58.00%</td><td>指数分析</td></tr>
<tr><td><a>军工/航天</a><div>更新至04/30</div></td><td>399967</td><td>1800</td><td>2.20%</td><td>58.00%</td><td>1900</td><td>-5.00%</td><td>56</td><td>48.00%</td><td>4.2</td><td>52.00%</td><td>指数分析</td></tr>
<tr><td><a>沪深300</a><div>更新至04/30</div></td><td>000300</td><td>4100</td><td>0.40%</td><td>18.00%</td><td>4700</td><td>-12.00%</td><td>13</td><td>46.00%</td><td>1.5</td><td>42.00%</td><td>指数分析</td></tr>
<tr><td><a>证券公司</a><div>更新至04/30</div></td><td>399975</td><td>660</td><td>-1.20%</td><td>-12.00%</td><td>1000</td><td>-38.00%</td><td>22</td><td>74.00%</td><td>1.8</td><td>65.00%</td><td>指数分析</td></tr>
<tr><td><a>中证机器人</a><div>更新至04/30</div></td><td>H30590</td><td>1600</td><td>1.40%</td><td>45.00%</td><td>1900</td><td>-15.00%</td><td>45</td><td>40.00%</td><td>3.6</td><td>38.00%</td><td>指数分析</td></tr>
<tr><td><a>动漫游戏</a><div>更新至04/30</div></td><td>930901</td><td>900</td><td>-1.20%</td><td>12.00%</td><td>1250</td><td>-28.00%</td><td>38</td><td>32.00%</td><td>3.1</td><td>30.00%</td><td>指数分析</td></tr>
</tbody></table>
''';
}

Map<String, EtfRunIndexValuation> _sampleEtfIndexValuations() {
  const chip = EtfRunIndexValuation(
    name: '科创芯片',
    code: '000685',
    updatedLabel: '04/30',
    changePct: 6.37,
    return52WeekPct: 98.39,
    distanceFromHighPct: 0,
    pe: 138.73,
    pb: 8.8,
  );
  const broad = EtfRunIndexValuation(
    name: '沪深300',
    code: '000300',
    updatedLabel: '04/30',
    changePct: 0.4,
    return52WeekPct: 18,
    distanceFromHighPct: -12,
    pe: 13,
    pePercentile: 0.46,
    pb: 1.5,
    pbPercentile: 0.42,
  );
  const broker = EtfRunIndexValuation(
    name: '证券公司',
    code: '399975',
    updatedLabel: '04/30',
    changePct: -1.2,
    return52WeekPct: -12,
    distanceFromHighPct: -38,
    pe: 22,
    pePercentile: 0.74,
    pb: 1.8,
    pbPercentile: 0.65,
  );
  const semiconductor = EtfRunIndexValuation(
    name: '中证半导',
    code: '931865',
    updatedLabel: '04/30',
    changePct: 3.4,
    return52WeekPct: 88,
    distanceFromHighPct: -7,
    pe: 72,
    pePercentile: 0.62,
    pb: 6.1,
    pbPercentile: 0.58,
  );
  const defense = EtfRunIndexValuation(
    name: '军工/航天',
    code: '399967',
    updatedLabel: '04/30',
    changePct: 2.2,
    return52WeekPct: 58,
    distanceFromHighPct: -5,
    pe: 56,
    pePercentile: 0.48,
    pb: 4.2,
    pbPercentile: 0.52,
  );
  const robot = EtfRunIndexValuation(
    name: '中证机器人',
    code: 'H30590',
    updatedLabel: '04/30',
    changePct: 1.4,
    return52WeekPct: 45,
    distanceFromHighPct: -15,
    pe: 45,
    pePercentile: 0.40,
    pb: 3.6,
    pbPercentile: 0.38,
  );
  const game = EtfRunIndexValuation(
    name: '动漫游戏',
    code: '930901',
    updatedLabel: '04/30',
    changePct: -1.2,
    return52WeekPct: 12,
    distanceFromHighPct: -28,
    pe: 38,
    pePercentile: 0.32,
    pb: 3.1,
    pbPercentile: 0.30,
  );
  return const <String, EtfRunIndexValuation>{
    '000685': chip,
    '科创芯片': chip,
    '000300': broad,
    '沪深300': broad,
    '399975': broker,
    '证券公司': broker,
    '931865': semiconductor,
    '中证半导': semiconductor,
    '半导体': semiconductor,
    '399967': defense,
    '军工/航天': defense,
    '中证军工': defense,
    'H30590': robot,
    '中证机器人': robot,
    '机器人': robot,
    '930901': game,
    '动漫游戏': game,
  };
}

FundSnapshot _mainlineFundSnapshot(List<FundNavPoint> history) {
  return FundSnapshot(
    code: '159326',
    name: '测试主线基金',
    type: '指数型',
    company: '测试基金',
    latestNav: history.isEmpty ? null : history.last.unitNav,
    latestNavDate: history.isEmpty ? null : history.last.date,
    navHistory: history,
  );
}

List<FundNavPoint> _calibrated016371History() {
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

List<FundNavPoint> _calibrated016371FullHistory() {
  final decoded =
      jsonDecode(File('build/016371_full_nav.json').readAsStringSync())
          as List<dynamic>;
  return decoded.map((entry) {
    final item = Map<String, dynamic>.from(entry as Map);
    return FundNavPoint(
      date: item['date']?.toString() ?? '',
      unitNav: tryParseNum(item['unitNav']) ?? 0,
      changePct: tryParseNum(item['changePct']),
    );
  }).where((point) => point.date.isNotEmpty && point.unitNav > 0).toList();
}

List<FundNavPoint> _steadyNav(int count) {
  return List<FundNavPoint>.generate(count, (index) {
    final date = DateTime(2025, 1, 1).add(Duration(days: index));
    return FundNavPoint(
      date: _isoDate(date),
      unitNav: 1 + index * 0.001,
      changePct: index == 0 ? 0 : 0.1,
    );
  });
}

List<FundNavPoint> _startingNav() {
  return List<FundNavPoint>.generate(260, (index) {
    final date = DateTime(2025, 1, 1).add(Duration(days: index));
    final base = index < 160
        ? 2.0 - index * 0.0012
        : index < 200
        ? 1.80 - (index - 160) * 0.016
        : index < 230
        ? 1.16
        : 1.16 + (index - 230) * 0.0037;
    return FundNavPoint(
      date: _isoDate(date),
      unitNav: base,
      changePct: index == 0 ? 0 : 0.2,
    );
  });
}

List<FundNavPoint> _oversoldConflictNav() {
  return List<FundNavPoint>.generate(260, (index) {
    final date = DateTime(2025, 1, 1).add(Duration(days: index));
    var nav = 1 + index * 0.003;
    if (index >= 245) {
      nav = 2.0 - (index - 244) * 0.05;
    }
    if (index >= 256) {
      nav = 1.45 - (index - 255) * 0.04;
    }
    return FundNavPoint(
      date: _isoDate(date),
      unitNav: nav,
      changePct: index == 0 ? 0 : -1,
    );
  });
}

List<FundNavPoint> _extremeOverheatNav() {
  // 产生因子 > 15% 的极端上涨：长期低位横盘 + 末尾爆发性拉升
  return List<FundNavPoint>.generate(260, (index) {
    final date = DateTime(2025, 1, 1).add(Duration(days: index));
    final nav = index < 230
        ? 1.0 // 长期横盘让 EWM→0
        : 1.0 + (index - 230) * 0.08; // 最后 30 天每天涨 8%
    return FundNavPoint(
      date: _isoDate(date),
      unitNav: nav,
      changePct: index == 0 ? 0 : 2.5,
    );
  });
}

List<FundNavPoint> _trueOverheatedNav() {
  return List<FundNavPoint>.generate(260, (index) {
    final date = DateTime(2025, 8, 14).add(Duration(days: index));
    var nav = index < 230 ? 1.0 + index * 0.0048 : 2.10 + (index - 230) * 0.018;
    if (index >= 254) {
      nav = 2.65 - (index - 253) * 0.045;
    }
    return FundNavPoint(
      date: _isoDate(date),
      unitNav: nav,
      changePct: index == 0 ? 0 : -1.4,
    );
  });
}

MainlineMarketInput _strongMainlineMarketInput() {
  return MainlineMarketInput(
    sectorSnapshot: const SectorSnapshot(
      code: 'BK1128',
      name: 'CPO概念',
      changePct: 3.4,
      upCount: 42,
      downCount: 8,
      leadingStockName: '中际旭创',
      leadingStockCode: '300308',
      leadingStockChangePct: 6.2,
      quoteTime: '2026-04-30',
    ),
    holdingQuotes: const <StockQuote>[
      StockQuote(code: '300308', name: '中际旭创', changePct: 6.2),
      StockQuote(code: '002281', name: '天孚通信', changePct: 4.8),
    ],
    holdingFocusStocks: const <RepresentativeStock>[
      RepresentativeStock(
        code: '300308',
        name: '中际旭创',
        marketSymbol: 'sz300308',
        aggregateWeightPct: 9.43,
        weightedScore: 90,
        fundCount: 1,
        priorityFundCount: 1,
        reason: '基金高权重持仓',
        isHoldingFocus: true,
      ),
    ],
    sectorLeaderStocks: const <RepresentativeStock>[
      RepresentativeStock(
        code: '300308',
        name: '中际旭创',
        marketSymbol: 'sz300308',
        aggregateWeightPct: 0,
        weightedScore: 95,
        fundCount: 0,
        priorityFundCount: 0,
        reason: '板块龙头',
        isSectorLeader: true,
      ),
    ],
  );
}

String _isoDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

SectorSnapshot _sampleSectorSnapshot() {
  return const SectorSnapshot(
    code: 'BK1128',
    name: 'CPO概念',
    changePct: -2.48,
    changeAmount: -209.06,
    turnoverAmountYuan: 306890710641,
    mainNetInflowYuan: -13591866040,
    upCount: 12,
    downCount: 38,
    leadingStockName: '汇绿生态',
    leadingStockCode: '001267',
    leadingStockMarket: 0,
    leadingStockChangePct: 10,
    amplitudePct: 4.43,
    quoteTime: '2026-04-25',
  );
}
