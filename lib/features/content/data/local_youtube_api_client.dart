import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../../../core/config/dev_api_config.dart';
import '../../../shared/models/entitlements_models.dart';
import '../../../shared/models/playlist_fetch_models.dart';

typedef HttpGet = Future<http.Response> Function(
  Uri url, {
  Map<String, String>? headers,
});

typedef HttpPost = Future<http.Response> Function(
  Uri url, {
  Map<String, String>? headers,
  Object? body,
});

/// Provides a Firebase ID Token for Worker auth (never persisted by this client).
typedef IdTokenProvider = Future<String?> Function({bool forceRefresh});

/// Talks to the local Node proxy (debug) or Cloudflare Worker (release).
/// YouTube API keys stay on the server — never in Flutter.
class LocalYoutubeApiClient {
  LocalYoutubeApiClient({
    String? baseUrl,
    HttpGet? httpGet,
    HttpPost? httpPost,
    IdTokenProvider? idTokenProvider,
    this.timeout = const Duration(seconds: 45),
  }) : baseUrl = baseUrl ?? DevApiConfig.youtubeApiBaseUrl,
       _httpGet = httpGet ?? http.get,
       _httpPost = httpPost ?? http.post,
       _idTokenProvider = idTokenProvider;

  final String baseUrl;
  final HttpGet _httpGet;
  final HttpPost _httpPost;
  final IdTokenProvider? _idTokenProvider;
  final Duration timeout;

  bool get isConfigured => baseUrl.isNotEmpty;
  bool get requiresAuth => DevApiConfig.usesRemoteWorker;

  Future<EntitlementsSnapshot> fetchEntitlements() async {
    final uri = Uri.parse('$baseUrl/api/me/entitlements');
    final response = await _get(uri, auth: true);
    final body = _decodeBody(response);
    if (response.statusCode >= 400) {
      throw _exceptionFromBody(body, response.statusCode);
    }
    return EntitlementsSnapshot.fromJson(body);
  }

  Future<PlaylistFetchResult> fetchPlaylistVideos({
    required String playlistId,
    required int maxVideos,
    bool forceRefresh = false,
    String? idempotencyKey,
  }) async {
    if (!isConfigured) {
      throw const YoutubeApiException(
        code: 'proxy_disabled',
        message: 'YouTube playlist API is not configured for this build.',
      );
    }

    final capped = maxVideos.clamp(1, DevApiConfig.firstShipMaxVideos);
    final uri = Uri.parse(
      '$baseUrl/api/youtube/playlists/${Uri.encodeComponent(playlistId)}/videos',
    ).replace(
      queryParameters: {
        'maxVideos': '$capped',
        if (forceRefresh && !DevApiConfig.usesRemoteWorker) 'refresh': '1',
      },
    );

    final response = await _get(
      uri,
      auth: requiresAuth,
      idempotencyKey: idempotencyKey,
    );
    final body = _decodeBody(response);

    if (response.statusCode >= 400) {
      throw _exceptionFromBody(body, response.statusCode);
    }

    return PlaylistFetchResult.fromJson(body);
  }

  Future<ResolvedYoutubeChannel> resolveChannel({
    String? channelId,
    String? handle,
    String? username,
    String? customName,
  }) async {
    if (!isConfigured || DevApiConfig.usesRemoteWorker) {
      throw const YoutubeApiException(
        code: 'proxy_disabled',
        message:
            'Creator import requires the local YouTube proxy (debug builds).',
      );
    }
    final query = <String, String>{
      if (channelId != null && channelId.isNotEmpty) 'channelId': channelId,
      if (handle != null && handle.isNotEmpty) 'handle': handle,
      if (username != null && username.isNotEmpty) 'username': username,
      if (customName != null && customName.isNotEmpty) 'customName': customName,
    };
    if (query.isEmpty) {
      throw const YoutubeApiException(
        code: 'invalid_channel',
        message: 'Channel identifier required.',
      );
    }
    final uri = Uri.parse('$baseUrl/api/youtube/channels/resolve').replace(
      queryParameters: query,
    );
    final response = await _get(uri, auth: false);
    final body = _decodeBody(response);
    if (response.statusCode >= 400) {
      throw _exceptionFromBody(body, response.statusCode);
    }
    try {
      return ResolvedYoutubeChannel.fromJson(body);
    } catch (_) {
      throw const YoutubeApiException(
        code: 'invalid_response',
        message: 'Channel resolve response was incomplete.',
      );
    }
  }

  Future<VideoValidationResult> validateVideos(
    List<String> youtubeVideoIds,
  ) async {
    if (!isConfigured || !DevApiConfig.supportsProxyVideoValidation) {
      throw const YoutubeApiException(
        code: 'proxy_disabled',
        message: 'Video validation is only available via the local proxy.',
      );
    }

    final ids = youtubeVideoIds
        .where((id) => RegExp(r'^[\w-]{11}$').hasMatch(id))
        .toSet()
        .take(100)
        .toList(growable: false);
    if (ids.isEmpty) {
      return const VideoValidationResult(
        playableIds: [],
        unplayableIds: [],
      );
    }

    final uri = Uri.parse('$baseUrl/api/youtube/videos/validate');
    late final http.Response response;
    try {
      response = await _httpPost(
        uri,
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'ids': ids}),
      ).timeout(timeout);
    } on TimeoutException {
      throw const YoutubeApiException(
        code: 'timeout',
        message: 'YouTube API timed out. Try again shortly.',
      );
    } catch (_) {
      throw const YoutubeApiException(
        code: 'connection_failed',
        message: 'Cannot reach the YouTube API service. Check your connection.',
      );
    }

    final body = _decodeBody(response);
    if (response.statusCode >= 400) {
      throw _exceptionFromBody(body, response.statusCode);
    }
    return VideoValidationResult.fromJson(body);
  }

  Future<http.Response> _get(
    Uri uri, {
    required bool auth,
    String? idempotencyKey,
    bool didRefreshToken = false,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (idempotencyKey != null && idempotencyKey.isNotEmpty)
        'Idempotency-Key': idempotencyKey,
    };

    if (auth) {
      final provider = _idTokenProvider;
      if (provider == null) {
        throw const YoutubeApiException(
          code: 'unauthorized',
          message: 'Sign in required.',
        );
      }
      final token = await provider(forceRefresh: didRefreshToken);
      if (token == null || token.isEmpty) {
        throw const YoutubeApiException(
          code: 'unauthorized',
          message: 'Sign in required.',
        );
      }
      headers['Authorization'] = 'Bearer $token';
    }

    try {
      final response = await _httpGet(uri, headers: headers).timeout(timeout);
      if (auth &&
          response.statusCode == 401 &&
          !didRefreshToken &&
          _idTokenProvider != null) {
        return await _get(
          uri,
          auth: auth,
          idempotencyKey: idempotencyKey,
          didRefreshToken: true,
        );
      }
      return response;
    } on TimeoutException {
      throw const YoutubeApiException(
        code: 'timeout',
        message: 'YouTube API timed out. Try again shortly.',
      );
    } catch (error) {
      if (error is YoutubeApiException) rethrow;
      throw const YoutubeApiException(
        code: 'connection_failed',
        message: 'Cannot reach the YouTube API service. Check your connection.',
      );
    }
  }

  Map<String, dynamic> _decodeBody(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return const {};
  }

  YoutubeApiException _exceptionFromBody(
    Map<String, dynamic> body,
    int statusCode,
  ) {
    final error = body['error'];
    var code = error is Map && error['code'] is String
        ? error['code'] as String
        : 'http_$statusCode';
    if (statusCode == 401) code = 'unauthorized';
    if (statusCode == 409 && code != 'conflict') code = 'conflict';
    if (statusCode == 429 && code == 'http_429') code = 'rate_limited';
    if (statusCode == 503 && code == 'http_503') code = 'quota_exhausted';
    if (statusCode == 404) code = 'not_found';

    final message = error is Map && error['message'] is String
        ? error['message'] as String
        : 'Request failed ($statusCode)';
    return YoutubeApiException(code: code, message: message);
  }

  /// Opaque key safe for Worker `Idempotency-Key` (`[\\w.:-]{8,128}`).
  static String newIdempotencyKey() {
    final rand = Random.secure();
    final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
    final suffix = List.generate(
      8,
      (_) => rand.nextInt(16).toRadixString(16),
    ).join();
    return 'pl-$stamp-$suffix';
  }
}
