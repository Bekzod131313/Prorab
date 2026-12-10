import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// What the app should do about updates. See APP_UPDATES.md.
enum AppUpdateType { none, optional, required }

class AppUpdateStatus {
  final AppUpdateType type;
  final String latestVersion;
  final String storeUrl;

  const AppUpdateStatus(this.type,
      {this.latestVersion = '', this.storeUrl = ''});

  static const none = AppUpdateStatus(AppUpdateType.none);
}

class AppUpdateService {
  AppUpdateService._();
  static final instance = AppUpdateService._();

  SupabaseClient get _db => Supabase.instance.client;

  String? get _platform {
    if (kIsWeb) return null;
    if (Platform.isIOS) return 'ios';
    if (Platform.isAndroid) return 'android';
    return null;
  }

  /// Compares versions number by number: `1.0.10` is newer than `1.0.9`.
  /// Only the version name is compared, never build numbers.
  static int compareVersions(String a, String b) {
    List<int> parse(String v) => v
        .split('+')
        .first
        .split('.')
        .map((p) => int.tryParse(p.trim()) ?? 0)
        .toList();
    final pa = parse(a), pb = parse(b);
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x < y ? -1 : 1;
    }
    return 0;
  }

  /// Never throws. Any failure (offline, no row, server down) means [AppUpdateStatus.none],
  /// so users are never locked out because the check itself failed.
  Future<AppUpdateStatus> check() async {
    final platform = _platform;
    if (platform == null) return AppUpdateStatus.none;
    try {
      final row = await _db
          .from('app_versions')
          .select('latest_version, min_version, store_url')
          .eq('platform', platform)
          .maybeSingle()
          .timeout(const Duration(seconds: 4));
      if (row == null) return AppUpdateStatus.none;

      final installed = (await PackageInfo.fromPlatform()).version;
      final latest = (row['latest_version'] ?? '').toString();
      final min = (row['min_version'] ?? '0.0.0').toString();
      final url = (row['store_url'] ?? '').toString();

      if (compareVersions(installed, min) < 0) {
        return AppUpdateStatus(AppUpdateType.required,
            latestVersion: latest, storeUrl: url);
      }
      if (latest.isNotEmpty && compareVersions(installed, latest) < 0) {
        return AppUpdateStatus(AppUpdateType.optional,
            latestVersion: latest, storeUrl: url);
      }
    } catch (e) {
      debugPrint('App update check failed: $e');
    }
    return AppUpdateStatus.none;
  }

  Future<void> openStore(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Could not open store: $e');
    }
  }

  /// Records which version the signed-in user runs. Failures are ignored.
  Future<void> reportUsage() async {
    final platform = _platform;
    if (platform == null || _db.auth.currentUser == null) return;
    try {
      final version = (await PackageInfo.fromPlatform()).version;
      await _db.rpc('report_app_usage',
          params: {'p_version': version, 'p_platform': platform});
    } catch (_) {}
  }
}
