// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:async';
import 'dart:html' as html;
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

Future<Map<String, dynamic>> eastMoneyLoadJsonp(
  Uri uri, {
  required String callbackName,
  Duration timeout = const Duration(seconds: 15),
}) async {
  final completer = Completer<Map<String, dynamic>>();
  final script = html.ScriptElement()
    ..src = uri.toString()
    ..async = true;
  final previousCallback = _captureProperty(callbackName);
  var cleaned = false;

  void cleanup() {
    if (cleaned) {
      return;
    }
    cleaned = true;
    script.remove();
    _restoreProperty(callbackName, previousCallback);
  }

  globalContext[callbackName] = ((JSAny? data) {
    if (!completer.isCompleted) {
      final dartData = data?.dartify();
      completer.complete(
        dartData is Map
            ? Map<String, dynamic>.from(dartData)
            : <String, dynamic>{},
      );
    }
    cleanup();
  }).toJS;

  script.onError.first.then((_) {
    if (!completer.isCompleted) {
      completer.completeError(Exception('脚本加载失败：$uri'));
    }
    cleanup();
  });

  _scriptHost().append(script);

  return completer.future.timeout(
    timeout,
    onTimeout: () {
      cleanup();
      throw TimeoutException('脚本加载超时：$uri');
    },
  );
}

Future<Map<String, dynamic>> eastMoneyLoadGlobals(
  Uri uri,
  List<String> globalNames, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final completer = Completer<Map<String, dynamic>>();
  final script = html.ScriptElement()
    ..src = uri.toString()
    ..async = true;
  final previousValues = <String, dynamic>{
    for (final name in globalNames) name: _captureProperty(name),
  };
  var cleaned = false;

  void cleanup() {
    if (cleaned) {
      return;
    }
    cleaned = true;
    script.remove();
    for (final entry in previousValues.entries) {
      _restoreProperty(entry.key, entry.value);
    }
  }

  script.onLoad.first.then((_) {
    if (!completer.isCompleted) {
      final values = <String, dynamic>{};
      for (final name in globalNames) {
        values[name] = _dartifyProperty(name);
      }
      completer.complete(values);
    }
    cleanup();
  });

  script.onError.first.then((_) {
    if (!completer.isCompleted) {
      completer.completeError(Exception('脚本加载失败：$uri'));
    }
    cleanup();
  });

  _scriptHost().append(script);

  return completer.future.timeout(
    timeout,
    onTimeout: () {
      cleanup();
      throw TimeoutException('脚本加载超时：$uri');
    },
  );
}

html.Element _scriptHost() {
  return html.document.head ??
      html.document.body ??
      html.document.documentElement!;
}

final Object _missing = Object();

dynamic _captureProperty(String name) {
  if (globalContext.has(name)) {
    return globalContext[name];
  }
  return _missing;
}

void _restoreProperty(String name, dynamic previousValue) {
  try {
    if (identical(previousValue, _missing)) {
      if (globalContext.has(name)) {
        globalContext[name] = null;
      }
      return;
    }
    globalContext[name] = previousValue as JSAny?;
  } catch (_) {
    // Some globals created by third-party scripts are non-configurable window
    // properties in Chrome debug builds. Cleanup must never surface as an app
    // error because the loaded payload has already been captured.
  }
}

dynamic _dartifyProperty(String name) {
  if (!globalContext.has(name)) {
    return null;
  }
  return globalContext[name]?.dartify();
}
