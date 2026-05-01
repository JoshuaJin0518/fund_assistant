// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

final Set<String> _registeredViewTypes = <String>{};

Widget createIframeView(String url) {
  final viewType = 'iframe-$url';
  if (_registeredViewTypes.add(viewType)) {
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final iframe = html.IFrameElement()
        ..src = url
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%';
      return iframe;
    });
  }
  return HtmlElementView(viewType: viewType);
}

Widget createGlassBackdropView({
  required Color color,
  required double blurSigma,
  double borderRadius = 0,
}) {
  final viewType =
      'glass-backdrop-${color.toARGB32()}-${blurSigma.toStringAsFixed(1)}'
      '-${borderRadius.toStringAsFixed(1)}';
  if (_registeredViewTypes.add(viewType)) {
    final cssColor = _toCssColor(color);
    final blur = 'blur(${blurSigma.toStringAsFixed(1)}px)';
    final radius = '${borderRadius.toStringAsFixed(1)}px';
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final div = html.DivElement()
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.display = 'block'
        ..style.backgroundColor = cssColor
        ..style.borderRadius = radius
        ..style.overflow = 'hidden'
        ..style.pointerEvents = 'none';
      div.style.setProperty('backdrop-filter', blur);
      div.style.setProperty('-webkit-backdrop-filter', blur);
      return div;
    });
  }
  return HtmlElementView(viewType: viewType);
}

String _toCssColor(Color color) {
  final value = color.toARGB32();
  final alpha = ((value >> 24) & 0xff) / 255;
  final red = (value >> 16) & 0xff;
  final green = (value >> 8) & 0xff;
  final blue = value & 0xff;
  return 'rgba($red, $green, $blue, ${alpha.toStringAsFixed(3)})';
}
