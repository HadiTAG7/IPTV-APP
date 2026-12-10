import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @companionTitle.
  ///
  /// In en, this message translates to:
  /// **'Phone remote'**
  String get companionTitle;

  /// No description provided for @companionNetworkNotice.
  ///
  /// In en, this message translates to:
  /// **'Control this app from a phone on the same Wi-Fi. Pairing stays active while you browse or watch. Use a trusted network: local HTTP is not encrypted. Backgrounding or closing the app revokes access.'**
  String get companionNetworkNotice;

  /// No description provided for @companionScan.
  ///
  /// In en, this message translates to:
  /// **'Scan this QR code with your phone camera to browse lists, search, tune and control playback.'**
  String get companionScan;

  /// No description provided for @companionExpires.
  ///
  /// In en, this message translates to:
  /// **'This pairing expires after two hours. Stop and enable again for a new code.'**
  String get companionExpires;

  /// No description provided for @companionCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy pairing link'**
  String get companionCopy;

  /// No description provided for @companionDisable.
  ///
  /// In en, this message translates to:
  /// **'Stop phone access'**
  String get companionDisable;

  /// No description provided for @companionEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable phone remote'**
  String get companionEnable;

  /// No description provided for @companionDevices.
  ///
  /// In en, this message translates to:
  /// **'Playback receivers'**
  String get companionDevices;

  /// No description provided for @companionHandoffNotice.
  ///
  /// In en, this message translates to:
  /// **'LAN only: both apps must stay open on the same network, signed in to the same account with the subscription synced. Internet is needed to verify the account. The receiver must accept; playback then stops here before starting there. Live TV, movies and episodes are supported; catch-up is not.'**
  String get companionHandoffNotice;

  /// No description provided for @companionAddDevice.
  ///
  /// In en, this message translates to:
  /// **'Add receiver'**
  String get companionAddDevice;

  /// No description provided for @companionNoDevices.
  ///
  /// In en, this message translates to:
  /// **'No receiver added for this session.'**
  String get companionNoDevices;

  /// No description provided for @companionRemoveDevice.
  ///
  /// In en, this message translates to:
  /// **'Remove receiver'**
  String get companionRemoveDevice;

  /// No description provided for @companionPairInstructions.
  ///
  /// In en, this message translates to:
  /// **'On the receiving device, open Phone remote and enable it. Copy its full pairing link and paste it here. No camera scanning inside this app is required. Links are kept only for this app session.'**
  String get companionPairInstructions;

  /// No description provided for @companionPairLink.
  ///
  /// In en, this message translates to:
  /// **'Receiver pairing link'**
  String get companionPairLink;

  /// No description provided for @companionSend.
  ///
  /// In en, this message translates to:
  /// **'Send playback to device'**
  String get companionSend;

  /// No description provided for @companionWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the other device to accept and start…'**
  String get companionWaiting;

  /// No description provided for @companionSent.
  ///
  /// In en, this message translates to:
  /// **'Playback request sent. Check the receiving device.'**
  String get companionSent;

  /// No description provided for @companionAcceptTitle.
  ///
  /// In en, this message translates to:
  /// **'Receive playback?'**
  String get companionAcceptTitle;

  /// No description provided for @companionAcceptMessage.
  ///
  /// In en, this message translates to:
  /// **'A device verified on your account wants to play this item here. Your current playback will be replaced. This request expires shortly.'**
  String get companionAcceptMessage;

  /// No description provided for @companionAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept playback'**
  String get companionAccept;

  /// No description provided for @companionAccountRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to the same account on both devices and sync the subscription before sending.'**
  String get companionAccountRequired;

  /// No description provided for @companionDeclined.
  ///
  /// In en, this message translates to:
  /// **'The receiver declined or did not accept in time. Playback here was kept running.'**
  String get companionDeclined;

  /// No description provided for @companionMissingItem.
  ///
  /// In en, this message translates to:
  /// **'This item is unavailable on the receiver. Sync its catalog and retry. Catch-up handoff is not supported.'**
  String get companionMissingItem;

  /// No description provided for @companionConnections.
  ///
  /// In en, this message translates to:
  /// **'The receiver has no free subscription connection. Close another stream there and retry.'**
  String get companionConnections;

  /// No description provided for @companionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the request. Check the network, account and pairing link. If playback here has stopped, check the receiver before manually starting again to avoid using two connections.'**
  String get companionFailed;

  /// No description provided for @alternativesTitle.
  ///
  /// In en, this message translates to:
  /// **'Channel alternatives'**
  String get alternativesTitle;

  /// No description provided for @alternativesHelp.
  ///
  /// In en, this message translates to:
  /// **'Suggested matching feeds from your subscriptions. Programmes, language and delay may differ.'**
  String get alternativesHelp;

  /// No description provided for @alternativesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching alternatives in the downloaded channel catalogues.'**
  String get alternativesEmpty;

  /// No description provided for @pictureTitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust this channel\'s picture'**
  String get pictureTitle;

  /// No description provided for @pictureHelp.
  ///
  /// In en, this message translates to:
  /// **'If colours look washed out or too bright, try the other video output. Keep it only if the picture improves; it reverts after 15 seconds. Saved on this device only.'**
  String get pictureHelp;

  /// No description provided for @pictureTryChannel.
  ///
  /// In en, this message translates to:
  /// **'Try other output for this channel'**
  String get pictureTryChannel;

  /// No description provided for @pictureTryDevice.
  ///
  /// In en, this message translates to:
  /// **'Try other output for this device'**
  String get pictureTryDevice;

  /// No description provided for @pictureResetChannel.
  ///
  /// In en, this message translates to:
  /// **'Use device default for this channel'**
  String get pictureResetChannel;

  /// App name shown in the launcher, title bar and About.
  ///
  /// In en, this message translates to:
  /// **'IPTV Player'**
  String get appTitle;

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get commonAdd;

  /// No description provided for @commonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get commonNext;

  /// No description provided for @commonDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// No description provided for @commonYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get commonYes;

  /// No description provided for @commonNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get commonNo;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get commonLoading;

  /// No description provided for @commonEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get commonEmpty;

  /// No description provided for @commonErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get commonErrorGeneric;

  /// No description provided for @commonUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get commonUnavailable;

  /// No description provided for @commonCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get commonCopied;

  /// No description provided for @commonOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get commonOn;

  /// No description provided for @commonOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get commonOff;

  /// No description provided for @commonSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search channels, movies and series'**
  String get commonSearchHint;

  /// No description provided for @commonPressBackAgainToExit.
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit'**
  String get commonPressBackAgainToExit;

  /// No description provided for @onboardingWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get onboardingWelcomeTitle;

  /// No description provided for @onboardingWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Watch your own IPTV sources on your TV, phone and PC.'**
  String get onboardingWelcomeBody;

  /// No description provided for @onboardingChooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose language'**
  String get onboardingChooseLanguage;

  /// No description provided for @onboardingDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'The app is a player only and provides no content.'**
  String get onboardingDisclaimer;

  /// No description provided for @onboardingLearnMore.
  ///
  /// In en, this message translates to:
  /// **'Learn more'**
  String get onboardingLearnMore;

  /// No description provided for @onboardingGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get onboardingGetStarted;

  /// No description provided for @onboardingAddSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a source'**
  String get onboardingAddSourceTitle;

  /// No description provided for @onboardingAddSourceBody.
  ///
  /// In en, this message translates to:
  /// **'Add an M3U link, an M3U file or an Xtream Codes login from a provider you have the right to use.'**
  String get onboardingAddSourceBody;

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get onboardingSkip;

  /// No description provided for @sourceTypeM3uUrl.
  ///
  /// In en, this message translates to:
  /// **'M3U link'**
  String get sourceTypeM3uUrl;

  /// No description provided for @sourceTypeM3uUrlHint.
  ///
  /// In en, this message translates to:
  /// **'A playlist URL, usually ending in .m3u or .m3u8'**
  String get sourceTypeM3uUrlHint;

  /// No description provided for @sourceTypeM3uFile.
  ///
  /// In en, this message translates to:
  /// **'M3U file'**
  String get sourceTypeM3uFile;

  /// No description provided for @sourceTypeM3uFileHint.
  ///
  /// In en, this message translates to:
  /// **'A playlist file saved on this device'**
  String get sourceTypeM3uFileHint;

  /// No description provided for @sourceTypeXtream.
  ///
  /// In en, this message translates to:
  /// **'Xtream Codes'**
  String get sourceTypeXtream;

  /// No description provided for @sourceTypeXtreamHint.
  ///
  /// In en, this message translates to:
  /// **'Server address, username and password'**
  String get sourceTypeXtreamHint;

  /// No description provided for @fieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get fieldName;

  /// No description provided for @fieldNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Home'**
  String get fieldNameHint;

  /// No description provided for @fieldServer.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get fieldServer;

  /// No description provided for @fieldServerHint.
  ///
  /// In en, this message translates to:
  /// **'http://example.com:8080'**
  String get fieldServerHint;

  /// No description provided for @fieldUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get fieldUsername;

  /// No description provided for @fieldPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get fieldPassword;

  /// No description provided for @fieldShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get fieldShowPassword;

  /// No description provided for @fieldHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get fieldHidePassword;

  /// No description provided for @fieldPlaylistUrl.
  ///
  /// In en, this message translates to:
  /// **'Playlist URL'**
  String get fieldPlaylistUrl;

  /// No description provided for @fieldPlaylistUrlHint.
  ///
  /// In en, this message translates to:
  /// **'http://example.com/playlist.m3u'**
  String get fieldPlaylistUrlHint;

  /// No description provided for @fieldFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get fieldFile;

  /// No description provided for @fieldChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get fieldChooseFile;

  /// No description provided for @fieldNoFileChosen.
  ///
  /// In en, this message translates to:
  /// **'No file chosen'**
  String get fieldNoFileChosen;

  /// No description provided for @fieldUserAgent.
  ///
  /// In en, this message translates to:
  /// **'User agent'**
  String get fieldUserAgent;

  /// No description provided for @fieldUserAgentCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get fieldUserAgentCustom;

  /// No description provided for @fieldReferer.
  ///
  /// In en, this message translates to:
  /// **'Referer'**
  String get fieldReferer;

  /// No description provided for @fieldEpgUrl.
  ///
  /// In en, this message translates to:
  /// **'EPG URL'**
  String get fieldEpgUrl;

  /// No description provided for @fieldEpgUrlHint.
  ///
  /// In en, this message translates to:
  /// **'XMLTV guide link (optional)'**
  String get fieldEpgUrlHint;

  /// No description provided for @fieldLiveFormat.
  ///
  /// In en, this message translates to:
  /// **'Live format'**
  String get fieldLiveFormat;

  /// No description provided for @liveFormatTs.
  ///
  /// In en, this message translates to:
  /// **'MPEG-TS (.ts)'**
  String get liveFormatTs;

  /// No description provided for @liveFormatHls.
  ///
  /// In en, this message translates to:
  /// **'HLS (.m3u8)'**
  String get liveFormatHls;

  /// No description provided for @fieldAdvancedOptions.
  ///
  /// In en, this message translates to:
  /// **'Advanced options'**
  String get fieldAdvancedOptions;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get fieldRequired;

  /// No description provided for @fieldOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get fieldOptional;

  /// No description provided for @typeOnYourPhone.
  ///
  /// In en, this message translates to:
  /// **'Type on your phone'**
  String get typeOnYourPhone;

  /// No description provided for @testAndSave.
  ///
  /// In en, this message translates to:
  /// **'Test & save'**
  String get testAndSave;

  /// No description provided for @validating.
  ///
  /// In en, this message translates to:
  /// **'Validating…'**
  String get validating;

  /// No description provided for @errorInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Invalid URL. It must start with http:// or https://.'**
  String get errorInvalidUrl;

  /// No description provided for @errorUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server. Check the address and your internet connection.'**
  String get errorUnreachable;

  /// No description provided for @errorTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server took too long to respond. Try again later.'**
  String get errorTimeout;

  /// No description provided for @errorAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Wrong username or password.'**
  String get errorAuthFailed;

  /// Account expiry error with the expiry date.
  ///
  /// In en, this message translates to:
  /// **'This subscription expired on {date}.'**
  String errorExpired(DateTime date);

  /// No description provided for @errorBanned.
  ///
  /// In en, this message translates to:
  /// **'This account has been banned by the provider.'**
  String get errorBanned;

  /// No description provided for @errorDisabled.
  ///
  /// In en, this message translates to:
  /// **'This account is disabled.'**
  String get errorDisabled;

  /// No description provided for @errorNotM3u.
  ///
  /// In en, this message translates to:
  /// **'This doesn\'t look like an M3U playlist.'**
  String get errorNotM3u;

  /// No description provided for @errorFileRead.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the file.'**
  String get errorFileRead;

  /// No description provided for @errorCatalogIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Some lists came back empty, so the previous ones were kept. Try again later.'**
  String get errorCatalogIncomplete;

  /// No description provided for @errorHttpStatus.
  ///
  /// In en, this message translates to:
  /// **'The server returned error {code}.'**
  String errorHttpStatus(int code);

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Importing your source'**
  String get importTitle;

  /// Number of live channels imported so far.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No live channels} =1{1 live channel} other{{count} live channels}}'**
  String importLiveCount(int count);

  /// No description provided for @importMoviesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No movies} =1{1 movie} other{{count} movies}}'**
  String importMoviesCount(int count);

  /// No description provided for @importSeriesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No series} =1{1 series} other{{count} series}}'**
  String importSeriesCount(int count);

  /// No description provided for @importGuide.
  ///
  /// In en, this message translates to:
  /// **'Loading the TV guide…'**
  String get importGuide;

  /// No description provided for @importCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel import'**
  String get importCancel;

  /// No description provided for @importDone.
  ///
  /// In en, this message translates to:
  /// **'Import complete'**
  String get importDone;

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed'**
  String get importFailed;

  /// No description provided for @navLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get navLive;

  /// No description provided for @navGuide.
  ///
  /// In en, this message translates to:
  /// **'Guide'**
  String get navGuide;

  /// No description provided for @navMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get navMovies;

  /// No description provided for @navSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get navSeries;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// No description provided for @navFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get navFavorites;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get navSources;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @navSwitchSource.
  ///
  /// In en, this message translates to:
  /// **'Switch source'**
  String get navSwitchSource;

  /// No description provided for @liveAllChannels.
  ///
  /// In en, this message translates to:
  /// **'All channels'**
  String get liveAllChannels;

  /// No description provided for @liveFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get liveFavorites;

  /// No description provided for @liveRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get liveRecent;

  /// No description provided for @liveCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get liveCategories;

  /// No description provided for @liveNoProgrammeInfo.
  ///
  /// In en, this message translates to:
  /// **'No programme info'**
  String get liveNoProgrammeInfo;

  /// No description provided for @liveNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get liveNow;

  /// No description provided for @liveNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get liveNext;

  /// {title} is wrapped in U+2068/U+2069 (first-strong isolate) so text in either script keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'Now: ⁨{title}⁩'**
  String liveNowTitle(String title);

  /// {title} is wrapped in U+2068/U+2069 (first-strong isolate) so text in either script keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'Next: ⁨{title}⁩'**
  String liveNextTitle(String title);

  /// No description provided for @liveChannelCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No channels} =1{1 channel} other{{count} channels}}'**
  String liveChannelCount(int count);

  /// No description provided for @liveNoChannels.
  ///
  /// In en, this message translates to:
  /// **'No channels in this category'**
  String get liveNoChannels;

  /// No description provided for @liveAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get liveAddFavorite;

  /// No description provided for @liveRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get liveRemoveFavorite;

  /// No description provided for @liveHideCategory.
  ///
  /// In en, this message translates to:
  /// **'Hide category'**
  String get liveHideCategory;

  /// No description provided for @liveAssignGuideChannel.
  ///
  /// In en, this message translates to:
  /// **'Assign guide channel'**
  String get liveAssignGuideChannel;

  /// No description provided for @livePlayWithOtherPlayer.
  ///
  /// In en, this message translates to:
  /// **'Play with the other player'**
  String get livePlayWithOtherPlayer;

  /// No description provided for @liveChannelNumber.
  ///
  /// In en, this message translates to:
  /// **'Channel {number}'**
  String liveChannelNumber(int number);

  /// No description provided for @guideToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get guideToday;

  /// No description provided for @guideTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get guideTomorrow;

  /// No description provided for @guideNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get guideNow;

  /// No description provided for @guideRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh guide'**
  String get guideRefresh;

  /// No description provided for @guideUpdating.
  ///
  /// In en, this message translates to:
  /// **'Updating the guide…'**
  String get guideUpdating;

  /// No description provided for @guideEmpty.
  ///
  /// In en, this message translates to:
  /// **'No guide data yet. Add an EPG URL in Settings.'**
  String get guideEmpty;

  /// No description provided for @guideUpdated.
  ///
  /// In en, this message translates to:
  /// **'Guide updated {date}'**
  String guideUpdated(DateTime date);

  /// No description provided for @guideYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get guideYesterday;

  /// No description provided for @guideCatchup.
  ///
  /// In en, this message translates to:
  /// **'Catch-up'**
  String get guideCatchup;

  /// No description provided for @guideWatchCatchup.
  ///
  /// In en, this message translates to:
  /// **'Watch catch-up'**
  String get guideWatchCatchup;

  /// Shown in programme details when a past programme on a catch-up channel is older than its archive window.
  ///
  /// In en, this message translates to:
  /// **'Outside the {days, plural, =1{1-day} other{{days}-day}} catch-up window'**
  String guideCatchupExpired(int days);

  /// No description provided for @guideSearch.
  ///
  /// In en, this message translates to:
  /// **'Search guide'**
  String get guideSearch;

  /// No description provided for @guideSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search programmes by title or description'**
  String get guideSearchHint;

  /// {query} is wrapped in U+2068/U+2069 (first-strong isolate) so text in either script keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'No programmes match “⁨{query}⁩”'**
  String guideSearchEmpty(String query);

  /// No description provided for @guideSearchUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get guideSearchUpcoming;

  /// No description provided for @guideSearchPast.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get guideSearchPast;

  /// No description provided for @guideReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get guideReminders;

  /// No description provided for @guideRemindersCount.
  ///
  /// In en, this message translates to:
  /// **'Reminders ({count})'**
  String guideRemindersCount(int count);

  /// No description provided for @guideSetReminder.
  ///
  /// In en, this message translates to:
  /// **'Set reminder'**
  String get guideSetReminder;

  /// No description provided for @guideRemoveReminder.
  ///
  /// In en, this message translates to:
  /// **'Remove reminder'**
  String get guideRemoveReminder;

  /// {title} is wrapped in U+2068/U+2069 (first-strong isolate) so text in either script keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'Reminder set for “⁨{title}⁩”'**
  String guideReminderSet(String title);

  /// No description provided for @guideReminderRemoved.
  ///
  /// In en, this message translates to:
  /// **'Reminder removed'**
  String get guideReminderRemoved;

  /// No description provided for @guideRemindersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No reminders set yet. Choose an upcoming programme in the guide to set one.'**
  String get guideRemindersEmpty;

  /// No description provided for @guideReminderDueTitle.
  ///
  /// In en, this message translates to:
  /// **'Programme starting'**
  String get guideReminderDueTitle;

  /// No description provided for @guideReminderDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get guideReminderDismiss;

  /// No description provided for @guideReminderBadge.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get guideReminderBadge;

  /// No description provided for @vodContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue watching'**
  String get vodContinueWatching;

  /// No description provided for @vodPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get vodPlay;

  /// Resume button; time is a formatted position such as 42:10.
  ///
  /// In en, this message translates to:
  /// **'Resume from {time}'**
  String vodResumeFrom(String time);

  /// No description provided for @vodStartOver.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get vodStartOver;

  /// No description provided for @vodSeasons.
  ///
  /// In en, this message translates to:
  /// **'Seasons'**
  String get vodSeasons;

  /// No description provided for @vodEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get vodEpisodes;

  /// No description provided for @vodSeasonN.
  ///
  /// In en, this message translates to:
  /// **'Season {n}'**
  String vodSeasonN(int n);

  /// No description provided for @vodEpisodeN.
  ///
  /// In en, this message translates to:
  /// **'Episode {n}'**
  String vodEpisodeN(int n);

  /// No description provided for @vodEpisodeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No episodes} =1{1 episode} other{{count} episodes}}'**
  String vodEpisodeCount(int count);

  /// No description provided for @vodNextEpisodeIn.
  ///
  /// In en, this message translates to:
  /// **'{seconds, plural, =1{Next episode in 1 second} other{Next episode in {seconds} seconds}}'**
  String vodNextEpisodeIn(int seconds);

  /// No description provided for @vodNextEpisode.
  ///
  /// In en, this message translates to:
  /// **'Next episode'**
  String get vodNextEpisode;

  /// Runtime, e.g. 95 min.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String vodMinutes(int minutes);

  /// No description provided for @vodNoEpisodes.
  ///
  /// In en, this message translates to:
  /// **'No episodes available'**
  String get vodNoEpisodes;

  /// No description provided for @vodWatched.
  ///
  /// In en, this message translates to:
  /// **'Watched'**
  String get vodWatched;

  /// No description provided for @vodAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get vodAddFavorite;

  /// No description provided for @vodRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get vodRemoveFavorite;

  /// No description provided for @playerAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get playerAudio;

  /// No description provided for @playerSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get playerSubtitles;

  /// No description provided for @playerOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get playerOff;

  /// No description provided for @playerAspectRatio.
  ///
  /// In en, this message translates to:
  /// **'Aspect ratio'**
  String get playerAspectRatio;

  /// No description provided for @aspectFit.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get aspectFit;

  /// No description provided for @aspectFill.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get aspectFill;

  /// No description provided for @aspectStretch.
  ///
  /// In en, this message translates to:
  /// **'Stretch'**
  String get aspectStretch;

  /// No description provided for @aspect16x9.
  ///
  /// In en, this message translates to:
  /// **'16:9'**
  String get aspect16x9;

  /// No description provided for @aspect4x3.
  ///
  /// In en, this message translates to:
  /// **'4:3'**
  String get aspect4x3;

  /// No description provided for @playerSwitchPlayer.
  ///
  /// In en, this message translates to:
  /// **'Switch player'**
  String get playerSwitchPlayer;

  /// No description provided for @playerStats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get playerStats;

  /// No description provided for @playerFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get playerFullscreen;

  /// No description provided for @playerExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get playerExitFullscreen;

  /// No description provided for @playerFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get playerFavorite;

  /// No description provided for @playerGuide.
  ///
  /// In en, this message translates to:
  /// **'Guide'**
  String get playerGuide;

  /// Player OSD button, options entry and title of the in-player channel panel: browse the channel lists and switch channel without leaving the player.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get playerChannels;

  /// Desktop player OSD button and options entry: plays the live channel in a window of its own (movable to another monitor) and closes the player.
  ///
  /// In en, this message translates to:
  /// **'Separate window'**
  String get playerDetach;

  /// Snack bar when the separate player window could not be started.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the separate window.'**
  String get playerDetachFailed;

  /// Title of the dialog shown when a channel is opened while the subscription's only connection is used by a separate player window.
  ///
  /// In en, this message translates to:
  /// **'“⁨{channel}⁩” is playing in a separate window'**
  String detachInUseTitle(String channel);

  /// No description provided for @detachInUseMessage.
  ///
  /// In en, this message translates to:
  /// **'Your subscription can\'t play another channel at the same time.'**
  String get detachInUseMessage;

  /// Message of the in-use dialog when a movie or an episode is opened while the subscription's only connection is used by a separate player window.
  ///
  /// In en, this message translates to:
  /// **'Your subscription can\'t play this and the window\'s channel at the same time.'**
  String get detachInUseMessageVod;

  /// Choice in the in-use dialog: the separate window switches to the channel just picked.
  ///
  /// In en, this message translates to:
  /// **'Play this channel in the window instead'**
  String get detachPlayInWindow;

  /// No description provided for @detachCloseWindow.
  ///
  /// In en, this message translates to:
  /// **'Close the window and play here'**
  String get detachCloseWindow;

  /// No description provided for @detachPlayInWindowFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t play in the separate window.'**
  String get detachPlayInWindowFailed;

  /// Title of the dialog shown when something is opened while the subscription's connection is still used by a stream that is closing (a split-screen tile left while its channel was still opening). It closes by itself and the player opens once that stream has closed; Cancel opens nothing.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the connection'**
  String get playerWaitStopsTitle;

  /// No description provided for @playerWaitStopsMessage.
  ///
  /// In en, this message translates to:
  /// **'The subscription\'s previous stream is still closing. This opens as soon as it has closed.'**
  String get playerWaitStopsMessage;

  /// No description provided for @viewerMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get viewerMute;

  /// No description provided for @viewerUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get viewerUnmute;

  /// No description provided for @viewerVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get viewerVolume;

  /// Separate player window button: keeps the window above all other windows.
  ///
  /// In en, this message translates to:
  /// **'Keep on top'**
  String get viewerPin;

  /// No description provided for @viewerUnpin.
  ///
  /// In en, this message translates to:
  /// **'Stop keeping on top'**
  String get viewerUnpin;

  /// Separate player window button: shrinks it to a small window in the screen's corner, above other windows (picture in picture).
  ///
  /// In en, this message translates to:
  /// **'Small window'**
  String get viewerCompact;

  /// No description provided for @viewerNormalSize.
  ///
  /// In en, this message translates to:
  /// **'Normal size'**
  String get viewerNormalSize;

  /// Separate player window, after Retry: the channel can't play again because the app's own player now uses the subscription's only connection.
  ///
  /// In en, this message translates to:
  /// **'The subscription\'s connection is in use in the main window.'**
  String get viewerInUseMainWindow;

  /// Separate player window, after Retry: the channel can't play again because another separate window now uses the subscription's connection.
  ///
  /// In en, this message translates to:
  /// **'The subscription\'s connection is in use in another separate window.'**
  String get viewerInUseOtherWindow;

  /// No description provided for @playerPictureInPicture.
  ///
  /// In en, this message translates to:
  /// **'Picture-in-picture'**
  String get playerPictureInPicture;

  /// No description provided for @playerPipUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Picture-in-picture is unavailable. Check the app’s picture-in-picture permission in Android settings.'**
  String get playerPipUnavailable;

  /// No description provided for @multiviewRemoteHint.
  ///
  /// In en, this message translates to:
  /// **'Left or right selects a tile and its audio. OK opens it. Down shows channel options.'**
  String get multiviewRemoteHint;

  /// Live player action and split-screen title on desktop and Android TV.
  ///
  /// In en, this message translates to:
  /// **'Split screen'**
  String get playerSplitScreen;

  /// Split screen: the big button of an empty tile, and the title of the channel picker for it.
  ///
  /// In en, this message translates to:
  /// **'Add channel'**
  String get multiviewAddChannel;

  /// Split screen: tile button (and channel picker title) that plays another channel in the tile.
  ///
  /// In en, this message translates to:
  /// **'Change channel'**
  String get multiviewChangeChannel;

  /// Split screen: tile button that stops the tile's channel and empties the tile.
  ///
  /// In en, this message translates to:
  /// **'Remove channel'**
  String get multiviewRemoveChannel;

  /// Split screen layout button: two tiles side by side.
  ///
  /// In en, this message translates to:
  /// **'2 channels'**
  String get multiviewTwoChannels;

  /// Split screen layout button: four tiles, two by two.
  ///
  /// In en, this message translates to:
  /// **'4 channels'**
  String get multiviewFourChannels;

  /// Split screen channel picker: label of the row of the user's sources (subscriptions and playlists) to pick a channel from.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get multiviewSource;

  /// Split screen: spoken name of a tile's number badge.
  ///
  /// In en, this message translates to:
  /// **'Tile {tile}'**
  String multiviewTile(int tile);

  /// Split screen: title of the message shown when a channel can't play because its subscription's connections are all in use.
  ///
  /// In en, this message translates to:
  /// **'No free connection'**
  String get multiviewNoConnectionTitle;

  /// Split screen: a channel can't play in a tile because its one-connection subscription is used by another tile (numbered as on screen).
  ///
  /// In en, this message translates to:
  /// **'Subscription “⁨{source}⁩” allows one connection, and it is in use in tile {tile}. Choose a channel from another source, or upgrade your subscription.'**
  String multiviewInUseTile(String source, int tile);

  /// Split screen: a channel can't play in a tile because its one-connection subscription is used by a separate player window.
  ///
  /// In en, this message translates to:
  /// **'Subscription “⁨{source}⁩” allows one connection, and it is in use in a separate window. Choose a channel from another source, or upgrade your subscription.'**
  String multiviewInUseWindow(String source);

  /// Split screen: a channel can't play in a tile because all the connections its subscription allows are in use (tiles and separate windows).
  ///
  /// In en, this message translates to:
  /// **'Subscription “⁨{source}⁩” allows {limit} connections, and all of them are in use. Choose a channel from another source, or upgrade your subscription.'**
  String multiviewInUseMany(String source, int limit);

  /// Split screen: a channel can't play in a tile because all the connections its subscription allows are in use; places lists where (e.g. 'tile 1 and a separate window', built from multiviewPlaceTile, multiviewPlaceWindows, multiviewPlacesSeparator and multiviewPlacesAnd).
  ///
  /// In en, this message translates to:
  /// **'Subscription “⁨{source}⁩” allows {limit} connections, and all of them are in use in {places}. Choose a channel from another source, or upgrade your subscription.'**
  String multiviewInUseManyAt(String source, int limit, String places);

  /// Split screen: a tile (numbered as on screen) in the list of places using a subscription's connections (multiviewInUseManyAt).
  ///
  /// In en, this message translates to:
  /// **'tile {tile}'**
  String multiviewPlaceTile(int tile);

  /// Split screen: the separate player windows in the list of places using a subscription's connections (multiviewInUseManyAt).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{a separate window} other{{count} separate windows}}'**
  String multiviewPlaceWindows(int count);

  /// Split screen: joins the places using a subscription's connections, except the last two (multiviewPlacesAnd). Keep its spaces.
  ///
  /// In en, this message translates to:
  /// **', '**
  String get multiviewPlacesSeparator;

  /// Split screen: joins the last place using a subscription's connections to the ones before it.
  ///
  /// In en, this message translates to:
  /// **'{first} and {last}'**
  String multiviewPlacesAnd(String first, String last);

  /// Split screen: button on a maximized tile that shows all the tiles again.
  ///
  /// In en, this message translates to:
  /// **'Show all tiles'**
  String get multiviewShowAll;

  /// No description provided for @playerLive.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get playerLive;

  /// No description provided for @playerBuffering.
  ///
  /// In en, this message translates to:
  /// **'Buffering…'**
  String get playerBuffering;

  /// Reconnect banner with attempt number and maximum attempts.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting… ({n}/{max})'**
  String playerReconnecting(int n, int max);

  /// No description provided for @playerPlaybackFailed.
  ///
  /// In en, this message translates to:
  /// **'Playback failed'**
  String get playerPlaybackFailed;

  /// No description provided for @playerRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get playerRetry;

  /// No description provided for @playerTryOtherFormat.
  ///
  /// In en, this message translates to:
  /// **'Try other format'**
  String get playerTryOtherFormat;

  /// No description provided for @playerCopyReport.
  ///
  /// In en, this message translates to:
  /// **'Copy report'**
  String get playerCopyReport;

  /// No description provided for @playerSubtitlesNeedMpv.
  ///
  /// In en, this message translates to:
  /// **'Subtitles need the mpv player.'**
  String get playerSubtitlesNeedMpv;

  /// No description provided for @playerTrackN.
  ///
  /// In en, this message translates to:
  /// **'Track {n}'**
  String playerTrackN(int n);

  /// No description provided for @statsEngine.
  ///
  /// In en, this message translates to:
  /// **'Engine'**
  String get statsEngine;

  /// No description provided for @statsCodec.
  ///
  /// In en, this message translates to:
  /// **'Codec'**
  String get statsCodec;

  /// No description provided for @statsResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get statsResolution;

  /// No description provided for @statsFirstFrame.
  ///
  /// In en, this message translates to:
  /// **'Time to first frame'**
  String get statsFirstFrame;

  /// No description provided for @statsDroppedFrames.
  ///
  /// In en, this message translates to:
  /// **'Dropped frames'**
  String get statsDroppedFrames;

  /// No description provided for @settingsGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get settingsGeneral;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @languageAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto (system)'**
  String get languageAuto;

  /// No description provided for @languageArabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @settingsDeviceMode.
  ///
  /// In en, this message translates to:
  /// **'Device mode'**
  String get settingsDeviceMode;

  /// No description provided for @deviceModeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get deviceModeAuto;

  /// No description provided for @deviceModeTv.
  ///
  /// In en, this message translates to:
  /// **'TV'**
  String get deviceModeTv;

  /// No description provided for @deviceModePhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get deviceModePhone;

  /// No description provided for @settingsLiteMode.
  ///
  /// In en, this message translates to:
  /// **'Lite mode'**
  String get settingsLiteMode;

  /// No description provided for @settingsLiteModeHint.
  ///
  /// In en, this message translates to:
  /// **'Smaller buffers and fewer images for devices with 2 GB of RAM or less.'**
  String get settingsLiteModeHint;

  /// No description provided for @settingsPlayer.
  ///
  /// In en, this message translates to:
  /// **'Player'**
  String get settingsPlayer;

  /// No description provided for @settingsPlayLastChannelOnStart.
  ///
  /// In en, this message translates to:
  /// **'Play last channel on startup'**
  String get settingsPlayLastChannelOnStart;

  /// No description provided for @settingsLiveEngine.
  ///
  /// In en, this message translates to:
  /// **'Live engine'**
  String get settingsLiveEngine;

  /// No description provided for @settingsVodEngine.
  ///
  /// In en, this message translates to:
  /// **'VOD engine'**
  String get settingsVodEngine;

  /// No description provided for @engineAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get engineAuto;

  /// No description provided for @engineExo.
  ///
  /// In en, this message translates to:
  /// **'ExoPlayer'**
  String get engineExo;

  /// No description provided for @engineMpv.
  ///
  /// In en, this message translates to:
  /// **'mpv'**
  String get engineMpv;

  /// No description provided for @settingsExoViewType.
  ///
  /// In en, this message translates to:
  /// **'ExoPlayer view'**
  String get settingsExoViewType;

  /// No description provided for @viewTypeTexture.
  ///
  /// In en, this message translates to:
  /// **'Texture'**
  String get viewTypeTexture;

  /// No description provided for @viewTypePlatform.
  ///
  /// In en, this message translates to:
  /// **'Platform view'**
  String get viewTypePlatform;

  /// No description provided for @settingsHardwareDecoding.
  ///
  /// In en, this message translates to:
  /// **'Hardware decoding'**
  String get settingsHardwareDecoding;

  /// No description provided for @settingsPreferredAudioLanguage.
  ///
  /// In en, this message translates to:
  /// **'Preferred audio language'**
  String get settingsPreferredAudioLanguage;

  /// No description provided for @settingsGuide.
  ///
  /// In en, this message translates to:
  /// **'TV guide'**
  String get settingsGuide;

  /// No description provided for @settingsEpgUrls.
  ///
  /// In en, this message translates to:
  /// **'Guide URLs'**
  String get settingsEpgUrls;

  /// No description provided for @settingsEpgOffset.
  ///
  /// In en, this message translates to:
  /// **'EPG offset'**
  String get settingsEpgOffset;

  /// EPG time shift; minutes may be negative.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String settingsEpgOffsetMinutes(int minutes);

  /// No description provided for @settingsRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get settingsRefresh;

  /// No description provided for @settingsAddSource.
  ///
  /// In en, this message translates to:
  /// **'Add source'**
  String get settingsAddSource;

  /// No description provided for @settingsEditSource.
  ///
  /// In en, this message translates to:
  /// **'Edit source'**
  String get settingsEditSource;

  /// No description provided for @settingsDeleteSource.
  ///
  /// In en, this message translates to:
  /// **'Delete source'**
  String get settingsDeleteSource;

  /// {name} is wrapped in U+2068/U+2069 (first-strong isolate) so text in either script keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'Delete “⁨{name}⁩”? Its channels, favorites and watch progress will be removed from this device.'**
  String settingsDeleteSourceConfirm(String name);

  /// Shown instead of settingsDeleteSourceConfirm on a device linked to an account, where a deletion syncs. {name} is wrapped in U+2068/U+2069 (first-strong isolate) so text in either script keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'Delete “⁨{name}⁩”? Its channels, favorites, lists and watch progress will be removed from this device and from your other devices that use your account.'**
  String settingsDeleteSourceConfirmSynced(String name);

  /// No description provided for @settingsSetActive.
  ///
  /// In en, this message translates to:
  /// **'Set active'**
  String get settingsSetActive;

  /// No description provided for @settingsActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get settingsActive;

  /// No description provided for @settingsAccountExpires.
  ///
  /// In en, this message translates to:
  /// **'Account expires {date}'**
  String settingsAccountExpires(DateTime date);

  /// No description provided for @settingsAccountNoExpiry.
  ///
  /// In en, this message translates to:
  /// **'No expiry date'**
  String get settingsAccountNoExpiry;

  /// No description provided for @settingsExpiresSoon.
  ///
  /// In en, this message translates to:
  /// **'Your subscription expires soon'**
  String get settingsExpiresSoon;

  /// No description provided for @settingsExpiresInDays.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{Expires today} =1{Expires in 1 day} other{Expires in {days} days}}'**
  String settingsExpiresInDays(int days);

  /// No description provided for @settingsLastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last updated {date}'**
  String settingsLastUpdated(DateTime date);

  /// No description provided for @settingsNoSources.
  ///
  /// In en, this message translates to:
  /// **'No sources yet.'**
  String get settingsNoSources;

  /// No description provided for @settingsHelpLegal.
  ///
  /// In en, this message translates to:
  /// **'Help & legal'**
  String get settingsHelpLegal;

  /// No description provided for @settingsDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get settingsDiagnostics;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String settingsVersion(String version);

  /// No description provided for @settingsLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get settingsLicenses;

  /// No description provided for @settingsCheckForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get settingsCheckForUpdates;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help & legal'**
  String get helpTitle;

  /// No description provided for @helpAsOf.
  ///
  /// In en, this message translates to:
  /// **'As of 2026'**
  String get helpAsOf;

  /// No description provided for @helpLegalBody.
  ///
  /// In en, this message translates to:
  /// **'The app is only a player and contains no channels. You add an M3U link or an Xtream login from a source you have the right to use. Free legal sources: the public iptv-org playlists (links published by the broadcasters themselves; some stop working or are geo-blocked), or your own satellite receiver if it can export M3U. Free official apps: Aloula, Shahid\'s free tier and Thmanyah. Legal paid subscriptions (Shahid VIP, TOD by beIN, stc tv, OSN+) work only in their official apps and don\'t give you an M3U link or Xtream login. Beware of cheap “IPTV subscriptions” sold on WhatsApp and Telegram: they are usually unlicensed, the new Saudi Copyright Law (in force since August 2026) raises the penalties, and they carry a real risk of fraud and malware.'**
  String get helpLegalBody;

  /// No description provided for @helpWarningSignsTitle.
  ///
  /// In en, this message translates to:
  /// **'Signs of an unlicensed seller'**
  String get helpWarningSignsTitle;

  /// No description provided for @helpWarningSigns.
  ///
  /// In en, this message translates to:
  /// **'• Thousands of premium channels for a small yearly fee\n• Sold through WhatsApp, Telegram or social media ads\n• An Xtream code or M3U link instead of an official app\n• No commercial registration and no VAT invoice'**
  String get helpWarningSigns;

  /// No description provided for @helpNotLegalAdvice.
  ///
  /// In en, this message translates to:
  /// **'This is general information, not legal advice.'**
  String get helpNotLegalAdvice;

  /// No description provided for @diagTitle.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagTitle;

  /// No description provided for @diagDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get diagDevice;

  /// No description provided for @diagTvSignals.
  ///
  /// In en, this message translates to:
  /// **'TV signals'**
  String get diagTvSignals;

  /// No description provided for @diagAbis.
  ///
  /// In en, this message translates to:
  /// **'ABIs'**
  String get diagAbis;

  /// No description provided for @diagMemory.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get diagMemory;

  /// No description provided for @diagRamMb.
  ///
  /// In en, this message translates to:
  /// **'{mb} MB RAM'**
  String diagRamMb(int mb);

  /// No description provided for @diagDecoders.
  ///
  /// In en, this message translates to:
  /// **'Decoders'**
  String get diagDecoders;

  /// No description provided for @diagSupported.
  ///
  /// In en, this message translates to:
  /// **'Supported'**
  String get diagSupported;

  /// No description provided for @diagNotSupported.
  ///
  /// In en, this message translates to:
  /// **'Not supported'**
  String get diagNotSupported;

  /// No description provided for @diagEngineTest.
  ///
  /// In en, this message translates to:
  /// **'Engine test'**
  String get diagEngineTest;

  /// No description provided for @diagRunTest.
  ///
  /// In en, this message translates to:
  /// **'Run test'**
  String get diagRunTest;

  /// No description provided for @diagFirstFrameMs.
  ///
  /// In en, this message translates to:
  /// **'First frame in {ms} ms'**
  String diagFirstFrameMs(int ms);

  /// No description provided for @diagTestPassed.
  ///
  /// In en, this message translates to:
  /// **'Passed'**
  String get diagTestPassed;

  /// No description provided for @diagTestFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get diagTestFailed;

  /// No description provided for @diagLog.
  ///
  /// In en, this message translates to:
  /// **'Recent log'**
  String get diagLog;

  /// No description provided for @diagCopyReport.
  ///
  /// In en, this message translates to:
  /// **'Copy report'**
  String get diagCopyReport;

  /// No description provided for @diagShowQr.
  ///
  /// In en, this message translates to:
  /// **'Show QR'**
  String get diagShowQr;

  /// No description provided for @lanScanWithPhone.
  ///
  /// In en, this message translates to:
  /// **'Scan with your phone'**
  String get lanScanWithPhone;

  /// No description provided for @lanSameNetwork.
  ///
  /// In en, this message translates to:
  /// **'Your phone must be on the same Wi-Fi network as this device.'**
  String get lanSameNetwork;

  /// No description provided for @lanOrOpen.
  ///
  /// In en, this message translates to:
  /// **'Or open {url}'**
  String lanOrOpen(String url);

  /// No description provided for @lanWaitingForInput.
  ///
  /// In en, this message translates to:
  /// **'Waiting for input…'**
  String get lanWaitingForInput;

  /// No description provided for @lanReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get lanReceived;

  /// No description provided for @lanCodeExpired.
  ///
  /// In en, this message translates to:
  /// **'The code has expired. Start again.'**
  String get lanCodeExpired;

  /// No description provided for @lanNoNetwork.
  ///
  /// In en, this message translates to:
  /// **'No local network found.'**
  String get lanNoNetwork;

  /// No description provided for @favoritesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet. Choose “Add to favorites” in a channel\'s options.'**
  String get favoritesEmpty;

  /// {query} is wrapped in U+2068/U+2069 (first-strong isolate) so text in either script keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'No results for “⁨{query}⁩”'**
  String searchNoResults(String query);

  /// No description provided for @searchChannels.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get searchChannels;

  /// No description provided for @searchMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get searchMovies;

  /// No description provided for @searchSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get searchSeries;

  /// Account expiry error when the provider sent no expiry date.
  ///
  /// In en, this message translates to:
  /// **'This subscription has expired.'**
  String get errorExpiredNoDate;

  /// No description provided for @sourcesEditorType.
  ///
  /// In en, this message translates to:
  /// **'Source type'**
  String get sourcesEditorType;

  /// No description provided for @sourcesKeepPassword.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to keep the saved password.'**
  String get sourcesKeepPassword;

  /// No description provided for @sourcesReenterUrl.
  ///
  /// In en, this message translates to:
  /// **'Saved credentials are hidden. Enter the full link again.'**
  String get sourcesReenterUrl;

  /// No description provided for @sourcesXtreamLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'This is an Xtream Codes link'**
  String get sourcesXtreamLinkTitle;

  /// No description provided for @sourcesXtreamLinkBody.
  ///
  /// In en, this message translates to:
  /// **'Save it as an Xtream Codes source to get movie and series details, a short guide for each channel and the provider\'s TV guide.'**
  String get sourcesXtreamLinkBody;

  /// No description provided for @sourcesXtreamLinkConvert.
  ///
  /// In en, this message translates to:
  /// **'Use Xtream Codes'**
  String get sourcesXtreamLinkConvert;

  /// No description provided for @sourcesXtreamLinkConverted.
  ///
  /// In en, this message translates to:
  /// **'Switched to Xtream Codes. Check the details, then press Test & save.'**
  String get sourcesXtreamLinkConverted;

  /// No description provided for @sourcesUserAgentDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get sourcesUserAgentDefault;

  /// No description provided for @sourcesReceivedFromPhone.
  ///
  /// In en, this message translates to:
  /// **'Received from your phone.'**
  String get sourcesReceivedFromPhone;

  /// No description provided for @sourcesNoFilePicker.
  ///
  /// In en, this message translates to:
  /// **'This device has no file picker. Use Type on your phone to send the playlist file.'**
  String get sourcesNoFilePicker;

  /// No description provided for @sourcesImportSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get sourcesImportSaving;

  /// No description provided for @sourcesImportCancelled.
  ///
  /// In en, this message translates to:
  /// **'Import cancelled.'**
  String get sourcesImportCancelled;

  /// No description provided for @sourcesNeverImported.
  ///
  /// In en, this message translates to:
  /// **'Not imported yet'**
  String get sourcesNeverImported;

  /// No description provided for @sourcesDuplicatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Duplicate sources'**
  String get sourcesDuplicatesTitle;

  /// No description provided for @sourcesDuplicatesBody.
  ///
  /// In en, this message translates to:
  /// **'The same subscription is saved more than once. Merge the copies to keep one source with all your lists and favorites.'**
  String get sourcesDuplicatesBody;

  /// No description provided for @sourcesMergeDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Merge duplicates'**
  String get sourcesMergeDuplicates;

  /// No description provided for @sourcesMergeTitle.
  ///
  /// In en, this message translates to:
  /// **'Merge duplicate sources?'**
  String get sourcesMergeTitle;

  /// Which source of a duplicate group stays. {name} is wrapped in U+2068/U+2069 (first-strong isolate).
  ///
  /// In en, this message translates to:
  /// **'Keep “⁨{name}⁩”'**
  String sourcesMergeKeep(String name);

  /// A duplicate copy that is merged into the kept source and then removed. {name} is wrapped in U+2068/U+2069.
  ///
  /// In en, this message translates to:
  /// **'Merge in and remove “⁨{name}⁩”'**
  String sourcesMergeRemove(String name);

  /// No description provided for @sourcesMergeExplain.
  ///
  /// In en, this message translates to:
  /// **'Lists, favorites, watch progress and hidden categories move to the source that stays.'**
  String get sourcesMergeExplain;

  /// No description provided for @sourcesMergeSyncedNote.
  ///
  /// In en, this message translates to:
  /// **'The removed copies are removed from your other devices too.'**
  String get sourcesMergeSyncedNote;

  /// No description provided for @sourcesMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get sourcesMerge;

  /// No description provided for @sourcesMergeDone.
  ///
  /// In en, this message translates to:
  /// **'Duplicates merged. Your lists and favorites were kept.'**
  String get sourcesMergeDone;

  /// No description provided for @sourcesRenew.
  ///
  /// In en, this message translates to:
  /// **'Renew subscription'**
  String get sourcesRenew;

  /// No description provided for @sourcesRenewBody.
  ///
  /// In en, this message translates to:
  /// **'Enter the new login details from your provider. Your lists and favorites stay, and channels that come back under a new number are re-linked automatically.'**
  String get sourcesRenewBody;

  /// No description provided for @sourcesRenewEditLogin.
  ///
  /// In en, this message translates to:
  /// **'Update login details'**
  String get sourcesRenewEditLogin;

  /// No description provided for @sourcesRenewMoveLists.
  ///
  /// In en, this message translates to:
  /// **'Copy my lists to another source'**
  String get sourcesRenewMoveLists;

  /// Title of the picker of the source that receives a copy of the channel lists and live favorites of {name} (an expired or replaced subscription). {name} is wrapped in U+2068/U+2069.
  ///
  /// In en, this message translates to:
  /// **'Copy lists of “⁨{name}⁩” to:'**
  String sourcesRenewMoveTitle(String name);

  /// After copying lists to a renewed source; {count} is the number of channels with no match in its catalog.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Channel lists copied. Your viewing history stays on the original source.} =1{Lists copied. 1 channel has no match yet and shows as unavailable.} other{Lists copied. {count} channels have no match yet and show as unavailable.}}'**
  String sourcesRenewMoveDone(int count);

  /// After a sync: favorites and list entries re-linked to the same channel under its new key.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 channel in your lists got a new number and was re-linked.} other{{count} channels in your lists got a new number and were re-linked.}}'**
  String sourcesRelinked(int count);

  /// After a sync: favorites and list entries whose channel is missing and has no single match; they stay and show as unavailable.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 channel in your lists is not offered right now.} other{{count} channels in your lists are not offered right now.}}'**
  String sourcesUnmatched(int count);

  /// No description provided for @lanNewCode.
  ///
  /// In en, this message translates to:
  /// **'New code'**
  String get lanNewCode;

  /// No description provided for @liveShowHiddenCategories.
  ///
  /// In en, this message translates to:
  /// **'Show hidden categories'**
  String get liveShowHiddenCategories;

  /// No description provided for @liveMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get liveMoreOptions;

  /// No description provided for @liveRecentEmpty.
  ///
  /// In en, this message translates to:
  /// **'Channels you watch will appear here.'**
  String get liveRecentEmpty;

  /// Channel action: opens the dialog that adds the channel to one of the user's own channel lists (or removes it).
  ///
  /// In en, this message translates to:
  /// **'Add to list…'**
  String get liveAddToList;

  /// Title of the dialog listing the user's channel lists; a check mark shows the lists holding the channel.
  ///
  /// In en, this message translates to:
  /// **'Add to list'**
  String get liveAddToListTitle;

  /// Asks for a name and creates a channel list.
  ///
  /// In en, this message translates to:
  /// **'New list…'**
  String get liveNewList;

  /// Title of the dialog that names a new channel list.
  ///
  /// In en, this message translates to:
  /// **'New list'**
  String get liveNewListTitle;

  /// No description provided for @liveListName.
  ///
  /// In en, this message translates to:
  /// **'List name'**
  String get liveListName;

  /// No description provided for @liveListNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Sports'**
  String get liveListNameHint;

  /// Button that creates the new channel list.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get liveListCreate;

  /// No description provided for @liveListNameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter a name for the list.'**
  String get liveListNameEmpty;

  /// No description provided for @liveListNameTaken.
  ///
  /// In en, this message translates to:
  /// **'You already have a list with this name.'**
  String get liveListNameTaken;

  /// Snack bar after adding a channel to the list {name}. {name} is wrapped in U+2068/U+2069 (first-strong isolate) so text in either script keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'Added to “⁨{name}⁩”'**
  String liveListAdded(String name);

  /// Snack bar after removing a channel from the list {name}. {name} is wrapped in U+2068/U+2069 (first-strong isolate) so text in either script keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'Removed from “⁨{name}⁩”'**
  String liveListRemoved(String name);

  /// Shown for a channel list without channels.
  ///
  /// In en, this message translates to:
  /// **'This list is empty. Choose “Add to list…” in a channel\'s options.'**
  String get liveListEmpty;

  /// No description provided for @liveRenameList.
  ///
  /// In en, this message translates to:
  /// **'Rename list'**
  String get liveRenameList;

  /// No description provided for @liveDeleteList.
  ///
  /// In en, this message translates to:
  /// **'Delete list'**
  String get liveDeleteList;

  /// {name} is wrapped in U+2068/U+2069 (first-strong isolate) so text in either script keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'Delete the list “⁨{name}⁩”? Only the list is deleted; its channels stay in the source.'**
  String liveDeleteListConfirm(String name);

  /// Moves a channel one place up in its list.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get liveMoveUp;

  /// Moves a channel one place down in its list.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get liveMoveDown;

  /// Removes a channel from the list {name}. {name} is wrapped in U+2068/U+2069 (first-strong isolate) so text in either script keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'Remove from “⁨{name}⁩”'**
  String liveRemoveFromList(String name);

  /// Start and end time of a programme. Each time is wrapped in U+2068/U+2069 (first-strong isolate).
  ///
  /// In en, this message translates to:
  /// **'⁨{start}⁩ – ⁨{end}⁩'**
  String liveTimeRange(String start, String end);

  /// Shown when the number typed on the remote matches no channel in the list.
  ///
  /// In en, this message translates to:
  /// **'No channel {number}'**
  String liveNoChannelNumber(int number);

  /// No description provided for @favoritesEmptyMovies.
  ///
  /// In en, this message translates to:
  /// **'No favorite movies yet.'**
  String get favoritesEmptyMovies;

  /// No description provided for @favoritesEmptySeries.
  ///
  /// In en, this message translates to:
  /// **'No favorite series yet.'**
  String get favoritesEmptySeries;

  /// No description provided for @player_playNow.
  ///
  /// In en, this message translates to:
  /// **'Play now'**
  String get player_playNow;

  /// No description provided for @player_pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get player_pause;

  /// No description provided for @player_options.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get player_options;

  /// No description provided for @player_noTracks.
  ///
  /// In en, this message translates to:
  /// **'No tracks available'**
  String get player_noTracks;

  /// No description provided for @player_itemUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This item can\'t be played.'**
  String get player_itemUnavailable;

  /// Shown when a typed channel number is not in the current list.
  ///
  /// In en, this message translates to:
  /// **'No channel {number}'**
  String player_noChannelNumber(int number);

  /// No description provided for @player_favoriteAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to favorites'**
  String get player_favoriteAdded;

  /// No description provided for @player_favoriteRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed from favorites'**
  String get player_favoriteRemoved;

  /// No description provided for @player_episodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Season {season} · Episode {episode}'**
  String player_episodeLabel(int season, int episode);

  /// No description provided for @player_statsBuffer.
  ///
  /// In en, this message translates to:
  /// **'Buffer'**
  String get player_statsBuffer;

  /// No description provided for @player_statsReconnects.
  ///
  /// In en, this message translates to:
  /// **'Reconnects'**
  String get player_statsReconnects;

  /// No description provided for @player_statsVideoOutput.
  ///
  /// In en, this message translates to:
  /// **'Video output'**
  String get player_statsVideoOutput;

  /// No description provided for @player_statsFormat.
  ///
  /// In en, this message translates to:
  /// **'Stream format'**
  String get player_statsFormat;

  /// No description provided for @player_statsAudioCodec.
  ///
  /// In en, this message translates to:
  /// **'Audio codec'**
  String get player_statsAudioCodec;

  /// No description provided for @diagnostics_app.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get diagnostics_app;

  /// No description provided for @diagnostics_platform.
  ///
  /// In en, this message translates to:
  /// **'Platform'**
  String get diagnostics_platform;

  /// No description provided for @diagnostics_model.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get diagnostics_model;

  /// No description provided for @diagnostics_chipset.
  ///
  /// In en, this message translates to:
  /// **'Chipset'**
  String get diagnostics_chipset;

  /// No description provided for @diagnostics_cpuCores.
  ///
  /// In en, this message translates to:
  /// **'CPU cores'**
  String get diagnostics_cpuCores;

  /// No description provided for @diagnostics_lowRam.
  ///
  /// In en, this message translates to:
  /// **'Low-RAM device'**
  String get diagnostics_lowRam;

  /// No description provided for @diagnostics_detectedTv.
  ///
  /// In en, this message translates to:
  /// **'Detected as TV'**
  String get diagnostics_detectedTv;

  /// No description provided for @diagnostics_touch.
  ///
  /// In en, this message translates to:
  /// **'Touchscreen'**
  String get diagnostics_touch;

  /// No description provided for @diagnostics_layout.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get diagnostics_layout;

  /// No description provided for @diagnostics_testing.
  ///
  /// In en, this message translates to:
  /// **'Testing…'**
  String get diagnostics_testing;

  /// No description provided for @diagnostics_notRun.
  ///
  /// In en, this message translates to:
  /// **'Not run yet'**
  String get diagnostics_notRun;

  /// No description provided for @diagnostics_testStream.
  ///
  /// In en, this message translates to:
  /// **'Test stream {n}'**
  String diagnostics_testStream(int n);

  /// No description provided for @diagnostics_testStreamsNote.
  ///
  /// In en, this message translates to:
  /// **'Public test streams from Apple and Mux. Each engine plays them one after the other.'**
  String get diagnostics_testStreamsNote;

  /// No description provided for @diagnostics_unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get diagnostics_unknown;

  /// No description provided for @diagnostics_qrHint.
  ///
  /// In en, this message translates to:
  /// **'Scan this code with your phone to share the summary.'**
  String get diagnostics_qrHint;

  /// No description provided for @diagnostics_subtitleLanguage.
  ///
  /// In en, this message translates to:
  /// **'Preferred subtitle language'**
  String get diagnostics_subtitleLanguage;

  /// No description provided for @diagnostics_maxConnections.
  ///
  /// In en, this message translates to:
  /// **'Max connections'**
  String get diagnostics_maxConnections;

  /// No description provided for @diagnostics_desktop.
  ///
  /// In en, this message translates to:
  /// **'Desktop'**
  String get diagnostics_desktop;

  /// No description provided for @diagnostics_runAgain.
  ///
  /// In en, this message translates to:
  /// **'Run again'**
  String get diagnostics_runAgain;

  /// No description provided for @vod_allMovies.
  ///
  /// In en, this message translates to:
  /// **'All movies'**
  String get vod_allMovies;

  /// No description provided for @vod_allSeries.
  ///
  /// In en, this message translates to:
  /// **'All series'**
  String get vod_allSeries;

  /// No description provided for @vod_noMovies.
  ///
  /// In en, this message translates to:
  /// **'No movies here'**
  String get vod_noMovies;

  /// No description provided for @vod_noSeries.
  ///
  /// In en, this message translates to:
  /// **'No series here'**
  String get vod_noSeries;

  /// No description provided for @vod_detailsFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load more details.'**
  String get vod_detailsFailed;

  /// Cast line on a movie page. {names} is wrapped in U+2068/U+2069 (first-strong isolate).
  ///
  /// In en, this message translates to:
  /// **'Cast: ⁨{names}⁩'**
  String vod_cast(String names);

  /// Director line on a movie page. {name} is wrapped in U+2068/U+2069 (first-strong isolate).
  ///
  /// In en, this message translates to:
  /// **'Director: ⁨{name}⁩'**
  String vod_director(String name);

  /// Series page button that plays an episode from the start, e.g. Play S1 E3.
  ///
  /// In en, this message translates to:
  /// **'Play S{season} E{episode}'**
  String vod_playEpisode(int season, int episode);

  /// Series page button that resumes a partly watched episode, e.g. Resume S1 E3.
  ///
  /// In en, this message translates to:
  /// **'Resume S{season} E{episode}'**
  String vod_resumeEpisode(int season, int episode);

  /// No description provided for @vod_pageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Some titles couldn\'t be loaded. Trying again shortly.'**
  String get vod_pageLoadFailed;

  /// Lite mode Auto choice with the value detected on this device (On or Off).
  ///
  /// In en, this message translates to:
  /// **'Auto ({state})'**
  String settings_liteAuto(String state);

  /// No description provided for @settings_preferredSubtitleLanguage.
  ///
  /// In en, this message translates to:
  /// **'Preferred subtitle language'**
  String get settings_preferredSubtitleLanguage;

  /// No description provided for @settings_defaultAspect.
  ///
  /// In en, this message translates to:
  /// **'Default aspect ratio'**
  String get settings_defaultAspect;

  /// No description provided for @settings_langArabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get settings_langArabic;

  /// No description provided for @settings_langEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settings_langEnglish;

  /// No description provided for @settings_langFrench.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get settings_langFrench;

  /// No description provided for @settings_langTurkish.
  ///
  /// In en, this message translates to:
  /// **'Turkish'**
  String get settings_langTurkish;

  /// Under the TV guide header: the source these settings belong to. {name} is wrapped in U+2068/U+2069 (first-strong isolate).
  ///
  /// In en, this message translates to:
  /// **'For ⁨{name}⁩'**
  String settings_guideFor(String name);

  /// No description provided for @settings_epgNoUrls.
  ///
  /// In en, this message translates to:
  /// **'No guide URLs yet. Sync the source or add one.'**
  String get settings_epgNoUrls;

  /// No description provided for @settings_addEpgUrl.
  ///
  /// In en, this message translates to:
  /// **'Add guide URL'**
  String get settings_addEpgUrl;

  /// No description provided for @settings_epgUrlHint.
  ///
  /// In en, this message translates to:
  /// **'http://example.com/guide.xml.gz'**
  String get settings_epgUrlHint;

  /// No description provided for @settings_epgUrlExists.
  ///
  /// In en, this message translates to:
  /// **'This guide URL is already in the list.'**
  String get settings_epgUrlExists;

  /// No description provided for @settings_deleteEpgUrl.
  ///
  /// In en, this message translates to:
  /// **'Delete guide URL'**
  String get settings_deleteEpgUrl;

  /// No description provided for @settings_deleteEpgUrlBody.
  ///
  /// In en, this message translates to:
  /// **'Its programmes will be removed from this device.'**
  String get settings_deleteEpgUrlBody;

  /// No description provided for @settings_epgOriginXtream.
  ///
  /// In en, this message translates to:
  /// **'From the provider'**
  String get settings_epgOriginXtream;

  /// No description provided for @settings_epgOriginPlaylist.
  ///
  /// In en, this message translates to:
  /// **'From the playlist'**
  String get settings_epgOriginPlaylist;

  /// No description provided for @settings_epgOriginManual.
  ///
  /// In en, this message translates to:
  /// **'Added by you'**
  String get settings_epgOriginManual;

  /// No description provided for @settings_epgStatusNever.
  ///
  /// In en, this message translates to:
  /// **'Not loaded yet'**
  String get settings_epgStatusNever;

  /// No description provided for @settings_epgStatusOk.
  ///
  /// In en, this message translates to:
  /// **'Loaded'**
  String get settings_epgStatusOk;

  /// No description provided for @settings_epgStatusNotModified.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get settings_epgStatusNotModified;

  /// No description provided for @settings_epgStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get settings_epgStatusFailed;

  /// No description provided for @settings_epgStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get settings_epgStatusCancelled;

  /// Programmes stored for one guide URL.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No programmes} =1{1 programme} other{{count} programmes}}'**
  String settings_programmeCount(int count);

  /// When a guide URL was last downloaded in full.
  ///
  /// In en, this message translates to:
  /// **'Imported {date}'**
  String settings_epgLastImport(DateTime date);

  /// No description provided for @settings_epgOffsetHint.
  ///
  /// In en, this message translates to:
  /// **'Moves this source\'s guide times. Use it when programmes show at the wrong time.'**
  String get settings_epgOffsetHint;

  /// No description provided for @settings_epgOffsetNone.
  ///
  /// In en, this message translates to:
  /// **'No offset'**
  String get settings_epgOffsetNone;

  /// No description provided for @settings_epgOffsetEarlier.
  ///
  /// In en, this message translates to:
  /// **'30 minutes earlier'**
  String get settings_epgOffsetEarlier;

  /// No description provided for @settings_epgOffsetLater.
  ///
  /// In en, this message translates to:
  /// **'30 minutes later'**
  String get settings_epgOffsetLater;

  /// No description provided for @settings_epgRefreshNow.
  ///
  /// In en, this message translates to:
  /// **'Download the guide again now'**
  String get settings_epgRefreshNow;

  /// No description provided for @settings_epgRefreshInterval.
  ///
  /// In en, this message translates to:
  /// **'Guide refresh interval'**
  String get settings_epgRefreshInterval;

  /// How often the guide is refreshed.
  ///
  /// In en, this message translates to:
  /// **'{hours, plural, =1{Every hour} other{Every {hours} hours}}'**
  String settings_everyHours(int hours);

  /// No description provided for @settings_saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the change.'**
  String get settings_saveFailed;

  /// No description provided for @help_playerOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'The app is a player only'**
  String get help_playerOnlyTitle;

  /// No description provided for @help_playerOnlyBody.
  ///
  /// In en, this message translates to:
  /// **'IPTV Player contains no channels, playlists or provider links. It plays only the M3U links and Xtream logins you add yourself, from sources you have the right to use.'**
  String get help_playerOnlyBody;

  /// No description provided for @help_freeSourcesTitle.
  ///
  /// In en, this message translates to:
  /// **'Free legal sources'**
  String get help_freeSourcesTitle;

  /// No description provided for @help_freeSourcesBody.
  ///
  /// In en, this message translates to:
  /// **'The iptv-org project lists public links that broadcasters such as Al Arabiya, Al Jazeera, Sky News Arabia, France 24, DW and BBC Arabic publish themselves. Some links stop working or are geo-blocked, and a public link is not always cleared for use in other apps, so prefer channels hosted on the broadcasters\' own sites. The app never adds these lists for you: type a link when you add a source.'**
  String get help_freeSourcesBody;

  /// No description provided for @help_iptvOrgSaudi.
  ///
  /// In en, this message translates to:
  /// **'Saudi channels'**
  String get help_iptvOrgSaudi;

  /// No description provided for @help_iptvOrgArabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic-language channels'**
  String get help_iptvOrgArabic;

  /// No description provided for @help_addAsSource.
  ///
  /// In en, this message translates to:
  /// **'Add as source'**
  String get help_addAsSource;

  /// No description provided for @help_receiverBody.
  ///
  /// In en, this message translates to:
  /// **'Your own satellite receiver (for example Enigma2 with OpenWebif, Tvheadend or a SAT>IP tuner) can export M3U and XMLTV for the free-to-air channels you already receive. It is the cleanest legal way to get a playlist with a guide.'**
  String get help_receiverBody;

  /// No description provided for @help_officialAppsTitle.
  ///
  /// In en, this message translates to:
  /// **'Official apps'**
  String get help_officialAppsTitle;

  /// No description provided for @help_officialAppsBody.
  ///
  /// In en, this message translates to:
  /// **'Free: Aloula (the Saudi channels), Shahid\'s free tier, Thmanyah and Samsung TV Plus. Paid: Shahid VIP, TOD by beIN, stc tv and OSN+. These services work only in their own apps and don\'t give M3U links or Xtream logins, so they can\'t be added here. No licensed Saudi service sells premium channels as M3U or Xtream.'**
  String get help_officialAppsBody;

  /// No description provided for @help_warningSignsMore.
  ///
  /// In en, this message translates to:
  /// **'• Free 24-hour trials\n• Payment by transfer to a person, gift cards or crypto\n• Asks you to install the seller\'s own app or a modified copy of a known app, or to use a VPN, to get the channels'**
  String get help_warningSignsMore;

  /// No description provided for @help_legitServices.
  ///
  /// In en, this message translates to:
  /// **'Legitimate services are known broadcasters or telecom companies, with official store apps, VAT invoices and official payment methods.'**
  String get help_legitServices;

  /// No description provided for @help_updatesTitle.
  ///
  /// In en, this message translates to:
  /// **'How to install updates'**
  String get help_updatesTitle;

  /// No description provided for @help_updatesBody.
  ///
  /// In en, this message translates to:
  /// **'This app is free and is published only on its project\'s releases page; it is never sold, so don\'t get it from a seller. Download the latest version from there and install it over the current one; your sources, favorites and watch progress stay. On Android TV or Fire TV, type this link into the Downloader app. On Windows, close the app and extract the new zip into the same folder.'**
  String get help_updatesBody;

  /// No description provided for @help_downloadLink.
  ///
  /// In en, this message translates to:
  /// **'Download link'**
  String get help_downloadLink;

  /// Snack bar when a guide refresh fails as a whole.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update the guide'**
  String get guideRefreshFailed;

  /// Time left of the programme on air, in the guide's info panel.
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =0{Ending now} =1{1 min left} other{{minutes} min left}}'**
  String guideMinutesLeft(int minutes);

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'Account & sync'**
  String get accountTitle;

  /// No description provided for @accountIntro.
  ///
  /// In en, this message translates to:
  /// **'Use the same account on your phone, TV and Windows. Subscriptions and their login details, lists, channel order, favorites, viewing progress and language settings sync automatically. Your existing data is merged when you sign in.'**
  String get accountIntro;

  /// No description provided for @accountEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get accountEmail;

  /// No description provided for @accountPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get accountPassword;

  /// No description provided for @accountConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get accountConfirmPassword;

  /// No description provided for @accountSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get accountSignIn;

  /// No description provided for @accountCreate.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get accountCreate;

  /// No description provided for @accountNeedAccount.
  ///
  /// In en, this message translates to:
  /// **'New here? Create an account'**
  String get accountNeedAccount;

  /// No description provided for @accountHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get accountHaveAccount;

  /// No description provided for @accountReset.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get accountReset;

  /// No description provided for @accountResetSent.
  ///
  /// In en, this message translates to:
  /// **'If an account exists for this email, you will receive a password reset link.'**
  String get accountResetSent;

  /// No description provided for @accountSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get accountSyncNow;

  /// No description provided for @accountSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get accountSyncing;

  /// No description provided for @accountSynced.
  ///
  /// In en, this message translates to:
  /// **'Your account is up to date'**
  String get accountSynced;

  /// No description provided for @accountWaiting.
  ///
  /// In en, this message translates to:
  /// **'Ready to sync'**
  String get accountWaiting;

  /// Status line under the signed-in email on the account screen while a failure that does not clear by itself stops sync; the reason shows under Sync now.
  ///
  /// In en, this message translates to:
  /// **'Sync stopped'**
  String get accountStopped;

  /// No description provided for @accountSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get accountSignOut;

  /// No description provided for @accountLocalData.
  ///
  /// In en, this message translates to:
  /// **'Signing out pauses sync. Downloaded data stays on this device and remains linked to this account. Device performance settings stay independent.'**
  String get accountLocalData;

  /// No description provided for @accountInvalidForm.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email and a password of at least 8 characters. Password confirmation must match.'**
  String get accountInvalidForm;

  /// No description provided for @accountAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to sign in. Check your email and password and try again.'**
  String get accountAuthFailed;

  /// No description provided for @accountExists.
  ///
  /// In en, this message translates to:
  /// **'This email already has an account. Sign in instead.'**
  String get accountExists;

  /// No description provided for @accountOtherOwner.
  ///
  /// In en, this message translates to:
  /// **'This device\'s data belongs to another account. Sign in with that account to keep syncing it, or switch this device to the account you entered.'**
  String get accountOtherOwner;

  /// No description provided for @accountSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync could not finish. Your changes are saved on this device; retry when connected.'**
  String get accountSyncFailed;

  /// No description provided for @accountStorageFailed.
  ///
  /// In en, this message translates to:
  /// **'Secure sign-in storage is unavailable. Your existing data is safe. Try signing in again.'**
  String get accountStorageFailed;

  /// No description provided for @accountFileError.
  ///
  /// In en, this message translates to:
  /// **'A playlist file is missing or exceeds 32 MB. Restore it or use a playlist URL, then retry sync.'**
  String get accountFileError;

  /// No description provided for @accountNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Account sync has not been configured for this build.'**
  String get accountNotConfigured;

  /// No description provided for @accountInvalidSignIn.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email and your password.'**
  String get accountInvalidSignIn;

  /// No description provided for @accountInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get accountInvalidEmail;

  /// No description provided for @accountTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a few minutes or reset your password.'**
  String get accountTooManyAttempts;

  /// No description provided for @accountServiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the account service. Check your connection and try again.'**
  String get accountServiceUnavailable;

  /// No description provided for @accountSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in has expired. Sign in again to resume sync; your data on this device is safe.'**
  String get accountSessionExpired;

  /// Value of the Account & sync row in Settings after the sign-in expired.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get accountSignInAgain;

  /// Shown instead of accountOtherOwner when the email of the account this device's data belongs to is known. {owner} is that email, wrapped in U+2068/U+2069 (first-strong isolate) so it keeps its own direction.
  ///
  /// In en, this message translates to:
  /// **'This device\'s data belongs to ⁨{owner}⁩. Sign in with that account to keep syncing it, or switch this device to the account you entered.'**
  String accountOtherOwnerNamed(String owner);

  /// Button under the other-account message: unlinks this device from the account its data belongs to, after a confirmation, and signs in with the account just entered.
  ///
  /// In en, this message translates to:
  /// **'Switch this device to this account'**
  String get accountSwitch;

  /// No description provided for @accountSwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch this device to another account?'**
  String get accountSwitchTitle;

  /// Confirmation before switching accounts. {owner} is the email of the account this device's data belonged to, wrapped in U+2068/U+2069 (first-strong isolate).
  ///
  /// In en, this message translates to:
  /// **'This device stops syncing with ⁨{owner}⁩. Its subscriptions and their login details, lists, favorites and viewing progress stay on this device and are merged into the account you sign in with, replacing that account\'s copies of the same items. ⁨{owner}⁩ keeps its own copy, which this device no longer changes.'**
  String accountSwitchBody(String owner);

  /// accountSwitchBody for a device linked by an earlier version, which did not keep the account's email.
  ///
  /// In en, this message translates to:
  /// **'This device stops syncing with the account it was linked to. Its subscriptions and their login details, lists, favorites and viewing progress stay on this device and are merged into the account you sign in with, replacing that account\'s copies of the same items. The previous account keeps its own copy, which this device no longer changes.'**
  String get accountSwitchBodyUnnamed;

  /// No description provided for @accountSwitchConfirm.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get accountSwitchConfirm;

  /// Line under the Account & sync row in Settings while a failure that does not clear by itself stops sync.
  ///
  /// In en, this message translates to:
  /// **'Sync stopped. Open to see why.'**
  String get accountSyncStopped;

  /// Account screen, signed in, when the account database refuses this device (its access rules): sync stops until that is fixed.
  ///
  /// In en, this message translates to:
  /// **'Sync stopped: the account service refused access to your data. Your changes stay on this device. Press Sync now once the account\'s setup is fixed.'**
  String get accountSyncDenied;

  /// Account screen, signed in, for any other failure that does not clear by itself (unlike a dropped connection): sync stops until it is dealt with.
  ///
  /// In en, this message translates to:
  /// **'Sync stopped: a change on this device or in the account could not be saved. Your changes stay on this device. Press Sync now to try again; if it keeps failing, update the app on all your devices.'**
  String get accountSyncBlocked;

  /// Button in the programme info of the guide: plays the programme's channel live.
  ///
  /// In en, this message translates to:
  /// **'Watch channel'**
  String get guideWatchChannel;

  /// No description provided for @guideFilterLists.
  ///
  /// In en, this message translates to:
  /// **'My lists'**
  String get guideFilterLists;

  /// ExoPlayer view type Auto choice showing the mode picked for this device.
  ///
  /// In en, this message translates to:
  /// **'Auto ({view})'**
  String settingsExoViewAuto(String view);

  /// No description provided for @playerVideoOutput.
  ///
  /// In en, this message translates to:
  /// **'Video output'**
  String get playerVideoOutput;

  /// No description provided for @playerVideoOutputSwitched.
  ///
  /// In en, this message translates to:
  /// **'Video output: {view}'**
  String playerVideoOutputSwitched(String view);

  /// No description provided for @playerVideoOutputKeepTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep this video output?'**
  String get playerVideoOutputKeepTitle;

  /// No description provided for @playerVideoOutputKeepBody.
  ///
  /// In en, this message translates to:
  /// **'Switched to {view}. Reverting in {seconds} s if colors or picture look worse.'**
  String playerVideoOutputKeepBody(String view, int seconds);

  /// No description provided for @playerVideoOutputKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get playerVideoOutputKeep;

  /// No description provided for @playerVideoOutputRevert.
  ///
  /// In en, this message translates to:
  /// **'Revert'**
  String get playerVideoOutputRevert;

  /// No description provided for @player_statsHdrDisplay.
  ///
  /// In en, this message translates to:
  /// **'HDR display'**
  String get player_statsHdrDisplay;

  /// No description provided for @playerSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get playerSleepTimer;

  /// No description provided for @playerSleepOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get playerSleepOff;

  /// No description provided for @playerSleepMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String playerSleepMinutes(int minutes);

  /// No description provided for @playerSleepEndOfProgramme.
  ///
  /// In en, this message translates to:
  /// **'End of current programme'**
  String get playerSleepEndOfProgramme;

  /// No description provided for @playerSleepSet.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer set for {minutes} min'**
  String playerSleepSet(int minutes);

  /// No description provided for @playerSleepSetProgramme.
  ///
  /// In en, this message translates to:
  /// **'Playback will stop at the end of this programme'**
  String get playerSleepSetProgramme;

  /// No description provided for @playerSleepCancelled.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer off'**
  String get playerSleepCancelled;

  /// No description provided for @playerSleepStillWatchingTitle.
  ///
  /// In en, this message translates to:
  /// **'Still watching?'**
  String get playerSleepStillWatchingTitle;

  /// No description provided for @playerSleepStillWatchingBody.
  ///
  /// In en, this message translates to:
  /// **'Playback will stop in {seconds} s.'**
  String playerSleepStillWatchingBody(int seconds);

  /// No description provided for @playerSleepKeepWatching.
  ///
  /// In en, this message translates to:
  /// **'Keep watching'**
  String get playerSleepKeepWatching;

  /// No description provided for @playerSleepStopNow.
  ///
  /// In en, this message translates to:
  /// **'Stop now'**
  String get playerSleepStopNow;

  /// No description provided for @playerSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get playerSpeed;

  /// No description provided for @playerSpeedNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal (1x)'**
  String get playerSpeedNormal;

  /// No description provided for @multiviewSaveLayout.
  ///
  /// In en, this message translates to:
  /// **'Save layout'**
  String get multiviewSaveLayout;

  /// No description provided for @multiviewOpenLayout.
  ///
  /// In en, this message translates to:
  /// **'Saved layouts'**
  String get multiviewOpenLayout;

  /// No description provided for @multiviewSaveLayoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Save multiview layout'**
  String get multiviewSaveLayoutTitle;

  /// No description provided for @multiviewLayoutNameHint.
  ///
  /// In en, this message translates to:
  /// **'Layout name'**
  String get multiviewLayoutNameHint;

  /// No description provided for @multiviewLayoutSaved.
  ///
  /// In en, this message translates to:
  /// **'Layout saved'**
  String get multiviewLayoutSaved;

  /// No description provided for @multiviewLayoutDeleted.
  ///
  /// In en, this message translates to:
  /// **'Layout deleted'**
  String get multiviewLayoutDeleted;

  /// No description provided for @multiviewNoSavedLayouts.
  ///
  /// In en, this message translates to:
  /// **'No saved layouts yet.'**
  String get multiviewNoSavedLayouts;

  /// No description provided for @multiviewLayoutChannelCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 channel} other{{count} channels}}'**
  String multiviewLayoutChannelCount(int count);

  /// No description provided for @multiviewLayoutMissingChannels.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 channel is no longer available} other{{count} channels are no longer available}}'**
  String multiviewLayoutMissingChannels(int count);

  /// No description provided for @multiviewDeleteLayout.
  ///
  /// In en, this message translates to:
  /// **'Delete layout'**
  String get multiviewDeleteLayout;

  /// No description provided for @multiviewLayoutEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add at least one channel before saving.'**
  String get multiviewLayoutEmpty;

  /// No description provided for @updateCheckTitle.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get updateCheckTitle;

  /// No description provided for @updateDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'App update'**
  String get updateDialogTitle;

  /// No description provided for @updateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get updateChecking;

  /// No description provided for @updateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You are using the latest official version.'**
  String get updateUpToDate;

  /// Short badge shown on the Check for updates row in Settings when a newer official release is found. {version} is wrapped in U+2068/U+2069.
  ///
  /// In en, this message translates to:
  /// **'Update available: ⁨{version}⁩'**
  String updateAvailableBadge(String version);

  /// No description provided for @updateCurrentVersion.
  ///
  /// In en, this message translates to:
  /// **'Current version: ⁨{version}⁩'**
  String updateCurrentVersion(String version);

  /// No description provided for @updateLatestVersion.
  ///
  /// In en, this message translates to:
  /// **'Latest version: ⁨{version}⁩'**
  String updateLatestVersion(String version);

  /// No description provided for @updateReleaseNotes.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get updateReleaseNotes;

  /// No description provided for @updateNoReleaseNotes.
  ///
  /// In en, this message translates to:
  /// **'No release notes provided.'**
  String get updateNoReleaseNotes;

  /// No description provided for @updatePackageInfo.
  ///
  /// In en, this message translates to:
  /// **'Package: ⁨{file}⁩ (⁨{size}⁩)'**
  String updatePackageInfo(String file, String size);

  /// No description provided for @updateDownloadAction.
  ///
  /// In en, this message translates to:
  /// **'Download update'**
  String get updateDownloadAction;

  /// No description provided for @updateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading update…'**
  String get updateDownloading;

  /// No description provided for @updateDownloadProgress.
  ///
  /// In en, this message translates to:
  /// **'⁨{received}⁩ / ⁨{total}⁩'**
  String updateDownloadProgress(String received, String total);

  /// No description provided for @updateDownloadCancelled.
  ///
  /// In en, this message translates to:
  /// **'Download cancelled.'**
  String get updateDownloadCancelled;

  /// No description provided for @updateVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying SHA-256 checksum…'**
  String get updateVerifying;

  /// No description provided for @updateReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Update verified and ready to install'**
  String get updateReadyTitle;

  /// No description provided for @updateReadyBody.
  ///
  /// In en, this message translates to:
  /// **'The official package checksum matched. Confirm below to open the Android installer. Your sources, lists, favorites and watch progress stay untouched.'**
  String get updateReadyBody;

  /// No description provided for @updateInstallAction.
  ///
  /// In en, this message translates to:
  /// **'Install update'**
  String get updateInstallAction;

  /// No description provided for @updatePermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow installing updates'**
  String get updatePermissionTitle;

  /// No description provided for @updatePermissionBody.
  ///
  /// In en, this message translates to:
  /// **'Android requires permission to install updates from this app. Open Settings, allow installs from this source, then return here to confirm installation.'**
  String get updatePermissionBody;

  /// No description provided for @updatePermissionSettingsAction.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get updatePermissionSettingsAction;

  /// No description provided for @updatePermissionSettingsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the permission screen automatically. Enable “Install unknown apps” for this app in your device Settings, then press Install update.'**
  String get updatePermissionSettingsUnavailable;

  /// No description provided for @updatePermissionGrantedNote.
  ///
  /// In en, this message translates to:
  /// **'Permission granted. Press Install update to open the Android installer.'**
  String get updatePermissionGrantedNote;

  /// No description provided for @updateLaunchingInstaller.
  ///
  /// In en, this message translates to:
  /// **'Opening Android installer…'**
  String get updateLaunchingInstaller;

  /// No description provided for @updateInstallerOpenedBody.
  ///
  /// In en, this message translates to:
  /// **'The Android installer has been opened. Confirm the system prompt to complete the update.'**
  String get updateInstallerOpenedBody;

  /// No description provided for @updateOpenInstallerAgain.
  ///
  /// In en, this message translates to:
  /// **'Open installer again'**
  String get updateOpenInstallerAgain;

  /// No description provided for @updateWindowsNotice.
  ///
  /// In en, this message translates to:
  /// **'Installing here isn\'t possible because the app\'s folder can\'t be changed (for example under Program Files). Download the latest zip from the official GitHub Releases page, close the app, and extract it into the same folder.'**
  String get updateWindowsNotice;

  /// No description provided for @updateOfficialReleasesLabel.
  ///
  /// In en, this message translates to:
  /// **'Official GitHub Releases'**
  String get updateOfficialReleasesLabel;

  /// No description provided for @updateCheckAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get updateCheckAgain;

  /// No description provided for @updateErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach GitHub Releases. Check your connection and try again.'**
  String get updateErrorNetwork;

  /// No description provided for @updateErrorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'GitHub temporarily rate-limited update checks. Try again in a few minutes.'**
  String get updateErrorRateLimited;

  /// No description provided for @updateErrorInvalidRelease.
  ///
  /// In en, this message translates to:
  /// **'The release information from GitHub could not be verified.'**
  String get updateErrorInvalidRelease;

  /// No description provided for @updateErrorUntrustedUrl.
  ///
  /// In en, this message translates to:
  /// **'Blocked an untrusted download link or redirect.'**
  String get updateErrorUntrustedUrl;

  /// No description provided for @updateErrorNoCompatibleAsset.
  ///
  /// In en, this message translates to:
  /// **'No compatible official APK was found for this device in the latest release.'**
  String get updateErrorNoCompatibleAsset;

  /// No description provided for @updateErrorChecksumMissing.
  ///
  /// In en, this message translates to:
  /// **'The release is missing a SHA-256 checksum for this package, so the update was blocked.'**
  String get updateErrorChecksumMissing;

  /// No description provided for @updateErrorChecksumMalformed.
  ///
  /// In en, this message translates to:
  /// **'The release checksum file is malformed, so the update was blocked.'**
  String get updateErrorChecksumMalformed;

  /// No description provided for @updateErrorChecksumMismatch.
  ///
  /// In en, this message translates to:
  /// **'The downloaded file failed SHA-256 verification and was deleted.'**
  String get updateErrorChecksumMismatch;

  /// No description provided for @updateErrorSizeLimit.
  ///
  /// In en, this message translates to:
  /// **'The update file size exceeded safety limits and was rejected.'**
  String get updateErrorSizeLimit;

  /// No description provided for @updateErrorStorage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t write the update file to temporary storage. Check free space and try again.'**
  String get updateErrorStorage;

  /// No description provided for @updateErrorUnsupported.
  ///
  /// In en, this message translates to:
  /// **'In-app installation is not supported on this platform.'**
  String get updateErrorUnsupported;

  /// No description provided for @updateErrorPackageMismatch.
  ///
  /// In en, this message translates to:
  /// **'The downloaded APK does not match this app\'s package ID and was rejected.'**
  String get updateErrorPackageMismatch;

  /// No description provided for @updateErrorDowngrade.
  ///
  /// In en, this message translates to:
  /// **'The downloaded APK has an older build number than the installed app.'**
  String get updateErrorDowngrade;

  /// No description provided for @updateErrorInstallFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the Android package installer on this device.'**
  String get updateErrorInstallFailed;

  /// Split screen: keeps the sound on this tile whichever tile is selected (tile button, remote options, P key).
  ///
  /// In en, this message translates to:
  /// **'Pin audio to this tile'**
  String get multiviewPinAudio;

  /// Split screen: the sound follows the selected tile again.
  ///
  /// In en, this message translates to:
  /// **'Unpin audio'**
  String get multiviewPinRelease;

  /// Split screen: message and remote hint while the sound is pinned to a tile.
  ///
  /// In en, this message translates to:
  /// **'Audio pinned to tile {tile}'**
  String multiviewPinSet(int tile);

  /// No description provided for @multiviewPinCleared.
  ///
  /// In en, this message translates to:
  /// **'Audio follows the selected tile'**
  String get multiviewPinCleared;

  /// No description provided for @multiviewPinEnded.
  ///
  /// In en, this message translates to:
  /// **'The pinned tile stopped. Audio follows the selected tile.'**
  String get multiviewPinEnded;

  /// Reminder prompt, third action: opens the reminded channel next to the live channel playing, in the split screen.
  ///
  /// In en, this message translates to:
  /// **'Open beside current'**
  String get multiviewPinBeside;

  /// No description provided for @multiviewPinBesideNote.
  ///
  /// In en, this message translates to:
  /// **'“Open beside current” keeps the channel you are watching, with its sound, and shows this one next to it.'**
  String get multiviewPinBesideNote;

  /// No description provided for @multiviewPinBesideNoteChannel.
  ///
  /// In en, this message translates to:
  /// **'“Open beside current” keeps ⁨{channel}⁩ playing with its sound and shows this channel next to it.'**
  String multiviewPinBesideNoteChannel(String channel);

  /// Guide: page listing guide programmes that name the user’s saved teams and competitions, from every source.
  ///
  /// In en, this message translates to:
  /// **'My matches'**
  String get matchesTitle;

  /// No description provided for @matchesEditKeywords.
  ///
  /// In en, this message translates to:
  /// **'Teams & competitions'**
  String get matchesEditKeywords;

  /// No description provided for @matchesEditKeywordsCount.
  ///
  /// In en, this message translates to:
  /// **'Teams & competitions ({count})'**
  String matchesEditKeywordsCount(int count);

  /// No description provided for @matchesKeywordHint.
  ///
  /// In en, this message translates to:
  /// **'Team or competition name'**
  String get matchesKeywordHint;

  /// No description provided for @matchesKeywordExample.
  ///
  /// In en, this message translates to:
  /// **'For example: Al Hilal, الاتحاد, Champions League'**
  String get matchesKeywordExample;

  /// No description provided for @matchesKeywordRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove ⁨{keyword}⁩'**
  String matchesKeywordRemove(String keyword);

  /// No description provided for @matchesKeywordInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a name of 2 to 60 characters.'**
  String get matchesKeywordInvalid;

  /// No description provided for @matchesKeywordDuplicate.
  ///
  /// In en, this message translates to:
  /// **'That name is already in your list.'**
  String get matchesKeywordDuplicate;

  /// No description provided for @matchesKeywordFull.
  ///
  /// In en, this message translates to:
  /// **'You can save up to {count} names. Remove one first.'**
  String matchesKeywordFull(int count);

  /// No description provided for @matchesKeywordsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No teams or competitions saved yet.'**
  String get matchesKeywordsEmpty;

  /// No description provided for @matchesLocalNote.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device only (not synced to your account). Matches are found in the TV guide already downloaded for all your sources. Names are matched as they are written in the guide, so add both the Arabic and the English spelling if your guides use both.'**
  String get matchesLocalNote;

  /// No description provided for @matchesEmptyKeywords.
  ///
  /// In en, this message translates to:
  /// **'Add your favorite teams or competitions to see their matches from the TV guide of all your sources.'**
  String get matchesEmptyKeywords;

  /// No description provided for @matchesNoGuide.
  ///
  /// In en, this message translates to:
  /// **'No TV guide has been downloaded yet. Refresh the guide, or add a guide URL in Settings.'**
  String get matchesNoGuide;

  /// No description provided for @matchesEmptyResults.
  ///
  /// In en, this message translates to:
  /// **'No matches found for your teams and competitions in this period.'**
  String get matchesEmptyResults;

  /// No description provided for @matchesRangeWeek.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get matchesRangeWeek;

  /// No description provided for @matchesChannelsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 channel} other{{count} channels}}'**
  String matchesChannelsCount(int count);

  /// No description provided for @matchesChooseChannel.
  ///
  /// In en, this message translates to:
  /// **'Choose a channel'**
  String get matchesChooseChannel;

  /// No description provided for @matchesReminderNote.
  ///
  /// In en, this message translates to:
  /// **'Reminders alert only while the app is open.'**
  String get matchesReminderNote;

  /// No description provided for @matchesTruncated.
  ///
  /// In en, this message translates to:
  /// **'Only the soonest matches are shown. Use more specific names to narrow the list.'**
  String get matchesTruncated;

  /// No description provided for @matchesReload.
  ///
  /// In en, this message translates to:
  /// **'Update list'**
  String get matchesReload;

  /// No description provided for @matchesSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'The TV guide could not be read.'**
  String get matchesSearchFailed;

  /// No description provided for @fixturesTitle.
  ///
  /// In en, this message translates to:
  /// **'Matches'**
  String get fixturesTitle;

  /// No description provided for @fixturesTopCompetitions.
  ///
  /// In en, this message translates to:
  /// **'Top competitions'**
  String get fixturesTopCompetitions;

  /// No description provided for @fixturesAllCompetitions.
  ///
  /// In en, this message translates to:
  /// **'All competitions'**
  String get fixturesAllCompetitions;

  /// No description provided for @fixturesRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get fixturesRefresh;

  /// No description provided for @fixturesUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String fixturesUpdated(String time);

  /// No description provided for @fixturesLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading the week\'s matches…'**
  String get fixturesLoading;

  /// No description provided for @fixturesFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update the schedule. Showing the last saved one.'**
  String get fixturesFailed;

  /// No description provided for @fixturesFailedEmpty.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download the match schedule. Check your internet connection.'**
  String get fixturesFailedEmpty;

  /// No description provided for @fixturesEmptyDay.
  ///
  /// In en, this message translates to:
  /// **'No matches on this day.'**
  String get fixturesEmptyDay;

  /// No description provided for @fixturesEmptyDayTop.
  ///
  /// In en, this message translates to:
  /// **'No matches in the top competitions on this day.'**
  String get fixturesEmptyDayTop;

  /// No description provided for @fixturesLive.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get fixturesLive;

  /// No description provided for @fixturesFinished.
  ///
  /// In en, this message translates to:
  /// **'FT'**
  String get fixturesFinished;

  /// No description provided for @fixturesOff.
  ///
  /// In en, this message translates to:
  /// **'Postponed'**
  String get fixturesOff;

  /// No description provided for @fixturesOtherCompetitions.
  ///
  /// In en, this message translates to:
  /// **'Other competitions'**
  String get fixturesOtherCompetitions;

  /// No description provided for @fixturesFavoriteSection.
  ///
  /// In en, this message translates to:
  /// **'Your teams'**
  String get fixturesFavoriteSection;

  /// No description provided for @fixturesSourceNote.
  ///
  /// In en, this message translates to:
  /// **'Schedule from ESPN, refreshed automatically every day and during live matches. Times are in this device\'s time zone. Channels are found in your sources\' TV guide and channel names.'**
  String get fixturesSourceNote;

  /// No description provided for @fixturesChannelsSearching.
  ///
  /// In en, this message translates to:
  /// **'Finding channels…'**
  String get fixturesChannelsSearching;

  /// No description provided for @fixturesChannelsConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Showing this match (TV guide or channel name)'**
  String get fixturesChannelsConfirmed;

  /// No description provided for @fixturesChannelsLikely.
  ///
  /// In en, this message translates to:
  /// **'May show it (one team in the TV guide)'**
  String get fixturesChannelsLikely;

  /// No description provided for @fixturesChannelsInternational.
  ///
  /// In en, this message translates to:
  /// **'Carries the competition in other countries (not confirmed)'**
  String get fixturesChannelsInternational;

  /// No description provided for @fixturesChannelsBroadcaster.
  ///
  /// In en, this message translates to:
  /// **'Usual broadcaster in the region (not confirmed until the TV guide lists the match)'**
  String get fixturesChannelsBroadcaster;

  /// No description provided for @fixturesChannelsNone.
  ///
  /// In en, this message translates to:
  /// **'No channel for this match was found in your sources. Your TV guide may not name the teams.'**
  String get fixturesChannelsNone;

  /// No description provided for @fixturesChannelsFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t search for channels.'**
  String get fixturesChannelsFailed;

  /// No description provided for @castTitle.
  ///
  /// In en, this message translates to:
  /// **'Cast to TV'**
  String get castTitle;

  /// No description provided for @castSearching.
  ///
  /// In en, this message translates to:
  /// **'Looking for TVs on this Wi-Fi…'**
  String get castSearching;

  /// No description provided for @castNoDevices.
  ///
  /// In en, this message translates to:
  /// **'No TV found. Make sure the TV is on and connected to the same Wi-Fi as this device.'**
  String get castNoDevices;

  /// No description provided for @castSearchAgain.
  ///
  /// In en, this message translates to:
  /// **'Search again'**
  String get castSearchAgain;

  /// No description provided for @castKindChromecast.
  ///
  /// In en, this message translates to:
  /// **'Chromecast / Google TV'**
  String get castKindChromecast;

  /// No description provided for @castKindDlna.
  ///
  /// In en, this message translates to:
  /// **'Smart TV (DLNA)'**
  String get castKindDlna;

  /// No description provided for @castNowOn.
  ///
  /// In en, this message translates to:
  /// **'Now casting to {name}'**
  String castNowOn(String name);

  /// No description provided for @castNothing.
  ///
  /// In en, this message translates to:
  /// **'Wait for the stream to start, then cast it.'**
  String get castNothing;

  /// No description provided for @castConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to {name}…'**
  String castConnecting(String name);

  /// No description provided for @castLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading on the TV…'**
  String get castLoading;

  /// No description provided for @castPlayingOn.
  ///
  /// In en, this message translates to:
  /// **'Playing on {name}'**
  String castPlayingOn(String name);

  /// No description provided for @castPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get castPaused;

  /// No description provided for @castIdle.
  ///
  /// In en, this message translates to:
  /// **'The TV stopped playing'**
  String get castIdle;

  /// No description provided for @castFailed.
  ///
  /// In en, this message translates to:
  /// **'The TV couldn\'t play this stream.'**
  String get castFailed;

  /// No description provided for @castFailedHint.
  ///
  /// In en, this message translates to:
  /// **'Some TVs can\'t play some IPTV streams, and the TV must reach your provider directly. Try again, try another TV, or play it here.'**
  String get castFailedHint;

  /// No description provided for @castRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get castRetry;

  /// No description provided for @castPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get castPause;

  /// No description provided for @castResume.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get castResume;

  /// No description provided for @castVolumeDown.
  ///
  /// In en, this message translates to:
  /// **'Volume down'**
  String get castVolumeDown;

  /// No description provided for @castVolumeUp.
  ///
  /// In en, this message translates to:
  /// **'Volume up'**
  String get castVolumeUp;

  /// No description provided for @castStop.
  ///
  /// In en, this message translates to:
  /// **'Stop casting'**
  String get castStop;

  /// No description provided for @castPlayHere.
  ///
  /// In en, this message translates to:
  /// **'Play on this device'**
  String get castPlayHere;

  /// No description provided for @castLeaveNote.
  ///
  /// In en, this message translates to:
  /// **'You can leave this page: the TV keeps playing. Your phone becomes the remote.'**
  String get castLeaveNote;

  /// No description provided for @castEnded.
  ///
  /// In en, this message translates to:
  /// **'Nothing is casting.'**
  String get castEnded;

  /// No description provided for @updateReadyBodyWindows.
  ///
  /// In en, this message translates to:
  /// **'The official package checksum matched. Press Install and restart: the app closes, updates itself and opens again in a few seconds. Your sources, lists, favorites and watch progress stay untouched.'**
  String get updateReadyBodyWindows;

  /// No description provided for @updateDownloadInstallAction.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get updateDownloadInstallAction;

  /// No description provided for @updateInstallRestartAction.
  ///
  /// In en, this message translates to:
  /// **'Install and restart'**
  String get updateInstallRestartAction;

  /// No description provided for @updateOpenDownloadPage.
  ///
  /// In en, this message translates to:
  /// **'Open download page'**
  String get updateOpenDownloadPage;

  /// No description provided for @updateWindowsRestartNote.
  ///
  /// In en, this message translates to:
  /// **'The app downloads the update, checks it, then closes and reopens on the new version.'**
  String get updateWindowsRestartNote;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
