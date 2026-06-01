// lib/ad_helper.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdHelper {
  static InterstitialAd? _interstitialAd;
  static bool _isAdLoaded = false;

  // 🚨 Google's Official TEST Interstitial IDs
  static final String _testInterstitialId = Platform.isAndroid 
      ? 'ca-app-pub-3940256099942544/1033173712' 
      : 'ca-app-pub-3940256099942544/4411468910';

  /// 1. Call this when the user STARTS the quiz
  static void loadInterstitialAd() {
    InterstitialAd.load(
      adUnitId: _testInterstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isAdLoaded = true;
          debugPrint('✅ Interstitial Ad fully loaded in the background.');
        },
        onAdFailedToLoad: (error) {
          debugPrint('❌ Interstitial Ad failed to load: $error');
          _interstitialAd = null;
          _isAdLoaded = false;
        },
      ),
    );
  }

  /// 2. Call this when the user FINISHES the quiz
  static void showInterstitialAd({required VoidCallback onAdClosed}) {
    // If the ad successfully loaded, show it
    if (_isAdLoaded && _interstitialAd != null) {
      _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (ad) {
          // When the user clicks the "X" to close the ad
          ad.dispose();
          _interstitialAd = null;
          _isAdLoaded = false;
          onAdClosed(); // Continue to the score screen!
        },
        onAdFailedToShowFullScreenContent: (ad, error) {
          // If the ad breaks while showing, skip it so the user isn't stuck
          ad.dispose();
          _interstitialAd = null;
          _isAdLoaded = false;
          onAdClosed(); 
        },
      );
      _interstitialAd!.show();
    } else {
      // If the ad never loaded (e.g. bad internet), just skip it and show their score
      onAdClosed();
    }
  }
}