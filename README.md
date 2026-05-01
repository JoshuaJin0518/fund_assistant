# Fund Assistant

基金助手是一个 Flutter 投研辅助应用，用公开基金、行情、新闻公告、基金吧社区情绪和可选 OpenAI 兼容模型生成结构化简报。

## 功能边界

- 支持 CPO、半导体、纳斯达克、商业航天等板块工作区。
- 支持跟踪多只基金、标记重点基金、维护持仓成本和查看重仓股行情。
- 未配置模型时使用规则引擎；配置模型后使用“规则基线 + 模型增强”。
- 模型输出优先采用结构化 JSON，旧 Markdown 输出仍兼容。
- 简报会显示数据质量、来源状态、社区情绪可用性和模型搜索状态。
- 所有结论仅用于观察和复盘，不构成投资建议或收益承诺。

## 数据源

- 基金净值、估值、持仓：东方财富公开接口。
- 板块、个股行情和公告新闻：东方财富、腾讯财经、Nasdaq 公开接口。
- 社区情绪：东方财富基金吧公开帖子和回复；浏览器 Web 端暂不直接抓取基金吧 HTML。
- 模型增强：用户自行配置 OpenAI 兼容 Base URL、API Key 和 Model。

公开接口可能变更、限流或返回缺字段。应用会保留部分成功结果，并在简报中标记降级状态。

## 运行

```bash
flutter pub get
flutter run -d chrome
```

常用检查：

```bash
flutter analyze
flutter test
```

## 本地 LLM 代理

Web 端直接请求第三方模型服务时可能遇到 CORS。可启动本地代理：

```bash
dart run bin/llm_proxy.dart
```

默认监听 `http://127.0.0.1:8787`，应用 Base URL 填 `http://127.0.0.1:8787/v1`。

可通过环境变量覆盖：

- `LLM_PROXY_PORT`
- `LLM_UPSTREAM`

## 隐私与安全

API Key 通过 `flutter_secure_storage` 单独保存；普通配置、基金列表、缓存简报和追问记录保存在本地偏好存储中。请不要把个人 API Key、真实持仓截图或本地日志提交到仓库。
