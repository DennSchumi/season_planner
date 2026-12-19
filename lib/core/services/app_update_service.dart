import 'dart:async';
import 'package:appwrite/appwrite.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:season_planner/core/appwrite_config.dart';
import 'package:season_planner/core/services/auth_service.dart';
import 'package:season_planner/core/services/web_url_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

enum AppUpdateStatus {
  upToDate,
  optionalUpdate,
  forceUpdate,
  maintenance,
}

enum AppPlatformKind {
  android,
  ios,
  web,
  other,
}

class AppConfigModel {
  final int androidMinBuild;
  final int androidLatestBuild;
  final String androidStoreUrl;
  final int iosMinBuild;
  final int iosLatestBuild;
  final String iosStoreUrl;
  final int webMinBuild;
  final int webLatestBuild;
  final String updateMessage;
  final bool maintenanceMode;
  final String maintenanceMessage;

  const AppConfigModel({
    this.androidMinBuild = 1,
    this.androidLatestBuild = 1,
    this.androidStoreUrl =
        'https://play.google.com/store/apps/details?id=com.tragegurt.seasonplanner',
    this.iosMinBuild = 1,
    this.iosLatestBuild = 1,
    this.iosStoreUrl = '',
    this.webMinBuild = 1,
    this.webLatestBuild = 1,
    this.updateMessage = '',
    this.maintenanceMode = false,
    this.maintenanceMessage = '',
  });

  static int _parseInt(dynamic raw, int fallback) {
    if (raw is int) return raw;
    return int.tryParse('${raw ?? ''}') ?? fallback;
  }

  factory AppConfigModel.fromMap(Map<String, dynamic> map) {
    return AppConfigModel(
      androidMinBuild: _parseInt(map['android_min_build'], 1),
      androidLatestBuild: _parseInt(map['android_latest_build'], 1),
      androidStoreUrl: (map['android_store_url'] ?? '').toString().trim(),
      iosMinBuild: _parseInt(map['ios_min_build'], 1),
      iosLatestBuild: _parseInt(map['ios_latest_build'], 1),
      iosStoreUrl: (map['ios_store_url'] ?? '').toString().trim(),
      webMinBuild: _parseInt(map['web_min_build'], 1),
      webLatestBuild: _parseInt(map['web_latest_build'], 1),
      updateMessage: (map['update_message'] ?? '').toString().trim(),
      maintenanceMode: map['maintenance_mode'] == true,
      maintenanceMessage: (map['maintenance_message'] ?? '').toString().trim(),
    );
  }
}

class AppUpdateCheckResult {
  final AppUpdateStatus status;
  final AppPlatformKind platform;
  final String currentVersion;
  final int currentBuild;
  final int minBuild;
  final int latestBuild;
  final String storeUrl;
  final String message;

  const AppUpdateCheckResult({
    required this.status,
    required this.platform,
    required this.currentVersion,
    required this.currentBuild,
    required this.minBuild,
    required this.latestBuild,
    required this.storeUrl,
    required this.message,
  });

  bool get isBlocking =>
      status == AppUpdateStatus.forceUpdate ||
      status == AppUpdateStatus.maintenance;
}

/// Zentrale Versions- & Wartungsprüfung über `core_db.app_config/season_planner`:
/// - Liest die installierte App-Version genau einmal beim Start (wichtig im Web,
///   damit ein lange geöffneter Tab verlässlich erkennt, wenn ein neuer Web-Build live ist).
/// - Prüft getrennt nach Android, iOS und Web gegen `min_build` (harte Sperre)
///   und `latest_build` (freundlicher Hinweis) sowie `maintenance_mode`.
/// - Auf Android wird zuerst Google Play In-App-Update versucht (mit Store-Link-Fallback).
class AppUpdateService {
  static final AppUpdateService _instance = AppUpdateService._internal();
  factory AppUpdateService() => _instance;
  AppUpdateService._internal();

  static const _dismissedBuildPrefKey = 'dismissed_optional_update_build';
  static const _minCheckInterval = Duration(minutes: 15);
  static const _defaultAndroidStoreUrl =
      'https://play.google.com/store/apps/details?id=com.tragegurt.seasonplanner';

  PackageInfo? _startupPackageInfo;
  DateTime? _lastCheckedAt;
  AppUpdateCheckResult? _lastResult;

  AppUpdateCheckResult? get lastResult => _lastResult;

  static AppPlatformKind detectPlatform() {
    if (kIsWeb) return AppPlatformKind.web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return AppPlatformKind.android;
      case TargetPlatform.iOS:
        return AppPlatformKind.ios;
      default:
        return AppPlatformKind.other;
    }
  }

  /// Liest & cached die installierte Version genau einmal pro App-Laufzeit.
  Future<({String version, int buildNumber})> getRunningVersion() async {
    _startupPackageInfo ??= await PackageInfo.fromPlatform();
    final info = _startupPackageInfo!;
    final parsedBuild = int.tryParse(info.buildNumber.trim()) ?? 0;
    return (version: info.version.trim(), buildNumber: parsedBuild);
  }

  /// Reine, plattformunabhängige Auswertungslogik (direkt unit-testbar).
  static AppUpdateCheckResult evaluate({
    required AppConfigModel config,
    required AppPlatformKind platform,
    required int currentBuild,
    required String currentVersion,
  }) {
    if (config.maintenanceMode) {
      return AppUpdateCheckResult(
        status: AppUpdateStatus.maintenance,
        platform: platform,
        currentVersion: currentVersion,
        currentBuild: currentBuild,
        minBuild: 0,
        latestBuild: 0,
        storeUrl: '',
        message: config.maintenanceMessage.isNotEmpty
            ? config.maintenanceMessage
            : 'Der Season Planner wird gerade gewartet. Bitte versuche es in wenigen Minuten erneut.',
      );
    }

    int minBuild = 1;
    int latestBuild = 1;
    String storeUrl = '';

    switch (platform) {
      case AppPlatformKind.android:
        minBuild = config.androidMinBuild;
        latestBuild = config.androidLatestBuild;
        storeUrl = config.androidStoreUrl.isNotEmpty
            ? config.androidStoreUrl
            : _defaultAndroidStoreUrl;
        break;
      case AppPlatformKind.ios:
        minBuild = config.iosMinBuild;
        latestBuild = config.iosLatestBuild;
        storeUrl = config.iosStoreUrl;
        break;
      case AppPlatformKind.web:
        minBuild = config.webMinBuild;
        latestBuild = config.webLatestBuild;
        storeUrl = '';
        break;
      case AppPlatformKind.other:
        return AppUpdateCheckResult(
          status: AppUpdateStatus.upToDate,
          platform: platform,
          currentVersion: currentVersion,
          currentBuild: currentBuild,
          minBuild: 0,
          latestBuild: 0,
          storeUrl: '',
          message: '',
        );
    }

    if (currentBuild > 0 && minBuild > 0 && currentBuild < minBuild) {
      return AppUpdateCheckResult(
        status: AppUpdateStatus.forceUpdate,
        platform: platform,
        currentVersion: currentVersion,
        currentBuild: currentBuild,
        minBuild: minBuild,
        latestBuild: latestBuild,
        storeUrl: storeUrl,
        message: config.updateMessage,
      );
    }

    if (currentBuild > 0 && latestBuild > 0 && currentBuild < latestBuild) {
      return AppUpdateCheckResult(
        status: AppUpdateStatus.optionalUpdate,
        platform: platform,
        currentVersion: currentVersion,
        currentBuild: currentBuild,
        minBuild: minBuild,
        latestBuild: latestBuild,
        storeUrl: storeUrl,
        message: config.updateMessage,
      );
    }

    return AppUpdateCheckResult(
      status: AppUpdateStatus.upToDate,
      platform: platform,
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      minBuild: minBuild,
      latestBuild: latestBuild,
      storeUrl: storeUrl,
      message: '',
    );
  }

  /// Ruft die zentrale Versions-Konfiguration aus Appwrite ab.
  /// Fail-Safe: Bei Offline-Start oder Timeout (5s) wird `null` zurückgegeben,
  /// damit Nutzer ohne Netz nicht ausgesperrt werden.
  Future<AppUpdateCheckResult?> checkForUpdates({
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _lastCheckedAt != null &&
        _lastResult != null &&
        !_lastResult!.isBlocking &&
        now.difference(_lastCheckedAt!) < _minCheckInterval) {
      return _lastResult;
    }

    try {
      final running = await getRunningVersion();
      final cfg = AppwriteConfig();
      final tablesDB = TablesDB(AuthService().client);
      final row = await tablesDB
          .getRow(
            databaseId: cfg.mainDatabaseId,
            tableId: cfg.appConfigTableId,
            rowId: cfg.appConfigRowId,
          )
          .timeout(const Duration(seconds: 5));

      final config = AppConfigModel.fromMap(row.data);
      final result = evaluate(
        config: config,
        platform: detectPlatform(),
        currentBuild: running.buildNumber,
        currentVersion: running.version,
      );
      _lastCheckedAt = now;
      _lastResult = result;
      return result;
    } catch (e) {
      debugPrint('AppUpdateService.checkForUpdates skipped/offline: $e');
      return _lastResult;
    }
  }

  Future<bool> isOptionalUpdateDismissed(int latestBuild) async {
    if (latestBuild <= 0) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getInt(_dismissedBuildPrefKey) ?? 0) >= latestBuild;
    } catch (_) {
      return false;
    }
  }

  Future<void> dismissOptionalUpdate(int latestBuild) async {
    if (latestBuild <= 0) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_dismissedBuildPrefKey, latestBuild);
    } catch (_) {}
  }

  /// Führt den plattformspezifischen Update-Flow aus:
  /// - Web: Service-Worker-Check + Hard-Reload
  /// - Android: Google Play In-App-Update (Immediate bei Pflicht, Flexible bei Optional)
  ///   mit automatischem Fallback auf den Play-Store-Link
  /// - iOS: Öffnet den App-Store-Link (sobald in `app_config.ios_store_url` hinterlegt)
  ///
  /// Gibt `true` zurück, wenn eine Update-Aktion ausgelöst werden konnte.
  Future<bool> triggerUpdate(AppUpdateCheckResult result) async {
    if (result.platform == AppPlatformKind.web) {
      await reloadWebApp();
      return true;
    }

    if (result.platform == AppPlatformKind.android) {
      final handledInApp = await _tryAndroidInAppUpdate(
        immediate: result.status == AppUpdateStatus.forceUpdate,
      );
      if (handledInApp) return true;
    }

    final url = result.storeUrl.trim();
    if (url.isEmpty) return false;
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('AppUpdateService.triggerUpdate launchUrl error: $e');
      return false;
    }
  }

  Future<bool> _tryAndroidInAppUpdate({required bool immediate}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) {
        return false;
      }

      if (immediate && info.immediateUpdateAllowed) {
        final res = await InAppUpdate.performImmediateUpdate();
        return res == AppUpdateResult.success;
      }

      if (!immediate && info.flexibleUpdateAllowed) {
        final res = await InAppUpdate.startFlexibleUpdate();
        if (res == AppUpdateResult.success) {
          await InAppUpdate.completeFlexibleUpdate();
          return true;
        }
        return false;
      }

      if (info.immediateUpdateAllowed) {
        final res = await InAppUpdate.performImmediateUpdate();
        return res == AppUpdateResult.success;
      }
      return false;
    } catch (e) {
      debugPrint(
        'AppUpdateService Android InAppUpdate unavailable (using Store fallback): $e',
      );
      return false;
    }
  }
}
