import 'models.dart';
import 'services.dart';

const List<FundSearchItem> demoFundSearchItems = <FundSearchItem>[
  FundSearchItem(
    code: '018957',
    name: '中航机遇领航混合发起C',
    type: '混合型-偏股',
    company: '中航基金',
    manager: '韩浩, 王森',
    latestNav: 4.8592,
    latestNavDate: '2026-04-22',
  ),
  FundSearchItem(
    code: '320007',
    name: '诺安成长混合',
    type: '混合型',
    company: '诺安基金',
    manager: '蔡嵩松',
    latestNav: 1.8820,
    latestNavDate: '2026-04-22',
  ),
  FundSearchItem(
    code: '017813',
    name: '永赢先进制造智选混合发起A',
    type: '混合型-偏股',
    company: '永赢基金',
    manager: '张璐',
    latestNav: 1.2634,
    latestNavDate: '2026-04-22',
  ),
];

const Map<String, FundSnapshot> demoFundSnapshots = <String, FundSnapshot>{
  '018957': FundSnapshot(
    code: '018957',
    name: '中航机遇领航混合发起C',
    type: '混合型-偏股',
    company: '中航基金',
    manager: '韩浩, 王森',
    latestNav: 4.8592,
    latestNavDate: '2026-04-22',
    estimatedNav: 4.7438,
    estimatedChangePct: -2.37,
    estimateTime: '2026-04-23 14:25',
    oneMonthReturn: 31.13,
    reportDate: '2026-03-31',
    holdings: <FundHolding>[
      FundHolding(stockCode: '300502', stockName: '新易盛', weightPct: 9.75),
      FundHolding(stockCode: '300308', stockName: '中际旭创', weightPct: 8.11),
      FundHolding(stockCode: '688313', stockName: '仕佳光子', weightPct: 3.62),
    ],
    navHistory: <FundNavPoint>[
      FundNavPoint(date: '2026-04-22', unitNav: 4.8592, changePct: 3.91),
      FundNavPoint(date: '2026-04-21', unitNav: 4.6763, changePct: -0.78),
      FundNavPoint(date: '2026-04-18', unitNav: 4.7132, changePct: 1.14),
    ],
  ),
  '320007': FundSnapshot(
    code: '320007',
    name: '诺安成长混合',
    type: '混合型',
    company: '诺安基金',
    manager: '蔡嵩松',
    latestNav: 1.8820,
    latestNavDate: '2026-04-22',
    estimatedNav: 1.9012,
    estimatedChangePct: 1.02,
    estimateTime: '2026-04-23 14:25',
    oneMonthReturn: 5.24,
    reportDate: '2026-03-31',
    holdings: <FundHolding>[
      FundHolding(stockCode: '688313', stockName: '仕佳光子', weightPct: 4.20),
      FundHolding(stockCode: '300308', stockName: '中际旭创', weightPct: 2.11),
    ],
    navHistory: <FundNavPoint>[
      FundNavPoint(date: '2026-04-22', unitNav: 1.8820, changePct: 0.35),
      FundNavPoint(date: '2026-04-21', unitNav: 1.8754, changePct: -0.41),
    ],
  ),
  '017813': FundSnapshot(
    code: '017813',
    name: '永赢先进制造智选混合发起A',
    type: '混合型-偏股',
    company: '永赢基金',
    manager: '张璐',
    latestNav: 1.2634,
    latestNavDate: '2026-04-22',
    estimatedNav: 1.2711,
    estimatedChangePct: 0.61,
    estimateTime: '2026-04-23 14:25',
    oneMonthReturn: 8.73,
    reportDate: '2026-03-31',
    holdings: <FundHolding>[
      FundHolding(stockCode: '300502', stockName: '新易盛', weightPct: 5.08),
      FundHolding(stockCode: '600584', stockName: '长电科技', weightPct: 3.27),
    ],
    navHistory: <FundNavPoint>[
      FundNavPoint(date: '2026-04-22', unitNav: 1.2634, changePct: 0.82),
      FundNavPoint(date: '2026-04-21', unitNav: 1.2531, changePct: -0.12),
    ],
  ),
};

const List<StockQuote> demoQuotes = <StockQuote>[
  StockQuote(
    code: '300308',
    name: '中际旭创',
    currentPrice: 897.96,
    previousClose: 886.61,
    changePct: 1.28,
    changeAmount: 11.35,
    tradeAmountYuan: 26774674166,
    quoteTime: '14:57:31',
  ),
  StockQuote(
    code: '300502',
    name: '新易盛',
    currentPrice: 124.51,
    previousClose: 120.64,
    changePct: 3.21,
    changeAmount: 3.87,
    tradeAmountYuan: 12543890032,
    quoteTime: '14:57:31',
  ),
  StockQuote(
    code: '688313',
    name: '仕佳光子',
    currentPrice: 32.14,
    previousClose: 32.89,
    changePct: -2.28,
    changeAmount: -0.75,
    tradeAmountYuan: 2135478021,
    quoteTime: '14:57:31',
  ),
];

const List<NewsSignal> demoSignals = <NewsSignal>[
  NewsSignal(
    title: '中际旭创发布年度权益分派实施公告',
    source: '巨潮资讯',
    publishedAt: '2026-04-22T12:00:00',
    url: 'https://static.cninfo.com.cn/finalpage/2026-04-22/1225145429.PDF',
    credibility: '【已公告】',
    targetCode: '300308',
    targetName: '中际旭创',
    summary: '分红公告已落地，属于正式披露信息。',
  ),
  NewsSignal(
    title: '新易盛成交额放大，资金继续围绕 CPO 核心标的集中',
    source: '东方财富',
    publishedAt: '2026-04-23T14:30:00',
    url: 'https://quote.eastmoney.com/sz300502.html',
    credibility: '【媒体报道·东方财富】',
    targetCode: '300502',
    targetName: '新易盛',
    summary: '盘中成交额继续放大，短线情绪保持活跃。',
  ),
];

const SectorSnapshot demoSectorSnapshot = SectorSnapshot(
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
);

const CpoBrief demoBrief = CpoBrief(
  engine: '规则引擎',
  generatedAtIso: '2026-04-23T14:30:00',
  majorUpdate: '本期无重大突发更新。',
  corePoints: <CorePoint>[
    CorePoint(
      judgement: '龙头股仍是本轮景气度锚，资金没有明显离开 CPO 主线。',
      event: '中际旭创维持强势，公告级信息仍偏正面。',
      logic: '正式披露与资金表现共振，板块主线未见明显松动。',
      sourceLabel: '【已公告】',
      sourceUrl:
          'https://static.cninfo.com.cn/finalpage/2026-04-22/1225145429.PDF',
    ),
    CorePoint(
      judgement: '资金风格仍偏向集中交易，二线弹性标的波动更大。',
      event: '新易盛成交额继续放大，仕佳光子短线承压。',
      logic: '说明当前更像围绕核心资产做结构性博弈，而不是全面扩散。',
      sourceLabel: '【媒体报道·东方财富】',
      sourceUrl: 'https://quote.eastmoney.com/sz300502.html',
    ),
  ],
  marketOverview: '跟踪股平均涨跌幅约 +0.74%，核心股偏强但板块内部继续分化。',
  stockMoves: <StockMove>[
    StockMove(
      code: '300502',
      name: '新易盛',
      summary: '+3.21% / 成交额 125.4 亿元',
      judgement: '短线资金继续偏好高弹性龙头，情绪仍偏热。',
    ),
    StockMove(
      code: '300308',
      name: '中际旭创',
      summary: '+1.28% / 成交额 267.7 亿元',
      judgement: '主线锚仍稳，公告与成交配合度较好。',
    ),
    StockMove(
      code: '688313',
      name: '仕佳光子',
      summary: '-2.28% / 成交额 21.4 亿元',
      judgement: '分歧仍在，板块内高波动特征没有结束。',
    ),
  ],
  companyProgress: CompanyProgress(
    performanceDelivery: '中际旭创出现公告级新增信息，属于已落地催化。',
    productIteration: '1.6T/3.2T 仍是市场聚焦方向，但本期新增验证有限。',
    customerValidation: '暂无公告级客户验证新增信息。',
    massProduction: '量产逻辑仍围绕龙头兑现能力展开。',
  ),
  policyIndustry: '本期暂无新增政策催化，市场更偏交易产业景气与业绩兑现。',
  fundObservations: <FundObservation>[
    FundObservation(
      code: '018957',
      name: '中航机遇领航混合发起C',
      disclosedInfo: '最新净值 4.8592（2026-04-22）',
      impact: '受益',
      rationale: '组合与核心 CPO 标的重合度较高，能较直接映射板块弹性。',
      basis: '【推断·高置信度】因为前排持仓与当前主线龙头重合度较高。',
    ),
  ],
  outlook: InvestmentOutlook(
    shortTerm: '短期催化仍在，但内部轮动加快，节奏比方向更重要。',
    midTerm: '中期逻辑尚未破坏，仍需继续跟踪订单兑现与业绩释放。',
    risks: '估值过高、交易拥挤，以及量产进度不及预期。',
  ),
  sentiment: BriefSentiment.bullish,
  coreReason: '核心龙头继续承担景气度锚，资金没有系统性撤离主线。',
  maxRisk: '高拥挤交易下，一旦业绩兑现弱于预期，波动会明显放大。',
  aiAnalysisMarkdown:
      '## AI分析\n\n- 当前更值得重视的是龙头公告级催化能否继续过渡到订单和量产兑现。\n- 018957 的组合弹性仍较高，若主线继续强化，基金端通常会同步受益；若情绪交易降温，回撤也会更直接。',
);

class DemoFundRepository implements FundRepository {
  @override
  Future<FundSnapshot> fetchSnapshot(
    String code, {
    String? fallbackName,
  }) async {
    final snapshot = demoFundSnapshots[code];
    if (snapshot != null) {
      return snapshot;
    }
    final name = fallbackName?.trim().isNotEmpty == true
        ? fallbackName!.trim()
        : '演示基金 $code';
    return FundSnapshot(
      code: code,
      name: name,
      type: '基金',
      company: '演示数据',
      manager: 'Web 演示模式',
      latestNav: null,
      latestNavDate: null,
      estimatedNav: null,
      estimatedChangePct: null,
      estimateTime: null,
      oneMonthReturn: null,
      reportDate: null,
      holdings: const <FundHolding>[],
      navHistory: const <FundNavPoint>[],
    );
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
    final keyword = query.trim();
    if (keyword.isEmpty) {
      return const <FundSearchItem>[];
    }
    final results = demoFundSearchItems.where((item) {
      return item.code.contains(keyword) ||
          item.name.contains(keyword) ||
          item.company.contains(keyword);
    }).toList();
    results.sort((left, right) {
      final leftExact = left.code == keyword || left.name == keyword;
      final rightExact = right.code == keyword || right.name == keyword;
      if (leftExact != rightExact) {
        return leftExact ? -1 : 1;
      }
      return left.code.compareTo(right.code);
    });
    if (results.isNotEmpty) {
      return results;
    }
    if (RegExp(r'^\d{6}$').hasMatch(keyword)) {
      return <FundSearchItem>[
        FundSearchItem(
          code: keyword,
          name: '演示基金 $keyword',
          type: '基金',
          company: '演示数据',
          manager: 'Web 演示模式',
        ),
      ];
    }
    return const <FundSearchItem>[];
  }
}

class DemoBriefRepository implements BriefRepository {
  DemoBriefRepository({required FundRepository fundRepository})
    : _fundRepository = fundRepository;

  final FundRepository _fundRepository;

  @override
  Future<BriefBundle> buildBrief(
    ApiSettings settings,
    List<TrackedFund> trackedFunds,
    SectorConfig sectorConfig, {
    void Function(AiAnalysisProgress progress)? onProgress,
  }) async {
    final snapshots = <String, FundSnapshot>{};
    for (final fund in trackedFunds) {
      onProgress?.call(
        AiAnalysisProgress(
          phase: AiAnalysisPhase.collectingData,
          progress: 0.24,
          title: '采集基金快照',
          detail: '正在读取 ${fund.code} ${fund.name} 的演示基金材料。',
        ),
      );
      final snapshot = await _fundRepository.fetchSnapshot(
        fund.code,
        fallbackName: fund.name,
      );
      snapshots[fund.code] = snapshot;
    }
    return BriefBundle(
      brief: demoBrief,
      quotes: demoQuotes,
      signals: demoSignals,
      fundSnapshots: snapshots,
      sectorSnapshot: demoSectorSnapshot,
      warnings: const <String>['浏览器版使用演示数据，不直接调用第三方基金与行情接口。'],
    );
  }
}
