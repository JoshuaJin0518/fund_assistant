part of '../services.dart';

abstract class AppStore {
  Future<AppThemePreset> loadAppThemePreset();

  Future<void> saveAppThemePreset(AppThemePreset preset);

  Future<InvestmentSector> loadActiveSector();

  Future<void> saveActiveSector(InvestmentSector sector);

  Future<ApiSettings> loadApiSettings();

  Future<void> saveApiSettings(ApiSettings settings);

  Future<List<TrackedFund>> loadTrackedFunds({
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<void> saveTrackedFunds(
    List<TrackedFund> funds, {
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<Map<String, FundSnapshot>> loadFundSnapshots({
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<void> saveFundSnapshots(
    Map<String, FundSnapshot> snapshots, {
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<Map<String, FundPosition>> loadFundPositions({
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<void> saveFundPositions(
    Map<String, FundPosition> positions, {
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<String?> loadMainlineSelectedFundCode({
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<void> saveMainlineSelectedFundCode(
    String? code, {
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<CpoBrief?> loadCachedBrief({
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<void> saveCachedBrief(
    CpoBrief? brief, {
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<StockMarketCache?> loadCachedStockMarket({
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<void> saveCachedStockMarket(
    StockMarketCache? cache, {
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<List<BriefChatMessage>> loadBriefChatMessages({
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<void> saveBriefChatMessages(
    List<BriefChatMessage> messages, {
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<List<BriefChatSession>> loadBriefChatSessions({
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<void> saveBriefChatSessions(
    List<BriefChatSession> sessions, {
    InvestmentSector sector = InvestmentSector.cpo,
  });

  Future<EtfFlowSnapshotSummary?> loadCachedEtfFlowSnapshotSummary();

  Future<void> saveCachedEtfFlowSnapshotSummary(
    EtfFlowSnapshotSummary? summary,
  );

  Future<Map<String, EtfShareBaseline>> loadEtfShareBaselines();

  Future<void> saveEtfShareBaselines(Map<String, EtfShareBaseline> baselines);
}

abstract class FundRepository {
  Future<List<FundSearchItem>> searchFunds(String query);

  Future<FundSnapshot> fetchSnapshot(String code, {String? fallbackName});

  Future<FundSnapshot> fetchRealtimeEstimate(
    String code, {
    String? fallbackName,
  });
}

abstract class BriefRepository {
  Future<BriefBundle> buildBrief(
    ApiSettings settings,
    List<TrackedFund> trackedFunds,
    SectorConfig sectorConfig, {
    void Function(AiAnalysisProgress progress)? onProgress,
  });
}

abstract class EtfFlowRepository {
  Future<EtfFlowSnapshot> fetchSnapshot({
    Map<String, EtfShareBaseline> shareBaselines =
        const <String, EtfShareBaseline>{},
    EtfFlowFetchProfile? fetchProfile,
  });
}

class SharedPrefsAppStore implements AppStore {
  static const String _themePresetKey = 'app_theme_preset_v1';
  static const String _activeSectorKey = 'active_sector_v1';
  static const String _settingsKey = 'api_settings_v2';
  static const String _legacySettingsKey = 'api_settings_v1';
  static const String _fundsKey = 'tracked_funds_v1';
  static const String _snapshotsKey = 'fund_snapshots_v1';
  static const String _positionsKey = 'fund_positions_v1';
  static const String _briefKey = 'cached_brief_v1';
  static const String _sectorFundsPrefix = 'tracked_funds_v2_';
  static const String _sectorSnapshotsPrefix = 'fund_snapshots_v2_';
  static const String _sectorPositionsPrefix = 'fund_positions_v2_';
  static const String _sectorMainlineSelectedPrefix =
      'mainline_selected_fund_v1_';
  static const String _sectorBriefPrefix = 'cached_brief_v2_';
  static const String _sectorStockMarketPrefix = 'stock_market_cache_v1_';
  static const String _sectorBriefChatPrefix = 'brief_chat_v1_';
  static const String _sectorBriefChatSessionsPrefix =
      'brief_chat_sessions_v1_';
  static const String _etfFlowSummaryKey = 'etf_flow_summary_v7';
  static const String _etfShareBaselinesKey = 'etf_share_baselines_v1';
  static const String _legacyApiKeySecureKey = 'api_key_v1';
  static const String _apiKeySecurePrefix = 'api_key_v2_';
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  Future<SharedPreferences> get _prefs async => SharedPreferences.getInstance();

  @override
  Future<AppThemePreset> loadAppThemePreset() async {
    final prefs = await _prefs;
    return appThemePresetFromId(prefs.getString(_themePresetKey));
  }

  @override
  Future<void> saveAppThemePreset(AppThemePreset preset) async {
    final prefs = await _prefs;
    await prefs.setString(_themePresetKey, appThemePresetId(preset));
  }

  @override
  Future<InvestmentSector> loadActiveSector() async {
    final prefs = await _prefs;
    return investmentSectorFromId(prefs.getString(_activeSectorKey));
  }

  @override
  Future<void> saveActiveSector(InvestmentSector sector) async {
    final prefs = await _prefs;
    await prefs.setString(_activeSectorKey, investmentSectorId(sector));
  }

  @override
  Future<ApiSettings> loadApiSettings() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_settingsKey);
    final legacyRaw = raw == null ? prefs.getString(_legacySettingsKey) : null;
    final legacyApiKey =
        await _secureStorage.read(key: _legacyApiKeySecureKey) ?? '';
    final persistedRaw = raw ?? legacyRaw;
    if (persistedRaw == null || persistedRaw.isEmpty) {
      final profile = ApiProfile(
        id: ApiSettings.defaultProfileId,
        name: '默认 API',
        apiKey: legacyApiKey,
      );
      return ApiSettings.fromProfiles(
        profiles: <ApiProfile>[profile],
        activeProfileId: profile.id,
      );
    }
    final settings = ApiSettings.fromJson(
      Map<String, dynamic>.from(jsonDecode(persistedRaw) as Map),
    );
    final profiles = settings.effectiveProfiles;
    final hydratedProfiles = <ApiProfile>[];
    for (final profile in profiles) {
      var apiKey =
          await _secureStorage.read(key: _apiKeySecureKey(profile.id)) ?? '';
      if (apiKey.isEmpty && profile.apiKey.trim().isNotEmpty) {
        apiKey = profile.apiKey.trim();
        await _secureStorage.write(
          key: _apiKeySecureKey(profile.id),
          value: apiKey,
        );
      }
      if (apiKey.isEmpty &&
          profile.id == ApiSettings.defaultProfileId &&
          legacyApiKey.isNotEmpty) {
        apiKey = legacyApiKey;
        await _secureStorage.write(
          key: _apiKeySecureKey(profile.id),
          value: apiKey,
        );
      }
      hydratedProfiles.add(profile.copyWith(apiKey: apiKey));
    }
    return ApiSettings.fromProfiles(
      profiles: hydratedProfiles,
      activeProfileId: settings.activeProfileId,
      promptStyle: settings.promptStyle,
    );
  }

  @override
  Future<void> saveApiSettings(ApiSettings settings) async {
    final prefs = await _prefs;
    final previousProfiles = await _loadPersistedProfiles(prefs);
    final profiles = settings.effectiveProfiles;
    await prefs.setString(
      _settingsKey,
      jsonEncode(
        ApiSettings.fromProfiles(
          profiles: profiles,
          activeProfileId: settings.activeProfileId,
          promptStyle: settings.promptStyle,
        ).toJson(includeApiKeys: false),
      ),
    );
    for (final profile in profiles) {
      if (profile.apiKey.trim().isEmpty) {
        await _secureStorage.delete(key: _apiKeySecureKey(profile.id));
      } else {
        await _secureStorage.write(
          key: _apiKeySecureKey(profile.id),
          value: profile.apiKey,
        );
      }
    }
    final activeIds = profiles.map((profile) => profile.id).toSet();
    for (final profile in previousProfiles) {
      if (!activeIds.contains(profile.id)) {
        await _secureStorage.delete(key: _apiKeySecureKey(profile.id));
      }
    }
  }

  String _apiKeySecureKey(String profileId) => '$_apiKeySecurePrefix$profileId';

  Future<List<ApiProfile>> _loadPersistedProfiles(
    SharedPreferences prefs,
  ) async {
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) {
      return const <ApiProfile>[];
    }
    final settings = ApiSettings.fromJson(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
    return settings.effectiveProfiles;
  }

  @override
  Future<List<TrackedFund>> loadTrackedFunds({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final raw =
        prefs.getString(_sectorKey(_sectorFundsPrefix, sector)) ??
        (sector == InvestmentSector.cpo ? prefs.getString(_fundsKey) : null);
    if (raw == null || raw.isEmpty) {
      return const <TrackedFund>[];
    }
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map>()
        .map((entry) => TrackedFund.fromJson(Map<String, dynamic>.from(entry)))
        .toList();
  }

  @override
  Future<void> saveTrackedFunds(
    List<TrackedFund> funds, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    await prefs.setString(
      _sectorKey(_sectorFundsPrefix, sector),
      jsonEncode(funds.map((fund) => fund.toJson()).toList()),
    );
  }

  @override
  Future<Map<String, FundSnapshot>> loadFundSnapshots({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final raw =
        prefs.getString(_sectorKey(_sectorSnapshotsPrefix, sector)) ??
        (sector == InvestmentSector.cpo
            ? prefs.getString(_snapshotsKey)
            : null);
    if (raw == null || raw.isEmpty) {
      return <String, FundSnapshot>{};
    }
    final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    final snapshots = <String, FundSnapshot>{};
    decoded.forEach((key, value) {
      if (value is Map) {
        snapshots[key] = FundSnapshot.fromJson(
          Map<String, dynamic>.from(value),
        );
      }
    });
    return snapshots;
  }

  @override
  Future<void> saveFundSnapshots(
    Map<String, FundSnapshot> snapshots, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final encoded = <String, dynamic>{
      for (final entry in snapshots.entries) entry.key: entry.value.toJson(),
    };
    await prefs.setString(
      _sectorKey(_sectorSnapshotsPrefix, sector),
      jsonEncode(encoded),
    );
  }

  @override
  Future<Map<String, FundPosition>> loadFundPositions({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final raw =
        prefs.getString(_sectorKey(_sectorPositionsPrefix, sector)) ??
        (sector == InvestmentSector.cpo
            ? prefs.getString(_positionsKey)
            : null);
    if (raw == null || raw.isEmpty) {
      return <String, FundPosition>{};
    }
    final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    final positions = <String, FundPosition>{};
    decoded.forEach((key, value) {
      if (value is Map) {
        positions[key] = FundPosition.fromJson(
          Map<String, dynamic>.from(value),
        );
      }
    });
    return positions;
  }

  @override
  Future<void> saveFundPositions(
    Map<String, FundPosition> positions, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final encoded = <String, dynamic>{
      for (final entry in positions.entries) entry.key: entry.value.toJson(),
    };
    await prefs.setString(
      _sectorKey(_sectorPositionsPrefix, sector),
      jsonEncode(encoded),
    );
  }

  @override
  Future<String?> loadMainlineSelectedFundCode({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final raw = prefs.getString(
      _sectorKey(_sectorMainlineSelectedPrefix, sector),
    );
    final code = raw?.trim() ?? '';
    return code.isEmpty ? null : code;
  }

  @override
  Future<void> saveMainlineSelectedFundCode(
    String? code, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final key = _sectorKey(_sectorMainlineSelectedPrefix, sector);
    final normalized = code?.trim() ?? '';
    if (normalized.isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, normalized);
  }

  @override
  Future<CpoBrief?> loadCachedBrief({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final raw =
        prefs.getString(_sectorKey(_sectorBriefPrefix, sector)) ??
        (sector == InvestmentSector.cpo ? prefs.getString(_briefKey) : null);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      return CpoBrief.decode(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveCachedBrief(
    CpoBrief? brief, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final key = _sectorKey(_sectorBriefPrefix, sector);
    if (brief == null) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, brief.encode());
  }

  @override
  Future<StockMarketCache?> loadCachedStockMarket({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final raw = prefs.getString(_sectorKey(_sectorStockMarketPrefix, sector));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final cache = StockMarketCache.decode(raw);
      return cache.hasData ? cache : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveCachedStockMarket(
    StockMarketCache? cache, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final key = _sectorKey(_sectorStockMarketPrefix, sector);
    if (cache == null || !cache.hasData) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, cache.encode());
  }

  @override
  Future<List<BriefChatMessage>> loadBriefChatMessages({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final raw = prefs.getString(_sectorKey(_sectorBriefChatPrefix, sector));
    if (raw == null || raw.isEmpty) {
      return const <BriefChatMessage>[];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map(
            (entry) =>
                BriefChatMessage.fromJson(Map<String, dynamic>.from(entry)),
          )
          .where((message) => message.id.trim().isNotEmpty)
          .toList();
    } catch (_) {
      return const <BriefChatMessage>[];
    }
  }

  @override
  Future<void> saveBriefChatMessages(
    List<BriefChatMessage> messages, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    await prefs.setString(
      _sectorKey(_sectorBriefChatPrefix, sector),
      jsonEncode(messages.map((message) => message.toJson()).toList()),
    );
  }

  @override
  Future<List<BriefChatSession>> loadBriefChatSessions({
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final raw = prefs.getString(
      _sectorKey(_sectorBriefChatSessionsPrefix, sector),
    );
    if (raw == null || raw.isEmpty) {
      final legacyMessages = await loadBriefChatMessages(sector: sector);
      if (legacyMessages.isEmpty) {
        return const <BriefChatSession>[];
      }
      final latestMessageTime = legacyMessages
          .map((message) => message.createdAt)
          .fold<DateTime>(
            legacyMessages.first.createdAt,
            (latest, current) => current.isAfter(latest) ? current : latest,
          );
      return <BriefChatSession>[
        BriefChatSession(
          id: 'legacy_${latestMessageTime.microsecondsSinceEpoch}',
          sector: sector,
          briefGeneratedAtIso: latestMessageTime.toIso8601String(),
          messages: legacyMessages,
          updatedAtIso: latestMessageTime.toIso8601String(),
        ),
      ];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final sessions = decoded
          .whereType<Map>()
          .map(
            (entry) =>
                BriefChatSession.fromJson(Map<String, dynamic>.from(entry)),
          )
          .where((session) => session.id.trim().isNotEmpty)
          .toList();
      sessions.sort((left, right) => right.updatedAt.compareTo(left.updatedAt));
      return sessions;
    } catch (_) {
      return const <BriefChatSession>[];
    }
  }

  @override
  Future<void> saveBriefChatSessions(
    List<BriefChatSession> sessions, {
    InvestmentSector sector = InvestmentSector.cpo,
  }) async {
    final prefs = await _prefs;
    final normalized = _sortBriefChatSessions(
      sessions,
    ).take(20).map((session) => session.toJson()).toList();
    await prefs.setString(
      _sectorKey(_sectorBriefChatSessionsPrefix, sector),
      jsonEncode(normalized),
    );
  }

  @override
  Future<EtfFlowSnapshotSummary?> loadCachedEtfFlowSnapshotSummary() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_etfFlowSummaryKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      return EtfFlowSnapshotSummary.decode(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveCachedEtfFlowSnapshotSummary(
    EtfFlowSnapshotSummary? summary,
  ) async {
    final prefs = await _prefs;
    if (summary == null) {
      await prefs.remove(_etfFlowSummaryKey);
      return;
    }
    await prefs.setString(_etfFlowSummaryKey, summary.encode());
  }

  @override
  Future<Map<String, EtfShareBaseline>> loadEtfShareBaselines() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_etfShareBaselinesKey);
    if (raw == null || raw.isEmpty) {
      return <String, EtfShareBaseline>{};
    }
    try {
      final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final baselines = <String, EtfShareBaseline>{};
      decoded.forEach((key, value) {
        if (value is Map) {
          final baseline = EtfShareBaseline.fromJson(
            Map<String, dynamic>.from(value),
          );
          final code = baseline.code.trim().isEmpty ? key : baseline.code;
          if (code.trim().isNotEmpty && baseline.estimatedShares > 0) {
            baselines[code] = baseline;
          }
        }
      });
      return baselines;
    } catch (_) {
      return <String, EtfShareBaseline>{};
    }
  }

  @override
  Future<void> saveEtfShareBaselines(
    Map<String, EtfShareBaseline> baselines,
  ) async {
    final prefs = await _prefs;
    if (baselines.isEmpty) {
      await prefs.remove(_etfShareBaselinesKey);
      return;
    }
    final encoded = <String, dynamic>{
      for (final entry in baselines.entries) entry.key: entry.value.toJson(),
    };
    await prefs.setString(_etfShareBaselinesKey, jsonEncode(encoded));
  }

  String _sectorKey(String prefix, InvestmentSector sector) {
    return '$prefix${investmentSectorId(sector)}';
  }
}

List<BriefChatSession> _sortBriefChatSessions(List<BriefChatSession> sessions) {
  return List<BriefChatSession>.from(sessions)
    ..sort((left, right) => right.updatedAt.compareTo(left.updatedAt));
}
