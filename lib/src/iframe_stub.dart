import 'package:flutter/widgets.dart';

Widget createIframeView(String url) {
  throw UnsupportedError('createIframeView is only supported on web');
}

Widget createGlassBackdropView({
  required Color color,
  required double blurSigma,
  double borderRadius = 0,
}) {
  throw UnsupportedError('createGlassBackdropView is only supported on web');
}
