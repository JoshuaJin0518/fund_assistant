part of '../services.dart';

abstract class FundCommunityRepository {
  Future<List<FundForumPost>> fetchRecentPosts(
    String fundCode, {
    String? fundName,
    int pageLimit = 3,
    int postLimit = 30,
    int replyLimit = 50,
  });
}

class EastMoneyFundForumRepository implements FundCommunityRepository {
  EastMoneyFundForumRepository({
    http.Client? client,
    Duration detailDelay = const Duration(milliseconds: 400),
    Duration timeout = const Duration(seconds: 12),
  }) : _client = client ?? http.Client(),
       _detailDelay = detailDelay,
       _timeout = timeout;

  final http.Client _client;
  final Duration _detailDelay;
  final Duration _timeout;

  static const Map<String, String> _headers = <String, String>{
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Referer': 'https://guba.eastmoney.com/',
  };

  @override
  Future<List<FundForumPost>> fetchRecentPosts(
    String fundCode, {
    String? fundName,
    int pageLimit = 3,
    int postLimit = 30,
    int replyLimit = 50,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError('浏览器 Web 端暂不直接抓取基金吧 HTML，需要服务端或本地代理。');
    }
    final normalizedCode = _normalizeFundCode(fundCode);
    if (normalizedCode.isEmpty) {
      return const <FundForumPost>[];
    }
    final deduped = <String, FundForumPost>{};
    for (var page = 1; page <= pageLimit; page++) {
      final html = await _getText(_listUri(normalizedCode, page));
      for (final post in parseListHtml(normalizedCode, html)) {
        deduped.putIfAbsent(post.postId, () => post);
        if (deduped.length >= postLimit) {
          break;
        }
      }
      if (deduped.length >= postLimit) {
        break;
      }
    }

    final detailed = <FundForumPost>[];
    final posts = deduped.values.take(postLimit).toList();
    for (var index = 0; index < posts.length; index++) {
      final post = posts[index];
      try {
        final html = await _getText(Uri.parse(post.url));
        detailed.add(parseDetailHtml(post, html, replyLimit: replyLimit));
      } catch (_) {
        detailed.add(post);
      }
      if (_detailDelay > Duration.zero && index < posts.length - 1) {
        await Future<void>.delayed(_detailDelay);
      }
    }
    return detailed;
  }

  @visibleForTesting
  List<FundForumPost> parseListHtml(String fundCode, String html) {
    final normalizedCode = _normalizeFundCode(fundCode);
    final document = html_parser.parse(html);
    final legacyPosts = document
        .querySelectorAll('div.articleh.normal_post')
        .map((row) => _parseListRow(normalizedCode, row))
        .whereType<FundForumPost>()
        .toList();
    if (legacyPosts.isNotEmpty) {
      return legacyPosts;
    }
    final articleListPosts = _parseArticleListPosts(
      normalizedCode,
      _decodeAssignedObject(html, 'article_list'),
    );
    if (articleListPosts.isNotEmpty) {
      return articleListPosts;
    }
    return document
        .querySelectorAll('tr.listitem')
        .map((row) => _parseTableListRow(normalizedCode, row))
        .whereType<FundForumPost>()
        .toList();
  }

  @visibleForTesting
  FundForumPost parseDetailHtml(
    FundForumPost base,
    String html, {
    int replyLimit = 50,
  }) {
    final postJson = _decodeAssignedObject(html, 'post_article');
    final replyJson = _decodeAssignedObject(html, 'reply_list');
    final post = postJson['post'] is Map
        ? Map<String, dynamic>.from(postJson['post'] as Map)
        : <String, dynamic>{};
    final user = post['post_user'] is Map
        ? Map<String, dynamic>.from(post['post_user'] as Map)
        : <String, dynamic>{};
    final rawContent =
        post['post_content']?.toString() ??
        post['post_abstract']?.toString() ??
        '';
    final title = nonEmptyOrFallback(
      post['post_title']?.toString(),
      base.title,
    );
    final comments = intFromJson(post['post_comment_count'], base.commentCount);
    final replies = _parseReplies(
      base.postId,
      replyJson,
      replyLimit: replyLimit,
    );
    return base.copyWith(
      title: title,
      textSnippet: _truncate(_plainTextFromHtml(rawContent), 220),
      authorHash: _hashAuthor(
        user['user_id']?.toString() ?? user['user_nickname']?.toString() ?? '',
      ),
      publishedAt: post['post_publish_time']?.toString() ?? base.publishedAt,
      lastUpdatedAt:
          post['post_last_time']?.toString() ??
          post['post_display_time']?.toString() ??
          base.lastUpdatedAt,
      readCount: intFromJson(post['post_click_count'], base.readCount),
      commentCount: comments > 0 ? comments : replies.length,
      replies: replies,
    );
  }

  FundForumPost? _parseListRow(String fundCode, dom.Element row) {
    final link = row.querySelector('span.l3 a[href]');
    final href = link?.attributes['href'] ?? '';
    final match = RegExp(r'/news,of(\d{6}),(\d+)\.html').firstMatch(href);
    if (match == null || match.group(1) != fundCode) {
      return null;
    }
    final authorLink = row.querySelector('span.l4 a');
    final authorToken =
        authorLink?.attributes['data-popper'] ?? authorLink?.text.trim() ?? '';
    final lastUpdated = _normalizeForumTime(row.querySelector('span.l5')?.text);
    final title = nonEmptyOrFallback(
      link?.attributes['title'],
      _normalizeText(link?.text ?? ''),
    );
    return FundForumPost(
      fundCode: fundCode,
      postId: match.group(2)!,
      title: title,
      textSnippet: title,
      authorHash: _hashAuthor(authorToken),
      publishedAt: '',
      lastUpdatedAt: lastUpdated,
      readCount: intFromJson(row.querySelector('span.l1')?.text),
      commentCount: intFromJson(row.querySelector('span.l2')?.text),
      url: Uri.https('guba.eastmoney.com', href).toString(),
    );
  }

  FundForumPost? _parseTableListRow(String fundCode, dom.Element row) {
    final link = row.querySelector('td div.title a[data-postid], td .title a');
    final postId =
        link?.attributes['data-postid'] ??
        RegExp(
          r'/news,[^,]+,(\d+)\.html',
        ).firstMatch(link?.attributes['href'] ?? '')?.group(1) ??
        '';
    if (postId.isEmpty) {
      return null;
    }
    final title = nonEmptyOrFallback(
      link?.attributes['title'],
      _normalizeText(link?.text ?? ''),
    );
    if (title.trim().isEmpty) {
      return null;
    }
    final authorLink = row.querySelector('td div.author a, td .author a');
    final authorToken =
        authorLink?.attributes['href'] ?? authorLink?.text ?? '';
    final lastUpdated = _normalizeForumTime(
      row.querySelector('td div.update, td .update')?.text,
    );
    return FundForumPost(
      fundCode: fundCode,
      postId: postId,
      title: title,
      textSnippet: title,
      authorHash: _hashAuthor(authorToken),
      publishedAt: '',
      lastUpdatedAt: lastUpdated,
      readCount: intFromJson(row.querySelector('td div.read, td .read')?.text),
      commentCount: intFromJson(
        row.querySelector('td div.reply, td .reply')?.text,
      ),
      url: Uri.https(
        'guba.eastmoney.com',
        '/news,of$fundCode,$postId.html',
      ).toString(),
    );
  }

  List<FundForumPost> _parseArticleListPosts(
    String fundCode,
    Map<String, dynamic> articleList,
  ) {
    final entries = articleList['re'] as List<dynamic>? ?? <dynamic>[];
    return entries
        .whereType<Map>()
        .map((entry) {
          final json = Map<String, dynamic>.from(entry);
          final stockbarCode = json['stockbar_code']?.toString() ?? '';
          if (_normalizeFundCode(stockbarCode) != fundCode) {
            return null;
          }
          final postId = json['post_id']?.toString() ?? '';
          if (postId.isEmpty) {
            return null;
          }
          final title = nonEmptyOrFallback(
            json['post_title']?.toString(),
            json['post_abstract']?.toString() ?? '',
          );
          if (title.trim().isEmpty) {
            return null;
          }
          final rawSnippet =
              json['post_abstract']?.toString() ??
              json['post_content']?.toString() ??
              title;
          final user = json['post_user'] is Map
              ? Map<String, dynamic>.from(json['post_user'] as Map)
              : <String, dynamic>{};
          return FundForumPost(
            fundCode: fundCode,
            postId: postId,
            title: _normalizeText(title),
            textSnippet: _truncate(_plainTextFromHtml(rawSnippet), 220),
            authorHash: _hashAuthor(
              json['user_id']?.toString() ??
                  user['user_id']?.toString() ??
                  json['user_nickname']?.toString() ??
                  user['user_nickname']?.toString() ??
                  '',
            ),
            publishedAt: json['post_publish_time']?.toString() ?? '',
            lastUpdatedAt:
                json['post_last_time']?.toString() ??
                json['post_display_time']?.toString() ??
                '',
            readCount: intFromJson(json['post_click_count']),
            commentCount: intFromJson(json['post_comment_count']),
            url: Uri.https(
              'guba.eastmoney.com',
              '/news,of$fundCode,$postId.html',
            ).toString(),
          );
        })
        .whereType<FundForumPost>()
        .toList();
  }

  List<FundForumReply> _parseReplies(
    String postId,
    Map<String, dynamic> replyJson, {
    required int replyLimit,
  }) {
    final entries = replyJson['re'] as List<dynamic>? ?? <dynamic>[];
    return entries
        .whereType<Map>()
        .take(replyLimit)
        .map((entry) {
          final reply = Map<String, dynamic>.from(entry);
          final user = reply['reply_user'] is Map
              ? Map<String, dynamic>.from(reply['reply_user'] as Map)
              : <String, dynamic>{};
          return FundForumReply(
            replyId: reply['reply_id']?.toString() ?? '',
            postId: postId,
            textSnippet: _truncate(
              _plainTextFromHtml(reply['reply_text']?.toString() ?? ''),
              180,
            ),
            authorHash: _hashAuthor(
              user['user_id']?.toString() ??
                  user['user_nickname']?.toString() ??
                  '',
            ),
            publishedAt: reply['reply_publish_time']?.toString() ?? '',
            likeCount: intFromJson(reply['reply_like_count']),
          );
        })
        .where((reply) => reply.textSnippet.isNotEmpty)
        .toList();
  }

  Future<String> _getText(Uri uri) async {
    http.Response? lastResponse;
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await _client
            .get(uri, headers: _headers)
            .timeout(_timeout);
        if (!_shouldRetry(response.statusCode) || attempt == 1) {
          if (response.statusCode < 200 || response.statusCode >= 300) {
            throw Exception('基金吧接口异常：${response.statusCode}');
          }
          return utf8.decode(response.bodyBytes, allowMalformed: true);
        }
        lastResponse = response;
      } on TimeoutException catch (error) {
        lastError = error;
        if (attempt == 1) {
          break;
        }
      } on http.ClientException catch (error) {
        lastError = error;
        if (attempt == 1) {
          break;
        }
      }
      await Future<void>.delayed(Duration(milliseconds: 600 * (attempt + 1)));
    }
    if (lastResponse != null) {
      throw Exception('基金吧接口异常：${lastResponse.statusCode}');
    }
    throw Exception('基金吧请求失败：${lastError ?? '未知错误'}');
  }

  bool _shouldRetry(int statusCode) {
    return statusCode == 429 ||
        statusCode == 502 ||
        statusCode == 503 ||
        statusCode == 504;
  }

  Uri _listUri(String fundCode, int page) {
    final path = page <= 1
        ? '/list,of$fundCode.html'
        : '/list,of$fundCode,f_$page.html';
    return Uri.https('guba.eastmoney.com', path);
  }
}

CommunityLabelingResult buildRuleBasedCommunityLabelingResult(
  List<FundSnapshot> funds,
  Map<String, List<FundForumPost>> postsByFund,
) {
  final insights = <FundCommunityInsight>[];
  final labels = <CommunityItemLabel>[];
  for (final fund in funds) {
    final posts = postsByFund[fund.code] ?? const <FundForumPost>[];
    final itemLabels = <CommunityItemLabel>[];
    for (final post in posts) {
      final postLabel = _labelCommunityText(
        itemId: 'post:${post.postId}',
        text: '${post.title} ${post.textSnippet}',
      );
      itemLabels.add(postLabel);
      for (final reply in post.replies) {
        itemLabels.add(
          _labelCommunityText(
            itemId: 'reply:${reply.replyId}',
            text: reply.textSnippet,
          ),
        );
      }
    }
    labels.addAll(itemLabels);
    insights.add(_aggregateCommunityInsight(fund, posts, itemLabels));
  }
  return CommunityLabelingResult(insights: insights, itemLabels: labels);
}

CommunityItemLabel _labelCommunityText({
  required String itemId,
  required String text,
}) {
  final normalized = text.trim();
  final topics = <String>[
    if (_containsAny(normalized, const <String>[
      '跌',
      '亏',
      '回撤',
      '绿',
      '套',
      '腰斩',
    ]))
      '净值回撤',
    if (_containsAny(normalized, const <String>[
      '经理',
      '基金经理',
      '公司',
      '易方达',
      '诺安',
      '信任',
      '投诉',
      '骂',
    ]))
      '经理/公司信任',
    if (_containsAny(normalized, const <String>[
      '补仓',
      '加仓',
      '定投',
      '低吸',
      '买入',
      '筹码',
    ]))
      '补仓/定投',
    if (_containsAny(normalized, const <String>[
      '赎回',
      '清仓',
      '卖了',
      '跑路',
      '割肉',
      '撤',
    ]))
      '赎回/清仓',
    if (_containsAny(normalized, const <String>['持仓', '估值', '重仓', '净值', '调仓']))
      '估值/持仓',
    if (_containsAny(normalized, const <String>['同类', '别人家', '跑输', '排名', '比较']))
      '同类比较',
    if (_containsAny(normalized, const <String>[
      '平台',
      '费率',
      '天天基金',
      '支付宝',
      '体验',
    ]))
      '平台/费率/体验',
    if (_containsAny(normalized, const <String>[
      '大盘',
      '美股',
      '汇率',
      '利率',
      '行业',
      '政策',
      '宏观',
    ]))
      '宏观/行业',
  ];
  final biases = <String>[
    if (_containsAny(normalized, const <String>['亏', '回本', '受不了', '割肉', '血汗钱']))
      '亏损厌恶',
    if (_containsAny(normalized, const <String>[
      '今天',
      '最近',
      '这几天',
      '天天跌',
      '一直跌',
    ]))
      '近因偏差',
    if (_containsAny(normalized, const <String>['成本', '本钱', '回本', '买在', '套在']))
      '锚定成本',
    if (_containsAny(normalized, const <String>['大家', '都在', '一起', '跟着', '没人买']))
      '羊群效应',
    if (_containsAny(normalized, const <String>['永远', '肯定', '一定', '彻底', '没救']))
      '过度外推',
    if (_containsAny(normalized, const <String>['果然', '早说', '证明', '就是']))
      '确认偏误',
    if (_containsAny(normalized, const <String>['涨了就卖', '落袋', '止盈', '拿不住']))
      '处置效应',
  ];
  final anxiety = _communityScore(normalized, const <String>[
    '亏',
    '跌',
    '回撤',
    '套',
    '投诉',
    '受不了',
    '血汗钱',
    '焦虑',
    '担心',
  ]);
  final redemption = _communityScore(normalized, const <String>[
    '赎回',
    '清仓',
    '割肉',
    '卖了',
    '跑路',
    '撤',
    '不玩了',
  ]);
  final hasPositiveSignal = _containsAny(normalized, const <String>[
    '加仓',
    '低吸',
    '看好',
    '上涨',
    '反弹',
    '补仓',
  ]);
  final hasNegativeSignal =
      topics.contains('赎回/清仓') ||
      _containsAny(normalized, const <String>['亏', '跌', '回撤', '套', '投诉', '割肉']);
  final sentiment =
      (redemption >= 55 || anxiety >= 65 || hasNegativeSignal) &&
          !hasPositiveSignal
      ? '偏谨慎'
      : hasPositiveSignal
      ? '偏多'
      : '中性';
  return CommunityItemLabel(
    itemId: itemId,
    sentiment: sentiment,
    topics: topics.isEmpty ? const <String>['其他'] : topics.take(3).toList(),
    cognitiveBiases: biases.isEmpty
        ? const <String>['无明显偏差']
        : biases.take(3).toList(),
    holdingAnxietyScore: anxiety,
    redemptionTendencyScore: redemption,
  );
}

FundCommunityInsight _aggregateCommunityInsight(
  FundSnapshot fund,
  List<FundForumPost> posts,
  List<CommunityItemLabel> labels,
) {
  final replyCount = posts.fold<int>(
    0,
    (sum, post) =>
        sum + (post.replies.isEmpty ? post.commentCount : post.replies.length),
  );
  final readCount = posts.fold<int>(0, (sum, post) => sum + post.readCount);
  final positiveCount = labels.where((label) => label.sentiment == '偏多').length;
  final negativeCount = labels
      .where((label) => label.sentiment == '偏谨慎')
      .length;
  final positivePercentage = labels.isEmpty
      ? 0
      : (positiveCount * 100 / labels.length).round();
  final negativePercentage = labels.isEmpty
      ? 0
      : (negativeCount * 100 / labels.length).round();
  final anxiety = labels.isEmpty
      ? 0
      : (labels.fold<int>(0, (sum, label) => sum + label.holdingAnxietyScore) /
                labels.length)
            .round();
  final redemption = labels.isEmpty
      ? 0
      : (labels.fold<int>(
                  0,
                  (sum, label) => sum + label.redemptionTendencyScore,
                ) /
                labels.length)
            .round();
  final sentiment = _dominantSentiment(labels, anxiety, redemption);
  final topTopics = _topLabels(
    labels.expand((label) => label.topics),
    fallback: '其他',
  );
  final topBiases = _topLabels(
    labels.expand((label) => label.cognitiveBiases),
    fallback: '无明显偏差',
  );
  final samples = _representativeSamples(posts);
  final positiveHighlight = _bestCommunityHighlight(
    posts: posts,
    labels: labels,
    sentiment: '偏多',
  );
  final negativeHighlight = _bestCommunityHighlight(
    posts: posts,
    labels: labels,
    sentiment: '偏谨慎',
  );
  final summary = posts.isEmpty
      ? '暂无可用基金吧样本。'
      : '基金吧近样本以${topTopics.take(2).join('、')}为主，整体情绪$sentiment，正面 $positivePercentage%，消极 $negativePercentage%，持仓焦虑 $anxiety/100，赎回倾向 $redemption/100。该信号只代表散户讨论热度，不等同于基金基本面。';
  return FundCommunityInsight(
    fundCode: fund.code,
    fundName: fund.name,
    postCount: posts.length,
    replyCount: replyCount,
    readCount: readCount,
    overallSentiment: sentiment,
    topTopics: topTopics,
    topCognitiveBiases: topBiases,
    holdingAnxietyScore: anxiety,
    redemptionTendencyScore: redemption,
    positivePercentage: positivePercentage,
    negativePercentage: negativePercentage,
    positiveHighlight: positiveHighlight,
    negativeHighlight: negativeHighlight,
    summary: summary,
    representativeSamples: samples,
  );
}

String _dominantSentiment(
  List<CommunityItemLabel> labels,
  int anxiety,
  int redemption,
) {
  if (labels.isEmpty) {
    return '中性';
  }
  final counts = <String, int>{};
  for (final label in labels) {
    counts[label.sentiment] = (counts[label.sentiment] ?? 0) + 1;
  }
  final cautious = counts['偏谨慎'] ?? 0;
  final bullish = counts['偏多'] ?? 0;
  if (redemption >= 45 || anxiety >= 60 || cautious > labels.length / 3) {
    return '偏谨慎';
  }
  if (bullish > cautious && anxiety < 55) {
    return '偏多';
  }
  return '中性';
}

List<String> _topLabels(Iterable<String> labels, {required String fallback}) {
  final counts = <String, int>{};
  for (final label in labels) {
    final normalized = label.trim();
    if (normalized.isEmpty) {
      continue;
    }
    counts[normalized] = (counts[normalized] ?? 0) + 1;
  }
  if (counts.isEmpty) {
    return <String>[fallback];
  }
  final entries = counts.entries.toList()
    ..sort((left, right) {
      final countOrder = right.value.compareTo(left.value);
      return countOrder == 0 ? left.key.compareTo(right.key) : countOrder;
    });
  return entries.take(3).map((entry) => entry.key).toList();
}

List<String> _representativeSamples(List<FundForumPost> posts) {
  final samples = <String>[];
  for (final post in posts) {
    final text = _truncate(
      post.textSnippet.trim().isEmpty ? post.title : post.textSnippet,
      80,
    );
    if (text.isNotEmpty) {
      samples.add(text);
    }
    if (samples.length >= 3) {
      break;
    }
    for (final reply in post.replies) {
      final replyText = _truncate(reply.textSnippet, 80);
      if (replyText.isNotEmpty) {
        samples.add(replyText);
      }
      if (samples.length >= 3) {
        break;
      }
    }
    if (samples.length >= 3) {
      break;
    }
  }
  return samples;
}

CommunityHighlight _bestCommunityHighlight({
  required List<FundForumPost> posts,
  required List<CommunityItemLabel> labels,
  required String sentiment,
}) {
  final labelById = <String, CommunityItemLabel>{
    for (final label in labels) label.itemId: label,
  };
  CommunityHighlight best = const CommunityHighlight(text: '', url: '');
  for (final post in posts) {
    final postLabel = labelById['post:${post.postId}'];
    if (postLabel?.sentiment == sentiment) {
      final candidate = CommunityHighlight(
        text: _truncate(
          post.textSnippet.trim().isEmpty ? post.title : post.textSnippet,
          96,
        ),
        url: post.url,
        sentiment: sentiment,
        heatScore: _postHeatScore(post),
      );
      if (candidate.heatScore > best.heatScore) {
        best = candidate;
      }
    }
    for (final reply in post.replies) {
      final replyLabel = labelById['reply:${reply.replyId}'];
      if (replyLabel?.sentiment != sentiment) {
        continue;
      }
      final candidate = CommunityHighlight(
        text: _truncate(reply.textSnippet, 96),
        url: post.url,
        sentiment: sentiment,
        heatScore: _replyHeatScore(post, reply),
      );
      if (candidate.heatScore > best.heatScore) {
        best = candidate;
      }
    }
  }
  return best;
}

int _postHeatScore(FundForumPost post) {
  return post.readCount + post.commentCount * 30;
}

int _replyHeatScore(FundForumPost post, FundForumReply reply) {
  return (post.readCount / 10).round() +
      post.commentCount * 10 +
      reply.likeCount * 60;
}

bool _containsAny(String text, List<String> keywords) {
  return keywords.any(text.contains);
}

int _communityScore(String text, List<String> keywords) {
  var score = 0;
  for (final keyword in keywords) {
    if (text.contains(keyword)) {
      score += 18;
    }
  }
  if (text.length > 80 && score > 0) {
    score += 10;
  }
  if (score > 100) {
    return 100;
  }
  return score;
}

Map<String, dynamic> _decodeAssignedObject(String html, String variableName) {
  final raw = _extractAssignedObject(html, variableName);
  if (raw == null || raw.isEmpty) {
    return <String, dynamic>{};
  }
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : <String, dynamic>{};
  } catch (_) {
    return <String, dynamic>{};
  }
}

String? _extractAssignedObject(String source, String variableName) {
  final marker = RegExp('\\bvar\\s+$variableName\\s*=').firstMatch(source);
  if (marker == null) {
    return null;
  }
  final objectStart = source.indexOf('{', marker.end);
  if (objectStart < 0) {
    return null;
  }
  var depth = 0;
  var inString = false;
  var escaped = false;
  for (var index = objectStart; index < source.length; index++) {
    final unit = source.codeUnitAt(index);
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
        return source.substring(objectStart, index + 1);
      }
    }
  }
  return null;
}

String _plainTextFromHtml(String html) {
  return _normalizeText(html_parser.parseFragment(html).text ?? '');
}

String _normalizeText(String value) {
  return value.replaceAll('\u00A0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _normalizeForumTime(String? value) {
  final normalized = _normalizeText(value ?? '');
  if (RegExp(r'^\d{2}-\d{2} \d{2}:\d{2}$').hasMatch(normalized)) {
    return '${DateTime.now().year}-$normalized';
  }
  return normalized;
}

String _normalizeFundCode(String value) {
  final match = RegExp(r'\d{6}').firstMatch(value);
  return match?.group(0) ?? '';
}

String _hashAuthor(String value) {
  final normalized = value.trim().isEmpty ? 'unknown' : value.trim();
  final digest = sha256.convert(utf8.encode('eastmoney|fundbar|$normalized'));
  return digest.toString().substring(0, 16);
}

String _truncate(String value, int maxLength) {
  final normalized = _normalizeText(value);
  if (normalized.length <= maxLength) {
    return normalized;
  }
  return '${normalized.substring(0, maxLength)}...';
}
