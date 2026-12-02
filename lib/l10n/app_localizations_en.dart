// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'TUPIC';

  @override
  String helloUser(String name) {
    return 'Hello, $name!';
  }

  @override
  String get menuOpen => 'Open menu';

  @override
  String get menuClose => 'Close menu';

  @override
  String get menuChannels => 'Channels';

  @override
  String get menuCreateChannel => 'Create channel';

  @override
  String get menuManageChannels => 'Manage channels';

  @override
  String get menuImportSharedChannel => 'Explore channels';

  @override
  String get exploreChannelsTitle => 'Explore channels';

  @override
  String get exploreBannerTitle => 'Explore channels';

  @override
  String get exploreBannerBody => 'Discover channels made by other people.';

  @override
  String get exploreBannerCta => 'Browse channels';

  @override
  String get homeExploreViewAll => 'See all';

  @override
  String get homeExploreSearchEntry => 'Search channels or content';

  @override
  String get homeExploreCategoryPopular => 'Popular';

  @override
  String get homeExploreCategoryLatest => 'Latest';

  @override
  String get exploreSearchHint => 'What channel are you looking for?';

  @override
  String get exploreSearchPrefixHint =>
      'Prefix search on channel title (case-sensitive).';

  @override
  String get exploreSearchComingSoon => 'Search is coming soon.';

  @override
  String get exploreCategoryComingSoon => 'Category filters are coming soon.';

  @override
  String get exploreRecommendedSection => 'Recommended channels';

  @override
  String get exploreLatestSection => 'Latest channels';

  @override
  String get exploreEmptyTitle => 'No shared channels yet.';

  @override
  String get exploreEmptyBody => 'Be the first to share a channel!';

  @override
  String get exploreLoadFailedTitle => 'Could not load shared channels.';

  @override
  String get exploreLoadFailedBody => 'Check your connection and try again.';

  @override
  String get exploreLoadFailedUnknownBody =>
      'Something went wrong. Please try again later.';

  @override
  String get exploreLoadFailedIndexTitle => 'A Firestore index is required.';

  @override
  String get exploreLoadFailedIndexBody =>
      'Create the sharePosts composite index in Firebase Console, wait until it is Enabled, then retry.';

  @override
  String get exploreLoadFailedPermissionTitle =>
      'You cannot view shared channels.';

  @override
  String get exploreLoadFailedPermissionBody =>
      'Access was denied by security rules. Sign in or try again later.';

  @override
  String get exploreLoadMore => 'Load more';

  @override
  String get exploreShareMyChannel => 'Share my channel';

  @override
  String get exploreShareComingSoon => 'Channel sharing is on the way.';

  @override
  String get exploreNoLocalChannelsToShare =>
      'You have no channels to share yet. Create a channel first.';

  @override
  String get sharePreviewTitle => 'Shared channel';

  @override
  String get sharePreviewUnavailable => 'This shared channel is unavailable.';

  @override
  String get sharePreviewPlayAll => 'Play all';

  @override
  String get sharePreviewVideosSection => 'Shared videos';

  @override
  String get sharePreviewAddChannel => 'Add channel';

  @override
  String get sharePreviewAddVideos => 'Add videos to my channel';

  @override
  String shareVersionLabel(int version) {
    return 'v$version';
  }

  @override
  String get retry => 'Retry';

  @override
  String get exploreCategoryAll => 'All';

  @override
  String get exploreCategoryKids => 'Kids';

  @override
  String get exploreCategoryEducation => 'Education';

  @override
  String get exploreCategoryMusic => 'Music';

  @override
  String get exploreCategoryEntertainment => 'Entertainment';

  @override
  String get exploreCategoryGames => 'Games';

  @override
  String get exploreCategorySports => 'Sports';

  @override
  String get exploreCategoryLifestyle => 'Lifestyle';

  @override
  String get exploreCategoryOther => 'Other';

  @override
  String get accountNicknameSuggestGoogle =>
      'We suggested your Google name. You can edit it to any public nickname you prefer.';

  @override
  String get shareChannelTitle => 'Share channel';

  @override
  String get shareChannelAction => 'Share channel';

  @override
  String get shareAsNewVersionTitle => 'Share as new version';

  @override
  String get shareAsNewVersionAction => 'Share as new version';

  @override
  String shareNewVersionHint(int version, int next) {
    return 'Existing v$version stays available, and the current channel will be shared as v$next.';
  }

  @override
  String get shareConfirmNewVersionCheckbox =>
      'I confirm sharing as a new version';

  @override
  String get shareConfirmNewVersionRequired =>
      'Check the box to confirm sharing a new version.';

  @override
  String get shareCategoryLabel => 'Category';

  @override
  String get shareDescriptionLabel => 'Description (optional)';

  @override
  String get shareDescriptionHint => 'Add a short description for this channel';

  @override
  String sharePublicNicknameLabel(String nickname) {
    return 'Public nickname: $nickname';
  }

  @override
  String get shareNeedSignIn => 'Sign in to share a channel.';

  @override
  String get shareNeedNickname => 'Set a public nickname before sharing.';

  @override
  String get shareNoVideos =>
      'There are no videos to share. Add videos and try again.';

  @override
  String get shareTooManyVideos => 'This channel has too many videos to share.';

  @override
  String get shareNonShareableSource =>
      'This channel includes content that cannot be shared publicly.';

  @override
  String get shareInvalidCategory => 'Please choose a category.';

  @override
  String get shareUnavailable =>
      'Sharing is unavailable right now. Try again later.';

  @override
  String get sharePermissionDenied =>
      'You do not have permission to share this channel.';

  @override
  String get sharePublishFailed =>
      'Could not share the channel. Please try again.';

  @override
  String sharePublishSuccess(int version) {
    return 'Channel shared as v$version.';
  }

  @override
  String get mySharedChannelsTitle => 'My shared channels';

  @override
  String get mySharedChannelsEmpty => 'You have not shared any channels yet.';

  @override
  String get shareStatusPublished => 'Published';

  @override
  String get shareStatusCancelled => 'Cancelled';

  @override
  String get shareCancelAction => 'Cancel share';

  @override
  String get shareCancelTitle => 'Cancel this version?';

  @override
  String shareCancelBody(String title, int version) {
    return '「$title」 v$version will be hidden from discovery. Channels others already imported are not affected.';
  }

  @override
  String get shareCancelConfirm => 'Cancel share';

  @override
  String get shareCancelSuccess => 'This version is no longer shared.';

  @override
  String get shareCancelFailed => 'Could not cancel sharing.';

  @override
  String get menuSettings => 'Settings';

  @override
  String get menuMyAccount => 'My account';

  @override
  String get menuPremiumHint => 'Premium plans arrive in a later update.';

  @override
  String get myChannels => 'My Channels';

  @override
  String get recommended => 'Recommended';

  @override
  String get exploreMyContent => 'Explore My Content';

  @override
  String get createChannelCard => 'Create channel';

  @override
  String get kidsBadge => 'Kids';

  @override
  String get generalBadge => 'General';

  @override
  String videoCount(int count) {
    return '$count videos';
  }

  @override
  String get playChannel => 'Play';

  @override
  String get categoryAll => 'All';

  @override
  String get categoryEnglish => 'English';

  @override
  String get categoryMusic => 'Music';

  @override
  String get categoryScience => 'Science';

  @override
  String get categoryArt => 'Art';

  @override
  String get categoryAnimals => 'Animals';

  @override
  String get categoryOther => 'Other';

  @override
  String get loading => 'Loading…';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get errorRetry => 'Try again';

  @override
  String get emptyChannelsTitle => 'No channels yet';

  @override
  String get emptyChannelsBody =>
      'Create your first TUPIC channel to start curating YouTube content.';

  @override
  String get emptyRecommendedTitle => 'No recommendations yet';

  @override
  String get emptyRecommendedBody =>
      'Recommendations appear after channels have popular videos.';

  @override
  String get emptyExploreTitle => 'No videos in this category';

  @override
  String get emptyExploreBody =>
      'Try another category or add more videos to your channels.';

  @override
  String get mockDataBanner => 'Demo data — not linked to a live account';

  @override
  String get demoContentBanner =>
      'Recommended & Explore show demo content — not your saved videos';

  @override
  String get comingSoonTitle => 'Coming soon';

  @override
  String get comingSoonBody =>
      'This feature will be available in a later update.';

  @override
  String get comingSoonOk => 'OK';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get languageSystem => 'System default';

  @override
  String get languageKorean => '한국어';

  @override
  String get languageEnglish => 'English';

  @override
  String get accountTitle => 'My account';

  @override
  String get accountPlaceholder =>
      'Sign-in will be available when Firebase Authentication is connected.';

  @override
  String get helloGuest => 'Hello!';

  @override
  String get accountGuestTitle => 'Account';

  @override
  String get accountGuestBody =>
      'Sign in with Google to view account details and use playback, channel create/manage, and sharing. Home and public channel browsing work without signing in.';

  @override
  String get signInRequiredTitle => 'Sign in required';

  @override
  String get signInRequiredBody =>
      'Please sign in with Google to use this feature.';

  @override
  String get accountContinueWithGoogle => 'Continue with Google';

  @override
  String get accountSignOut => 'Sign out';

  @override
  String get accountSignedOut =>
      'Signed out. Local channel data is kept on this device.';

  @override
  String get accountSignInSuccess => 'Signed in with Google.';

  @override
  String get accountSignInFailed => 'Sign-in failed. Please try again.';

  @override
  String get accountSignInBusy => 'Sign-in is already in progress.';

  @override
  String get accountSignInNetworkError =>
      'Network error. Check your connection and try again.';

  @override
  String get accountSignInUnavailable =>
      'Google sign-in is unavailable here. Use the Android or Chrome (web) Firebase build.';

  @override
  String get accountSignInPopupBlocked =>
      'The sign-in popup was blocked. Allow popups for this site and try again.';

  @override
  String get accountSignInUnauthorizedDomain =>
      'This web domain is not authorized in Firebase Authentication.';

  @override
  String get accountConsentRequired =>
      'Please accept the required terms to continue.';

  @override
  String get accountAnonymousName => 'Google user';

  @override
  String get accountLocalDataNote =>
      'Local channels, videos, and resume data are not shown as owned by this Google account and are not uploaded automatically.';

  @override
  String get accountGoogleSectionTitle => 'Google account';

  @override
  String get accountPublicNicknameSectionTitle => 'Public nickname';

  @override
  String get accountPublicNicknameHint =>
      'Shown on shared channels. Separate from your Google name and email.';

  @override
  String get accountPublicNicknameEmpty => 'No public nickname yet.';

  @override
  String get accountPublicNicknameLabel => 'Public nickname';

  @override
  String get accountSetNickname => 'Set nickname';

  @override
  String get accountChangeNickname => 'Change nickname';

  @override
  String get accountNicknameDialogTitle => 'Public nickname';

  @override
  String get accountNicknameSaveSuccess => 'Public nickname saved.';

  @override
  String get accountNicknameUnavailable =>
      'Public profiles are unavailable. Enable Cloud Firestore in the Firebase Console, then try again.';

  @override
  String get accountNicknameNotSignedIn => 'Sign in to save a public nickname.';

  @override
  String get accountNicknamePermissionDenied =>
      'You do not have permission to edit this profile.';

  @override
  String get accountNicknameSaveFailed =>
      'Could not save the nickname. Please try again.';

  @override
  String get accountNicknameInvalidEmpty => 'Enter a nickname.';

  @override
  String get accountNicknameInvalidLength =>
      'Nicknames must be 2–20 characters.';

  @override
  String get accountNicknameInvalidChars =>
      'Invalid characters. Email-style names (@) are not allowed.';

  @override
  String get accountNicknameInappropriate => 'This nickname is not allowed.';

  @override
  String get accountUnder14Policy =>
      'Independent accounts for users under 14 are not allowed until a lawful parental-consent process is ready. A Google account alone is not age verification, and this build does not provide reliable age verification.';

  @override
  String get createChannelDialogTitle => 'Create channel';

  @override
  String get createChannelNameHint => 'Channel name';

  @override
  String get createChannelKidsCheckbox => 'Kids channel';

  @override
  String get cancel => 'Cancel';

  @override
  String get create => 'Create';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get channelNameRequired => 'Enter a channel name.';

  @override
  String get selectAudienceTitle => 'What would you like to explore?';

  @override
  String get selectAudienceKids => 'Kids content';

  @override
  String get selectAudienceGeneral => 'General content';

  @override
  String get back => 'Back';

  @override
  String get premiumTitle => 'Premium';

  @override
  String get premiumDeveloperTestBadge => 'Premium (Developer Test)';

  @override
  String get premiumBody =>
      'More channels, higher limits, and auto-sync. Billing is not enabled yet.';

  @override
  String get premiumLimitTitle => 'Free plan channel limit';

  @override
  String premiumLimitBody(int count) {
    return 'The free plan allows up to $count channel. Upgrade to Premium for more channels.';
  }

  @override
  String get premiumBillingDisabled =>
      'Payments are not enabled in this version.';

  @override
  String get channelDetailTitle => 'Channel';

  @override
  String get channelNotFound => 'This channel is no longer available.';

  @override
  String get manageThisChannel => 'Manage channel';

  @override
  String get channelSettingsTooltip => 'Channel settings';

  @override
  String get channelVideosComingSoon =>
      'Adding YouTube videos will be available in the next step.';

  @override
  String get playOrderLabel => 'Playback order';

  @override
  String get playOrderTitleAsc => 'A–Z';

  @override
  String get playOrderTitleDesc => 'Z–A';

  @override
  String get playOrderNewestAdded => 'Newest added';

  @override
  String get playOrderOldestAdded => 'Oldest added';

  @override
  String get playOrderShuffle => 'Shuffle';

  @override
  String get channelTypeLabel => 'Channel type';

  @override
  String get registeredVideosLabel => 'Registered videos';

  @override
  String get channelRenamed => 'Channel name updated.';

  @override
  String get deleteChannel => 'Delete channel';

  @override
  String get deleteChannelTitle => 'Delete channel?';

  @override
  String deleteChannelBody(String name) {
    return 'Delete \"$name\"? Only this channel’s local data will be removed.';
  }

  @override
  String get parentalGateTitle => 'Parent check';

  @override
  String get parentalGateBody =>
      'Enter your birth year to switch from a kids channel to a general channel during playback.';

  @override
  String get parentalGateHint => 'YYYY';

  @override
  String get parentalGateContinue => 'Continue';

  @override
  String get parentalGateInvalidYear => 'Enter a valid 4-digit birth year.';

  @override
  String get parentalGateDenied => 'Access is limited to ages 18 and over.';

  @override
  String get parentalGateDisclaimer =>
      'This is a simple access check, not legal age verification. Birth year is not stored.';

  @override
  String get importSharedPlaceholder =>
      'Importing a shared TUPIC channel will be available in a later update.';

  @override
  String get addContentTitle => 'Add content';

  @override
  String get manageContentTitle => 'Manage content';

  @override
  String get addContentUrlHint => 'Paste a YouTube link';

  @override
  String get openYoutubeTooltip => 'Open YouTube';

  @override
  String get openYoutubeFailed => 'Unable to open YouTube.';

  @override
  String get paste => 'Paste';

  @override
  String get analyzeUrl => 'Analyze';

  @override
  String get confirmContent => 'Check content';

  @override
  String get addSingleVideo => 'Add video';

  @override
  String get addSelectedVideos => 'Add selected videos';

  @override
  String get checkNewVideos => 'Check for new videos';

  @override
  String get contentNothingSelected => 'Select at least one video to add.';

  @override
  String contentImportSuccess(int count) {
    return 'Added $count video(s).';
  }

  @override
  String contentImportPartial(int imported, int omitted) {
    return 'Added $imported video(s). $omitted were skipped due to the limit.';
  }

  @override
  String get contentCreatorResolveFailed =>
      'Could not find this creator channel. Check the link.';

  @override
  String get previewSortTitleAsc => 'Title A–Z';

  @override
  String get previewSortTitleDesc => 'Title Z–A';

  @override
  String get previewSortNewest => 'Newest uploads';

  @override
  String get previewSortOldest => 'Oldest uploads';

  @override
  String get selectAllVideos => 'Select all';

  @override
  String get clearVideoSelection => 'Clear selection';

  @override
  String get loadMoreVideos => 'Load more';

  @override
  String get noNewCreatorVideos => 'No new videos to add.';

  @override
  String get registerContent => 'Register';

  @override
  String get displayNameHint => 'Display name';

  @override
  String get contentTypeVideo => 'Video';

  @override
  String get contentTypePlaylist => 'Playlist';

  @override
  String get contentTypeCreator => 'Creator';

  @override
  String get contentUrlEmpty => 'Enter a YouTube URL.';

  @override
  String get contentUrlInvalid => 'This YouTube link is not supported.';

  @override
  String get contentUrlUnsupportedHost =>
      'Only official YouTube links are allowed.';

  @override
  String get contentUrlRedirectBlocked => 'Redirect links are not followed.';

  @override
  String get contentDuplicateVideo =>
      'This video is already registered in this channel.';

  @override
  String contentVideoLimit(int count) {
    return 'Free plan allows up to $count videos per channel.';
  }

  @override
  String get contentAmbiguousTitle =>
      'This link includes a video and a playlist';

  @override
  String get contentAmbiguousVideo => 'Add this video only';

  @override
  String get contentAmbiguousPlaylist => 'Add the whole playlist';

  @override
  String get playlistPendingFetch =>
      'Playlist source saved. Video list fetch waits for YouTube API.';

  @override
  String get creatorPendingFetch =>
      'Creator source saved. Video list fetch waits for YouTube API.';

  @override
  String get creatorImportModeLabel => 'Import range';

  @override
  String get creatorImportRecent30 => 'Latest 30';

  @override
  String get creatorImportAll => 'All videos';

  @override
  String get creatorImportManual => 'Pick manually';

  @override
  String get creatorManualNeedsApi =>
      'Manual selection will be available after YouTube API is connected.';

  @override
  String get creatorSortLabel => 'Sort order';

  @override
  String get creatorSortNewest => 'Newest';

  @override
  String get creatorSortOldest => 'Oldest';

  @override
  String get creatorSortShuffle => 'Shuffle';

  @override
  String get autoSyncLabel => 'Auto sync (Premium)';

  @override
  String get autoSyncFreeLocked =>
      'Auto sync is Premium-only and is not running yet.';

  @override
  String get autoSyncPremiumHint =>
      'Premium can auto-check once per day (not enabled in this build).';

  @override
  String get contentSourcesSection => 'Content sources';

  @override
  String get contentVideosSection => 'Videos';

  @override
  String get emptySourcesBody =>
      'No content sources yet. Add a YouTube link to get started.';

  @override
  String get emptyVideosBody =>
      'No confirmed videos yet. Individual video links appear here immediately.';

  @override
  String get apiNotConnectedBanner =>
      'Creator import needs the local YouTube proxy (dev only). On Hosting/release, use playlist or individual video URLs.';

  @override
  String get contentPlaylistCreatorUnavailable =>
      'Playlist and creator import need the local YouTube proxy. Run npm start in the server folder (debug builds).';

  @override
  String get contentCreatorUnavailableOnHosting =>
      'Creator (YouTuber) import is not available yet. Use a playlist URL or add individual videos.';

  @override
  String playlistImportUsageLabel(
    String plan,
    int used,
    int limit,
    int remaining,
  ) {
    return 'Plan $plan · Playlist imports this month: $used/$limit (remaining $remaining)';
  }

  @override
  String get playlistImportUsageWarningTitle => 'Use one playlist import?';

  @override
  String get playlistImportUsageWarningBody =>
      'Checking this playlist uses 1 of your monthly import allowances, even if you do not save any videos afterward.';

  @override
  String get playlistImportUsageWarningConfirm => 'Continue';

  @override
  String playlistImportTruncatedNotice(int count) {
    return 'Showing up to $count videos from this playlist. This is not the full playlist.';
  }

  @override
  String get playlistImportPlanLimitReached =>
      'You have used all playlist imports for this month.';

  @override
  String get playlistImportServiceQuotaExceeded =>
      'Daily service capacity is full. Please try again tomorrow.';

  @override
  String get playlistImportRateLimited =>
      'Too many requests. Please wait a moment and try again.';

  @override
  String get playlistImportConflict =>
      'This playlist is already being fetched. Please wait a moment and try again.';

  @override
  String get playlistImportNotAvailable =>
      'This playlist cannot be imported (private, deleted, or unavailable).';

  @override
  String get playlistImportNetworkError =>
      'Cannot reach the service. Check your connection and try again.';

  @override
  String get playlistImportServerError =>
      'The service is temporarily unavailable. Please try again shortly.';

  @override
  String get playlistImportSignInRequired =>
      'Sign in with Google to import playlists.';

  @override
  String get playlistImportChecking => 'Checking playlist…';

  @override
  String get importStatusReady => 'Ready';

  @override
  String get importStatusPending => 'Waiting to fetch';

  @override
  String get importStatusFetching => 'Fetching';

  @override
  String get importStatusFetched => 'Fetched';

  @override
  String get importStatusPartial => 'Partially fetched';

  @override
  String get importStatusFailed => 'Failed';

  @override
  String get fetchPlaylistVideos => 'Fetch videos';

  @override
  String get retryFetchPlaylist => 'Retry';

  @override
  String playlistFetchedCount(int count) {
    return 'Fetched $count videos';
  }

  @override
  String playlistFetchReport(
    int imported,
    int privateDeleted,
    int notEmbeddable,
    int duplicates,
  ) {
    return 'Imported: $imported · Private/deleted excluded: $privateDeleted · Not embeddable excluded: $notEmbeddable · Duplicates: $duplicates';
  }

  @override
  String playlistFetchReportPruned(int pruned) {
    return 'Cleaned $pruned previously saved unplayable videos';
  }

  @override
  String get contentAgeRestrictedBlocked =>
      'Age-restricted YouTube videos cannot be added.';

  @override
  String get contentVideoVerificationFailed =>
      'Unable to verify this video. Please try again later.';

  @override
  String get contentProxyConnectionFailed =>
      'Unable to reach the local YouTube proxy. Run npm start in the server folder and try again.';

  @override
  String get contentProxyQuotaExceeded =>
      'The video verification request limit has been reached.';

  @override
  String get contentProxyVerifyFailed => 'Unable to verify this video.';

  @override
  String playlistAgeRestrictedExcluded(int count) {
    return 'Excluded $count age-restricted videos.';
  }

  @override
  String get localServerRequired =>
      'Local YouTube server required. Run npm start in the server folder.';

  @override
  String get localApiKeyRequired =>
      'YOUTUBE_API_KEY is not set on the local server. Check server/.env.';

  @override
  String get quotaExceededMessage =>
      'YouTube API quota exceeded. Try again later.';

  @override
  String get dailyLocalLimitMessage => 'Local daily API request limit reached.';

  @override
  String get playlistFetchUnexpectedError =>
      'Could not fetch the playlist. Fully restart the app, confirm the local server (npm start), then try again.';

  @override
  String lastFetchedAtLabel(String time) {
    return 'Last fetched: $time';
  }

  @override
  String videoLimitLabel(int current, int max) {
    return '$current / $max';
  }

  @override
  String queuePreviewCount(int count) {
    return 'Playback queue: $count';
  }

  @override
  String get deleteSourceTitle => 'Delete content source?';

  @override
  String deleteSourceBody(String name) {
    return 'Delete \"$name\"? Videos only linked to this source will be removed. Videos linked to other sources stay.';
  }

  @override
  String deleteSourceResult(int removed, int kept) {
    return 'Removed $removed video(s). Kept $kept shared video(s).';
  }

  @override
  String get deleteVideoTitle => 'Delete video?';

  @override
  String deleteVideoBody(String title) {
    return 'Delete \"$title\" from this channel?';
  }

  @override
  String get excludeVideo => 'Exclude from playback';

  @override
  String get restoreVideo => 'Restore to playback';

  @override
  String get editVideoTitle => 'Edit title';

  @override
  String get editVideoTitleTitle => 'Edit video title';

  @override
  String get editVideoTitleLabel => 'Display title';

  @override
  String get restoreOriginalTitle => 'Restore original title';

  @override
  String originalVideoTitleHint(String title) {
    return 'Original: $title';
  }

  @override
  String get videoExcluded => 'Excluded';

  @override
  String get reorderHint => 'Long-press and drag to change video order.';

  @override
  String get playerPause => 'Pause';

  @override
  String get playerVideoList => 'Video list';

  @override
  String get playerSwitchChannel => 'Switch channel';

  @override
  String get playerChannelListTitle => 'TUPICK channels';

  @override
  String get playerLock => 'Screen lock';

  @override
  String get playerUnlock => 'Unlock';

  @override
  String get playerUnlockHint => 'Long press to unlock';

  @override
  String get playerNextVideo => 'Next video';

  @override
  String get playerRetry => 'Retry';

  @override
  String get playerEmptyQueue => 'No videos to play';

  @override
  String get playerVideoUnavailable => 'This video cannot be played';

  @override
  String get playerAllVideosUnavailable =>
      'No playable videos remain in this queue';

  @override
  String get playerPlaybackError => 'A playback error occurred';

  @override
  String get playerLastVideo => 'That was the last video';

  @override
  String get playerReplayQueue => 'Play again from start';

  @override
  String get playerWebOrientationHint =>
      'Browsers cannot lock orientation. Use landscape layout to watch.';

  @override
  String get playNow => 'Play now';

  @override
  String get playerResume => 'Resume';

  @override
  String get playerLastPosition => 'Last watched position';

  @override
  String get playerPreparing => 'Preparing playback…';

  @override
  String get playlistFetchPending => 'Waiting to fetch videos';

  @override
  String get playlistVideosNotFetchedYet =>
      'Playlist videos have not been fetched yet. Tap Fetch videos in content management.';

  @override
  String get playableVideosOnlyHint =>
      'Only confirmed playable videos are listed.';

  @override
  String sourceVsPlayableCount(int sources, int playable) {
    return '$sources sources · $playable playable';
  }

  @override
  String get settingsLegalSection => 'Terms & privacy';

  @override
  String get termsOfServiceTitle => 'Terms of Service';

  @override
  String get privacyPolicyTitle => 'Privacy Policy';

  @override
  String get legalView => 'View more';

  @override
  String legalVersionLabel(String version) {
    return 'Document version $version';
  }

  @override
  String get legalDraftNotice =>
      'This text is a draft. Unconfirmed business details are marked TODO in the document.';

  @override
  String get legalKoreanDraftNotice =>
      'This text is a draft. Unconfirmed business details are marked TODO in the document.';

  @override
  String get consentTitle => 'TUPICK service notice';

  @override
  String get consentSubtitle =>
      'Accept required items to continue. Opening a document alone does not count as consent.';

  @override
  String get consentTermsRequired => '[Required] Agree to the Terms of Service';

  @override
  String get consentPrivacyCollectionRequired =>
      '[Required] Agree to personal information collection & use';

  @override
  String get privacyPolicyViewAlways => 'View Privacy Policy';

  @override
  String get consentContinue => 'Agree and continue';

  @override
  String get storageRestoredNotice =>
      'Saved data had a problem and was restored from the last backup. Your most recent change may be missing.';

  @override
  String get storageWriteBlockedNotice =>
      'There is a problem with your saved data. Changes have been paused to protect your existing data.';

  @override
  String get storageNoticeDismiss => 'OK';
}
