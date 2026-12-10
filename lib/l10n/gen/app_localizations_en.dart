// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get companionTitle => 'Phone remote';

  @override
  String get companionNetworkNotice =>
      'Control this app from a phone on the same Wi-Fi. Pairing stays active while you browse or watch. Use a trusted network: local HTTP is not encrypted. Backgrounding or closing the app revokes access.';

  @override
  String get companionScan =>
      'Scan this QR code with your phone camera to browse lists, search, tune and control playback.';

  @override
  String get companionExpires =>
      'This pairing expires after two hours. Stop and enable again for a new code.';

  @override
  String get companionCopy => 'Copy pairing link';

  @override
  String get companionDisable => 'Stop phone access';

  @override
  String get companionEnable => 'Enable phone remote';

  @override
  String get companionDevices => 'Playback receivers';

  @override
  String get companionHandoffNotice =>
      'LAN only: both apps must stay open on the same network, signed in to the same account with the subscription synced. Internet is needed to verify the account. The receiver must accept; playback then stops here before starting there. Live TV, movies and episodes are supported; catch-up is not.';

  @override
  String get companionAddDevice => 'Add receiver';

  @override
  String get companionNoDevices => 'No receiver added for this session.';

  @override
  String get companionRemoveDevice => 'Remove receiver';

  @override
  String get companionPairInstructions =>
      'On the receiving device, open Phone remote and enable it. Copy its full pairing link and paste it here. No camera scanning inside this app is required. Links are kept only for this app session.';

  @override
  String get companionPairLink => 'Receiver pairing link';

  @override
  String get companionSend => 'Send playback to device';

  @override
  String get companionWaiting =>
      'Waiting for the other device to accept and start…';

  @override
  String get companionSent =>
      'Playback request sent. Check the receiving device.';

  @override
  String get companionAcceptTitle => 'Receive playback?';

  @override
  String get companionAcceptMessage =>
      'A device verified on your account wants to play this item here. Your current playback will be replaced. This request expires shortly.';

  @override
  String get companionAccept => 'Accept playback';

  @override
  String get companionAccountRequired =>
      'Sign in to the same account on both devices and sync the subscription before sending.';

  @override
  String get companionDeclined =>
      'The receiver declined or did not accept in time. Playback here was kept running.';

  @override
  String get companionMissingItem =>
      'This item is unavailable on the receiver. Sync its catalog and retry. Catch-up handoff is not supported.';

  @override
  String get companionConnections =>
      'The receiver has no free subscription connection. Close another stream there and retry.';

  @override
  String get companionFailed =>
      'Could not complete the request. Check the network, account and pairing link. If playback here has stopped, check the receiver before manually starting again to avoid using two connections.';

  @override
  String get alternativesTitle => 'Channel alternatives';

  @override
  String get alternativesHelp =>
      'Suggested matching feeds from your subscriptions. Programmes, language and delay may differ.';

  @override
  String get alternativesEmpty =>
      'No matching alternatives in the downloaded channel catalogues.';

  @override
  String get pictureTitle => 'Adjust this channel\'s picture';

  @override
  String get pictureHelp =>
      'If colours look washed out or too bright, try the other video output. Keep it only if the picture improves; it reverts after 15 seconds. Saved on this device only.';

  @override
  String get pictureTryChannel => 'Try other output for this channel';

  @override
  String get pictureTryDevice => 'Try other output for this device';

  @override
  String get pictureResetChannel => 'Use device default for this channel';

  @override
  String get appTitle => 'IPTV Player';

  @override
  String get commonOk => 'OK';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonBack => 'Back';

  @override
  String get commonClose => 'Close';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonNext => 'Next';

  @override
  String get commonDone => 'Done';

  @override
  String get commonYes => 'Yes';

  @override
  String get commonNo => 'No';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get commonEmpty => 'Nothing here yet';

  @override
  String get commonErrorGeneric => 'Something went wrong';

  @override
  String get commonUnavailable => 'Unavailable';

  @override
  String get commonCopied => 'Copied';

  @override
  String get commonOn => 'On';

  @override
  String get commonOff => 'Off';

  @override
  String get commonSearchHint => 'Search channels, movies and series';

  @override
  String get commonPressBackAgainToExit => 'Press back again to exit';

  @override
  String get onboardingWelcomeTitle => 'Welcome';

  @override
  String get onboardingWelcomeBody =>
      'Watch your own IPTV sources on your TV, phone and PC.';

  @override
  String get onboardingChooseLanguage => 'Choose language';

  @override
  String get onboardingDisclaimer =>
      'The app is a player only and provides no content.';

  @override
  String get onboardingLearnMore => 'Learn more';

  @override
  String get onboardingGetStarted => 'Get started';

  @override
  String get onboardingAddSourceTitle => 'Add a source';

  @override
  String get onboardingAddSourceBody =>
      'Add an M3U link, an M3U file or an Xtream Codes login from a provider you have the right to use.';

  @override
  String get onboardingSkip => 'Skip for now';

  @override
  String get sourceTypeM3uUrl => 'M3U link';

  @override
  String get sourceTypeM3uUrlHint =>
      'A playlist URL, usually ending in .m3u or .m3u8';

  @override
  String get sourceTypeM3uFile => 'M3U file';

  @override
  String get sourceTypeM3uFileHint => 'A playlist file saved on this device';

  @override
  String get sourceTypeXtream => 'Xtream Codes';

  @override
  String get sourceTypeXtreamHint => 'Server address, username and password';

  @override
  String get fieldName => 'Name';

  @override
  String get fieldNameHint => 'e.g. Home';

  @override
  String get fieldServer => 'Server';

  @override
  String get fieldServerHint => 'http://example.com:8080';

  @override
  String get fieldUsername => 'Username';

  @override
  String get fieldPassword => 'Password';

  @override
  String get fieldShowPassword => 'Show password';

  @override
  String get fieldHidePassword => 'Hide password';

  @override
  String get fieldPlaylistUrl => 'Playlist URL';

  @override
  String get fieldPlaylistUrlHint => 'http://example.com/playlist.m3u';

  @override
  String get fieldFile => 'File';

  @override
  String get fieldChooseFile => 'Choose file';

  @override
  String get fieldNoFileChosen => 'No file chosen';

  @override
  String get fieldUserAgent => 'User agent';

  @override
  String get fieldUserAgentCustom => 'Custom';

  @override
  String get fieldReferer => 'Referer';

  @override
  String get fieldEpgUrl => 'EPG URL';

  @override
  String get fieldEpgUrlHint => 'XMLTV guide link (optional)';

  @override
  String get fieldLiveFormat => 'Live format';

  @override
  String get liveFormatTs => 'MPEG-TS (.ts)';

  @override
  String get liveFormatHls => 'HLS (.m3u8)';

  @override
  String get fieldAdvancedOptions => 'Advanced options';

  @override
  String get fieldRequired => 'This field is required';

  @override
  String get fieldOptional => 'Optional';

  @override
  String get typeOnYourPhone => 'Type on your phone';

  @override
  String get testAndSave => 'Test & save';

  @override
  String get validating => 'Validating…';

  @override
  String get errorInvalidUrl =>
      'Invalid URL. It must start with http:// or https://.';

  @override
  String get errorUnreachable =>
      'Can\'t reach the server. Check the address and your internet connection.';

  @override
  String get errorTimeout =>
      'The server took too long to respond. Try again later.';

  @override
  String get errorAuthFailed => 'Wrong username or password.';

  @override
  String errorExpired(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'This subscription expired on $dateString.';
  }

  @override
  String get errorBanned => 'This account has been banned by the provider.';

  @override
  String get errorDisabled => 'This account is disabled.';

  @override
  String get errorNotM3u => 'This doesn\'t look like an M3U playlist.';

  @override
  String get errorFileRead => 'Couldn\'t read the file.';

  @override
  String get errorCatalogIncomplete =>
      'Some lists came back empty, so the previous ones were kept. Try again later.';

  @override
  String errorHttpStatus(int code) {
    return 'The server returned error $code.';
  }

  @override
  String get importTitle => 'Importing your source';

  @override
  String importLiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count live channels',
      one: '1 live channel',
      zero: 'No live channels',
    );
    return '$_temp0';
  }

  @override
  String importMoviesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count movies',
      one: '1 movie',
      zero: 'No movies',
    );
    return '$_temp0';
  }

  @override
  String importSeriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count series',
      one: '1 series',
      zero: 'No series',
    );
    return '$_temp0';
  }

  @override
  String get importGuide => 'Loading the TV guide…';

  @override
  String get importCancel => 'Cancel import';

  @override
  String get importDone => 'Import complete';

  @override
  String get importFailed => 'Import failed';

  @override
  String get navLive => 'Live';

  @override
  String get navGuide => 'Guide';

  @override
  String get navMovies => 'Movies';

  @override
  String get navSeries => 'Series';

  @override
  String get navSearch => 'Search';

  @override
  String get navFavorites => 'Favorites';

  @override
  String get navSettings => 'Settings';

  @override
  String get navSources => 'Sources';

  @override
  String get navMore => 'More';

  @override
  String get navSwitchSource => 'Switch source';

  @override
  String get liveAllChannels => 'All channels';

  @override
  String get liveFavorites => 'Favorites';

  @override
  String get liveRecent => 'Recent';

  @override
  String get liveCategories => 'Categories';

  @override
  String get liveNoProgrammeInfo => 'No programme info';

  @override
  String get liveNow => 'Now';

  @override
  String get liveNext => 'Next';

  @override
  String liveNowTitle(String title) {
    return 'Now: ⁨$title⁩';
  }

  @override
  String liveNextTitle(String title) {
    return 'Next: ⁨$title⁩';
  }

  @override
  String liveChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count channels',
      one: '1 channel',
      zero: 'No channels',
    );
    return '$_temp0';
  }

  @override
  String get liveNoChannels => 'No channels in this category';

  @override
  String get liveAddFavorite => 'Add to favorites';

  @override
  String get liveRemoveFavorite => 'Remove from favorites';

  @override
  String get liveHideCategory => 'Hide category';

  @override
  String get liveAssignGuideChannel => 'Assign guide channel';

  @override
  String get livePlayWithOtherPlayer => 'Play with the other player';

  @override
  String liveChannelNumber(int number) {
    return 'Channel $number';
  }

  @override
  String get guideToday => 'Today';

  @override
  String get guideTomorrow => 'Tomorrow';

  @override
  String get guideNow => 'Now';

  @override
  String get guideRefresh => 'Refresh guide';

  @override
  String get guideUpdating => 'Updating the guide…';

  @override
  String get guideEmpty => 'No guide data yet. Add an EPG URL in Settings.';

  @override
  String guideUpdated(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Guide updated $dateString';
  }

  @override
  String get guideYesterday => 'Yesterday';

  @override
  String get guideCatchup => 'Catch-up';

  @override
  String get guideWatchCatchup => 'Watch catch-up';

  @override
  String guideCatchupExpired(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days-day',
      one: '1-day',
    );
    return 'Outside the $_temp0 catch-up window';
  }

  @override
  String get guideSearch => 'Search guide';

  @override
  String get guideSearchHint => 'Search programmes by title or description';

  @override
  String guideSearchEmpty(String query) {
    return 'No programmes match “⁨$query⁩”';
  }

  @override
  String get guideSearchUpcoming => 'Upcoming';

  @override
  String get guideSearchPast => 'Earlier';

  @override
  String get guideReminders => 'Reminders';

  @override
  String guideRemindersCount(int count) {
    return 'Reminders ($count)';
  }

  @override
  String get guideSetReminder => 'Set reminder';

  @override
  String get guideRemoveReminder => 'Remove reminder';

  @override
  String guideReminderSet(String title) {
    return 'Reminder set for “⁨$title⁩”';
  }

  @override
  String get guideReminderRemoved => 'Reminder removed';

  @override
  String get guideRemindersEmpty =>
      'No reminders set yet. Choose an upcoming programme in the guide to set one.';

  @override
  String get guideReminderDueTitle => 'Programme starting';

  @override
  String get guideReminderDismiss => 'Dismiss';

  @override
  String get guideReminderBadge => 'Reminder';

  @override
  String get vodContinueWatching => 'Continue watching';

  @override
  String get vodPlay => 'Play';

  @override
  String vodResumeFrom(String time) {
    return 'Resume from $time';
  }

  @override
  String get vodStartOver => 'Start over';

  @override
  String get vodSeasons => 'Seasons';

  @override
  String get vodEpisodes => 'Episodes';

  @override
  String vodSeasonN(int n) {
    return 'Season $n';
  }

  @override
  String vodEpisodeN(int n) {
    return 'Episode $n';
  }

  @override
  String vodEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
      zero: 'No episodes',
    );
    return '$_temp0';
  }

  @override
  String vodNextEpisodeIn(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Next episode in $seconds seconds',
      one: 'Next episode in 1 second',
    );
    return '$_temp0';
  }

  @override
  String get vodNextEpisode => 'Next episode';

  @override
  String vodMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get vodNoEpisodes => 'No episodes available';

  @override
  String get vodWatched => 'Watched';

  @override
  String get vodAddFavorite => 'Add to favorites';

  @override
  String get vodRemoveFavorite => 'Remove from favorites';

  @override
  String get playerAudio => 'Audio';

  @override
  String get playerSubtitles => 'Subtitles';

  @override
  String get playerOff => 'Off';

  @override
  String get playerAspectRatio => 'Aspect ratio';

  @override
  String get aspectFit => 'Fit';

  @override
  String get aspectFill => 'Fill';

  @override
  String get aspectStretch => 'Stretch';

  @override
  String get aspect16x9 => '16:9';

  @override
  String get aspect4x3 => '4:3';

  @override
  String get playerSwitchPlayer => 'Switch player';

  @override
  String get playerStats => 'Stats';

  @override
  String get playerFullscreen => 'Full screen';

  @override
  String get playerExitFullscreen => 'Exit full screen';

  @override
  String get playerFavorite => 'Favorite';

  @override
  String get playerGuide => 'Guide';

  @override
  String get playerChannels => 'Channels';

  @override
  String get playerDetach => 'Separate window';

  @override
  String get playerDetachFailed => 'Couldn\'t open the separate window.';

  @override
  String detachInUseTitle(String channel) {
    return '“⁨$channel⁩” is playing in a separate window';
  }

  @override
  String get detachInUseMessage =>
      'Your subscription can\'t play another channel at the same time.';

  @override
  String get detachInUseMessageVod =>
      'Your subscription can\'t play this and the window\'s channel at the same time.';

  @override
  String get detachPlayInWindow => 'Play this channel in the window instead';

  @override
  String get detachCloseWindow => 'Close the window and play here';

  @override
  String get detachPlayInWindowFailed =>
      'Couldn\'t play in the separate window.';

  @override
  String get playerWaitStopsTitle => 'Waiting for the connection';

  @override
  String get playerWaitStopsMessage =>
      'The subscription\'s previous stream is still closing. This opens as soon as it has closed.';

  @override
  String get viewerMute => 'Mute';

  @override
  String get viewerUnmute => 'Unmute';

  @override
  String get viewerVolume => 'Volume';

  @override
  String get viewerPin => 'Keep on top';

  @override
  String get viewerUnpin => 'Stop keeping on top';

  @override
  String get viewerCompact => 'Small window';

  @override
  String get viewerNormalSize => 'Normal size';

  @override
  String get viewerInUseMainWindow =>
      'The subscription\'s connection is in use in the main window.';

  @override
  String get viewerInUseOtherWindow =>
      'The subscription\'s connection is in use in another separate window.';

  @override
  String get playerPictureInPicture => 'Picture-in-picture';

  @override
  String get playerPipUnavailable =>
      'Picture-in-picture is unavailable. Check the app’s picture-in-picture permission in Android settings.';

  @override
  String get multiviewRemoteHint =>
      'Left or right selects a tile and its audio. OK opens it. Down shows channel options.';

  @override
  String get playerSplitScreen => 'Split screen';

  @override
  String get multiviewAddChannel => 'Add channel';

  @override
  String get multiviewChangeChannel => 'Change channel';

  @override
  String get multiviewRemoveChannel => 'Remove channel';

  @override
  String get multiviewTwoChannels => '2 channels';

  @override
  String get multiviewFourChannels => '4 channels';

  @override
  String get multiviewSource => 'Source';

  @override
  String multiviewTile(int tile) {
    return 'Tile $tile';
  }

  @override
  String get multiviewNoConnectionTitle => 'No free connection';

  @override
  String multiviewInUseTile(String source, int tile) {
    return 'Subscription “⁨$source⁩” allows one connection, and it is in use in tile $tile. Choose a channel from another source, or upgrade your subscription.';
  }

  @override
  String multiviewInUseWindow(String source) {
    return 'Subscription “⁨$source⁩” allows one connection, and it is in use in a separate window. Choose a channel from another source, or upgrade your subscription.';
  }

  @override
  String multiviewInUseMany(String source, int limit) {
    return 'Subscription “⁨$source⁩” allows $limit connections, and all of them are in use. Choose a channel from another source, or upgrade your subscription.';
  }

  @override
  String multiviewInUseManyAt(String source, int limit, String places) {
    return 'Subscription “⁨$source⁩” allows $limit connections, and all of them are in use in $places. Choose a channel from another source, or upgrade your subscription.';
  }

  @override
  String multiviewPlaceTile(int tile) {
    return 'tile $tile';
  }

  @override
  String multiviewPlaceWindows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count separate windows',
      one: 'a separate window',
    );
    return '$_temp0';
  }

  @override
  String get multiviewPlacesSeparator => ', ';

  @override
  String multiviewPlacesAnd(String first, String last) {
    return '$first and $last';
  }

  @override
  String get multiviewShowAll => 'Show all tiles';

  @override
  String get playerLive => 'LIVE';

  @override
  String get playerBuffering => 'Buffering…';

  @override
  String playerReconnecting(int n, int max) {
    return 'Reconnecting… ($n/$max)';
  }

  @override
  String get playerPlaybackFailed => 'Playback failed';

  @override
  String get playerRetry => 'Retry';

  @override
  String get playerTryOtherFormat => 'Try other format';

  @override
  String get playerCopyReport => 'Copy report';

  @override
  String get playerSubtitlesNeedMpv => 'Subtitles need the mpv player.';

  @override
  String playerTrackN(int n) {
    return 'Track $n';
  }

  @override
  String get statsEngine => 'Engine';

  @override
  String get statsCodec => 'Codec';

  @override
  String get statsResolution => 'Resolution';

  @override
  String get statsFirstFrame => 'Time to first frame';

  @override
  String get statsDroppedFrames => 'Dropped frames';

  @override
  String get settingsGeneral => 'General';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get languageAuto => 'Auto (system)';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsDeviceMode => 'Device mode';

  @override
  String get deviceModeAuto => 'Auto';

  @override
  String get deviceModeTv => 'TV';

  @override
  String get deviceModePhone => 'Phone';

  @override
  String get settingsLiteMode => 'Lite mode';

  @override
  String get settingsLiteModeHint =>
      'Smaller buffers and fewer images for devices with 2 GB of RAM or less.';

  @override
  String get settingsPlayer => 'Player';

  @override
  String get settingsPlayLastChannelOnStart => 'Play last channel on startup';

  @override
  String get settingsLiveEngine => 'Live engine';

  @override
  String get settingsVodEngine => 'VOD engine';

  @override
  String get engineAuto => 'Auto';

  @override
  String get engineExo => 'ExoPlayer';

  @override
  String get engineMpv => 'mpv';

  @override
  String get settingsExoViewType => 'ExoPlayer view';

  @override
  String get viewTypeTexture => 'Texture';

  @override
  String get viewTypePlatform => 'Platform view';

  @override
  String get settingsHardwareDecoding => 'Hardware decoding';

  @override
  String get settingsPreferredAudioLanguage => 'Preferred audio language';

  @override
  String get settingsGuide => 'TV guide';

  @override
  String get settingsEpgUrls => 'Guide URLs';

  @override
  String get settingsEpgOffset => 'EPG offset';

  @override
  String settingsEpgOffsetMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get settingsRefresh => 'Refresh';

  @override
  String get settingsAddSource => 'Add source';

  @override
  String get settingsEditSource => 'Edit source';

  @override
  String get settingsDeleteSource => 'Delete source';

  @override
  String settingsDeleteSourceConfirm(String name) {
    return 'Delete “⁨$name⁩”? Its channels, favorites and watch progress will be removed from this device.';
  }

  @override
  String settingsDeleteSourceConfirmSynced(String name) {
    return 'Delete “⁨$name⁩”? Its channels, favorites, lists and watch progress will be removed from this device and from your other devices that use your account.';
  }

  @override
  String get settingsSetActive => 'Set active';

  @override
  String get settingsActive => 'Active';

  @override
  String settingsAccountExpires(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Account expires $dateString';
  }

  @override
  String get settingsAccountNoExpiry => 'No expiry date';

  @override
  String get settingsExpiresSoon => 'Your subscription expires soon';

  @override
  String settingsExpiresInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Expires in $days days',
      one: 'Expires in 1 day',
      zero: 'Expires today',
    );
    return '$_temp0';
  }

  @override
  String settingsLastUpdated(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Last updated $dateString';
  }

  @override
  String get settingsNoSources => 'No sources yet.';

  @override
  String get settingsHelpLegal => 'Help & legal';

  @override
  String get settingsDiagnostics => 'Diagnostics';

  @override
  String get settingsAbout => 'About';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsLicenses => 'Open-source licences';

  @override
  String get settingsCheckForUpdates => 'Check for updates';

  @override
  String get helpTitle => 'Help & legal';

  @override
  String get helpAsOf => 'As of 2026';

  @override
  String get helpLegalBody =>
      'The app is only a player and contains no channels. You add an M3U link or an Xtream login from a source you have the right to use. Free legal sources: the public iptv-org playlists (links published by the broadcasters themselves; some stop working or are geo-blocked), or your own satellite receiver if it can export M3U. Free official apps: Aloula, Shahid\'s free tier and Thmanyah. Legal paid subscriptions (Shahid VIP, TOD by beIN, stc tv, OSN+) work only in their official apps and don\'t give you an M3U link or Xtream login. Beware of cheap “IPTV subscriptions” sold on WhatsApp and Telegram: they are usually unlicensed, the new Saudi Copyright Law (in force since August 2026) raises the penalties, and they carry a real risk of fraud and malware.';

  @override
  String get helpWarningSignsTitle => 'Signs of an unlicensed seller';

  @override
  String get helpWarningSigns =>
      '• Thousands of premium channels for a small yearly fee\n• Sold through WhatsApp, Telegram or social media ads\n• An Xtream code or M3U link instead of an official app\n• No commercial registration and no VAT invoice';

  @override
  String get helpNotLegalAdvice =>
      'This is general information, not legal advice.';

  @override
  String get diagTitle => 'Diagnostics';

  @override
  String get diagDevice => 'Device';

  @override
  String get diagTvSignals => 'TV signals';

  @override
  String get diagAbis => 'ABIs';

  @override
  String get diagMemory => 'Memory';

  @override
  String diagRamMb(int mb) {
    return '$mb MB RAM';
  }

  @override
  String get diagDecoders => 'Decoders';

  @override
  String get diagSupported => 'Supported';

  @override
  String get diagNotSupported => 'Not supported';

  @override
  String get diagEngineTest => 'Engine test';

  @override
  String get diagRunTest => 'Run test';

  @override
  String diagFirstFrameMs(int ms) {
    return 'First frame in $ms ms';
  }

  @override
  String get diagTestPassed => 'Passed';

  @override
  String get diagTestFailed => 'Failed';

  @override
  String get diagLog => 'Recent log';

  @override
  String get diagCopyReport => 'Copy report';

  @override
  String get diagShowQr => 'Show QR';

  @override
  String get lanScanWithPhone => 'Scan with your phone';

  @override
  String get lanSameNetwork =>
      'Your phone must be on the same Wi-Fi network as this device.';

  @override
  String lanOrOpen(String url) {
    return 'Or open $url';
  }

  @override
  String get lanWaitingForInput => 'Waiting for input…';

  @override
  String get lanReceived => 'Received';

  @override
  String get lanCodeExpired => 'The code has expired. Start again.';

  @override
  String get lanNoNetwork => 'No local network found.';

  @override
  String get favoritesEmpty =>
      'No favorites yet. Choose “Add to favorites” in a channel\'s options.';

  @override
  String searchNoResults(String query) {
    return 'No results for “⁨$query⁩”';
  }

  @override
  String get searchChannels => 'Channels';

  @override
  String get searchMovies => 'Movies';

  @override
  String get searchSeries => 'Series';

  @override
  String get errorExpiredNoDate => 'This subscription has expired.';

  @override
  String get sourcesEditorType => 'Source type';

  @override
  String get sourcesKeepPassword => 'Leave empty to keep the saved password.';

  @override
  String get sourcesReenterUrl =>
      'Saved credentials are hidden. Enter the full link again.';

  @override
  String get sourcesXtreamLinkTitle => 'This is an Xtream Codes link';

  @override
  String get sourcesXtreamLinkBody =>
      'Save it as an Xtream Codes source to get movie and series details, a short guide for each channel and the provider\'s TV guide.';

  @override
  String get sourcesXtreamLinkConvert => 'Use Xtream Codes';

  @override
  String get sourcesXtreamLinkConverted =>
      'Switched to Xtream Codes. Check the details, then press Test & save.';

  @override
  String get sourcesUserAgentDefault => 'Default';

  @override
  String get sourcesReceivedFromPhone => 'Received from your phone.';

  @override
  String get sourcesNoFilePicker =>
      'This device has no file picker. Use Type on your phone to send the playlist file.';

  @override
  String get sourcesImportSaving => 'Saving…';

  @override
  String get sourcesImportCancelled => 'Import cancelled.';

  @override
  String get sourcesNeverImported => 'Not imported yet';

  @override
  String get sourcesDuplicatesTitle => 'Duplicate sources';

  @override
  String get sourcesDuplicatesBody =>
      'The same subscription is saved more than once. Merge the copies to keep one source with all your lists and favorites.';

  @override
  String get sourcesMergeDuplicates => 'Merge duplicates';

  @override
  String get sourcesMergeTitle => 'Merge duplicate sources?';

  @override
  String sourcesMergeKeep(String name) {
    return 'Keep “⁨$name⁩”';
  }

  @override
  String sourcesMergeRemove(String name) {
    return 'Merge in and remove “⁨$name⁩”';
  }

  @override
  String get sourcesMergeExplain =>
      'Lists, favorites, watch progress and hidden categories move to the source that stays.';

  @override
  String get sourcesMergeSyncedNote =>
      'The removed copies are removed from your other devices too.';

  @override
  String get sourcesMerge => 'Merge';

  @override
  String get sourcesMergeDone =>
      'Duplicates merged. Your lists and favorites were kept.';

  @override
  String get sourcesRenew => 'Renew subscription';

  @override
  String get sourcesRenewBody =>
      'Enter the new login details from your provider. Your lists and favorites stay, and channels that come back under a new number are re-linked automatically.';

  @override
  String get sourcesRenewEditLogin => 'Update login details';

  @override
  String get sourcesRenewMoveLists => 'Copy my lists to another source';

  @override
  String sourcesRenewMoveTitle(String name) {
    return 'Copy lists of “⁨$name⁩” to:';
  }

  @override
  String sourcesRenewMoveDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Lists copied. $count channels have no match yet and show as unavailable.',
      one: 'Lists copied. 1 channel has no match yet and shows as unavailable.',
      zero: 'Channel lists copied. Your viewing history stays on the original source.',
    );
    return '$_temp0';
  }

  @override
  String sourcesRelinked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count channels in your lists got a new number and were re-linked.',
      one: '1 channel in your lists got a new number and was re-linked.',
    );
    return '$_temp0';
  }

  @override
  String sourcesUnmatched(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count channels in your lists are not offered right now.',
      one: '1 channel in your lists is not offered right now.',
    );
    return '$_temp0';
  }

  @override
  String get lanNewCode => 'New code';

  @override
  String get liveShowHiddenCategories => 'Show hidden categories';

  @override
  String get liveMoreOptions => 'More options';

  @override
  String get liveRecentEmpty => 'Channels you watch will appear here.';

  @override
  String get liveAddToList => 'Add to list…';

  @override
  String get liveAddToListTitle => 'Add to list';

  @override
  String get liveNewList => 'New list…';

  @override
  String get liveNewListTitle => 'New list';

  @override
  String get liveListName => 'List name';

  @override
  String get liveListNameHint => 'e.g. Sports';

  @override
  String get liveListCreate => 'Create';

  @override
  String get liveListNameEmpty => 'Enter a name for the list.';

  @override
  String get liveListNameTaken => 'You already have a list with this name.';

  @override
  String liveListAdded(String name) {
    return 'Added to “⁨$name⁩”';
  }

  @override
  String liveListRemoved(String name) {
    return 'Removed from “⁨$name⁩”';
  }

  @override
  String get liveListEmpty =>
      'This list is empty. Choose “Add to list…” in a channel\'s options.';

  @override
  String get liveRenameList => 'Rename list';

  @override
  String get liveDeleteList => 'Delete list';

  @override
  String liveDeleteListConfirm(String name) {
    return 'Delete the list “⁨$name⁩”? Only the list is deleted; its channels stay in the source.';
  }

  @override
  String get liveMoveUp => 'Move up';

  @override
  String get liveMoveDown => 'Move down';

  @override
  String liveRemoveFromList(String name) {
    return 'Remove from “⁨$name⁩”';
  }

  @override
  String liveTimeRange(String start, String end) {
    return '⁨$start⁩ – ⁨$end⁩';
  }

  @override
  String liveNoChannelNumber(int number) {
    return 'No channel $number';
  }

  @override
  String get favoritesEmptyMovies => 'No favorite movies yet.';

  @override
  String get favoritesEmptySeries => 'No favorite series yet.';

  @override
  String get player_playNow => 'Play now';

  @override
  String get player_pause => 'Pause';

  @override
  String get player_options => 'Options';

  @override
  String get player_noTracks => 'No tracks available';

  @override
  String get player_itemUnavailable => 'This item can\'t be played.';

  @override
  String player_noChannelNumber(int number) {
    return 'No channel $number';
  }

  @override
  String get player_favoriteAdded => 'Added to favorites';

  @override
  String get player_favoriteRemoved => 'Removed from favorites';

  @override
  String player_episodeLabel(int season, int episode) {
    return 'Season $season · Episode $episode';
  }

  @override
  String get player_statsBuffer => 'Buffer';

  @override
  String get player_statsReconnects => 'Reconnects';

  @override
  String get player_statsVideoOutput => 'Video output';

  @override
  String get player_statsFormat => 'Stream format';

  @override
  String get player_statsAudioCodec => 'Audio codec';

  @override
  String get diagnostics_app => 'App';

  @override
  String get diagnostics_platform => 'Platform';

  @override
  String get diagnostics_model => 'Model';

  @override
  String get diagnostics_chipset => 'Chipset';

  @override
  String get diagnostics_cpuCores => 'CPU cores';

  @override
  String get diagnostics_lowRam => 'Low-RAM device';

  @override
  String get diagnostics_detectedTv => 'Detected as TV';

  @override
  String get diagnostics_touch => 'Touchscreen';

  @override
  String get diagnostics_layout => 'Layout';

  @override
  String get diagnostics_testing => 'Testing…';

  @override
  String get diagnostics_notRun => 'Not run yet';

  @override
  String diagnostics_testStream(int n) {
    return 'Test stream $n';
  }

  @override
  String get diagnostics_testStreamsNote =>
      'Public test streams from Apple and Mux. Each engine plays them one after the other.';

  @override
  String get diagnostics_unknown => 'Unknown';

  @override
  String get diagnostics_qrHint =>
      'Scan this code with your phone to share the summary.';

  @override
  String get diagnostics_subtitleLanguage => 'Preferred subtitle language';

  @override
  String get diagnostics_maxConnections => 'Max connections';

  @override
  String get diagnostics_desktop => 'Desktop';

  @override
  String get diagnostics_runAgain => 'Run again';

  @override
  String get vod_allMovies => 'All movies';

  @override
  String get vod_allSeries => 'All series';

  @override
  String get vod_noMovies => 'No movies here';

  @override
  String get vod_noSeries => 'No series here';

  @override
  String get vod_detailsFailed => 'Couldn\'t load more details.';

  @override
  String vod_cast(String names) {
    return 'Cast: ⁨$names⁩';
  }

  @override
  String vod_director(String name) {
    return 'Director: ⁨$name⁩';
  }

  @override
  String vod_playEpisode(int season, int episode) {
    return 'Play S$season E$episode';
  }

  @override
  String vod_resumeEpisode(int season, int episode) {
    return 'Resume S$season E$episode';
  }

  @override
  String get vod_pageLoadFailed =>
      'Some titles couldn\'t be loaded. Trying again shortly.';

  @override
  String settings_liteAuto(String state) {
    return 'Auto ($state)';
  }

  @override
  String get settings_preferredSubtitleLanguage =>
      'Preferred subtitle language';

  @override
  String get settings_defaultAspect => 'Default aspect ratio';

  @override
  String get settings_langArabic => 'Arabic';

  @override
  String get settings_langEnglish => 'English';

  @override
  String get settings_langFrench => 'French';

  @override
  String get settings_langTurkish => 'Turkish';

  @override
  String settings_guideFor(String name) {
    return 'For ⁨$name⁩';
  }

  @override
  String get settings_epgNoUrls =>
      'No guide URLs yet. Sync the source or add one.';

  @override
  String get settings_addEpgUrl => 'Add guide URL';

  @override
  String get settings_epgUrlHint => 'http://example.com/guide.xml.gz';

  @override
  String get settings_epgUrlExists => 'This guide URL is already in the list.';

  @override
  String get settings_deleteEpgUrl => 'Delete guide URL';

  @override
  String get settings_deleteEpgUrlBody =>
      'Its programmes will be removed from this device.';

  @override
  String get settings_epgOriginXtream => 'From the provider';

  @override
  String get settings_epgOriginPlaylist => 'From the playlist';

  @override
  String get settings_epgOriginManual => 'Added by you';

  @override
  String get settings_epgStatusNever => 'Not loaded yet';

  @override
  String get settings_epgStatusOk => 'Loaded';

  @override
  String get settings_epgStatusNotModified => 'Up to date';

  @override
  String get settings_epgStatusFailed => 'Failed';

  @override
  String get settings_epgStatusCancelled => 'Cancelled';

  @override
  String settings_programmeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programmes',
      one: '1 programme',
      zero: 'No programmes',
    );
    return '$_temp0';
  }

  @override
  String settings_epgLastImport(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName)
        .add_Hm();
    final String dateString = dateDateFormat.format(date);

    return 'Imported $dateString';
  }

  @override
  String get settings_epgOffsetHint =>
      'Moves this source\'s guide times. Use it when programmes show at the wrong time.';

  @override
  String get settings_epgOffsetNone => 'No offset';

  @override
  String get settings_epgOffsetEarlier => '30 minutes earlier';

  @override
  String get settings_epgOffsetLater => '30 minutes later';

  @override
  String get settings_epgRefreshNow => 'Download the guide again now';

  @override
  String get settings_epgRefreshInterval => 'Guide refresh interval';

  @override
  String settings_everyHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'Every $hours hours',
      one: 'Every hour',
    );
    return '$_temp0';
  }

  @override
  String get settings_saveFailed => 'Couldn\'t save the change.';

  @override
  String get help_playerOnlyTitle => 'The app is a player only';

  @override
  String get help_playerOnlyBody =>
      'IPTV Player contains no channels, playlists or provider links. It plays only the M3U links and Xtream logins you add yourself, from sources you have the right to use.';

  @override
  String get help_freeSourcesTitle => 'Free legal sources';

  @override
  String get help_freeSourcesBody =>
      'The iptv-org project lists public links that broadcasters such as Al Arabiya, Al Jazeera, Sky News Arabia, France 24, DW and BBC Arabic publish themselves. Some links stop working or are geo-blocked, and a public link is not always cleared for use in other apps, so prefer channels hosted on the broadcasters\' own sites. The app never adds these lists for you: type a link when you add a source.';

  @override
  String get help_iptvOrgSaudi => 'Saudi channels';

  @override
  String get help_iptvOrgArabic => 'Arabic-language channels';

  @override
  String get help_addAsSource => 'Add as source';

  @override
  String get help_receiverBody =>
      'Your own satellite receiver (for example Enigma2 with OpenWebif, Tvheadend or a SAT>IP tuner) can export M3U and XMLTV for the free-to-air channels you already receive. It is the cleanest legal way to get a playlist with a guide.';

  @override
  String get help_officialAppsTitle => 'Official apps';

  @override
  String get help_officialAppsBody =>
      'Free: Aloula (the Saudi channels), Shahid\'s free tier, Thmanyah and Samsung TV Plus. Paid: Shahid VIP, TOD by beIN, stc tv and OSN+. These services work only in their own apps and don\'t give M3U links or Xtream logins, so they can\'t be added here. No licensed Saudi service sells premium channels as M3U or Xtream.';

  @override
  String get help_warningSignsMore =>
      '• Free 24-hour trials\n• Payment by transfer to a person, gift cards or crypto\n• Asks you to install the seller\'s own app or a modified copy of a known app, or to use a VPN, to get the channels';

  @override
  String get help_legitServices =>
      'Legitimate services are known broadcasters or telecom companies, with official store apps, VAT invoices and official payment methods.';

  @override
  String get help_updatesTitle => 'How to install updates';

  @override
  String get help_updatesBody =>
      'This app is free and is published only on its project\'s releases page; it is never sold, so don\'t get it from a seller. Download the latest version from there and install it over the current one; your sources, favorites and watch progress stay. On Android TV or Fire TV, type this link into the Downloader app. On Windows, close the app and extract the new zip into the same folder.';

  @override
  String get help_downloadLink => 'Download link';

  @override
  String get guideRefreshFailed => 'Couldn\'t update the guide';

  @override
  String guideMinutesLeft(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes min left',
      one: '1 min left',
      zero: 'Ending now',
    );
    return '$_temp0';
  }

  @override
  String get accountTitle => 'Account & sync';

  @override
  String get accountIntro =>
      'Use the same account on your phone, TV and Windows. Subscriptions and their login details, lists, channel order, favorites, viewing progress and language settings sync automatically. Your existing data is merged when you sign in.';

  @override
  String get accountEmail => 'Email';

  @override
  String get accountPassword => 'Password';

  @override
  String get accountConfirmPassword => 'Confirm password';

  @override
  String get accountSignIn => 'Sign in';

  @override
  String get accountCreate => 'Create account';

  @override
  String get accountNeedAccount => 'New here? Create an account';

  @override
  String get accountHaveAccount => 'Already have an account? Sign in';

  @override
  String get accountReset => 'Reset password';

  @override
  String get accountResetSent =>
      'If an account exists for this email, you will receive a password reset link.';

  @override
  String get accountSyncNow => 'Sync now';

  @override
  String get accountSyncing => 'Syncing…';

  @override
  String get accountSynced => 'Your account is up to date';

  @override
  String get accountWaiting => 'Ready to sync';

  @override
  String get accountStopped => 'Sync stopped';

  @override
  String get accountSignOut => 'Sign out';

  @override
  String get accountLocalData =>
      'Signing out pauses sync. Downloaded data stays on this device and remains linked to this account. Device performance settings stay independent.';

  @override
  String get accountInvalidForm =>
      'Enter a valid email and a password of at least 8 characters. Password confirmation must match.';

  @override
  String get accountAuthFailed =>
      'Unable to sign in. Check your email and password and try again.';

  @override
  String get accountExists =>
      'This email already has an account. Sign in instead.';

  @override
  String get accountOtherOwner =>
      'This device\'s data belongs to another account. Sign in with that account to keep syncing it, or switch this device to the account you entered.';

  @override
  String get accountSyncFailed =>
      'Sync could not finish. Your changes are saved on this device; retry when connected.';

  @override
  String get accountStorageFailed =>
      'Secure sign-in storage is unavailable. Your existing data is safe. Try signing in again.';

  @override
  String get accountFileError =>
      'A playlist file is missing or exceeds 32 MB. Restore it or use a playlist URL, then retry sync.';

  @override
  String get accountNotConfigured =>
      'Account sync has not been configured for this build.';

  @override
  String get accountInvalidSignIn => 'Enter a valid email and your password.';

  @override
  String get accountInvalidEmail => 'Enter a valid email address.';

  @override
  String get accountTooManyAttempts =>
      'Too many attempts. Wait a few minutes or reset your password.';

  @override
  String get accountServiceUnavailable =>
      'Cannot reach the account service. Check your connection and try again.';

  @override
  String get accountSessionExpired =>
      'Your sign-in has expired. Sign in again to resume sync; your data on this device is safe.';

  @override
  String get accountSignInAgain => 'Sign in again';

  @override
  String accountOtherOwnerNamed(String owner) {
    return 'This device\'s data belongs to ⁨$owner⁩. Sign in with that account to keep syncing it, or switch this device to the account you entered.';
  }

  @override
  String get accountSwitch => 'Switch this device to this account';

  @override
  String get accountSwitchTitle => 'Switch this device to another account?';

  @override
  String accountSwitchBody(String owner) {
    return 'This device stops syncing with ⁨$owner⁩. Its subscriptions and their login details, lists, favorites and viewing progress stay on this device and are merged into the account you sign in with, replacing that account\'s copies of the same items. ⁨$owner⁩ keeps its own copy, which this device no longer changes.';
  }

  @override
  String get accountSwitchBodyUnnamed =>
      'This device stops syncing with the account it was linked to. Its subscriptions and their login details, lists, favorites and viewing progress stay on this device and are merged into the account you sign in with, replacing that account\'s copies of the same items. The previous account keeps its own copy, which this device no longer changes.';

  @override
  String get accountSwitchConfirm => 'Switch';

  @override
  String get accountSyncStopped => 'Sync stopped. Open to see why.';

  @override
  String get accountSyncDenied =>
      'Sync stopped: the account service refused access to your data. Your changes stay on this device. Press Sync now once the account\'s setup is fixed.';

  @override
  String get accountSyncBlocked =>
      'Sync stopped: a change on this device or in the account could not be saved. Your changes stay on this device. Press Sync now to try again; if it keeps failing, update the app on all your devices.';

  @override
  String get guideWatchChannel => 'Watch channel';

  @override
  String get guideFilterLists => 'My lists';

  @override
  String settingsExoViewAuto(String view) {
    return 'Auto ($view)';
  }

  @override
  String get playerVideoOutput => 'Video output';

  @override
  String playerVideoOutputSwitched(String view) {
    return 'Video output: $view';
  }

  @override
  String get playerVideoOutputKeepTitle => 'Keep this video output?';

  @override
  String playerVideoOutputKeepBody(String view, int seconds) {
    return 'Switched to $view. Reverting in $seconds s if colors or picture look worse.';
  }

  @override
  String get playerVideoOutputKeep => 'Keep';

  @override
  String get playerVideoOutputRevert => 'Revert';

  @override
  String get player_statsHdrDisplay => 'HDR display';

  @override
  String get playerSleepTimer => 'Sleep timer';

  @override
  String get playerSleepOff => 'Off';

  @override
  String playerSleepMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get playerSleepEndOfProgramme => 'End of current programme';

  @override
  String playerSleepSet(int minutes) {
    return 'Sleep timer set for $minutes min';
  }

  @override
  String get playerSleepSetProgramme =>
      'Playback will stop at the end of this programme';

  @override
  String get playerSleepCancelled => 'Sleep timer off';

  @override
  String get playerSleepStillWatchingTitle => 'Still watching?';

  @override
  String playerSleepStillWatchingBody(int seconds) {
    return 'Playback will stop in $seconds s.';
  }

  @override
  String get playerSleepKeepWatching => 'Keep watching';

  @override
  String get playerSleepStopNow => 'Stop now';

  @override
  String get playerSpeed => 'Speed';

  @override
  String get playerSpeedNormal => 'Normal (1x)';

  @override
  String get multiviewSaveLayout => 'Save layout';

  @override
  String get multiviewOpenLayout => 'Saved layouts';

  @override
  String get multiviewSaveLayoutTitle => 'Save multiview layout';

  @override
  String get multiviewLayoutNameHint => 'Layout name';

  @override
  String get multiviewLayoutSaved => 'Layout saved';

  @override
  String get multiviewLayoutDeleted => 'Layout deleted';

  @override
  String get multiviewNoSavedLayouts => 'No saved layouts yet.';

  @override
  String multiviewLayoutChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count channels',
      one: '1 channel',
    );
    return '$_temp0';
  }

  @override
  String multiviewLayoutMissingChannels(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count channels are no longer available',
      one: '1 channel is no longer available',
    );
    return '$_temp0';
  }

  @override
  String get multiviewDeleteLayout => 'Delete layout';

  @override
  String get multiviewLayoutEmpty => 'Add at least one channel before saving.';

  @override
  String get updateCheckTitle => 'Check for updates';

  @override
  String get updateDialogTitle => 'App update';

  @override
  String get updateChecking => 'Checking for updates…';

  @override
  String get updateUpToDate => 'You are using the latest official version.';

  @override
  String updateAvailableBadge(String version) {
    return 'Update available: ⁨$version⁩';
  }

  @override
  String updateCurrentVersion(String version) {
    return 'Current version: ⁨$version⁩';
  }

  @override
  String updateLatestVersion(String version) {
    return 'Latest version: ⁨$version⁩';
  }

  @override
  String get updateReleaseNotes => 'What\'s new';

  @override
  String get updateNoReleaseNotes => 'No release notes provided.';

  @override
  String updatePackageInfo(String file, String size) {
    return 'Package: ⁨$file⁩ (⁨$size⁩)';
  }

  @override
  String get updateDownloadAction => 'Download update';

  @override
  String get updateDownloading => 'Downloading update…';

  @override
  String updateDownloadProgress(String received, String total) {
    return '⁨$received⁩ / ⁨$total⁩';
  }

  @override
  String get updateDownloadCancelled => 'Download cancelled.';

  @override
  String get updateVerifying => 'Verifying SHA-256 checksum…';

  @override
  String get updateReadyTitle => 'Update verified and ready to install';

  @override
  String get updateReadyBody =>
      'The official package checksum matched. Confirm below to open the Android installer. Your sources, lists, favorites and watch progress stay untouched.';

  @override
  String get updateInstallAction => 'Install update';

  @override
  String get updatePermissionTitle => 'Allow installing updates';

  @override
  String get updatePermissionBody =>
      'Android requires permission to install updates from this app. Open Settings, allow installs from this source, then return here to confirm installation.';

  @override
  String get updatePermissionSettingsAction => 'Open settings';

  @override
  String get updatePermissionSettingsUnavailable =>
      'Couldn\'t open the permission screen automatically. Enable “Install unknown apps” for this app in your device Settings, then press Install update.';

  @override
  String get updatePermissionGrantedNote =>
      'Permission granted. Press Install update to open the Android installer.';

  @override
  String get updateLaunchingInstaller => 'Opening Android installer…';

  @override
  String get updateInstallerOpenedBody =>
      'The Android installer has been opened. Confirm the system prompt to complete the update.';

  @override
  String get updateOpenInstallerAgain => 'Open installer again';

  @override
  String get updateWindowsNotice =>
      'Installing here isn\'t possible because the app\'s folder can\'t be changed (for example under Program Files). Download the latest zip from the official GitHub Releases page, close the app, and extract it into the same folder.';

  @override
  String get updateOfficialReleasesLabel => 'Official GitHub Releases';

  @override
  String get updateCheckAgain => 'Check again';

  @override
  String get updateErrorNetwork =>
      'Couldn\'t reach GitHub Releases. Check your connection and try again.';

  @override
  String get updateErrorRateLimited =>
      'GitHub temporarily rate-limited update checks. Try again in a few minutes.';

  @override
  String get updateErrorInvalidRelease =>
      'The release information from GitHub could not be verified.';

  @override
  String get updateErrorUntrustedUrl =>
      'Blocked an untrusted download link or redirect.';

  @override
  String get updateErrorNoCompatibleAsset =>
      'No compatible official APK was found for this device in the latest release.';

  @override
  String get updateErrorChecksumMissing =>
      'The release is missing a SHA-256 checksum for this package, so the update was blocked.';

  @override
  String get updateErrorChecksumMalformed =>
      'The release checksum file is malformed, so the update was blocked.';

  @override
  String get updateErrorChecksumMismatch =>
      'The downloaded file failed SHA-256 verification and was deleted.';

  @override
  String get updateErrorSizeLimit =>
      'The update file size exceeded safety limits and was rejected.';

  @override
  String get updateErrorStorage =>
      'Couldn\'t write the update file to temporary storage. Check free space and try again.';

  @override
  String get updateErrorUnsupported =>
      'In-app installation is not supported on this platform.';

  @override
  String get updateErrorPackageMismatch =>
      'The downloaded APK does not match this app\'s package ID and was rejected.';

  @override
  String get updateErrorDowngrade =>
      'The downloaded APK has an older build number than the installed app.';

  @override
  String get updateErrorInstallFailed =>
      'Couldn\'t open the Android package installer on this device.';

  @override
  String get multiviewPinAudio => 'Pin audio to this tile';

  @override
  String get multiviewPinRelease => 'Unpin audio';

  @override
  String multiviewPinSet(int tile) {
    return 'Audio pinned to tile $tile';
  }

  @override
  String get multiviewPinCleared => 'Audio follows the selected tile';

  @override
  String get multiviewPinEnded =>
      'The pinned tile stopped. Audio follows the selected tile.';

  @override
  String get multiviewPinBeside => 'Open beside current';

  @override
  String get multiviewPinBesideNote =>
      '“Open beside current” keeps the channel you are watching, with its sound, and shows this one next to it.';

  @override
  String multiviewPinBesideNoteChannel(String channel) {
    return '“Open beside current” keeps ⁨$channel⁩ playing with its sound and shows this channel next to it.';
  }

  @override
  String get matchesTitle => 'My matches';

  @override
  String get matchesEditKeywords => 'Teams & competitions';

  @override
  String matchesEditKeywordsCount(int count) {
    return 'Teams & competitions ($count)';
  }

  @override
  String get matchesKeywordHint => 'Team or competition name';

  @override
  String get matchesKeywordExample =>
      'For example: Al Hilal, الاتحاد, Champions League';

  @override
  String matchesKeywordRemove(String keyword) {
    return 'Remove ⁨$keyword⁩';
  }

  @override
  String get matchesKeywordInvalid => 'Enter a name of 2 to 60 characters.';

  @override
  String get matchesKeywordDuplicate => 'That name is already in your list.';

  @override
  String matchesKeywordFull(int count) {
    return 'You can save up to $count names. Remove one first.';
  }

  @override
  String get matchesKeywordsEmpty => 'No teams or competitions saved yet.';

  @override
  String get matchesLocalNote =>
      'Saved on this device only (not synced to your account). Matches are found in the TV guide already downloaded for all your sources. Names are matched as they are written in the guide, so add both the Arabic and the English spelling if your guides use both.';

  @override
  String get matchesEmptyKeywords =>
      'Add your favorite teams or competitions to see their matches from the TV guide of all your sources.';

  @override
  String get matchesNoGuide =>
      'No TV guide has been downloaded yet. Refresh the guide, or add a guide URL in Settings.';

  @override
  String get matchesEmptyResults =>
      'No matches found for your teams and competitions in this period.';

  @override
  String get matchesRangeWeek => '7 days';

  @override
  String matchesChannelsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count channels',
      one: '1 channel',
    );
    return '$_temp0';
  }

  @override
  String get matchesChooseChannel => 'Choose a channel';

  @override
  String get matchesReminderNote =>
      'Reminders alert only while the app is open.';

  @override
  String get matchesTruncated =>
      'Only the soonest matches are shown. Use more specific names to narrow the list.';

  @override
  String get matchesReload => 'Update list';

  @override
  String get matchesSearchFailed => 'The TV guide could not be read.';

  @override
  String get fixturesTitle => 'Matches';

  @override
  String get fixturesTopCompetitions => 'Top competitions';

  @override
  String get fixturesAllCompetitions => 'All competitions';

  @override
  String get fixturesRefresh => 'Refresh';

  @override
  String fixturesUpdated(String time) {
    return 'Updated $time';
  }

  @override
  String get fixturesLoading => 'Loading the week\'s matches…';

  @override
  String get fixturesFailed =>
      'Couldn\'t update the schedule. Showing the last saved one.';

  @override
  String get fixturesFailedEmpty =>
      'Couldn\'t download the match schedule. Check your internet connection.';

  @override
  String get fixturesEmptyDay => 'No matches on this day.';

  @override
  String get fixturesEmptyDayTop =>
      'No matches in the top competitions on this day.';

  @override
  String get fixturesLive => 'LIVE';

  @override
  String get fixturesFinished => 'FT';

  @override
  String get fixturesOff => 'Postponed';

  @override
  String get fixturesOtherCompetitions => 'Other competitions';

  @override
  String get fixturesFavoriteSection => 'Your teams';

  @override
  String get fixturesSourceNote =>
      'Schedule from ESPN, refreshed automatically every day and during live matches. Times are in this device\'s time zone. Channels are found in your sources\' TV guide and channel names.';

  @override
  String get fixturesChannelsSearching => 'Finding channels…';

  @override
  String get fixturesChannelsConfirmed =>
      'Showing this match (TV guide or channel name)';

  @override
  String get fixturesChannelsLikely => 'May show it (one team in the TV guide)';

  @override
  String get fixturesChannelsInternational =>
      'Carries the competition in other countries (not confirmed)';

  @override
  String get fixturesChannelsBroadcaster =>
      'Usual broadcaster in the region (not confirmed until the TV guide lists the match)';

  @override
  String get fixturesChannelsNone =>
      'No channel for this match was found in your sources. Your TV guide may not name the teams.';

  @override
  String get fixturesChannelsFailed => 'Couldn\'t search for channels.';

  @override
  String get castTitle => 'Cast to TV';

  @override
  String get castSearching => 'Looking for TVs on this Wi-Fi…';

  @override
  String get castNoDevices =>
      'No TV found. Make sure the TV is on and connected to the same Wi-Fi as this device.';

  @override
  String get castSearchAgain => 'Search again';

  @override
  String get castKindChromecast => 'Chromecast / Google TV';

  @override
  String get castKindDlna => 'Smart TV (DLNA)';

  @override
  String castNowOn(String name) {
    return 'Now casting to $name';
  }

  @override
  String get castNothing => 'Wait for the stream to start, then cast it.';

  @override
  String castConnecting(String name) {
    return 'Connecting to $name…';
  }

  @override
  String get castLoading => 'Loading on the TV…';

  @override
  String castPlayingOn(String name) {
    return 'Playing on $name';
  }

  @override
  String get castPaused => 'Paused';

  @override
  String get castIdle => 'The TV stopped playing';

  @override
  String get castFailed => 'The TV couldn\'t play this stream.';

  @override
  String get castFailedHint =>
      'Some TVs can\'t play some IPTV streams, and the TV must reach your provider directly. Try again, try another TV, or play it here.';

  @override
  String get castRetry => 'Try again';

  @override
  String get castPause => 'Pause';

  @override
  String get castResume => 'Play';

  @override
  String get castVolumeDown => 'Volume down';

  @override
  String get castVolumeUp => 'Volume up';

  @override
  String get castStop => 'Stop casting';

  @override
  String get castPlayHere => 'Play on this device';

  @override
  String get castLeaveNote =>
      'You can leave this page: the TV keeps playing. Your phone becomes the remote.';

  @override
  String get castEnded => 'Nothing is casting.';

  @override
  String get updateReadyBodyWindows =>
      'The official package checksum matched. Press Install and restart: the app closes, updates itself and opens again in a few seconds. Your sources, lists, favorites and watch progress stay untouched.';

  @override
  String get updateDownloadInstallAction => 'Download and install';

  @override
  String get updateInstallRestartAction => 'Install and restart';

  @override
  String get updateOpenDownloadPage => 'Open download page';

  @override
  String get updateWindowsRestartNote =>
      'The app downloads the update, checks it, then closes and reopens on the new version.';
}
