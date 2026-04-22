import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LiveChatViewApp());
}

class LiveChatViewApp extends StatelessWidget {
  const LiveChatViewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LiveChatView',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C5CE7),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const LiveChatPage(),
    );
  }
}

class LiveChatPage extends StatefulWidget {
  const LiveChatPage({super.key});

  @override
  State<LiveChatPage> createState() => _LiveChatPageState();
}

enum BgOption { dark, light, gray }

class _LiveChatPageState extends State<LiveChatPage> {
  InAppWebViewController? _webViewController;
  String? _currentUrl;
  String _customCss = '';
  double _zoomLevel = 1.0;
  bool _isLoading = false;
  bool _isControlsExpanded = true;
  BgOption _bgOption = BgOption.dark;

  static const double _controlHeight = 38.0;

  Color get _bgColor {
    switch (_bgOption) {
      case BgOption.dark:
        return const Color(0xFF1A1A2E);
      case BgOption.light:
        return const Color(0xFFF5F5F5);
      case BgOption.gray:
        return const Color(0xFF3A3A4A);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadCss();
  }

  Future<void> _loadCss() async {
    final css = await rootBundle.loadString('css');
    setState(() {
      _customCss = css;
    });
  }

  Future<void> _injectCss() async {
    if (_webViewController == null || _customCss.isEmpty) return;

    final escapedCss = _customCss
        .replaceAll('\\', '\\\\')
        .replaceAll('\'', '\\\'')
        .replaceAll('\n', '\\n')
        .replaceAll('\r', '');

    await _webViewController!.evaluateJavascript(source: '''
      (function() {
        var existingStyle = document.getElementById('custom-livechat-css');
        if (existingStyle) existingStyle.remove();
        var style = document.createElement('style');
        style.id = 'custom-livechat-css';
        style.textContent = '$escapedCss';
        document.head.appendChild(style);
      })();
    ''');
  }

  Future<void> _enableScrolling() async {
    if (_webViewController == null) return;
    await _webViewController!.evaluateJavascript(source: '''
      (function() {
        var existingStyle = document.getElementById('scroll-override-css');
        if (existingStyle) existingStyle.remove();
        var style = document.createElement('style');
        style.id = 'scroll-override-css';
        style.textContent = '#item-scroller.yt-live-chat-item-list-renderer { overflow-y: auto !important; } #item-scroller.yt-live-chat-item-list-renderer::-webkit-scrollbar { width: 6px !important; } #item-scroller.yt-live-chat-item-list-renderer::-webkit-scrollbar-thumb { background: rgba(255,255,255,0.2) !important; border-radius: 3px !important; } #item-scroller.yt-live-chat-item-list-renderer::-webkit-scrollbar-track { background: transparent !important; }';
        document.head.appendChild(style);
      })();
    ''');
  }

  Future<void> _applyBgColor() async {
    if (_webViewController == null) return;
    final hex = '#${_bgColor.value.toRadixString(16).substring(2)}';
    await _webViewController!.evaluateJavascript(source: '''
      (function() {
        var existingStyle = document.getElementById('bg-override-css');
        if (existingStyle) existingStyle.remove();
        var style = document.createElement('style');
        style.id = 'bg-override-css';
        style.textContent = 'html, body, yt-live-chat-renderer, yt-live-chat-item-list-renderer, #items.yt-live-chat-item-list-renderer, #item-list.yt-live-chat-item-list-renderer, #contents.yt-live-chat-renderer, #chat.yt-live-chat-renderer, #item-scroller.yt-live-chat-item-list-renderer { background: $hex !important; background-color: $hex !important; }';
        document.head.appendChild(style);
      })();
    ''');
  }

  Future<void> _disableInteractions() async {
    if (_webViewController == null) return;
    await _webViewController!.evaluateJavascript(source: '''
      (function() {
        var existingStyle = document.getElementById('interaction-override-css');
        if (existingStyle) existingStyle.remove();
        var style = document.createElement('style');
        style.id = 'interaction-override-css';
        style.textContent = 'yt-live-chat-text-message-renderer, yt-live-chat-membership-item-renderer, yt-live-chat-paid-message-renderer, yt-live-chat-paid-sticker-renderer, ytd-sponsorships-live-chat-gift-purchase-announcement-renderer, yt-live-chat-text-message-renderer *, yt-live-chat-membership-item-renderer *, yt-live-chat-paid-message-renderer *, yt-live-chat-paid-sticker-renderer * { pointer-events: none !important; cursor: grab !important; user-select: none !important; -webkit-user-select: none !important; } #item-scroller.yt-live-chat-item-list-renderer, #items.yt-live-chat-item-list-renderer { pointer-events: auto !important; cursor: grab !important; } #item-scroller.yt-live-chat-item-list-renderer:active, #items.yt-live-chat-item-list-renderer:active { cursor: grabbing !important; } html, body, yt-live-chat-renderer, yt-live-chat-app { cursor: grab !important; } html:active, body:active, yt-live-chat-renderer:active, yt-live-chat-app:active { cursor: grabbing !important; }';
        document.head.appendChild(style);
      })();
    ''');
  }

  Future<void> _applyZoom() async {
    if (_webViewController == null) return;
    // Scale the base font-size (user CSS sets * { font-size: 20px })
    // and html font-size (which drives all rem units)
    final baseFontSize = (20 * _zoomLevel).toStringAsFixed(1);
    final htmlFontSize = (16 * _zoomLevel).toStringAsFixed(1);
    final emojiSize = (1.5 * _zoomLevel).toStringAsFixed(2);
    final lineHeight = (1.5 * _zoomLevel).toStringAsFixed(2);
    await _webViewController!.evaluateJavascript(source: '''
      (function() {
        var existingStyle = document.getElementById('zoom-override-css');
        if (existingStyle) existingStyle.remove();
        var style = document.createElement('style');
        style.id = 'zoom-override-css';
        style.textContent = 'html { font-size: ${htmlFontSize}px !important; } * { font-size: ${baseFontSize}px !important; line-height: ${lineHeight}rem !important; --yt-live-chat-emoji-size: ${emojiSize}rem !important; }';
        document.head.appendChild(style);
      })();
    ''');
  }

  void _refresh() {
    _webViewController?.reload();
  }

  void _zoomIn() {
    setState(() {
      _zoomLevel = (_zoomLevel + 0.1).clamp(0.3, 3.0);
    });
    _applyZoom();
  }

  void _zoomOut() {
    setState(() {
      _zoomLevel = (_zoomLevel - 0.1).clamp(0.3, 3.0);
    });
    _applyZoom();
  }

  void _showUrlDialog() {
    final controller = TextEditingController(text: _currentUrl ?? '');

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: const Color(0xFF2D2D3F),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.link, color: Color(0xFF6C5CE7), size: 24),
                    SizedBox(width: 10),
                    Text(
                      'Live Chat URL',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Paste a YouTube live chat popout URL',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: _controlHeight,
                  child: TextField(
                    controller: controller,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText:
                          'https://www.youtube.com/live_chat?is_popout=1&v=...',
                      hintStyle: TextStyle(
                        color: Colors.white.withValues(alpha: 0.25),
                        fontSize: 13,
                      ),
                      filled: true,
                      fillColor: const Color(0xFF1E1E2E),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: Color(0xFF6C5CE7),
                          width: 2,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 0,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          Icons.content_paste_rounded,
                          color: Colors.white.withValues(alpha: 0.5),
                          size: 20,
                        ),
                        tooltip: 'Paste from clipboard',
                        onPressed: () async {
                          final data =
                              await Clipboard.getData('text/plain');
                          if (data?.text != null) {
                            controller.text = data!.text!;
                            controller.selection =
                                TextSelection.fromPosition(
                              TextPosition(offset: controller.text.length),
                            );
                          }
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      height: _controlHeight,
                      child: TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: TextButton.styleFrom(
                          foregroundColor:
                              Colors.white.withValues(alpha: 0.6),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: _controlHeight,
                      child: ElevatedButton(
                        onPressed: () {
                          final url = controller.text.trim();
                          if (url.isNotEmpty) {
                            setState(() {
                              _currentUrl = url;
                              _isLoading = true;
                            });
                            _webViewController?.loadUrl(
                              urlRequest: URLRequest(url: WebUri(url)),
                            );
                          }
                          Navigator.pop(ctx);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6C5CE7),
                          foregroundColor: Colors.white,
                          padding:
                              const EdgeInsets.symmetric(horizontal: 24),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Set',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: Stack(
        children: [
          // Main content
          if (_currentUrl == null)
            _buildEmptyState()
          else
            Positioned.fill(
              child: Stack(
                children: [
                  InAppWebView(
                    initialUrlRequest:
                        URLRequest(url: WebUri(_currentUrl!)),
                    initialSettings: InAppWebViewSettings(
                      transparentBackground: true,
                      javaScriptEnabled: true,
                      userAgent:
                          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                    ),
                    onWebViewCreated: (controller) {
                      _webViewController = controller;
                    },
                    onLoadStop: (controller, url) async {
                      await _injectCss();
                      await _enableScrolling();
                      await _applyBgColor();
                      await _disableInteractions();
                      await _applyZoom();
                      setState(() {
                        _isLoading = false;
                      });
                      // Re-inject after YouTube dynamically loads content
                      Future.delayed(const Duration(seconds: 2), () {
                        _injectCss();
                        _enableScrolling();
                        _applyBgColor();
                        _disableInteractions();
                        _applyZoom();
                      });
                    },
                    onLoadStart: (controller, url) {
                      setState(() {
                        _isLoading = true;
                      });
                    },
                  ),
                  if (_isLoading)
                    const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF6C5CE7),
                        strokeWidth: 3,
                      ),
                    ),
                ],
              ),
            ),

          // Floating controls
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 16,
            right: MediaQuery.of(context).padding.right + 24,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Expand / Collapse toggle
                _buildControlButton(
                  icon: _isControlsExpanded
                      ? Icons.chevron_right_rounded
                      : Icons.chevron_left_rounded,
                  tooltip: _isControlsExpanded ? 'Collapse' : 'Expand',
                  onPressed: () {
                    setState(() {
                      _isControlsExpanded = !_isControlsExpanded;
                    });
                  },
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOutCubic,
                  alignment: Alignment.centerRight,
                  child: _isControlsExpanded
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(width: 6),
                            
                            // URL button
                            _buildControlButton(
                              icon: Icons.link_rounded,
                              tooltip: 'Set Live Chat URL',
                              onPressed: _showUrlDialog,
                              accent: true,
                            ),
                            const SizedBox(width: 6),

                            // Zoom out
                            _buildControlButton(
                              icon: Icons.remove_rounded,
                              tooltip: 'Zoom Out',
                              onPressed: _zoomOut,
                            ),
                            const SizedBox(width: 4),

                            // Zoom percentage dropdown
                            _buildZoomPopup(),
                            const SizedBox(width: 4),

                            // Zoom in
                            _buildControlButton(
                              icon: Icons.add_rounded,
                              tooltip: 'Zoom In',
                              onPressed: _zoomIn,
                            ),
                            const SizedBox(width: 6),

                            // Refresh button
                            _buildControlButton(
                              icon: Icons.refresh_rounded,
                              tooltip: 'Refresh',
                              onPressed: _refresh,
                            ),
                            const SizedBox(width: 6),

                            // Background color
                            _buildBgPopup(),
                          ],
                        )
                      : const SizedBox(width: 0),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildZoomPopup() {
    const presets = [50, 75, 100, 125, 150, 175, 200];
    return SizedBox(
      height: _controlHeight,
      child: Material(
        color: const Color(0xFF1E1E2C), // 100% opacity
        borderRadius: BorderRadius.circular(10),
        child: PopupMenuButton<int>(
          tooltip: 'Zoom Level',
          color: const Color(0xFF2D2D3F),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          onSelected: (value) {
            setState(() {
              _zoomLevel = value / 100.0;
            });
            _applyZoom();
          },
          itemBuilder: (context) => presets.map((p) {
            final isActive = (_zoomLevel * 100).round() == p;
            return PopupMenuItem<int>(
              value: p,
              child: Row(
                children: [
                  Text(
                    '$p%',
                    style: TextStyle(
                      color: isActive
                          ? const Color(0xFF6C5CE7)
                          : Colors.white,
                      fontSize: 14,
                      fontWeight:
                          isActive ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                  if (isActive) ...[
                    const Spacer(),
                    const Icon(Icons.check_rounded,
                        color: Color(0xFF6C5CE7), size: 18),
                  ],
                ],
              ),
            );
          }).toList(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(
              child: Text(
                '${(_zoomLevel * 100).round()}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool accent = false,
  }) {
    return SizedBox(
      width: _controlHeight,
      height: _controlHeight,
      child: Material(
        color: accent
            ? const Color(0xFF6C5CE7)
            : const Color(0xFF1E1E2C), // 100% opacity
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPressed,
          child: Tooltip(
            message: tooltip,
            child: Icon(
              icon,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBgPopup() {
    return SizedBox(
      width: _controlHeight,
      height: _controlHeight,
      child: Material(
        color: const Color(0xFF1E1E2C), // 100% opacity
        borderRadius: BorderRadius.circular(10),
        child: PopupMenuButton<BgOption>(
          tooltip: 'Background Color',
          icon: const Icon(
            Icons.palette_outlined,
            color: Colors.white,
            size: 20,
          ),
          color: const Color(0xFF2D2D3F),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          onSelected: (option) {
            setState(() {
              _bgOption = option;
            });
            _applyBgColor();
          },
          itemBuilder: (context) => [
            _bgMenuItem(BgOption.dark, 'Dark', const Color(0xFF1A1A2E)),
            _bgMenuItem(BgOption.light, 'Light', const Color(0xFFF5F5F5)),
            _bgMenuItem(BgOption.gray, 'Gray', const Color(0xFF3A3A4A)),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<BgOption> _bgMenuItem(
      BgOption option, String label, Color preview) {
    return PopupMenuItem<BgOption>(
      value: option,
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: preview,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: _bgOption == option
                    ? const Color(0xFF6C5CE7)
                    : Colors.white.withValues(alpha: 0.2),
                width: _bgOption == option ? 2 : 1,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 14,
            ),
          ),
          if (_bgOption == option) ...[
            const Spacer(),
            const Icon(Icons.check_rounded,
                color: Color(0xFF6C5CE7), size: 18),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline_rounded,
            size: 64,
            color: Colors.white.withValues(alpha: 0.15),
          ),
          const SizedBox(height: 16),
          Text(
            'No Live Chat loaded',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.3),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap the URL button to set a YouTube Live Chat link',
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: _controlHeight,
            child: ElevatedButton.icon(
              onPressed: _showUrlDialog,
              icon: const Icon(Icons.link_rounded, size: 18),
              label: const Text('Set URL'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6C5CE7),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
