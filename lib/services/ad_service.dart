import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; 
import 'package:flutter/foundation.dart';
import 'dart:ui';
import 'dart:async';

class AdService {
  static InterstitialAd? _interstitialAd;
  static RewardedAd? _rewardedAd;
  static bool _isRewardedLoading = false;
  static bool _isInterstitialLoading = false;

  // --- VARIABLES DE CONTROL ---
  static int _levelCounter = 0; 
  static int _levelsRequiredForAd = 5; 
  static bool adsEnabled = true;     
  static bool showBanner = true;      
  static int rewardAmount = 1;        

  // --- IDs DE BLOQUES ---
  static String bannerId = "ca-app-pub-8887980314186674/2349699537";
  static String interstitialId = "ca-app-pub-8887980314186674/3343217009";
  static String rewardedId = "ca-app-pub-8887980314186674/7309414573";

  // --- MÉTODOS DE ESTADO (Para WinScreen y GameScreen) ---

  /// Verifica si hay un anuncio de recompensa listo. 
  /// Esencial para que no falle la compilación en Web.
  static bool isRewardedReady() {
    if (kIsWeb) return false; 
    return _rewardedAd != null && adsEnabled;
  }

  static void init() {
    if (kIsWeb) return;
    
    MobileAds.instance.initialize().then((status) {
      debugPrint("Ads SDK Inicializado");
      syncConfig(); 
    });
  }

  static void syncConfig() {
    if (kIsWeb) return;

    FirebaseFirestore.instance
        .collection('config')
        .doc('ads')
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        final data = snapshot.data()!;
        _levelsRequiredForAd = data['clicks_per_ad'] ?? 5;
        adsEnabled = data['ads_enabled'] ?? true;
        showBanner = data['show_banner'] ?? true;
        rewardAmount = data['reward_amount'] ?? 1;

        if (data.containsKey('banner_id')) bannerId = data['banner_id'];
        if (data.containsKey('interstitial_id')) interstitialId = data['interstitial_id'];
        if (data.containsKey('rewarded_id')) rewardedId = data['rewarded_id'];

        if (adsEnabled) {
          loadInterstitial();
          loadRewarded();
        }
      }
    });
  }

  // --- LÓGICA INTERSTITIAL ---

  /// Lógica de contador para mostrar anuncio cada X niveles (RESTAURADO)
  static void showInterstitialWithCounter(VoidCallback onAdClosed) {
    if (kIsWeb || !adsEnabled) {
      onAdClosed();
      return;
    }

    _levelCounter++;
    debugPrint("Progreso para anuncio: $_levelCounter / $_levelsRequiredForAd");

    if (_levelCounter >= _levelsRequiredForAd) {
      _levelCounter = 0; 
      showInterstitial(onAdClosed);
    } else {
      onAdClosed();
    }
  }

  static void loadInterstitial() {
    if (kIsWeb || _isInterstitialLoading || _interstitialAd != null || !adsEnabled) return;
    _isInterstitialLoading = true;

    InterstitialAd.load(
      adUnitId: interstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isInterstitialLoading = false;
        },
        onAdFailedToLoad: (error) {
          _interstitialAd = null;
          _isInterstitialLoading = false;
          Future.delayed(const Duration(seconds: 30), () => loadInterstitial());
        },
      ),
    );
  }

  static void showInterstitial(VoidCallback onAdClosed) {
    if (kIsWeb || _interstitialAd == null || !adsEnabled) {
      onAdClosed();
      return;
    }

    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitialAd = null;
        loadInterstitial();
        onAdClosed();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _interstitialAd = null;
        loadInterstitial();
        onAdClosed();
      },
    );
    _interstitialAd!.show();
  }

  // --- LÓGICA REWARDED ---

  static void loadRewarded() {
    if (kIsWeb || _isRewardedLoading || _rewardedAd != null || !adsEnabled) return;
    _isRewardedLoading = true;
    
    RewardedAd.load(
      adUnitId: rewardedId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isRewardedLoading = false;
        },
        onAdFailedToLoad: (error) {
          _rewardedAd = null;
          _isRewardedLoading = false;
          Future.delayed(const Duration(seconds: 30), () => loadRewarded());
        },
      ),
    );
  }

  static void showRewarded({
    required VoidCallback onRewardEarned, 
    required VoidCallback onAdClosed
  }) {
    if (kIsWeb || _rewardedAd == null || !adsEnabled) {
      onAdClosed();
      return;
    }

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        loadRewarded(); 
        onAdClosed();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _rewardedAd = null;
        loadRewarded();
        onAdClosed();
      },
    );

    _rewardedAd!.show(onUserEarnedReward: (ad, reward) {
      onRewardEarned();
    });
  }
}