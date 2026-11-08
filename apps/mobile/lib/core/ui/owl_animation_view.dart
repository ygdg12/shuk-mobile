import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../theme.dart';
import 'owl_animation_web_stub.dart'
    if (dart.library.js_interop) 'owl_animation_web.dart' as web_scene;

/// Plays one of the bundled "Wise Owl" 3D scenes (exported from the
/// `Wise Owl 3D Animations.html` asset) inside a transparent WebView.
///
/// Android and iOS play the scene in a WebView. Web embeds the same HTML file
/// in a transparent `<iframe>`. Desktop and widget tests show the static
/// [fallbackAsset] so onboarding keeps working without a platform WebView.
class OwlAnimationView extends StatefulWidget {
  const OwlAnimationView({
    super.key,
    required this.scene,
    required this.fallbackAsset,
    this.fit = BoxFit.contain,
  });

  /// Zero-based scene index (the export ships with three owl animations).
  final int scene;

  /// Static image shown while the WebView loads or when it is unavailable.
  final String fallbackAsset;

  final BoxFit fit;

  @override
  State<OwlAnimationView> createState() => _OwlAnimationViewState();
}

class _OwlAnimationViewState extends State<OwlAnimationView> {
  WebViewController? _controller;
  bool _ready = false;
  bool _failed = false;

  static bool get _webViewSupported {
    if (kIsWeb) return false;
    if (WebViewPlatform.instance == null) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  void initState() {
    super.initState();
    if (!_webViewSupported) return;

    final scene = widget.scene.clamp(0, 2).toInt();
    final controller = WebViewController();
    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => _handlePageFinished(controller),
          onWebResourceError: (error) {
            if (mounted && (error.isForMainFrame ?? true)) {
              setState(() => _failed = true);
            }
          },
        ),
      )
      ..loadFlutterAsset('assets/images/owl_scene_$scene.html');
    _controller = controller;
  }

  Future<void> _handlePageFinished(WebViewController controller) async {
    var threeLoaded = false;
    try {
      final result = await controller.runJavaScriptReturningResult(
        'typeof THREE',
      );
      final value = result.toString();
      threeLoaded = value.contains('object') || value.contains('function');
    } catch (_) {
      threeLoaded = false;
    }
    if (!mounted) return;
    setState(() {
      _ready = threeLoaded;
      _failed = !threeLoaded;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return IgnorePointer(
        child: web_scene.buildWebOwlScene(
          scene: widget.scene.clamp(0, 2).toInt(),
          fallback: _buildFallback(),
        ),
      );
    }

    final controller = _controller;
    if (controller == null || _failed) {
      return _buildFallback();
    }

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!_ready) _buildFallback(),
          WebViewWidget(controller: controller),
        ],
      ),
    );
  }

  Widget _buildFallback() {
    return Image.asset(
      widget.fallbackAsset,
      fit: widget.fit,
      errorBuilder: (context, error, stackTrace) => const Center(
        child: Icon(Icons.auto_awesome, size: 64, color: ShukColors.orange),
      ),
    );
  }
}
