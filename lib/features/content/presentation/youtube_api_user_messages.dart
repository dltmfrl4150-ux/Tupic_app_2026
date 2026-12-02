import '../../../core/config/dev_api_config.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/models/playlist_fetch_models.dart';

/// Maps backend [YoutubeApiException] codes to user-facing copy (no internals).
///
/// Call sites: [AddContentPage._mapApiError], [ContentManagePage] fetch/import
/// snackbars. No prior shared mapper existed (each page had a partial switch).
/// Reads exception `code` only; writes nothing. User instruction §6 사용자 오류 메시지.
String youtubeApiUserMessage(AppLocalizations l10n, YoutubeApiException error) {
  return switch (error.code) {
    'unauthorized' => l10n.signInRequiredBody,
    'plan_limit_exceeded' => l10n.playlistImportPlanLimitReached,
    'quota_exhausted' || 'quota_exceeded' =>
      l10n.playlistImportServiceQuotaExceeded,
    'rate_limited' => l10n.playlistImportRateLimited,
    'conflict' || 'already_fetching' => l10n.playlistImportConflict,
    'not_found' => l10n.playlistImportNotAvailable,
    'proxy_disabled' => DevApiConfig.usesRemoteWorker
        ? l10n.contentCreatorUnavailableOnHosting
        : l10n.contentPlaylistCreatorUnavailable,
    'connection_failed' || 'timeout' => DevApiConfig.usesRemoteWorker
        ? l10n.playlistImportNetworkError
        : l10n.localServerRequired,
    'missing_api_key' => l10n.localApiKeyRequired,
    'daily_limit' => l10n.dailyLocalLimitMessage,
    'channel_not_found' || 'invalid_channel' || 'uploads_unavailable' =>
      l10n.contentCreatorResolveFailed,
    _ => DevApiConfig.usesRemoteWorker
        ? l10n.playlistImportServerError
        : l10n.contentProxyVerifyFailed,
  };
}
