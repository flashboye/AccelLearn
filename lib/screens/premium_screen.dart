// lib/screens/premium_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:app_links/app_links.dart';
import 'package:url_launcher/url_launcher.dart' as ul;
import '../theme/app_colors.dart';
// Note: If you want formatting for currency, you might want to add 'intl' package later
// import 'package:intl/intl.dart';

class PremiumScreen extends StatefulWidget {
  final VoidCallback? onPremiumActivated;
  const PremiumScreen({super.key, this.onPremiumActivated});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  final _sb = Supabase.instance.client;

  bool _checkingStatus = true;
  bool _initializingPayment = false;
  bool _verifying = false;

  bool _isPremium = false;
  DateTime? _premiumExpiry;

  // ✅ NEW: Dynamic Pricing Variables
  double _subscriptionPrice = 1499.99; // Fallback default
  String _formattedPrice = "₦1,499.99"; // Fallback default text

  String? _paymentUrl;
  String? _reference;

  WebViewController? _webController;
  bool _showWebView = false;

  String? _errorMsg;
  StreamSubscription? _linkSub;

  static const _gold = Color(0xFFF9A825);

  @override
  void initState() {
    super.initState();
    _fetchPricing(); // ✅ Load the price from DB immediately
    _checkPremiumStatus();
    _listenForDeepLink();
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }

  // ✅ NEW: Fetch dynamic pricing from Supabase
  Future<void> _fetchPricing() async {
    try {
      // Assuming you create a table named 'app_settings' with a row holding keys/values
      // Example row: { setting_key: 'premium_price', setting_value: 1499.99 }
      final resp = await _sb
          .from('app_settings')
          .select('setting_value')
          .eq('setting_key', 'premium_price')
          .maybeSingle();

      if (resp != null && resp['setting_value'] != null) {
        final price = double.tryParse(resp['setting_value'].toString());
        if (price != null) {
          setState(() {
            _subscriptionPrice = price;
            // Simple manual formatting. For robust formatting, use NumberFormat from 'intl' package
            _formattedPrice = "₦${price.toStringAsFixed(2)}"; 
          });
        }
      }
    } catch (e) {
      debugPrint("Failed to fetch dynamic pricing. Using default. Error: $e");
    }
  }

  Future<void> _checkPremiumStatus() async {
    setState(() => _checkingStatus = true);
    try {
      final user = _sb.auth.currentUser;
      if (user == null) return;

      final resp = await _sb
          .from('users')
          .select('is_premium, premium_expires_at')
          .eq('id', user.id)
          .maybeSingle();

      if (resp != null && resp['is_premium'] == true) {
        final expiry = resp['premium_expires_at'] != null
            ? DateTime.parse(resp['premium_expires_at'])
            : null;

        if (expiry != null && expiry.isAfter(DateTime.now())) {
          setState(() {
            _isPremium = true;
            _premiumExpiry = expiry;
          });
          final box = await Hive.openBox('userBox');
          await box.put('isPremium', true);
        } else {
          final box = await Hive.openBox('userBox');
          await box.put('isPremium', false);
        }
      }
    } catch (e) {
      debugPrint("Premium status check error: $e");
    } finally {
      if (mounted) setState(() => _checkingStatus = false);
    }
  }

  void _listenForDeepLink() {
    final appLinks = AppLinks();
    _linkSub = appLinks.uriLinkStream.listen((uri) {
      debugPrint("Deep link received: $uri");
      if (uri.scheme == 'accellearn' &&
          uri.host == 'payment' &&
          uri.path == '/premium') {
        if (mounted) {
          setState(() => _showWebView = false);
          _verifyPayment();
        }
      }
    });
  }

  Future<void> _initializePayment() async {
    setState(() { _initializingPayment = true; _errorMsg = null; });

    try {
      final session = _sb.auth.currentSession;
      if (session == null) throw 'Not logged in. Please restart the app.';

      final resp = await _sb.functions.invoke(
        'paystack_premium',
        body: {'action': 'initialize'}, // Note: Your edge function might also need to read dynamic price
        headers: {'Authorization': 'Bearer ${session.accessToken}'},
      );

      if (resp.status != 200) {
        final errMsg = (resp.data as Map?)?['error'] ?? 'Payment setup failed';
        throw errMsg;
      }

      final data = resp.data as Map<String, dynamic>;

      if (data['already_premium'] == true) {
        final expiry = data['expires_at'] != null
            ? DateTime.parse(data['expires_at'])
            : null;
        setState(() {
          _isPremium = true;
          _premiumExpiry = expiry;
          _initializingPayment = false;
        });
        _showSnack("You already have an active premium subscription!");
        return;
      }

      final url = data['authorization_url'] as String?;
      final ref = data['reference'] as String?;

      if (url == null || ref == null) throw 'Invalid response from payment server';

      setState(() {
        _paymentUrl = url;
        _reference = ref;
        _initializingPayment = false;
      });

      _openWebView(url);
    } catch (e) {
      setState(() { _initializingPayment = false; _errorMsg = e.toString(); });
    }
  }

  // ── Well-known web schemes that should stay inside the WebView ──
  static const _webSchemes = {'http', 'https', 'about', 'data', 'blob', 'javascript'};

  bool _isWebUrl(String url) {
    final scheme = Uri.tryParse(url)?.scheme.toLowerCase() ?? '';
    return _webSchemes.contains(scheme);
  }

  /// Track the last custom-scheme URL for the error handler fallback
  String _lastCustomSchemeUrl = '';

  /// Auto-verification state
  bool _autoVerifyStarted = false;
  String _lastWebViewUrl = '';
  Timer? _pollTimer;

  void _openWebView(String url) {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)

      // ── JS Channel: catches deep links that JavaScript triggers ──
      ..addJavaScriptChannel(
        'ExternalLinkHandler',
        onMessageReceived: (JavaScriptMessage message) {
          final deepUrl = message.message;
          if (deepUrl.isNotEmpty && !_isWebUrl(deepUrl)) {
            debugPrint('JS Channel intercepted deep link: $deepUrl');
            _lastCustomSchemeUrl = deepUrl;
            _tryLaunchExternalApp(deepUrl);
          }
        },
      )

      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            debugPrint("WebView navigating to: ${request.url}");

            // Handle your own app deep link (payment callback)
            if (request.url.startsWith('accellearn://')) {
              setState(() => _showWebView = false);
              _verifyPayment();
              return NavigationDecision.prevent;
            }

            // Let standard web traffic pass normally
            if (_isWebUrl(request.url)) {
              return NavigationDecision.navigate;
            }

            // 🚨 It's a deep link (btravel, opay, kuda, etc.)
            debugPrint('Intercepted deep link: ${request.url}');
            _lastCustomSchemeUrl = request.url;
            _tryLaunchExternalApp(request.url);
            return NavigationDecision.prevent;
          },
          onPageStarted: (url) {
            debugPrint("WebView loading: $url");
            _lastWebViewUrl = url;
            _checkUrlForSuccess(url);
          },
          onUrlChange: (change) {
            final url = change.url ?? '';
            if (url.isNotEmpty) {
              _lastWebViewUrl = url;
              _checkUrlForSuccess(url);
            }
          },
          onPageFinished: (_) async {
            await _injectDeepLinkInterceptor();
            await _detectSuccessFromPageContent();
          },

          // 🚨 Safety net for ERR_UNKNOWN_URL_SCHEME
          onWebResourceError: (WebResourceError error) async {
            debugPrint('WebView Error: ${error.description}');
            final desc = error.description.toLowerCase();

            if (desc.contains('err_unknown_url_scheme') ||
                desc.contains('unknown url scheme')) {

              // Go back to a safe page
              if (_webController != null && await _webController!.canGoBack()) {
                await _webController!.goBack();
              }

              // Try to launch the deep link externally
              if (_lastCustomSchemeUrl.isNotEmpty) {
                debugPrint('Error handler launching: $_lastCustomSchemeUrl');
                await _tryLaunchExternalApp(_lastCustomSchemeUrl);
              } else {
                _showSnack('Could not open the payment app. Please try Card or Transfer.');
              }
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(url));

    setState(() {
      _webController = controller;
      _showWebView = true;
      _autoVerifyStarted = false;
      _lastWebViewUrl = '';
    });
  }

  // ── Auto-verification: detect Paystack success and verify automatically ──

  bool _looksLikeSuccessUrl(String url) {
    final u = url.toLowerCase();
    if (u.contains('reference=')) return true;
    if (u.contains('trxref=')) return true;
    if (u.contains('status=success')) return true;
    return false;
  }

  void _checkUrlForSuccess(String url) {
    if (_autoVerifyStarted) return;
    if (_looksLikeSuccessUrl(url)) {
      debugPrint('✅ Success URL detected: $url');
      _autoVerifyStarted = true;
      _autoVerifyAndClose();
    }
  }

  Future<void> _detectSuccessFromPageContent() async {
    if (_autoVerifyStarted || _webController == null) return;
    try {
      // Check URL first
      if (_looksLikeSuccessUrl(_lastWebViewUrl)) {
        _autoVerifyStarted = true;
        _autoVerifyAndClose();
        return;
      }
      // Read page text
      final raw = await _webController!.runJavaScriptReturningResult(
        "document.body ? document.body.innerText : ''",
      );
      final text = raw.toString().toLowerCase();
      if (text.contains('payment successful') ||
          text.contains('transaction successful') ||
          text.contains('payment complete') ||
          (text.contains('successful') && text.contains('paystack')) ||
          text.contains('you paid')) {
        debugPrint('✅ Success text detected on page');
        _autoVerifyStarted = true;
        _autoVerifyAndClose();
      }
    } catch (e) {
      debugPrint('Page content detection error: $e');
    }
  }

  /// Automatically verify and close the WebView on success
  Future<void> _autoVerifyAndClose() async {
    debugPrint('🔄 Auto-verifying payment...');
    // Start a polling timer as backup
    _startPollingForPayment();
    await _verifyPaymentWithRetries(auto: true);
  }

  void _startPollingForPayment() {
    _pollTimer?.cancel();
    int ticks = 0;
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (t) async {
      if (_isPremium || !mounted) { t.cancel(); return; }
      ticks++;
      if (ticks > 8) { t.cancel(); return; }
      await _verifyPaymentWithRetries(auto: true, maxAttempts: 1);
    });
  }

  /// Verify with retries — used by auto-verification
  Future<void> _verifyPaymentWithRetries({required bool auto, int maxAttempts = 5}) async {
    if (_verifying || _isPremium) return;
    if (_reference == null || !mounted) return;

    setState(() => _verifying = true);

    try {
      final session = _sb.auth.currentSession;
      if (session == null) throw 'Not logged in';

      for (int attempt = 1; attempt <= maxAttempts; attempt++) {
        final resp = await _sb.functions.invoke(
          'paystack_premium',
          body: {'action': 'verify', 'reference': _reference},
          headers: {'Authorization': 'Bearer ${session.accessToken}'},
        );

        final data = resp.data as Map<String, dynamic>;

        if (data['paid'] == true) {
          _pollTimer?.cancel();
          final expiry = data['expires_at'] != null
              ? DateTime.parse(data['expires_at'])
              : null;

          try {
            await _sb.rpc('notify_purchase', params: {
              'p_user_id': _sb.auth.currentUser!.id,
              'p_plan_name': 'Premium Monthly',
              'p_amount': _subscriptionPrice,
              'p_reference': _reference,
            });
          } catch (e) {
            debugPrint('notify_purchase error: $e');
          }

          final box = await Hive.openBox('userBox');
          await box.put('isPremium', true);

          if (!mounted) return;
          setState(() {
            _isPremium = true;
            _premiumExpiry = expiry;
            _verifying = false;
            _showWebView = false;
            _reference = null;
          });

          widget.onPremiumActivated?.call();
          _showSnack("🎉 Premium activated! Enjoy full access.");
          return;
        }

        if (attempt < maxAttempts) {
          await Future.delayed(Duration(milliseconds: auto ? 1200 : 800));
        }
      }

      if (!mounted) return;
      setState(() => _verifying = false);

      if (!auto) {
        _showSnack("Not confirmed yet. Wait a moment and try again.");
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _verifying = false);
      _showSnack("Verification error: $e");
    }
  }

  /// Inject JS to intercept custom-scheme navigations before WebView loads them
  Future<void> _injectDeepLinkInterceptor() async {
    if (_webController == null) return;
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

      document.addEventListener('click', function(e) {
        var el = e.target;
        while (el && el.tagName !== 'A') el = el.parentElement;
        if (el && el.href && isCustomScheme(el.href)) {
          e.preventDefault();
          e.stopPropagation();
          if (window.ExternalLinkHandler) ExternalLinkHandler.postMessage(el.href);
        }
      }, true);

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
      await _webController!.runJavaScript(js);
    } catch (e) {
      debugPrint('JS injection error: $e');
    }
  }

  /// Launch an external app for a deep link URL
  Future<void> _tryLaunchExternalApp(String url) async {
    try {
      final uri = Uri.parse(url);
      debugPrint('Launching external app: $url');

      final launched = await ul.launchUrl(
        uri,
        mode: ul.LaunchMode.externalApplication,
      );

      if (!launched) {
        await _tryLaunchInnerUrl(url);
      }
    } catch (e) {
      debugPrint('URL Launcher error: $e');
      await _tryLaunchInnerUrl(url);
    }
  }

  /// Extract inner deep link (e.g. opay:// from btravel://...?action=opay://...)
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
    _showSnack('Could not open payment app. Please try Card or Transfer.');
  }

  /// Manual verify button handler — delegates to the retry-capable version
  Future<void> _verifyPayment() async {
    if (_reference == null) {
      _showSnack("No payment reference found. Please try subscribing again.");
      return;
    }
    await _verifyPaymentWithRetries(auto: false);
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    // ── Theme ──
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    // Adaptive colours
    final blue = cs.primary;
    final teal = isDark ? const Color(0xFF4DB6AC) : const Color(0xFF00695C);

    if (_checkingStatus) {
      return Scaffold(
        backgroundColor: c.pageBg,
        body: Center(child: CircularProgressIndicator(color: cs.primary)),
      );
    }

    // ── WebView mode ──
    if (_showWebView && _webController != null) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: isDark ? c.surface : blue,
          foregroundColor: Colors.white,
          title: const Text('Secure Payment'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Cancel payment',
            onPressed: () => setState(() => _showWebView = false),
          ),
          actions: [
            TextButton.icon(
              onPressed: _verifying ? null : _verifyPayment,
              icon: _verifying
                  ? const SizedBox(
                      width: 14, height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_circle_outline, color: Colors.white70, size: 18),
              label: Text(_verifying ? 'Verifying...' : 'I Paid',
                  style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
        body: WebViewWidget(controller: _webController!),
      );
    }

    // ── Main screen ──
    return Scaffold(
      backgroundColor: c.pageBg,
      appBar: AppBar(
        backgroundColor: isDark ? c.surface : blue,
        foregroundColor: Colors.white,
        title: const Text('Premium'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [

            // ── Hero banner ──
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF1A237E), const Color(0xFF283593)]
                      : [const Color(0xFF0D47A1), const Color(0xFF1976D2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: blue.withOpacity(isDark ? 0.15 : 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const Icon(Icons.workspace_premium, color: _gold, size: 60),
                  const SizedBox(height: 14),
                  const Text(
                    'AccelLearn Premium',
                    style: TextStyle(
                        color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Unlock model answers, explanations\nand full access to all past questions',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                    decoration: BoxDecoration(
                        color: _gold, borderRadius: BorderRadius.circular(30)),
                    child: Text(
                      '$_formattedPrice / month', // ✅ Display Dynamic Price
                      style: const TextStyle(
                          color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 20),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // ── Active premium status ──
            if (_isPremium) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: teal.withOpacity(isDark ? 0.12 : 0.07),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: teal.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.verified, color: teal, size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Premium Active 🎉',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16, color: teal),
                          ),
                          if (_premiumExpiry != null)
                            Text(
                              'Renews on ${_premiumExpiry!.day}/${_premiumExpiry!.month}/${_premiumExpiry!.year}',
                              style: TextStyle(fontSize: 13, color: c.textSecondary),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _initializingPayment ? null : _initializePayment,
                icon: const Icon(Icons.refresh, color: Colors.white),
                label: const Text('Renew Early', style: TextStyle(color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: teal,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ] else ...[

              // ── Features list ──
              Text('What you get:',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15, color: c.textPrimary)),
              const SizedBox(height: 12),
              _FeatureRow(text: 'Model answers for all theory questions', teal: teal),
              _FeatureRow(text: 'MCQ correct answers highlighted', teal: teal),
              _FeatureRow(text: 'Explanations & marking guides', teal: teal),
              _FeatureRow(text: 'Answer PDF access', teal: teal),
              _FeatureRow(text: 'Quiz mode with scoring (coming soon)', teal: teal),

              const SizedBox(height: 24),

              // ── Error message ──
              if (_errorMsg != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.red.shade700, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_errorMsg!,
                            style: TextStyle(fontSize: 13, color: Colors.red.shade700)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // ── Subscribe button ──
              SizedBox(
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _initializingPayment ? null : _initializePayment,
                  icon: _initializingPayment
                      ? const SizedBox(
                          width: 20, height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.workspace_premium, color: Colors.white),
                  label: Text(
                    _initializingPayment
                        ? 'Setting up payment...'
                        : 'Subscribe — $_formattedPrice/month', // ✅ Dynamic Price Button Text
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: blue,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),

              // ── Manual verify fallback ──
              if (_reference != null) ...[
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: _verifying ? null : _verifyPayment,
                  icon: _verifying
                      ? const SizedBox(
                          width: 16, height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh, size: 18),
                  label: Text(
                    _verifying ? 'Verifying payment...' : 'Already paid? Tap to verify',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ],

            const SizedBox(height: 20),

            // ── Footer note ──
            Text(
              'Payments are secured by Paystack.\nSubscription renews every 30 days.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: c.textHint),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final String text;
  final Color teal;
  const _FeatureRow({required this.text, required this.teal});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: teal, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: 14,
                    color: AppColors.of(context).textPrimary)),
          ),
        ],
      ),
    );
  }
}