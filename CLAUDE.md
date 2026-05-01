# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
flutter pub get          # Install dependencies
flutter run -d chrome    # Run as web app (primary target)
flutter analyze          # Static analysis
flutter test             # Run all tests
dart run bin/llm_proxy.dart  # Start local LLM proxy for CORS workaround (default :8787)
```

Set env vars `LLM_PROXY_PORT` and `LLM_UPSTREAM` to override the proxy.

## Architecture

This is a **Flutter web/desktop** fund research assistant (基金助手) targeting Chinese A-share market data. The entire app code is organized in `lib/` using Dart part-files (single-library structure, all files under `lib/src/` are `part of` either `main.dart`, `models.dart`, or `services.dart`).

### Library structure

- **`lib/main.dart`** — Entry point, theme system (`_AppPalette` with 3 presets: skyBlue/mono/dark), 5-tab navigation shell (Brief/个股/基金/功能/设置). Contains all UI (`part 'src/ui/...'`).
- **`lib/src/models.dart`** — All data models, enums (InvestmentSector, BriefSentiment, AppThemePreset, PromptStyle, DataQuality), sector configs, and utility functions.
- **`lib/src/services.dart`** — All service classes via part directives:
  - `prompt.dart` — LLM prompt templates for brief generation
  - `brief_parser.dart` — Parse structured JSON + legacy Markdown briefs
  - `store.dart` — `AppStore` persistence (shared_preferences + flutter_secure_storage for API keys)
  - `eastmoney_fund_repository.dart` — `FundRepository` fetching from East Money public APIs
  - `fund_community_repository.dart` — Community sentiment from 东方财富基金吧
  - `market_service.dart` — `CpoMarketService` for sector/stock market data
  - `llm_service.dart` — `OpenAiCompatibleLlmService` for AI-enhanced briefs
  - `representative_stocks.dart` — Representative stock lists per sector
  - `mainline_signal_service.dart` — `MainlineSignalService`: thematic fund discovery and signal classification (starting/safe/overheated/oversold/watch)
  - `fund_factor_service.dart` — `FundFactorAnalysisService`: swarm-based fund factor analysis (data/risk/theme officers)
  - `live_brief_repository.dart` — `BriefRepository`: live brief generation from all data sources
- **`lib/src/controller.dart`** — `AppController` (ChangeNotifier): central state management, coordinates all services
- **`lib/src/demo_data.dart`** — `DemoFundRepository` / `DemoBriefRepository` for web demo mode (no real API calls)
- **`lib/src/eastmoney_browser.dart`** — Conditional export stub resolving to `_web.dart` (dart:html JSONP) or `_stub.dart`
- **`bin/llm_proxy.dart`** — Standalone HTTP proxy server to bypass CORS when using OpenAI-compatible LLM from web

### Key data flow

1. `AppController` orchestrates all operations and notifies listeners
2. `FundRepository` fetches NAV snapshots, estimates, holdings, search results from East Money
3. `MarketService` loads sector snapshots, stock quotes, news signals
4. `BriefRepository.buildBrief()` collects all data, optionally calls LLM for AI analysis, returns `BriefBundle`
5. `MainlineSignalService.buildMatrix()` analyzes fund NAV history to produce thematic signals (position, trend, risk scores)
6. `FundFactorAnalysisService` produces swarm-based factor analyses for individual funds

### Supported sectors

CPO、半导体(半导体/芯片/集成电路)、纳斯达克、商业航天 — each with its own sector config (`kSectorConfigs`).

### Data sources

- Fund NAV, estimates, holdings: 东方财富 public JSONP APIs
- Sector/stock quotes, news: 东方财富, 腾讯财经, Nasdaq public APIs
- Community sentiment: 东方财富基金吧
- LLM: User-configured OpenAI-compatible endpoint (optional, rule engine fallback)

### Theming

`_AppPalette` is a `ThemeExtension` with 3 presets. Applied via `_paletteForPreset()` and accessed via `_paletteOf(context)`.

### Platform awareness

- Web uses `dart:html` based JSONP loading for East Money APIs (cross-origin)
- Non-web uses stub implementations (desktop builds don't call East Money JSONP)
- Web demo mode uses hardcoded demo data (no real API calls)
