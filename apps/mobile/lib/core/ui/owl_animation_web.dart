import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// Embeds one of the bundled owl scene HTML files in a transparent `<iframe>`.
///
/// Flutter web cannot host a native WebView, so the same offline HTML scenes
/// used on mobile are loaded here instead.
Widget buildWebOwlScene({
  required int scene,
  required Widget fallback,
}) {
  return _WebOwlScene(scene: scene, fallback: fallback);
}

class _WebOwlScene extends StatefulWidget {
  const _WebOwlScene({required this.scene, required this.fallback});

  final int scene;
  final Widget fallback;

  @override
  State<_WebOwlScene> createState() => _WebOwlSceneState();
}

class _WebOwlSceneState extends State<_WebOwlScene> {
  bool _ready = false;

  String get _url => ui_web.assetManager.getAssetUrl(
        'assets/images/owl_scene_${widget.scene}.html',
      );

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!_ready) widget.fallback,
        HtmlElementView.fromTagName(
          tagName: 'iframe',
          hitTestBehavior: PlatformViewHitTestBehavior.transparent,
          onElementCreated: (Object element) {
            final iframe = element as web.HTMLIFrameElement;
            iframe.src = _url;
            iframe.style
              ..border = 'none'
              ..width = '100%'
              ..height = '100%'
              ..backgroundColor = 'transparent'
              ..overflow = 'hidden'
              ..pointerEvents = 'none';
            iframe.setAttribute('scrolling', 'no');
            iframe.setAttribute('allowtransparency', 'true');
            iframe.setAttribute('title', 'Shuk owl animation');
            iframe.addEventListener(
              'load',
              ((web.Event event) {
                if (mounted) setState(() => _ready = true);
              }).toJS,
            );
          },
        ),
      ],
    );
  }
}
