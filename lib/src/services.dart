import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'eastmoney_browser.dart';
import 'models.dart';

part 'services/prompt.dart';
part 'services/brief_parser.dart';
part 'services/store.dart';
part 'services/eastmoney_fund_repository.dart';
part 'services/fund_community_repository.dart';
part 'services/etf_flow_repository.dart';
part 'services/mainline_signal_service.dart';
part 'services/mainline_swarm_analysis_service.dart';
part 'services/market_service.dart';
part 'services/llm_service.dart';
part 'services/representative_stocks.dart';
part 'services/live_brief_repository.dart';

int _eastMoneyCallbackSeed = 0;

String _eastMoneyCallbackName(String prefix) {
  final seed = _eastMoneyCallbackSeed++;
  return '${prefix}_${DateTime.now().millisecondsSinceEpoch}_$seed';
}
