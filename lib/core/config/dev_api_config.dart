import 'package:flutter/foundation.dart';

/// YouTube backend routing for TUPICK.
///
/// - **Debug / local**: Node.js proxy at [localPort] (`server/`, `npm start`).
/// - **Release (Hosting / Android)**: Cloudflare Worker HTTPS.
///
/// Never embeds a YouTube Data API key in the Flutter app.
abstract final class DevApiConfig {
  static const int localPort = 8787;

  /// Deployed Worker (Workers Free). No custom domain.
  static const String cloudflareWorkerBaseUrl =
      'https://tupic-youtube-api.dltmfrl4150.workers.dev';

  /// Matches Worker `FIRST_SHIP_MAX_VIDEOS` (server also clamps).
  static const int firstShipMaxVideos = 50;

  /// True when talking to the Cloudflare Worker (release builds).
  static bool get usesRemoteWorker => kReleaseMode;

  /// Base URL for playlist APIs.
  static String get youtubeApiBaseUrl {
    if (kReleaseMode) return cloudflareWorkerBaseUrl;
    if (kIsWeb) return 'http://127.0.0.1:$localPort';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        // Android emulator loopback to host machine (local Node proxy).
        return 'http://10.0.2.2:$localPort';
      default:
        return 'http://127.0.0.1:$localPort';
    }
  }

  /// Back-compat alias.
  static String get youtubeProxyBaseUrl => youtubeApiBaseUrl;

  /// Playlist fetch via Worker (release) or local proxy (debug).
  static bool get isPlaylistFetchAvailable => youtubeApiBaseUrl.isNotEmpty;

  /// Creator resolve still requires local Node proxy (not on Worker yet).
  static bool get isCreatorImportAvailable =>
      !kReleaseMode && youtubeApiBaseUrl.isNotEmpty;

  /// `videos/validate` exists only on the local Node proxy.
  static bool get supportsProxyVideoValidation => !usesRemoteWorker;
}
