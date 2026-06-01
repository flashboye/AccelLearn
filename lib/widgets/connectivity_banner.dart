// lib/widgets/connectivity_banner.dart
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';

/// A banner that slides in at the top when the device goes offline.
/// Wrap your Scaffold body with this widget.
///
/// Usage:
///   ConnectivityBanner(child: YourContent())
///
class ConnectivityBanner extends StatefulWidget {
  final Widget child;
  const ConnectivityBanner({super.key, required this.child});

  @override
  State<ConnectivityBanner> createState() => _ConnectivityBannerState();
}

class _ConnectivityBannerState extends State<ConnectivityBanner> {
  bool _isOffline = false;
  bool _wasOffline = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _checkConnectivity();
    // Poll every 5 seconds
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _checkConnectivity());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _checkConnectivity() async {
    try {
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 3));
      final hasConnection = result.isNotEmpty && result[0].rawAddress.isNotEmpty;

      if (!mounted) return;

      if (!hasConnection && !_isOffline) {
        setState(() { _isOffline = true; _wasOffline = true; });
      } else if (hasConnection && _isOffline) {
        setState(() => _isOffline = false);
        // Show "Back online" briefly
        if (_wasOffline) {
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) setState(() => _wasOffline = false);
          });
        }
      }
    } catch (_) {
      if (mounted && !_isOffline) {
        setState(() { _isOffline = true; _wasOffline = true; });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Offline banner
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          height: _isOffline ? 36 : (_wasOffline && !_isOffline ? 36 : 0),
          width: double.infinity,
          color: _isOffline
              ? const Color(0xFFD32F2F)
              : const Color(0xFF388E3C),
          alignment: Alignment.center,
          child: _isOffline
              ? const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.wifi_off_rounded, color: Colors.white, size: 16),
                    SizedBox(width: 8),
                    Text(
                      'No internet connection',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                )
              : (_wasOffline
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.wifi_rounded, color: Colors.white, size: 16),
                        SizedBox(width: 8),
                        Text(
                          'Back online',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    )
                  : null),
        ),
        // Main content
        Expanded(child: widget.child),
      ],
    );
  }
}
