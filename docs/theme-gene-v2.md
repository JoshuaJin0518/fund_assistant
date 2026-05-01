# 主题基因 2.0 功能规格

## Summary

全市场题材发现 → 基金映射 → 证据校验 → 主线排序的完整功能。

**设计原则：题材由市场决定，不由代码预设。** 系统从东财全量板块实时热度中发现强势题材，再用基金名称/持仓/搜索数据做映射和验证。归一化词库（强词、泛词、别名）只负责把同一题材的不同叫法收敛到一个名字，不负责让任何题材上榜。CPO/半导体/商业航天是验证样例，不是特殊待遇——它们上榜只因市场热，市场冷了就自然下去。

- 市场题材来自东财全量概念/行业板块实时热度。
- 手写词库只负责归一化、纠错和噪声过滤，不负责保送任何题材上榜。
- 排序由自选优先级、基金质量、真实表现、主题热度、主题证据综合决定。
- CPO/半导体/商业航天作为验证样例处理：处于市场热区时自然命中；热点切换时系统跟随切换。

---

## Architecture

### 新增组件

```
EastMoneyFundRepository
  └─ 候选发现时调用 MainlineThemeRegistry 拉取板块热度
  └─ 搜索增强路径解析 ZTJJInfo → MainlineCandidateFund.themeHints

MainlineThemeRegistry (独立 service)
  ├─ 主题归一化（名称级 + 证据级）
  ├─ 板块热度拉取 & 缓存 (TTL 60s)
  ├─ 热度评分 (rawHeatScore + boostHeatScore)
  ├─ 噪声过滤
  └─ 冲突消解

mainlineThemeFromText / discoverDynamicTheme (顶级函数)
  └─ 内部委托 MainlineThemeRegistry 单例
  └─ 保留原签名，避免大面积迁移调用点
```

### 全市场板块数据源

- 概念板块：`push2.eastmoney.com/api/qt/clist/get?fs=m:90+t:3`
- 行业板块：`push2.eastmoney.com/api/qt/clist/get?fs=m:90+t:2`
- 字段：`f12(代码),f14(名称),f3(涨跌幅),f6(成交额),f62(主力净流入),f104(涨家数),f105(跌家数),f128(领涨股名),f136(领涨股涨幅),f140(板块类型)`
- 回退 host：`76.push2.eastmoney.com`（已有成熟模式，复用 `_getEastMoneyJson`）

### 行情时段感知

非交易时段（周末、节假日、午休）缓存最后一份板块热度，不再重新拉取。TTL 按时段区分：

- 交易时段（工作日 9:30-11:30、13:00-15:05）：TTL 60s，实时刷新
- 非交易时段：TTL 24h（或直到下一个交易时段开盘），复用最后一份收盘数据
- 无缓存或缓存过期 → 拉取（交易时段返回实时数据，非交易时段返回收盘数据）

---

## Data Model

### 新增：`MarketThemeHeat`

临时中间数据（可带 `toJson` 供诊断，不作为长期业务状态依赖）。

```
MarketThemeHeat {
  String theme             // 归一化主题名
  String boardCode         // 板块代码 (BKxxxx)
  String boardName         // 原始板块名
  double? changePct        // 涨跌幅 f3
  double? turnoverYi       // 成交额(亿) f6
  double? netFlowYi        // 主力净流入(亿) f62
  int? upCount / downCount // 涨/跌家数 f104/f105
  String? leaderName       // 领涨股名 f128
  double? leaderChangePct  // 领涨股涨幅 f136
  double rawHeatScore      // 原始热度分（用于诊断）
  double boostHeatScore    // 排序用热度分: max(0, rawHeatScore)
  MarketThemeHeatState state  // normal | filtered | noData
}

state 枚举说明：
- `normal`：正常板块数据，参与热度排序
- `filtered`：板块名命中噪声词，不作为主线主题（诊断输出中仍可见）
- `noData`：板块代码存在于 registry 但 API 未返回匹配行（板块退市/代码变更/部分响应）
```

`boostHeatScore < 0 → 0`，负热度不压制 fund-only 候选。

语义说明：无板块匹配的 fund-only 候选 `themeHeatScore = 0`，高于负热度板块的基金。设计意图：无市场信号的基金不应比处于下跌板块的基金排得更低。

### 扩展：`MainlineCandidateFund`

增加以下字段，更新 `copyWith`、`toJson`、`fromJson`：

- `List<String> themeHints` — 从 ZTJJInfo.TTYPENAME / OTHERNAME 解析的题材提示
- `double themeHeatScore` — 主题热度分（对应候选主题的 boostHeatScore）
- `double themeEvidenceScore` — 主题证据分（持仓验证/多源确认）
- `int themeConflictCount` — 主题冲突次数（诊断用）

候选合并规则：

| 字段 | 合并策略 |
|---|---|
| `themeHints` | union（去重） |
| `sourceEvidence` | 按 `sourceId\|field\|value\|dataDate` 去重 |
| `themeHeatScore` | 取较高值 |
| `themeEvidenceScore` | 取较高值 |
| `dailyReturn` 等周期回报 | 非 null 优先；双方都有值且时间不同 → 取较晚更新值 |

### 不扩展：`FundSearchItem`

搜索接口的 `ZTJJInfo.TTYPENAME` 和 `OTHERNAME` 只在主线候选构建/增强路径（`enhanceMainlineCandidates`）中解析，直接映射到 `MainlineCandidateFund.themeHints`。

---

## Theme Logic

### 名称级归一

```
CPO 强词: CPO / 光模块 / 光通信模块 / 硅光 / 光芯片 / 光器件 / 800G / 1.6T / 3.2T → CPO
普通: 通信ETF / 通信 → 通信 (不因"通信"泛词升级)
卫星: 卫星互联网 / 星网 / 商业火箭 / 低轨星座 → 商业航天
```

强词优先级高于泛词：同时出现"通信"和"光模块"时优先归 CPO；只有"通信"归通信。

### 证据级纠正

仅在候选基金有持仓数据时执行。无持仓时停留名称级，写入 `partial` quality 的 `MainlineSourceEvidence`（"持仓未拉取，停留名称级主题"）。

- **升级条件**（满足任一即触发）：
  - 同一主题成分命中 ≥ 2 只前十大持仓
  - 命中权重合计 ≥ 12%
  - 单只持仓权重 ≥ 15%（单一重仓即为强证据）
- **示例**：基金名"某某通信混合"，前十大持仓含 新易盛(9%) + 中际旭创(8%) → CPO 持有权重 17% ≥ 12% → 升级到 CPO
- **冲突消解**：按 `名称强词分 + 持仓权重分 + boostHeatScore` 综合最高者
  - 领先 ≥ 10 分 → 采纳高分主题
  - 领先 < 10 分 → 保留原主题，记录冲突证据，`themeConflictCount++`
  - 10 分阈值标记 `TUNE_ME`，后续用诊断数据调参
  - 调参触发条件：通过诊断脚本收集 ≥ 100 条冲突样本后，根据误判率调整阈值（预期合理范围 5-15）

### 噪声过滤

排除板块名包含以下噪声词的板块。过滤后的板块不作为主线主题，但保留在诊断输出中。

```
涨停 / 跌停 / 融资 / 融券 / 重仓 / 增持 / 减持
扭亏 / 预增 / 预减 / 首板 / 连板 / 微盘
```

白名单（完整板块名匹配，不受子串过滤影响）：

```
融资担保 → 保留（真实行业）
```

通用规则：板块名包含噪声子串则排除；完整匹配白名单列表的豁免。噪声词只影响主线主题，不影响诊断输出——诊断脚本仍列出被过滤的板块及其数量。

---

## Scoring & Ranking

### 板块热度公式

```
price   = changePct.clamp(-5, 8) × 8            // clamp(-5,8): A股板块涨跌幅限制±10%，8≈99分位观测值
turnover = min(18, log(turnoverYi + 1) × 4)     // 板块成交额典型范围 1-500亿，log压缩防止成交量主导
flow    = ((netFlowYi / max(turnoverYi, 1)) × 120).clamp(-12, 16)
breadth = ((upRatio - 0.5) × 24).clamp(-10, 12)    // upRatio = upCount / (upCount + downCount)
leader  = max(leaderChangePct, 0).clamp(0, 20) × 0.8

rawHeatScore = price + turnover + flow + breadth + leader
boostHeatScore = rawHeatScore < 0 ? 0 : rawHeatScore
```

预估值参考（用于 mock 数据校准）：CPO 涨 3%、成交额 300 亿、主力净流入 5 亿、涨跌比 40:20、领涨 +8% → price=24 + turnover=12.5 + flow=2 + breadth=6.7 + leader=6.4 = rawHeatScore≈51.6、boostHeatScore≈51.6

### 候选综合评分

```
candidateScore = fundQuality + dailyReturnBoost + themeHeatScore + themeEvidenceScore - dynamicPenalty
```

`TUNE_ME`：`themeHeatScore` 峰值可达 ~60（如 CPO 示例），而 `fundQuality` 范围 0-100，热度分可能主导排序。Phase 3 默认对 `themeHeatScore` 设上限 cap=30，后续根据诊断数据调参。

- `fundQuality` ← `MainlineQualityMetrics.totalQualityScore` (0-100)
- `dailyReturnBoost` ← 当日估值涨跌分（正贡献 ≈ 值 × 1.5，上限 +12；负贡献 ≈ 值 × 0.8，下限 -6）
- `themeHeatScore` ← 候选主题的 `boostHeatScore`
- `themeEvidenceScore` ← 证据级确认 +5、持仓验证 +3、多源确认 +2、无额外证据 0
- `dynamicPenalty` ← 观察题材无板块热度、无多样本确认时生效：-30

### 排序链

1. 重点自选 (priority)
2. 普通自选 (userTracked)
3. 非自选按 `candidateScore` 降序
4. 稳定排序兜底：`candidateOrder`（发现顺序索引，从 0 开始，在 `discoverMainlineCandidates` 中按构建顺序赋值，保留原始发现排名作为最终 tiebreaker）

### Matrix 分桶

保留 `MainlineMatrixBucket` 按 row/column 截取的现有机制。热主题允许连续多只候选进入同一桶，不再执行"每个题材先拿一只"的前排限制。ETF/指数工具型基金的比例限制继续保留。

---

## Candidate Flow

### 主线发现流程

```
discoverMainlineCandidates(limit=120)
  ├─ 1. MainlineThemeRegistry 拉取全市场板块热度（60s 缓存）
  ├─ 2. 基金代码表候选构建
  │     ├─ 构建 FundRankInfo 接口请求 ≈300 只
  │     ├─ 名称/类型 → registry 归一主题
  │     └─ 写入 sourceEvidence：代码表来源
  ├─ 3. 搜索增强候选 (enhanceMainlineCandidates)
  │     ├─ 对候选名称关键词搜索
  │     ├─ 解析 Datas[].ZTJJInfo.TTYPENAME / OTHERNAME → themeHints
  │     └─ 候选合并（同 code 合并, themeHints union）
  └─ 4. 返回候选 + MarketThemeHeat 列表

buildMatrix(trackedFunds, snapshots, candidates, themeHeats)
  ├─ 已合并候选 + 自选 → 去重合并
  ├─ 读取候选的 themeHeatScore / themeEvidenceScore
  ├─ 执行证据级纠正（有持仓数据的候选）
  ├─ 计算综合排序
  └─ 分桶输出
```

### 快照 `dailyReturn` 修复

`_fetchMobileSnapshotBatch` 的 `dailyReturn` 读取链：

```
GSZZL ?? CHANGERATIO ?? NAVCHGRT → 写入 dailyReturn
```

当前 `estimatedChangePct` 已用 `GSZZL ?? CHANGERATIO`。现在 `dailyReturn` 用更宽的三级兜底。两个字段各自拉取（`estimatedChangePct` 用于实时估算，`dailyReturn` 用于主线评分）。

---

## Diagnostics

### 命令

`bin/mainline_theme_diagnostics.dart`

> **序列化稳定性**：诊断脚本依赖 `MarketThemeHeat.toJson` 的字段名和类型。Phase 4 上线后，字段重命名需同步更新诊断脚本。

### 运行方式

优先 `dart run` 模式（HTTP GET 路径，不依赖 `dart:html`），降级用 mock 数据测试诊断逻辑；完整数据诊断需在 `flutter run` debug 模式下通过内置诊断入口使用。

### 输出内容

1. 全市场前 50 热题材（topic / board / rawHeatScore / boostHeatScore / leader）
2. 被过滤的噪声板块列表（板块名 + 命中噪声词 + 数量统计）
3. 候选主题分布（theme / fundCount / avgScore / 最高分候选）
4. 前 40 候选及 `candidateScore` 拆分明细（fundQuality / dailyReturnBoost / themeHeatScore / themeEvidenceScore / dynamicPenalty / 总分）
5. 主题冲突决策记录（候选 code / 冲突主题对 / 分差 / 采纳结果 / TUNE_ME）

---

## Test Plan

### 主题归一 (4 cases)

| 输入 | 期望 | 备注 |
|---|---|---|
| `光通信ETF`、`硅光模块`、`1.6T光模块` | CPO | 强词路径 |
| `通信ETF` | 通信 | 泛词路径 |
| 光模块 ETF + 通信 ETF 同时出现 | 各自归 CPO / 通信 | 互不污染 |
| `卫星互联网`、`星网`、`商业火箭` | 商业航天 | 别名路径 |

### 热度排序 (3 cases)

- Mock 概念/行业板块列表，`boostHeatScore` 高的主题进入前排
- `rawHeatScore < 0` → `boostHeatScore = 0`，不压制 fund-only 候选
- 冷门动态题材（低热度、少样本）不能早于高热度确认主题

### 降级 (2 cases)

- 板块接口超时 → 仍产出基金候选，source status 中市场热度源为 degraded
- 板块接口空响应 → 同上

### 候选合并 (1 case)

- 同一基金来自代码表和搜索接口：`themeHints` union、`sourceEvidence` 合并、`dailyReturn` 取非 null、候选不重复

### 快照解析 (1 case)

- 只有 `NAVCHGRT`（缺 `GSZZL`/`CHANGERATIO`）的主动基金能生成 `dailyReturn`

### 噪声过滤 (2 cases)

| 输入 | 期望 |
|---|---|
| `昨日涨停`、`基金重仓`、`季报扭亏`、`微盘精选` | 不成为主线主题（在诊断输出中可见） |
| `融资融券`（排除）+ `融资担保`（白名单保留） | 融资融券过滤；融资担保保留 |

### 证据级纠正 (1 case)

- mock 持仓包含 CPO 成分 ≥ 12% → 基金主题从"通信"升级到"CPO"，`themeEvidenceScore` 包含验证加分

### 边界/异常 (4 cases)

| 输入 | 期望 |
|---|---|
| 板块列表为空 | 仍产出基金候选，source status 中市场热度源为 degraded |
| 候选基金 0 只 | 空 matrix 输出，无崩溃 |
| `themeHints` 包含噪声词（如 TTYPENAME 含"涨停"） | 噪声词被忽略，不从该 hint 分配主题 |
| `turnoverYi = 0` | `log(0+1) = 0`，turnover 分量为 0，无除零错误 |

---

## Implementation Phases

### Phase 1 — 基础设施

```
MainlineThemeRegistry（归一 + 噪声过滤 + 板块热度拉取 + heatScore 评分）
MarketThemeHeat 模型 + boostHeatScore 公式
行情时段感知缓存 (TTL 60s)
保留 mainlineThemeFromText() / discoverDynamicTheme() 委托 registry 单例
```

Phase 1 有独立诊断脚本可验证排序正确性，不影响已有功能。

### Phase 2 — 候选路径

```
EastMoneyFundRepository: enhanceMainlineCandidates 解析 ZTJJInfo
MainlineCandidateFund 扩展字段 (+toJson/fromJson/copyWith)
候选合并逻辑
_dailyReturn 三级兜底
```

### Phase 3 — 排序集成

```
排序链修改（自选 → candidateScore → candidateOrder）
MainlineSignalService 消费 themeHeatScore / themeEvidenceScore
candidateScore 公式集成
dynamicPenalty 逻辑
```

### Phase 4 — 降级 + 诊断

```
板块源超时/空响应处理
source status degraded 标记
bin/mainline_theme_diagnostics.dart
```
