// lib/screens/paystack_webview_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart' as ul;

class PaystackWebViewScreen extends StatefulWidget {
  final String authorizationUrl;
  final String reference;
  final String itemName;   
  final double amount;     

  const PaystackWebViewScreen({
    super.key,
    required this.authorizationUrl,
    required this.reference,
    this.itemName = 'Purchase',  
    this.amount = 0.0,
  });

  @override
  State<PaystackWebViewScreen> createState() => _PaystackWebViewScreenState();
}

class _PaystackWebViewScreenState extends State<PaystackWebViewScreen> {
  late final WebViewController _controller;

  bool _verifying = false;
  bool _successDetected = false;
  bool _done = false;
  bool _autoVerifyStarted = false;

  Timer? _pollTimer;
  String _lastUrl = '';

  /// Tracks the last custom-scheme URL we intercepted (from any source).
  /// Used by onWebResourceError to know *what* to launch.
  String _lastCustomSchemeUrl = '';

  static const _webSchemes = {'http', 'https', 'about', 'data', 'blob', 'javascript'};

  bool _isWebUrl(String url) {
    final scheme = Uri.tryParse(url)?.scheme.toLowerCase() ?? '';
    return _webSchemes.contains(scheme);
  }

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)

      // ── JS Channel: catches deep links that JavaScript triggers ──
      ..addJavaScriptChannel(
        'ExternalLinkHandler',
        onMessageReceived: (JavaScriptMessage message) {
          final url = message.message;
          if (url.isNotEmpty && !_isWebUrl(url)) {
            debugPrint('JS Channel intercepted deep link: $url');
            _lastCustomSchemeUrl = url;
            _tryLaunchExternalApp(url);
          }
        },
      )

      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final url = request.url;
            _lastUrl = url;
            _detectFromUrl(url);

            // Let standard web traffic pass normally
            if (url.startsWith('http://') || url.startsWith('https://') || url.startsWith('about:')) {
              return NavigationDecision.navigate;
            }

            // 🚨 IT IS A DEEP LINK (btravel, opay, kuda, etc.)
            debugPrint('onNavigationRequest intercepted deep link: $url');
            _lastCustomSchemeUrl = url;

            // ✅ ALWAYS PREVENT FIRST to stop the WebView from crashing natively.
            _tryLaunchExternalApp(url);

            return NavigationDecision.prevent;
          },
          onPageStarted: (url) {
            _lastUrl = url;
            _detectFromUrl(url);
          },
          onUrlChange: (change) {
            final url = change.url ?? '';
            if (url.isNotEmpty) {
              _lastUrl = url;
              _detectFromUrl(url);
            }
          },
          onPageFinished: (_) async {
            await _injectDeepLinkInterceptor();
            await _detectSuccess();
          },

          // 🚨 THE SAFETY NET: Catches ERR_UNKNOWN_URL_SCHEME when JS bypasses onNavigationRequest
          onWebResourceError: (WebResourceError error) async {
            debugPrint('WebView Resource Error: ${error.description}');

            if (error.description.contains('ERR_UNKNOWN_URL_SCHEME') || 
                error.description.contains('unknown url scheme')) {
              
              // Navigate the WebView back to a safe state
              if (await _controller.canGoBack()) {
                await _controller.goBack();
              } else {
                await _controller.loadRequest(Uri.parse(widget.authorizationUrl));
              }

              // ✅ FIX: Actually try to open the external app!
              if (_lastCustomSchemeUrl.isNotEmpty) {
                debugPrint('onWebResourceError launching: $_lastCustomSchemeUrl');
                await _tryLaunchExternalApp(_lastCustomSchemeUrl);
              } else {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not open the payment app. Please try Card or Transfer.'),
                      backgroundColor: Colors.redAccent,
                      behavior: SnackBarBehavior.floating,
                      duration: Duration(seconds: 5),
                    ),
                  );
                }
              }
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.authorizationUrl));
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Inject JS that intercepts custom-scheme navigations BEFORE the WebView
  // tries to load them. Covers the case where Paystack sets window.location.
  // ─────────────────────────────────────────────────────────────────────────
  Future<void> _injectDeepLinkInterceptor() async {
    const js = r'''
    (function() {
      if (window.__deepLinkInterceptorInstalled) return;
      window.__deepLinkInterceptorInstalled = true;

      var webSchemes = ['http:', 'https:', 'about:', 'data:', 'blob:', 'javascript:'];

      function isCustomScheme(url) {
        if (!url || typeof url !== 'string') return false;
        try {
          var scheme = url.split(':')[0].toLowerCase() + ':';
          return webSchemes.indexOf(scheme) === -1;
        } catch(e) { return false; }
      }

      // Intercept clicks on <a> tags
      document.addEventListener('click', function(e) {
        var el = e.target;
        while (el && el.tagName !== 'A') el = el.parentElement;
        if (el && el.href && isCustomScheme(el.href)) {
          e.preventDefault();
          e.stopPropagation();
          if (window.ExternalLinkHandler) {
            ExternalLinkHandler.postMessage(el.href);
          }
        }
      }, true);

      // Intercept location.assign and location.replace
      var origAssign = window.location.assign.bind(window.location);
      var origReplace = window.location.replace.bind(window.location);

      window.location.assign = function(url) {
        if (isCustomScheme(url)) {
          if (window.ExternalLinkHandler) ExternalLinkHandler.postMessage(url);
          return;
        }
        return origAssign(url);
      };

      window.location.replace = function(url) {
        if (isCustomScheme(url)) {
          if (window.ExternalLinkHandler) ExternalLinkHandler.postMessage(url);
          return;
        }
        return origReplace(url);
      };
    })();
    ''';
    try {
      await _controller.runJavaScript(js);
    } catch (e) {
      debugPrint('JS injection error: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Launch an external app for a deep link URL
  // ─────────────────────────────────────────────────────────────────────────
  Future<void> _tryLaunchExternalApp(String url) async {
    try {
      final uri = Uri.parse(url);
      debugPrint('Attempting to launch external app: $url');

      final launched = await ul.launchUrl(
        uri,
        mode: ul.LaunchMode.externalApplication,
      );

      if (!launched) {
        // The outer URL failed — try extracting an inner deep link
        await _tryLaunchInnerUrl(url);
      }
    } catch (e) {
      debugPrint('URL Launcher Error for "$url": $e');
      await _tryLaunchInnerUrl(url);
    }
  }

  /// Some Paystack redirects wrap the real deep link inside a query param,
  /// e.g. btravel://payment_new?action=opay://cashier/payment?...
  /// If launching the outer URL fails, extract and launch the inner link.
  Future<void> _tryLaunchInnerUrl(String url) async {
    try {
      final patterns = ['opay://', 'kuda://', 'palmpay://', 'gtbank://', 'intent://'];
      for (final pattern in patterns) {
        final idx = url.indexOf(pattern);
        if (idx != -1) {
          final innerUrl = url.substring(idx);
          debugPrint('Trying inner URL: $innerUrl');

          final launched = await ul.launchUrl(
            Uri.parse(innerUrl),
            mode: ul.LaunchMode.externalApplication,
          );
          if (launched) return;
        }
      }
    } catch (e) {
      debugPrint('Inner URL launch error: $e');
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to trigger the OPay app. Please try Card or Transfer.'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  bool _looksLikeSuccessUrl(String url) {
    final u = url.toLowerCase();
    if (u.contains('success')) return true;
    if (u.contains('reference=')) return true;
    if (u.contains('trxref=')) return true;
    if (u.contains('status=success')) return true;
    if (u.contains('paid')) return true;
    return false;
  }

  void _detectFromUrl(String url) {
    if (_done || _autoVerifyStarted) return;
    if (_looksLikeSuccessUrl(url)) {
      if (mounted) setState(() => _successDetected = true);
      _autoVerifyStarted = true;
      unawaited(_verifyWithRetries(auto: true));
      _startPollingWindow();
    }
  }

  Future<String> _readPageTextLower() async {
    final raw = await _controller.runJavaScriptReturningResult(
      "document.body ? document.body.innerText : ''",
    );
    var s = raw.toString();
    s = s.replaceAll(RegExp(r'^\"+|"\+$'), '');
    s = s.replaceAll(r'\n', '\n');
    s = s.replaceAll(r'\\n', '\n');
    s = s.replaceAll(r'\\', '');
    return s.toLowerCase();
  }

  bool _looksLikeSuccessText(String t) {
    if (t.contains('payment successful')) return true;
    if (t.contains('successful') && t.contains('paystack')) return true;
    if (t.contains('you paid')) return true;
    if (t.contains('transaction successful')) return true;
    if (t.contains('payment complete')) return true;
    return false;
  }

  Future<void> _detectSuccess() async {
    if (_done) return;
    try {
      if (_looksLikeSuccessUrl(_lastUrl)) {
        if (mounted) setState(() => _successDetected = true);
        if (!_autoVerifyStarted) {
          _autoVerifyStarted = true;
          await _verifyWithRetries(auto: true);
          _startPollingWindow();
        }
        return;
      }
      final t = await _readPageTextLower();
      if (!_looksLikeSuccessText(t)) return;
      if (!mounted) return;
      setState(() => _successDetected = true);
      if (!_autoVerifyStarted) {
        _autoVerifyStarted = true;
        await _verifyWithRetries(auto: true);
        _startPollingWindow();
      }
    } catch (_) {}
  }

  void _startPollingWindow() {
    _pollTimer?.cancel();
    int ticks = 0;
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (t) async {
      if (_done) { t.cancel(); return; }
      ticks++;
      if (ticks > 8) { t.cancel(); return; }
      await _verifyWithRetries(auto: true, maxAttempts: 1);
    });
  }

  Future<bool> _verifyOnce() async {
    final res = await Supabase.instance.client.functions.invoke(
      'paystack_verify',
      body: {'reference': widget.reference},
    );
    final data = (res.data is Map)
        ? Map<String, dynamic>.from(res.data as Map)
        : <String, dynamic>{};
    final status = (data['status'] ?? '').toString().toLowerCase();
    return data['paid'] == true || status == 'paid' || status == 'success';
  }

  Future<void> _sendPurchaseNotification() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      await Supabase.instance.client.rpc('notify_purchase', params: {
        'p_user_id': user.id,
        'p_plan_name': widget.itemName,
        'p_amount': widget.amount,
        'p_reference': widget.reference,
      });
    } catch (e) {
      debugPrint('notify_purchase error: $e');
    }
  }

  Future<void> _verifyWithRetries({
    required bool auto,
    int maxAttempts = 5,
  }) async {
    if (_verifying || _done) return;
    if (!mounted) return;

    setState(() => _verifying = true);

    try {
      for (int attempt = 1; attempt <= maxAttempts; attempt++) {
        final paid = await _verifyOnce();

        if (paid) {
          _done = true;
          _pollTimer?.cancel();
          await _sendPurchaseNotification();

          if (!mounted) return;
          Navigator.pop(context, true);
          return;
        }

        if (attempt < maxAttempts) {
          await Future.delayed(
            Duration(milliseconds: auto ? 1200 : 800),
          );
        }
      }

      if (!mounted) return;
      setState(() => _verifying = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auto
                ? "Payment detected. Waiting for confirmation…"
                : "Not confirmed yet. Wait a few seconds and tap Verify payment again.",
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _verifying = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Verification failed. Check internet and try again."),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<bool> _confirmExit() async {
    if (_done) return true;
    return await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Leave payment?'),
            content: const Text(
              'If you already paid, tap "Stay" and use "Verify payment" first so your purchase unlocks correctly.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Stay'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Leave'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final showBodyVerify = _successDetected && !_done;

    return PopScope(
      canPop: _done,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final leave = await _confirmExit();
        if (leave && mounted) Navigator.pop(context, false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Secure Payment"),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: TextButton.icon(
                onPressed: _verifying ? null : () => _verifyWithRetries(auto: false),
                icon: const Icon(Icons.verified, color: Colors.white),
                label: const Text(
                  "I Paid",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: Colors.black.withOpacity(0.22),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
              ),
            ),
          ],
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _controller),

            if (_verifying)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0x55000000),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),

            if (showBodyVerify && !_verifying)
              Positioned(
                left: 16, right: 16, bottom: 16,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Text(
                        "Payment success detected.\nWe're trying to confirm it automatically.",
                        style: TextStyle(fontWeight: FontWeight.w600),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: () => _verifyWithRetries(auto: false),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      child: const Text("Verify payment"),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
