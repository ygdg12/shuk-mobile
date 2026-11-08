import 'package:flutter/widgets.dart';

/// Non-web platforms cannot embed an HTML document this way, so they simply
/// keep showing the supplied fallback widget.
Widget buildWebOwlScene({
  required int scene,
  required Widget fallback,
}) {
  return fallback;
}
