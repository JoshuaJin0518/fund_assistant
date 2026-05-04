part of '../services.dart';

class OpenAiCompatibleLlmService {
  OpenAiCompatibleLlmService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  Future<String> testConnection(ApiSettings settings) async {
    final endpoint = _normalizeEndpoint(settings.baseUrl);
    final uri = Uri.parse(endpoint);
    final body = <String, dynamic>{
      'model': settings.model,
      'temperature': 0,
      'stream': false,
      'messages': const <Map<String, String>>[
        <String, String>{'role': 'system', 'content': '请只返回一个简短中文短句，表示连接成功。'},
        <String, String>{'role': 'user', 'content': 'ping'},
      ],
    };
    final response = await _postChatCompletions(
      uri,
      settings: settings,
      body: _applyModelCapabilityOptions(body, settings),
      timeout: const Duration(seconds: 20),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (settings.enableWebSearch &&
          _shouldRetryWithoutSearchOptions(response)) {
        final retryResponse = await _postChatCompletions(
          uri,
          settings: settings,
          body: body,
          timeout: const Duration(seconds: 20),
        );
        if (retryResponse.statusCode < 200 || retryResponse.statusCode >= 300) {
          throw Exception(_buildModelHttpError(retryResponse));
        }
        final content = _extractChatCompletionText(retryResponse);
        return '$content（普通连接通过；网页搜索参数被当前上游拒绝，生成简报时会自动回退普通模型输出。）';
      }
      throw Exception(_buildModelHttpError(response));
    }
    return _extractChatCompletionText(response);
  }

  Future<CommunityLabelingResult> generateCommunityInsights({
    required List<FundCommunityInsight> baseInsights,
    required Map<String, List<FundForumPost>> postsByFund,
    required ApiSettings settings,
  }) async {
    if (!settings.isReady || baseInsights.isEmpty) {
      return CommunityLabelingResult(insights: baseInsights);
    }
    final endpoint = _normalizeEndpoint(settings.baseUrl);
    final uri = Uri.parse(endpoint);
    final response = await _postChatCompletions(
      uri,
      settings: settings.copyWith(enableWebSearch: false),
      body: _applyModelCapabilityOptions(<String, dynamic>{
        'model': settings.model,
        'temperature': 0.1,
        'stream': false,
        'messages': <Map<String, String>>[
          <String, String>{
            'role': 'system',
            'content':
                '你是基金社区舆情标注器。只返回严格 JSON，不要 Markdown。评论区内容噪声高，只能标注散户认知和情绪，不能当作基金事实或收益承诺。',
          },
          <String, String>{
            'role': 'user',
            'content': _buildCommunityInsightPrompt(
              baseInsights: baseInsights,
              postsByFund: postsByFund,
            ),
          },
        ],
      }, settings.copyWith(enableWebSearch: false)),
      timeout: const Duration(seconds: 60),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_buildModelHttpError(response));
    }
    return parseCommunityInsightResponse(
      _extractChatCompletionText(response),
      baseInsights: baseInsights,
    );
  }

  Future<EtfFlowDigest> generateEtfFlowDigest({
    required EtfFlowSnapshotSummary summary,
    required ApiSettings settings,
  }) async {
    if (!settings.isReady) {
      return summary.digest;
    }
    final endpoint = _normalizeEndpoint(settings.baseUrl);
    final uri = Uri.parse(endpoint);
    final response = await _postChatCompletions(
      uri,
      settings: settings.copyWith(enableWebSearch: false),
      body: _applyModelCapabilityOptions(<String, dynamic>{
        'model': settings.model,
        'temperature': 0.15,
        'stream': false,
        'messages': <Map<String, String>>[
          <String, String>{
            'role': 'system',
            'content':
                '你是ETF盘中资金矩阵解读器。只基于输入的结构化ETF资金材料输出，不能编造材料外行情、估值或新闻。不要给确定性收益承诺。',
          },
          <String, String>{
            'role': 'user',
            'content': _buildEtfFlowDigestPrompt(summary),
          },
        ],
      }, settings.copyWith(enableWebSearch: false)),
      timeout: const Duration(seconds: 60),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_buildModelHttpError(response));
    }
    return parseEtfFlowDigestResponse(
      _extractChatCompletionText(response),
      fallback: summary.digest,
    );
  }

  Future<MainlineAiInterpretation> generateMainlineFundInterpretation({
    required MainlineFundSignalSnapshot snapshot,
    required ApiSettings settings,
  }) async {
    final fallback = _mainlineRuleInterpretation(snapshot);
    if (!settings.isReady) {
      return fallback;
    }
    final endpoint = _normalizeEndpoint(settings.baseUrl);
    final uri = Uri.parse(endpoint);
    final response = await _postChatCompletions(
      uri,
      settings: settings.copyWith(enableWebSearch: false),
      body: _applyModelCapabilityOptions(<String, dynamic>{
        'model': settings.model,
        'temperature': 0.1,
        'stream': false,
        'messages': <Map<String, String>>[
          <String, String>{
            'role': 'system',
            'content':
                '你是主线基金分析师。基于输入的规则结论、技术指标、市场状态、持仓同步性、回测摘要和交易记录进行综合分析。你可以对输入材料做深度解读和关联分析，但不能编造材料中不存在的数据、新闻或外部行情。不输出确定性收益承诺，不写建议买入/卖出。你的目标是提供比规则结论更有深度的分析洞察。',
          },
          <String, String>{
            'role': 'user',
            'content': _buildMainlineInterpretationPrompt(snapshot),
          },
        ],
      }, settings.copyWith(enableWebSearch: false)),
      timeout: const Duration(seconds: 60),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_buildModelHttpError(response));
    }
    return parseMainlineInterpretationResponse(
      _extractChatCompletionText(response),
      fallback: fallback,
    );
  }

  Future<MainlineSwarmAnalysis> generateMainlineSwarmExplanation({
    required MainlineFundSignalSnapshot snapshot,
    required MainlineSwarmAnalysis analysis,
    required ApiSettings settings,
  }) async {
    if (!settings.isReady) {
      return analysis;
    }
    final endpoint = _normalizeEndpoint(settings.baseUrl);
    final uri = Uri.parse(endpoint);
    final response = await _postChatCompletions(
      uri,
      settings: settings.copyWith(enableWebSearch: false),
      body: _applyModelCapabilityOptions(<String, dynamic>{
        'model': settings.model,
        'temperature': 0.1,
        'stream': false,
        'messages': <Map<String, String>>[
          <String, String>{
            'role': 'system',
            'content':
                '你是基金多因子蜂群分析师。基于输入的规则蜂群结果、六维因子、权重、投票、主线基金快照和ETF/板块资金数据进行综合分析。你可以分析因子间的关联性和趋势，但不能编造材料中不存在的数据。不要使用社区情绪，不要输出买入/卖出或收益承诺。你的目标是提供比因子分数更有深度的分析。',
          },
          <String, String>{
            'role': 'user',
            'content': _buildMainlineSwarmPrompt(
              snapshot: snapshot,
              analysis: analysis,
            ),
          },
        ],
      }, settings.copyWith(enableWebSearch: false)),
      timeout: const Duration(seconds: 60),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_buildModelHttpError(response));
    }
    return parseMainlineSwarmResponse(
      _extractChatCompletionText(response),
      fallback: analysis,
    );
  }

  @visibleForTesting
  MainlineAiInterpretation parseMainlineInterpretationResponse(
    String responseText, {
    required MainlineAiInterpretation fallback,
  }) {
    final jsonText = _extractJsonObject(responseText);
    if (jsonText == null) {
      final normalized = responseText.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (normalized.isEmpty) {
        throw const FormatException('主线基金模型未返回文本');
      }
      return fallback.copyWith(
        headline: 'AI 解读',
        summary: _truncate(normalized, 260),
        conclusion: _truncate(normalized, 80),
        updatedAtIso: DateTime.now().toIso8601String(),
      );
    }
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map) {
      throw const FormatException('主线基金模型 JSON 格式错误');
    }
    final json = Map<String, dynamic>.from(decoded);
    return MainlineAiInterpretation(
      headline: nonEmptyOrFallback(
        json['headline']?.toString(),
        fallback.headline,
      ),
      summary: nonEmptyOrFallback(
        json['summary']?.toString(),
        fallback.summary,
      ),
      conclusion: nonEmptyOrFallback(
        json['conclusion']?.toString(),
        fallback.conclusion,
      ),
      bullets: stringListFromJson(json['bullets']).isEmpty
          ? fallback.bullets
          : stringListFromJson(json['bullets']).take(4).toList(),
      watchItems: stringListFromJson(json['watchItems']).isEmpty
          ? fallback.watchItems
          : stringListFromJson(json['watchItems']).take(4).toList(),
      risks: stringListFromJson(json['risks']).isEmpty
          ? fallback.risks
          : stringListFromJson(json['risks']).take(4).toList(),
      riskFactors: stringListFromJson(json['riskFactors']).isEmpty
          ? fallback.riskFactors
          : stringListFromJson(json['riskFactors']).take(3).toList(),
      keyInsights: stringListFromJson(json['keyInsights']).isEmpty
          ? fallback.keyInsights
          : stringListFromJson(json['keyInsights']).take(3).toList(),
      historicalContext: nonEmptyOrFallback(
        json['historicalContext']?.toString(),
        fallback.historicalContext,
      ),
      updatedAtIso: DateTime.now().toIso8601String(),
    );
  }

  @visibleForTesting
  MainlineSwarmAnalysis parseMainlineSwarmResponse(
    String responseText, {
    required MainlineSwarmAnalysis fallback,
  }) {
    final jsonText = _extractJsonObject(responseText);
    if (jsonText == null) {
      final normalized = responseText.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (normalized.isEmpty) {
        throw const FormatException('蜂群模型未返回文本');
      }
      return fallback.copyWith(
        engine: 'AI增强蜂群',
        actionBias: _truncate(normalized, 120),
        confidence: fallback.confidence,
      );
    }
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map) {
      throw const FormatException('蜂群模型 JSON 格式错误');
    }
    final json = Map<String, dynamic>.from(decoded);
    final conclusion = json['conclusion']?.toString() ?? fallback.conclusion;
    return fallback.copyWith(
      engine: 'AI增强蜂群',
      conclusion:
          (conclusion == '偏多' || conclusion == '中性' || conclusion == '偏谨慎')
          ? conclusion
          : fallback.conclusion,
      actionBias: nonEmptyOrFallback(
        json['actionBias']?.toString(),
        fallback.actionBias,
      ),
      positionBias: nonEmptyOrFallback(
        json['positionBias']?.toString(),
        fallback.positionBias,
      ),
      triggerCondition: nonEmptyOrFallback(
        json['triggerCondition']?.toString(),
        fallback.triggerCondition,
      ),
      maxRisk: nonEmptyOrFallback(
        json['maxRisk']?.toString(),
        fallback.maxRisk,
      ),
      evidenceChain: nonEmptyOrFallback(
        json['evidenceChain']?.toString(),
        fallback.evidenceChain,
      ),
      confidence: (tryParseNum(json['confidence']) ?? fallback.confidence)
          .clamp(0, 1)
          .toDouble(),
      deepAnalysis: nonEmptyOrFallback(
        json['deepAnalysis']?.toString(),
        fallback.deepAnalysis,
      ),
      factorInteraction: nonEmptyOrFallback(
        json['factorInteraction']?.toString(),
        fallback.factorInteraction,
      ),
      trendJudgment: nonEmptyOrFallback(
        json['trendJudgment']?.toString(),
        fallback.trendJudgment,
      ),
      votes: (json['votes'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) =>
                MainlineAgentVote.fromJson(Map<String, dynamic>.from(entry)),
          )
          .toList(),
    );
  }

  @visibleForTesting
  EtfFlowDigest parseEtfFlowDigestResponse(
    String responseText, {
    required EtfFlowDigest fallback,
  }) {
    final jsonText = _extractJsonObject(responseText);
    if (jsonText == null) {
      final normalized = responseText.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (normalized.isEmpty) {
        throw const FormatException('ETF资金模型未返回文本');
      }
      return fallback.copyWith(
        engine: 'AI增强',
        summary: _truncate(normalized, 260),
      );
    }
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map) {
      throw const FormatException('ETF资金模型 JSON 格式错误');
    }
    final json = Map<String, dynamic>.from(decoded);
    return EtfFlowDigest(
      engine: 'AI增强',
      generatedAtIso: DateTime.now().toIso8601String(),
      headline: nonEmptyOrFallback(
        json['headline']?.toString(),
        fallback.headline,
      ),
      summary: nonEmptyOrFallback(
        json['summary']?.toString(),
        fallback.summary,
      ),
      bullets: stringListFromJson(json['bullets']).isEmpty
          ? fallback.bullets
          : stringListFromJson(json['bullets']).take(5).toList(),
      opportunities: stringListFromJson(json['opportunities']).isEmpty
          ? fallback.opportunities
          : stringListFromJson(json['opportunities']).take(4).toList(),
      risks: stringListFromJson(json['risks']).isEmpty
          ? fallback.risks
          : stringListFromJson(json['risks']).take(4).toList(),
      suggestedAction: nonEmptyOrFallback(
        json['suggestedAction']?.toString(),
        fallback.suggestedAction,
      ),
    );
  }

  String _buildEtfFlowDigestPrompt(EtfFlowSnapshotSummary summary) {
    final payload = const JsonEncoder.withIndent(
      '  ',
    ).convert(summary.toCompactPromptJson());
    return '''
请根据ETF资金矩阵材料输出严格 JSON 对象，不要 Markdown，不要代码块。

JSON 顶层字段固定为：
{
  "headline": "一句话结论",
  "summary": "80-160字盘中解释",
  "bullets": ["关键证据1", "关键证据2"],
  "opportunities": ["可观察方向"],
  "risks": ["需要规避的拥挤或流出信号"],
  "suggestedAction": "下一步观察顺序"
}

硬性要求：
1. 只能引用输入中出现的主题、指数、ETF名称和数值，不要补充材料外新闻或行情。
2. 可以引用输入里的估值分位、52周热度、披露申赎和盘中主力资金，但必须写清口径和置信度。
3. 默认先讲份额净申赎代表的中期方向，再讲盘中主力资金、拥挤和流出风险。
4. 每个数组最多4条，每条少于60个中文字符。

材料 JSON：
$payload
''';
  }

  MainlineAiInterpretation _mainlineRuleInterpretation(
    MainlineFundSignalSnapshot snapshot,
  ) {
    final summary = snapshot.hasFullSignal
        ? '${snapshot.name} 当前规则结论为${snapshot.conclusion}，市场状态为${mainlineMarketStateLabel(snapshot.marketState)}。这只是基于历史净值和现有市场快照的本地规则回放，不代表真实买卖建议。'
        : '${snapshot.name} 当前只有 ${snapshot.navPointCount} 个净值点，样本还不够完整，先看基础走势和风险状态更稳妥。';
    return MainlineAiInterpretation(
      headline: '规则解读：${snapshot.conclusion}',
      summary: summary,
      conclusion: snapshot.conclusion,
      bullets: <String>[
        '市场状态：${mainlineMarketStateLabel(snapshot.marketState)}',
        '规则信号：${mainlineSignalStatusLabel(snapshot.status)}',
        '风险状态：${snapshot.riskLabel}',
        '样本等级：${mainlineDataCapabilityLabel(snapshot.capability)}',
      ],
      watchItems: const <String>['先看当前判断，再看策略表现。', '模拟交易只代表历史规则回放。'],
      risks: snapshot.hasFullSignal
          ? <String>[snapshot.rationale]
          : const <String>['样本不足时不要放大单次信号。'],
      riskFactors: snapshot.hasFullSignal
          ? <String>['风险状态为${snapshot.riskLabel}，需结合回撤和波动率综合判断。']
          : const <String>[],
      keyInsights: <String>[
        '当前样本等级：${mainlineDataCapabilityLabel(snapshot.capability)}。',
      ],
      historicalContext: snapshot.hasFullSignal
          ? '当前规则结论为${snapshot.conclusion}，市场状态为${mainlineMarketStateLabel(snapshot.marketState)}。详细历史对比需要AI解读后提供。'
          : '',
      updatedAtIso: DateTime.now().toIso8601String(),
    );
  }

  String _buildMainlineInterpretationPrompt(
    MainlineFundSignalSnapshot snapshot,
  ) {
    final payload = const JsonEncoder.withIndent(
      '  ',
    ).convert(snapshot.toCompactPromptJson());
    return '''
请根据主线基金规则材料输出严格 JSON 对象，不要 Markdown，不要代码块。

JSON 顶层字段固定为：
{
  “headline”: “一句话结论”,
  “summary”: “200-400字综合分析，包含对技术指标、市场状态、回测表现的深度解读”,
  “conclusion”: “最终判断，若与规则冲突则以此为页面主结论”,
  “bullets”: [“关键证据1”, “关键证据2”],
  “watchItems”: [“下一步先看什么”],
  “risks”: [“容易误读或需要避开的风险”],
  “riskFactors”: [“综合回撤、波动率、分位等识别的复合风险信号”],
  “keyInsights”: [“跨维度洞察，如持仓同步、板块龙头、回测胜率的关联分析”],
  “historicalContext”: “当前指标与回测历史的对比分析，100-200字”
}

硬性要求：
1. 可以对输入中的净值、市场状态、持仓同步、回测、模拟交易做深度关联分析，但不要编造材料中不存在的数据、新闻或外部行情。
2. 不仅翻译术语，还要解释”为什么”和”意味着什么”。用小白能懂的话解释”高位强势/真过热/左侧/右侧”和”策略表现”。
3. conclusion 要优先表达输入里的市场状态，不要把”高位强势”重写成”趋势已经坏掉”。
4. 不输出确定性收益承诺，不写”建议买入/卖出”。
5. bullets、watchItems、risks 每个数组最多4条，每条少于80个中文字符。summary 200-400字。
6. riskFactors 最多3条，每条少于100字，综合回撤、波动率、分位、回测最大回撤等识别复合风险。
7. keyInsights 最多3条，每条少于100字，提供跨维度的关联洞察。
8. historicalContext 100-200字，将当前指标与回测历史胜率、平均持仓天数等做对比。

材料 JSON：
$payload
''';
  }

  String _buildMainlineSwarmPrompt({
    required MainlineFundSignalSnapshot snapshot,
    required MainlineSwarmAnalysis analysis,
  }) {
    final payload = <String, dynamic>{
      'snapshot': snapshot.toCompactPromptJson(),
      'swarmAnalysis': analysis.toCompactPromptJson(),
    };
    return '''
请根据基金 AI 多因子蜂群材料输出严格 JSON 对象，不要 Markdown，不要代码块。

JSON 顶层字段固定为：
{
  “conclusion”: “偏多/中性/偏谨慎”,
  “actionBias”: “一句话行动倾向”,
  “positionBias”: “一句话仓位倾向”,
  “triggerCondition”: “一句话触发条件”,
  “maxRisk”: “一句话最大风险”,
  “evidenceChain”: “一句话证据链”,
  “confidence”: 0.0,
  “deepAnalysis”: “200-400字综合深度分析，整合六维因子、投票分布和ETF资金的关联分析”,
  “factorInteraction”: “100-200字因子间关联性和矛盾分析”,
  “trendJudgment”: “80-150字基于因子分布和投票比例的趋势判断”,
  “votes”: [{“role”:””,”stance”:”偏多/中性/偏谨慎”,”score”:0,”reason”:””}]
}

硬性要求：
1. conclusion 只能从 偏多 / 中性 / 偏谨慎 中选择，不能写买入或卖出。
2. 可以对输入材料里的六维因子、权重、投票、主线规则和ETF/板块资金做深度关联分析，不要使用基金吧社区情绪。
3. 若提到持仓共振，必须使用”今日板块龙头”口径，不要写成长期或固定板块龙头。
4. 不要编造材料外新闻、行情、估值、收益承诺。
5. actionBias、positionBias、triggerCondition、maxRisk、evidenceChain 每条少于100个中文字符，votes 最多7条，每条reason少于100字。
6. deepAnalysis 200-400字，整合六维因子得分、投票分布、ETF资金流向，分析因子间的协同或矛盾关系。
7. factorInteraction 100-200字，重点分析哪些因子相互支撑、哪些因子存在矛盾张力。
8. trendJudgment 80-150字，基于因子分布和投票比例给出趋势方向判断。

材料 JSON：
${const JsonEncoder.withIndent('  ').convert(payload)}
''';
  }

  @visibleForTesting
  CommunityLabelingResult parseCommunityInsightResponse(
    String responseText, {
    required List<FundCommunityInsight> baseInsights,
  }) {
    final jsonText = _extractJsonObject(responseText);
    if (jsonText == null) {
      throw const FormatException('社区情绪模型未返回 JSON');
    }
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map) {
      throw const FormatException('社区情绪模型 JSON 格式错误');
    }
    final rawFunds = decoded['funds'] as List<dynamic>? ?? <dynamic>[];
    final byCode = <String, Map<String, dynamic>>{};
    final labels = <CommunityItemLabel>[];
    for (final entry in rawFunds.whereType<Map>()) {
      final fund = Map<String, dynamic>.from(entry);
      final code = fund['fundCode']?.toString() ?? '';
      if (code.isNotEmpty) {
        byCode[code] = fund;
      }
      final nestedLabels = fund['itemLabels'] as List<dynamic>? ?? <dynamic>[];
      labels.addAll(_parseCommunityItemLabels(nestedLabels));
    }
    labels.addAll(
      _parseCommunityItemLabels(
        decoded['itemLabels'] as List<dynamic>? ?? <dynamic>[],
      ),
    );
    final insights = baseInsights.map((base) {
      final model = byCode[base.fundCode];
      if (model == null) {
        return base;
      }
      final modelSamples = stringListFromJson(model['representativeSamples']);
      final topics = _constrainedCommunityLabels(
        stringListFromJson(model['topTopics']),
        kCommunityTopicLabels,
        fallback: base.topTopics.isEmpty ? '其他' : base.topTopics.first,
      );
      final biases = _constrainedCommunityLabels(
        stringListFromJson(model['topCognitiveBiases']),
        kCommunityBiasLabels,
        fallback: base.topCognitiveBiases.isEmpty
            ? '无明显偏差'
            : base.topCognitiveBiases.first,
      );
      return FundCommunityInsight(
        fundCode: base.fundCode,
        fundName: base.fundName,
        postCount: base.postCount,
        replyCount: base.replyCount,
        readCount: base.readCount,
        overallSentiment: _normalizeCommunitySentiment(
          model['overallSentiment']?.toString(),
          base.overallSentiment,
        ),
        topTopics: topics,
        topCognitiveBiases: biases,
        holdingAnxietyScore: scoreFromJson(
          model['holdingAnxietyScore'] ?? base.holdingAnxietyScore,
        ),
        redemptionTendencyScore: scoreFromJson(
          model['redemptionTendencyScore'] ?? base.redemptionTendencyScore,
        ),
        positivePercentage: scoreFromJson(
          model['positivePercentage'] ?? base.positivePercentage,
        ),
        negativePercentage: scoreFromJson(
          model['negativePercentage'] ?? base.negativePercentage,
        ),
        positiveHighlight: base.positiveHighlight,
        negativeHighlight: base.negativeHighlight,
        summary: nonEmptyOrFallback(model['summary']?.toString(), base.summary),
        representativeSamples: modelSamples.isEmpty
            ? base.representativeSamples
            : modelSamples.take(3).toList(),
      );
    }).toList();
    return CommunityLabelingResult(insights: insights, itemLabels: labels);
  }

  String _buildCommunityInsightPrompt({
    required List<FundCommunityInsight> baseInsights,
    required Map<String, List<FundForumPost>> postsByFund,
  }) {
    final payload = <String, dynamic>{
      'allowedTopics': kCommunityTopicLabels,
      'allowedCognitiveBiases': kCommunityBiasLabels,
      'funds': baseInsights.map((insight) {
        final posts = postsByFund[insight.fundCode] ?? const <FundForumPost>[];
        return <String, dynamic>{
          'fundCode': insight.fundCode,
          'fundName': insight.fundName,
          'postCount': insight.postCount,
          'replyCount': insight.replyCount,
          'readCount': insight.readCount,
          'posts': posts.take(30).map((post) {
            return <String, dynamic>{
              'itemId': 'post:${post.postId}',
              'title': post.title,
              'text': post.textSnippet,
              'readCount': post.readCount,
              'commentCount': post.commentCount,
              'replies': post.replies.take(8).map((reply) {
                return <String, dynamic>{
                  'itemId': 'reply:${reply.replyId}',
                  'text': reply.textSnippet,
                  'likeCount': reply.likeCount,
                };
              }).toList(),
            };
          }).toList(),
        };
      }).toList(),
    };
    return '''
请基于基金吧帖子/回复样本，为每只基金生成社区情绪洞察。

输出要求：
1. 只返回 JSON 对象，不要代码块。
2. 顶层格式：
{"funds":[{"fundCode":"","overallSentiment":"偏多/中性/偏谨慎","topTopics":[],"topCognitiveBiases":[],"holdingAnxietyScore":0,"redemptionTendencyScore":0,"positivePercentage":0,"negativePercentage":0,"summary":"","representativeSamples":[],"itemLabels":[]}]}
3. topTopics 只能从 allowedTopics 里选，topCognitiveBiases 只能从 allowedCognitiveBiases 里选。
4. holdingAnxietyScore、redemptionTendencyScore、positivePercentage、negativePercentage 必须是 0-100 整数。
5. representativeSamples 最多 3 条，每条少于 80 个中文字符。
6. summary 必须说明这是散户讨论情绪，不得把评论当作事实披露或投资建议。

材料 JSON：
${const JsonEncoder.withIndent('  ').convert(payload)}
''';
  }

  List<CommunityItemLabel> _parseCommunityItemLabels(List<dynamic> rawLabels) {
    return rawLabels
        .whereType<Map>()
        .map((entry) {
          final json = Map<String, dynamic>.from(entry);
          return CommunityItemLabel(
            itemId: json['itemId']?.toString() ?? '',
            sentiment: _normalizeCommunitySentiment(
              json['sentiment']?.toString(),
              '中性',
            ),
            topics: _constrainedCommunityLabels(
              stringListFromJson(json['topics']),
              kCommunityTopicLabels,
              fallback: '其他',
            ),
            cognitiveBiases: _constrainedCommunityLabels(
              stringListFromJson(json['cognitiveBiases']),
              kCommunityBiasLabels,
              fallback: '无明显偏差',
            ),
            holdingAnxietyScore: scoreFromJson(json['holdingAnxietyScore']),
            redemptionTendencyScore: scoreFromJson(
              json['redemptionTendencyScore'],
            ),
          );
        })
        .where((label) => label.itemId.isNotEmpty)
        .toList();
  }

  List<String> _constrainedCommunityLabels(
    List<String> labels,
    List<String> allowed, {
    required String fallback,
  }) {
    final result = <String>[];
    for (final label in labels) {
      if (allowed.contains(label) && !result.contains(label)) {
        result.add(label);
      }
    }
    return result.isEmpty ? <String>[fallback] : result.take(3).toList();
  }

  String _normalizeCommunitySentiment(String? value, String fallback) {
    final normalized = value?.trim() ?? '';
    if (normalized == '偏多' || normalized == '中性' || normalized == '偏谨慎') {
      return normalized;
    }
    return fallback;
  }

  String? _extractJsonObject(String value) {
    final start = value.indexOf('{');
    if (start < 0) {
      return null;
    }
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (var index = start; index < value.length; index++) {
      final unit = value.codeUnitAt(index);
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (unit == 0x5C) {
          escaped = true;
        } else if (unit == 0x22) {
          inString = false;
        }
        continue;
      }
      if (unit == 0x22) {
        inString = true;
        continue;
      }
      if (unit == 0x7B) {
        depth += 1;
      } else if (unit == 0x7D) {
        depth -= 1;
        if (depth == 0) {
          return value.substring(start, index + 1);
        }
      }
    }
    return null;
  }

  String _extractChatCompletionText(http.Response response) {
    final payload = Map<String, dynamic>.from(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map,
    );
    final choices = payload['choices'] as List<dynamic>? ?? <dynamic>[];
    if (choices.isEmpty) {
      throw Exception('模型未返回结果');
    }
    final content = _extractMessageContent(choices.first).trim();
    if (content.isEmpty) {
      throw Exception('模型未返回文本');
    }
    return content;
  }

  Future<String> streamAnalysis(
    BriefContext context,
    ApiSettings settings, {
    void Function(String fullText)? onProgress,
    void Function(String summary)? onReasoningSummary,
    void Function(String eventText)? onWebSearchEvent,
  }) async {
    if (settings.enableWebSearch) {
      try {
        return await _streamAnalysisWithResponses(
          context,
          settings,
          onProgress: onProgress,
          onReasoningSummary: onReasoningSummary,
          onWebSearchEvent: onWebSearchEvent,
        );
      } catch (error) {
        onWebSearchEvent?.call('当前上游未透传 Responses 网页搜索事件，已回退普通流式输出。');
        onWebSearchEvent?.call('回退原因：${describeError(error)}');
      }
    }
    return _streamAnalysisWithChatCompletions(
      context,
      settings.enableWebSearch
          ? settings.copyWith(enableWebSearch: false)
          : settings,
      onProgress: onProgress,
    );
  }

  Future<String> streamFollowUpQuestion({
    required BriefContext context,
    required CpoBrief brief,
    required ApiSettings settings,
    required String question,
    required List<BriefChatMessage> messages,
    void Function(String fullText)? onProgress,
  }) async {
    if (settings.enableWebSearch) {
      return _streamFollowUpQuestionWithResponses(
        context: context,
        brief: brief,
        settings: settings,
        question: question,
        messages: messages,
        onProgress: onProgress,
      );
    }
    return _streamFollowUpQuestionWithChatCompletions(
      context: context,
      brief: brief,
      settings: settings,
      question: question,
      messages: messages,
      onProgress: onProgress,
    );
  }

  Future<String> _streamFollowUpQuestionWithChatCompletions({
    required BriefContext context,
    required CpoBrief brief,
    required ApiSettings settings,
    required String question,
    required List<BriefChatMessage> messages,
    void Function(String fullText)? onProgress,
  }) async {
    final endpoint = _normalizeEndpoint(settings.baseUrl);
    final uri = Uri.parse(endpoint);
    final response = await _sendStreamingChatCompletions(
      uri,
      settings: settings,
      body: _applyModelCapabilityOptions(<String, dynamic>{
        'model': settings.model,
        'temperature': 0.25,
        'stream': true,
        'messages': <Map<String, String>>[
          <String, String>{
            'role': 'system',
            'content':
                '你是基金持有人的投研追问助手。回答必须基于用户当前简报、结构化材料、动态代表股评分和历史对话；先给结论，再给证据。不要给确定性收益承诺，不要编造材料外数据。\n\n${promptStyleSystemPrompt(settings.promptStyle)}',
          },
          <String, String>{
            'role': 'user',
            'content': _buildFollowUpPrompt(
              context: context,
              brief: brief,
              settings: settings,
              question: question,
              messages: messages,
            ),
          },
        ],
      }, settings),
      timeout: const Duration(seconds: 90),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errorResponse = await http.Response.fromStream(response);
      throw Exception(_buildModelHttpError(errorResponse));
    }

    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    if (contentType.contains('application/json')) {
      final fullResponse = await http.Response.fromStream(response);
      final content = _extractChatCompletionText(fullResponse);
      onProgress?.call(content);
      return content;
    }

    final buffer = StringBuffer();
    final eventLines = <String>[];
    await for (final line
        in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      final trimmedLine = line.trimRight();
      if (trimmedLine.isEmpty) {
        final shouldContinue = _consumeSseEvent(eventLines, buffer, onProgress);
        eventLines.clear();
        if (!shouldContinue) {
          break;
        }
        continue;
      }
      if (trimmedLine.startsWith('data:')) {
        eventLines.add(trimmedLine.substring(5).trimLeft());
      }
    }
    if (eventLines.isNotEmpty) {
      _consumeSseEvent(eventLines, buffer, onProgress);
    }
    final result = buffer.toString().trim();
    if (result.isEmpty) {
      throw Exception('模型未返回文本');
    }
    return result;
  }

  Future<String> _streamFollowUpQuestionWithResponses({
    required BriefContext context,
    required CpoBrief brief,
    required ApiSettings settings,
    required String question,
    required List<BriefChatMessage> messages,
    void Function(String fullText)? onProgress,
  }) async {
    final endpoint = _normalizeResponsesEndpoint(settings.baseUrl);
    final uri = Uri.parse(endpoint);
    final response = await _sendStreamingResponses(
      uri,
      settings: settings,
      body: <String, dynamic>{
        'model': settings.model,
        'stream': true,
        'instructions':
            '你是基金持有人的投研追问助手。回答必须基于用户当前简报、结构化材料、动态代表股评分和历史对话；先给结论，再给证据。不要给确定性收益承诺，不要编造材料外数据。\n\n${promptStyleSystemPrompt(settings.promptStyle)}',
        'input': _buildFollowUpPrompt(
          context: context,
          brief: brief,
          settings: settings,
          question: question,
          messages: messages,
        ),
        'tools': const <Map<String, String>>[
          <String, String>{'type': 'web_search'},
        ],
        'include': const <String>['web_search_call.action.sources'],
        'reasoning': const <String, String>{
          'effort': 'high',
          'summary': 'auto',
        },
      },
      timeout: const Duration(seconds: 180),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errorResponse = await http.Response.fromStream(response);
      throw Exception(_buildModelHttpError(errorResponse));
    }

    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    if (contentType.contains('application/json')) {
      final fullResponse = await http.Response.fromStream(response);
      final content = _extractResponsesOutputText(fullResponse);
      if (content.isEmpty) {
        throw Exception('Responses API 未返回文本');
      }
      onProgress?.call(content);
      return content;
    }

    final textBuffer = StringBuffer();
    final reasoningBuffer = StringBuffer();
    final eventLines = <String>[];
    await for (final line
        in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      final trimmedLine = line.trimRight();
      if (trimmedLine.isEmpty) {
        final shouldContinue = _consumeResponsesSseEvent(
          eventLines,
          textBuffer,
          reasoningBuffer,
          onProgress: onProgress,
        );
        eventLines.clear();
        if (!shouldContinue) {
          break;
        }
        continue;
      }
      if (trimmedLine.startsWith('data:')) {
        eventLines.add(trimmedLine.substring(5).trimLeft());
      }
    }
    if (eventLines.isNotEmpty) {
      _consumeResponsesSseEvent(
        eventLines,
        textBuffer,
        reasoningBuffer,
        onProgress: onProgress,
      );
    }
    final result = textBuffer.toString().trim();
    if (result.isEmpty) {
      throw Exception('Responses API 未返回文本');
    }
    return result;
  }

  Future<String> _streamAnalysisWithChatCompletions(
    BriefContext context,
    ApiSettings settings, {
    void Function(String fullText)? onProgress,
  }) async {
    final endpoint = _normalizeEndpoint(settings.baseUrl);
    final uri = Uri.parse(endpoint);
    final response = await _sendStreamingChatCompletions(
      uri,
      settings: settings,
      body: _applyModelCapabilityOptions(<String, dynamic>{
        'model': settings.model,
        'temperature': 0.3,
        'stream': true,
        'messages': <Map<String, String>>[
          <String, String>{
            'role': 'system',
            'content': systemPromptForSector(
              context.sectorConfig,
              promptStyle: settings.promptStyle,
            ),
          },
          <String, String>{
            'role': 'user',
            'content': _buildAnalysisPrompt(context, settings),
          },
        ],
      }, settings),
      timeout: const Duration(seconds: 90),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errorResponse = await http.Response.fromStream(response);
      throw Exception(_buildModelHttpError(errorResponse));
    }

    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    if (contentType.contains('application/json')) {
      final fullResponse = await http.Response.fromStream(response);
      final payload = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(fullResponse.bodyBytes)) as Map,
      );
      final choices = payload['choices'] as List<dynamic>? ?? <dynamic>[];
      if (choices.isEmpty) {
        throw Exception('模型未返回结果');
      }
      final content = _extractMessageContent(choices.first).trim();
      if (content.isEmpty) {
        throw Exception('模型未返回文本');
      }
      onProgress?.call(content);
      return content;
    }

    final buffer = StringBuffer();
    final eventLines = <String>[];
    await for (final line
        in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      final trimmedLine = line.trimRight();
      if (trimmedLine.isEmpty) {
        final shouldContinue = _consumeSseEvent(eventLines, buffer, onProgress);
        eventLines.clear();
        if (!shouldContinue) {
          break;
        }
        continue;
      }
      if (trimmedLine.startsWith('data:')) {
        eventLines.add(trimmedLine.substring(5).trimLeft());
      }
    }
    if (eventLines.isNotEmpty) {
      _consumeSseEvent(eventLines, buffer, onProgress);
    }
    final result = buffer.toString().trim();
    if (result.isEmpty) {
      throw Exception('模型未返回文本');
    }
    return result;
  }

  Future<String> _streamAnalysisWithResponses(
    BriefContext context,
    ApiSettings settings, {
    void Function(String fullText)? onProgress,
    void Function(String summary)? onReasoningSummary,
    void Function(String eventText)? onWebSearchEvent,
  }) async {
    final endpoint = _normalizeResponsesEndpoint(settings.baseUrl);
    final uri = Uri.parse(endpoint);
    final response = await _sendStreamingResponses(
      uri,
      settings: settings,
      body: <String, dynamic>{
        'model': settings.model,
        'stream': true,
        'instructions': systemPromptForSector(
          context.sectorConfig,
          promptStyle: settings.promptStyle,
        ),
        'input': _buildAnalysisPrompt(context, settings),
        'tools': const <Map<String, String>>[
          <String, String>{'type': 'web_search'},
        ],
        'include': const <String>['web_search_call.action.sources'],
        'reasoning': const <String, String>{
          'effort': 'high',
          'summary': 'auto',
        },
      },
      timeout: const Duration(seconds: 180),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errorResponse = await http.Response.fromStream(response);
      throw Exception(_buildModelHttpError(errorResponse));
    }

    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    if (contentType.contains('application/json')) {
      final fullResponse = await http.Response.fromStream(response);
      final content = _extractResponsesOutputText(fullResponse);
      if (content.isEmpty) {
        throw Exception('Responses API 未返回文本');
      }
      onProgress?.call(content);
      return content;
    }

    final textBuffer = StringBuffer();
    final reasoningBuffer = StringBuffer();
    final eventLines = <String>[];
    await for (final line
        in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      final trimmedLine = line.trimRight();
      if (trimmedLine.isEmpty) {
        final shouldContinue = _consumeResponsesSseEvent(
          eventLines,
          textBuffer,
          reasoningBuffer,
          onProgress: onProgress,
          onReasoningSummary: onReasoningSummary,
          onWebSearchEvent: onWebSearchEvent,
        );
        eventLines.clear();
        if (!shouldContinue) {
          break;
        }
        continue;
      }
      if (trimmedLine.startsWith('data:')) {
        eventLines.add(trimmedLine.substring(5).trimLeft());
      }
    }
    if (eventLines.isNotEmpty) {
      _consumeResponsesSseEvent(
        eventLines,
        textBuffer,
        reasoningBuffer,
        onProgress: onProgress,
        onReasoningSummary: onReasoningSummary,
        onWebSearchEvent: onWebSearchEvent,
      );
    }
    final result = textBuffer.toString().trim();
    if (result.isEmpty) {
      throw Exception('Responses API 未返回文本');
    }
    return result;
  }

  String _buildAnalysisPrompt(BriefContext context, ApiSettings settings) {
    final sectorConfig = context.sectorConfig;
    final priorityFundList = context.priorityFunds.isEmpty
        ? '暂无重点基金。'
        : context.priorityFunds
              .map((fund) => '- ${fund.code} ${fund.name}')
              .join('\n');
    final promptPayload = context.toCompactPromptPayload();
    return '''
请基于以下紧凑结构化材料，优先只输出严格 JSON 对象。应用会直接解析 JSON 字段并反哺简报顶部结论；不要把正文写成普通长文后再解释。

JSON 顶层字段固定为：
{
  "majorUpdate": "...",
  "corePoints": [{"judgement":"...","event":"...","logic":"...","sourceLabel":"...","sourceUrl":"..."}],
  "marketOverview": "...",
  "stockMoves": [{"code":"...","name":"...","summary":"...","judgement":"..."}],
  "companyProgress": {"performanceDelivery":"...","productIteration":"...","customerValidation":"...","massProduction":"..."},
  "policyIndustry": "...",
  "fundObservations": [{"code":"...","name":"...","disclosedInfo":"...","impact":"受益/承压/中性","rationale":"...","basis":"..."}],
  "outlook": {"shortTerm":"...","midTerm":"...","risks":"..."},
  "sentiment": "偏多/中性/偏谨慎",
  "coreReason": "...",
  "maxRisk": "...",
  "actionDecision": {"sentiment":"偏多/中性/偏谨慎","suggestedAction":"...","positionBias":"...","triggerCondition":"...","evidenceChain":"...","maxRisk":"..."},
  "markdown": "完整 Markdown 简报正文"
}
为了适配低上下文模型，markdown 字段可以为空字符串；不要为了展示重复一遍全部 JSON 内容。若你确实无法输出 JSON，才退回完整 Markdown 简报正文，应用会兼容旧格式。

当前板块：${sectorConfig.name}
${promptStyleTaskRules(settings.promptStyle)}

硬性要求：
1. 优先输出 JSON，不要代码块，不要 JSON 外说明文字。sentiment/actionDecision.sentiment 只能写“偏多”“中性”“偏谨慎”之一。
2. JSON 内字段必须尽量填满；无法判断时写"暂无"，不要省略字段。corePoints、stockMoves、fundObservations 至少各给 1 条。
3. 如果填写 markdown 字段或退回 Markdown 正文，必须严格按以下顺序输出这些二级标题：
## 【重大更新】
## 【核心要点】
## 【市场行情与个股】
## 【公司与技术进展】
## 【政策与行业动态】
## 【重点基金观察】
## 【投资观察与风险提示】
## 【交易结论】
4. 若退回 Markdown，直接输出正文；不要解释你接下来要做什么，不要说“开始分析”“继续输出”“等待下一步”之类的过程性话语。
5. 每个模块都必须输出；无内容只写"暂无"。
6. 可信度标签、判断优先、时间窗口、增量原则等要求，严格按 system prompt 执行。
7. fundObservations 字段或【重点基金观察】必须逐只覆盖当前重点基金清单中的所有基金，不得只分析第一只。当前重点基金清单：
$priorityFundList
   每只基金必须用独立小标题，格式固定为：### 基金代码 基金名称；小标题下只能写该基金自己的净值、估值、持仓和影响判断，禁止把其他基金的数据串入。
8. outlook 或【投资观察与风险提示】中请显式写出：
短期催化：...
中期逻辑：...
当前主要风险：...
9. actionDecision 或【交易结论】中请显式写出：
交易结论：偏多 / 中性 / 偏谨慎（三选一，只写一个词，不要保留候选项）
核心理由：...
最大风险：...
10. 写完交易结论前，必须回看前文：若市场行情、重点基金观察、投资观察或社区情绪出现负反馈，最终交易结论和核心理由必须吸收这些负反馈，禁止与前文判断脱节。
11. 如果退回 Markdown，【交易结论】必须是全文最后一个模块；其内容会被应用解析并反哺顶部最终结论，所以不要写成表格、段落说明或候选项。
12. 只输出 JSON 对象；若退回 Markdown，则只输出这一份 Markdown 简报正文，不要额外附加结语。
13. 【市场行情与个股】的重点个股必须先从材料里的“用户基金持仓代表股”中选择；这些标的是系统从用户关注基金重仓股中动态筛选出来的，不要照搬固定核心股名单。
14. 材料里的“用户基金持仓代表股”和“板块今日龙头/热点股”必须先比较是否重合；若不重合，要明确指出“板块热但基金未完全吃到主线”或“基金持仓与板块热点映射有限”。
15. 【交易结论】除原有三行外，必须额外输出：
建议动作：一句话，只能描述行动倾向。
仓位倾向：一句话，说明偏进攻/维持/偏防守。
触发条件：一句话，说明什么情况才提高或降低动作级别。
证据链：一句话，必须包含持仓代表股、板块龙头或新闻证据中的至少两项。
16. 当前板块重点主题：${sectorConfig.themes.join('、')}。
17. 当前板块关键变量：${sectorConfig.ecosystem.join('、')}。
18. ${settings.enableWebSearch ? '当前已启用网页搜索能力。请优先检索最近 24-48 小时的公开网页信息，再完成判断。' : '如果当前模型本身不支持网页搜索，只基于已提供材料作答。'}
19. 材料里的 communityInsights 来自东方财富基金吧公开评论区，只代表散户讨论情绪、认知偏差和行为倾向；它不能作为基金事实披露、基本面证据或收益承诺。若引用，只能写成“社区讨论显示/散户情绪显示”，并与净值、持仓、行情证据区分。
20. JSON 字段名只用于机器解析；用户可见的 markdown 和所有中文字段内容不得直接输出 focusStocks、priorityFunds、trackedFunds、holdingFocusStocks、sectorLeaderStocks 等字段名，请改写成“用户基金持仓代表股”“重点基金清单”“跟踪基金清单”“板块今日龙头”等中文业务称呼。

材料如下：
$promptPayload
''';
  }

  String _buildFollowUpPrompt({
    required BriefContext context,
    required CpoBrief brief,
    required ApiSettings settings,
    required String question,
    required List<BriefChatMessage> messages,
  }) {
    final recentMessages = messages.length <= 12
        ? messages
        : messages.sublist(messages.length - 12);
    final historyText = recentMessages.isEmpty
        ? '暂无历史追问。'
        : recentMessages
              .map((message) {
                final role = message.isUser ? '用户' : '助手';
                return '$role：${message.content}';
              })
              .join('\n\n');
    return '''
请回答用户关于当前基金简报的追问。
${promptStyleFollowUpRules(settings.promptStyle)}

回答要求：
1. 先给一句明确结论，再展开原因。
2. 必须区分“用户基金持仓代表股”和“板块龙头/热点股”，不要把板块热度直接等同于基金一定受益。
3. 若问题涉及操作，只能给行动倾向、触发条件和风险，不做收益承诺。
4. 若材料不足，直接说明缺口，并给出下一步应观察什么。
5. 输出 Markdown，不要 JSON，不要代码块。

当前行动卡片：
${const JsonEncoder.withIndent('  ').convert(brief.effectiveActionDecision.toJson())}

当前结构化材料：
${context.toCompactPromptPayload()}

当前简报摘要：
${const JsonEncoder.withIndent('  ').convert(brief.toJson())}

历史追问：
$historyText

用户最新问题：
$question
''';
  }

  Map<String, dynamic> _applyModelCapabilityOptions(
    Map<String, dynamic> body,
    ApiSettings settings,
  ) {
    if (!settings.enableWebSearch) {
      return body;
    }
    return <String, dynamic>{
      ...body,
      'web_search_options': <String, dynamic>{'search_context_size': 'medium'},
    };
  }

  Future<http.StreamedResponse> _sendStreamingResponses(
    Uri uri, {
    required ApiSettings settings,
    required Map<String, dynamic> body,
    required Duration timeout,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'text/event-stream',
      'Authorization': 'Bearer ${settings.apiKey}',
    };
    final payload = jsonEncode(body);
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final request = http.Request('POST', uri)
          ..headers.addAll(headers)
          ..body = payload;
        final response = await _client.send(request).timeout(timeout);
        if (!_shouldRetryStatus(response.statusCode) || attempt == 1) {
          return response;
        }
        await response.stream.drain<void>();
      } on TimeoutException {
        if (attempt == 1) {
          throw Exception('Responses API 超时，请检查服务商响应或网络。');
        }
      } on http.ClientException catch (error) {
        if (attempt == 1) {
          throw Exception(_buildModelClientError('Responses API', error));
        }
      }
      await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
    }
    throw Exception('Responses API 请求失败。');
  }

  Future<http.StreamedResponse> _sendStreamingChatCompletions(
    Uri uri, {
    required ApiSettings settings,
    required Map<String, dynamic> body,
    required Duration timeout,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'text/event-stream',
      'Authorization': 'Bearer ${settings.apiKey}',
    };
    final payload = jsonEncode(body);
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final request = http.Request('POST', uri)
          ..headers.addAll(headers)
          ..body = payload;
        final response = await _client.send(request).timeout(timeout);
        if (!_shouldRetryStatus(response.statusCode) || attempt == 1) {
          return response;
        }
        await response.stream.drain<void>();
      } on TimeoutException {
        if (attempt == 1) {
          throw Exception('模型接口超时，请检查服务商响应或网络。');
        }
      } on http.ClientException catch (error) {
        if (attempt == 1) {
          throw Exception(_buildModelClientError('模型接口', error));
        }
      }
      await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
    }
    throw Exception('模型接口请求失败。');
  }

  Future<http.Response> _postChatCompletions(
    Uri uri, {
    required ApiSettings settings,
    required Map<String, dynamic> body,
    required Duration timeout,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer ${settings.apiKey}',
    };
    final payload = jsonEncode(body);
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await _client
            .post(uri, headers: headers, body: payload)
            .timeout(timeout);
        if (!_shouldRetryStatus(response.statusCode) || attempt == 1) {
          return response;
        }
      } on TimeoutException {
        if (attempt == 1) {
          throw Exception('模型接口超时，请检查服务商响应或网络。');
        }
      } on http.ClientException catch (error) {
        if (attempt == 1) {
          throw Exception(_buildModelClientError('模型接口', error));
        }
      }
      await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
    }
    throw Exception('模型接口请求失败。');
  }

  bool _shouldRetryStatus(int statusCode) {
    return statusCode == 429 ||
        statusCode == 502 ||
        statusCode == 503 ||
        statusCode == 504;
  }

  String _buildModelClientError(String target, http.ClientException error) {
    final message = error.message.trim();
    if (kIsWeb) {
      final normalized = message.toLowerCase();
      if (normalized.contains('failed to fetch') ||
          normalized.contains('xmlhttprequest')) {
        return '$target请求失败：浏览器未能直接访问上游。常见原因是接口未开放 CORS、OPTIONS 预检返回非 2xx，或 HTTPS/代理拦截。';
      }
    }
    if (message.isEmpty) {
      return '$target请求失败。';
    }
    return '$target请求失败：$message';
  }

  String _buildModelHttpError(http.Response response) {
    final status = response.statusCode;
    final reasonPhrase = (response.reasonPhrase ?? '').trim();
    final detail = _extractErrorDetail(response);
    if (detail.isNotEmpty) {
      return '模型接口异常：HTTP $status${reasonPhrase.isEmpty ? '' : ' $reasonPhrase'}，$detail';
    }
    if (reasonPhrase.isNotEmpty) {
      return '模型接口异常：HTTP $status $reasonPhrase';
    }
    return '模型接口异常：HTTP $status';
  }

  String _extractErrorDetail(http.Response response) {
    final body = utf8.decode(response.bodyBytes, allowMalformed: true).trim();
    if (body.isEmpty) {
      return '';
    }
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final error = decoded['error'];
        if (error is Map) {
          final message = error['message']?.toString().trim() ?? '';
          if (message.isNotEmpty) {
            return _truncate(message);
          }
        }
        for (final key in <String>['message', 'detail', 'msg']) {
          final value = decoded[key]?.toString().trim() ?? '';
          if (value.isNotEmpty) {
            return _truncate(value);
          }
        }
      }
    } catch (_) {
      // Ignore JSON parsing failures and fall back to text extraction.
    }
    final flattened = body
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (flattened.isEmpty) {
      return '';
    }
    if (flattened == response.reasonPhrase) {
      return '';
    }
    return _truncate(flattened);
  }

  bool _shouldRetryWithoutSearchOptions(http.Response response) {
    final detail = _extractErrorDetail(response).toLowerCase();
    if (detail.isEmpty) {
      return false;
    }
    return detail.contains('web_search_options') ||
        detail.contains('web search') ||
        detail.contains('web_search') ||
        (detail.contains('tool output') && detail.contains('tool search'));
  }

  String _truncate(String value, [int maxLength = 160]) {
    if (value.length <= maxLength) {
      return value;
    }
    return '${value.substring(0, maxLength)}...';
  }

  String _extractResponsesOutputText(http.Response response) {
    final body = utf8.decode(response.bodyBytes, allowMalformed: true).trim();
    if (body.isEmpty) {
      return '';
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map) {
      return '';
    }
    final outputText = decoded['output_text'];
    if (outputText is String && outputText.trim().isNotEmpty) {
      return outputText.trim();
    }
    final output = decoded['output'] as List<dynamic>? ?? <dynamic>[];
    final buffer = StringBuffer();
    for (final item in output.whereType<Map>()) {
      final content = item['content'] as List<dynamic>? ?? <dynamic>[];
      for (final part in content.whereType<Map>()) {
        final text = part['text'];
        if (text is String && text.isNotEmpty) {
          buffer.write(text);
        }
      }
    }
    return buffer.toString().trim();
  }

  String _normalizeEndpoint(String baseUrl) {
    final trimmed = baseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    if (trimmed.endsWith('/chat/completions')) {
      return trimmed;
    }
    if (trimmed.endsWith('/responses')) {
      return trimmed.replaceFirst(RegExp(r'/responses$'), '/chat/completions');
    }
    if (trimmed.endsWith('/v1')) {
      return '$trimmed/chat/completions';
    }
    return '$trimmed/v1/chat/completions';
  }

  String _normalizeResponsesEndpoint(String baseUrl) {
    final trimmed = baseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    if (trimmed.endsWith('/responses')) {
      return trimmed;
    }
    if (trimmed.endsWith('/chat/completions')) {
      return trimmed.replaceFirst(RegExp(r'/chat/completions$'), '/responses');
    }
    if (trimmed.endsWith('/v1')) {
      return '$trimmed/responses';
    }
    return '$trimmed/v1/responses';
  }

  String _extractMessageContent(dynamic choice) {
    if (choice is! Map) {
      return '';
    }
    final text = choice['text'];
    if (text is String) {
      return text;
    }
    final message = choice['message'];
    if (message is! Map) {
      return '';
    }
    final content = message['content'];
    if (content is String) {
      return content;
    }
    if (content is List) {
      return content
          .whereType<Map>()
          .map((entry) => entry['text']?.toString() ?? '')
          .join('\n');
    }
    return '';
  }

  bool _consumeSseEvent(
    List<String> eventLines,
    StringBuffer buffer,
    void Function(String fullText)? onProgress,
  ) {
    final data = eventLines.join('\n').trim();
    if (data.isEmpty) {
      return true;
    }
    if (data == '[DONE]') {
      return false;
    }
    final delta = _extractStreamDelta(data);
    if (delta.isEmpty) {
      return true;
    }
    buffer.write(delta);
    onProgress?.call(buffer.toString());
    return true;
  }

  bool _consumeResponsesSseEvent(
    List<String> eventLines,
    StringBuffer textBuffer,
    StringBuffer reasoningBuffer, {
    void Function(String fullText)? onProgress,
    void Function(String summary)? onReasoningSummary,
    void Function(String eventText)? onWebSearchEvent,
  }) {
    final data = eventLines.join('\n').trim();
    if (data.isEmpty) {
      return true;
    }
    if (data == '[DONE]') {
      return false;
    }
    try {
      final decoded = jsonDecode(data);
      if (decoded is! Map) {
        return true;
      }
      final type = decoded['type']?.toString() ?? '';
      final textDelta = _extractResponsesTextDelta(decoded);
      if (textDelta.isNotEmpty) {
        textBuffer.write(textDelta);
        onProgress?.call(textBuffer.toString());
      }
      final reasoningDelta = _extractResponsesReasoningDelta(decoded);
      if (reasoningDelta.isNotEmpty) {
        reasoningBuffer.write(reasoningDelta);
        onReasoningSummary?.call(reasoningBuffer.toString());
      }
      final searchEvent = _extractResponsesSearchEvent(type, decoded);
      if (searchEvent != null && searchEvent.isNotEmpty) {
        onWebSearchEvent?.call(searchEvent);
      }
      return type != 'response.completed';
    } catch (_) {
      return true;
    }
  }

  String _extractResponsesTextDelta(Map<dynamic, dynamic> decoded) {
    final type = decoded['type']?.toString() ?? '';
    if (type == 'response.output_text.delta') {
      return decoded['delta']?.toString() ?? '';
    }
    if (type == 'response.output_text.done') {
      return '';
    }
    return '';
  }

  String _extractResponsesReasoningDelta(Map<dynamic, dynamic> decoded) {
    final type = decoded['type']?.toString() ?? '';
    if (type == 'response.reasoning_summary_text.delta') {
      return decoded['delta']?.toString() ?? '';
    }
    if (type == 'response.reasoning_summary_text.done') {
      return decoded['text']?.toString() ?? '';
    }
    return '';
  }

  String? _extractResponsesSearchEvent(
    String type,
    Map<dynamic, dynamic> decoded,
  ) {
    if (type == 'response.web_search_call.completed' ||
        type == 'response.output_item.done' ||
        type == 'response.output_item.added') {
      final item = decoded['item'] ?? decoded['output_item'] ?? decoded;
      if (item is! Map) {
        return null;
      }
      final itemType = item['type']?.toString() ?? '';
      if (itemType != 'web_search_call') {
        return null;
      }
      final action = item['action'];
      if (action is Map) {
        return _formatWebSearchAction(action);
      }
      final query = item['query']?.toString() ?? '';
      if (query.isNotEmpty) {
        return '搜索：$query';
      }
      return '已完成一次网页搜索。';
    }
    return null;
  }

  String _formatWebSearchAction(Map<dynamic, dynamic> action) {
    final type = action['type']?.toString() ?? '';
    if (type == 'search') {
      final query = action['query']?.toString() ?? '';
      final domains = (action['domains'] as List<dynamic>? ?? const <dynamic>[])
          .join('、');
      if (domains.isNotEmpty) {
        return '搜索：$query（站点：$domains）';
      }
      return query.isEmpty ? '发起一次网页搜索。' : '搜索：$query';
    }
    if (type == 'open_page') {
      final url = action['url']?.toString() ?? '';
      return url.isEmpty ? '打开一个网页来源。' : '打开页面：$url';
    }
    if (type == 'find_in_page') {
      final pattern = action['pattern']?.toString() ?? '';
      return pattern.isEmpty ? '在页面内继续查找关键信息。' : '页内检索：$pattern';
    }
    final sources = action['sources'] as List<dynamic>? ?? const <dynamic>[];
    if (sources.isNotEmpty) {
      final candidates = sources.whereType<Map>().toList();
      final first = candidates.isEmpty ? null : candidates.first;
      final title = first?['title']?.toString() ?? '';
      if (title.isNotEmpty) {
        return '参考来源：$title';
      }
    }
    return '执行网页搜索动作：${type.isEmpty ? 'unknown' : type}';
  }

  String _extractStreamDelta(String rawData) {
    try {
      final decoded = jsonDecode(rawData);
      if (decoded is! Map) {
        return '';
      }
      final choices = decoded['choices'] as List<dynamic>? ?? <dynamic>[];
      if (choices.isEmpty) {
        return '';
      }
      final choice = choices.first;
      if (choice is! Map) {
        return '';
      }
      final delta = choice['delta'];
      if (delta is Map) {
        final content = delta['content'];
        if (content is String) {
          return content;
        }
        if (content is List) {
          return content
              .whereType<Map>()
              .map((entry) => entry['text']?.toString() ?? '')
              .join();
        }
      }
      final text = choice['text'];
      if (text is String) {
        return text;
      }
    } catch (_) {
      return '';
    }
    return '';
  }
}
