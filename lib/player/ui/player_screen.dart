import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/form_factor.dart';
import '../../app/providers.dart';
import '../../core/db/queries/player_ui_queries.dart';
import '../../core/net/redact.dart';
import '../../core/platform/window_fullscreen.dart';
import '../../core/time/clock.dart';
import '../../epg/epg_providers.dart';
import '../../features/cast/cast_controller.dart';
import '../../features/cast/cast_models.dart';
import '../../features/cast/cast_screen.dart';
import '../../features/channel_lists/channel_list_dialogs.dart';
import '../../features/companion/companion_screen.dart';
import '../../features/companion/companion_service.dart';
import '../../features/diagnostics/providers.dart';
import '../../features/live/channel_source.dart';
import '../../features/live/live_models.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../sources/models.dart';
import '../../theme/tokens.dart';
import '../../tv/dpad_shortcuts.dart';
import '../../tv/focus_watchdog.dart';
import '../../tv/key_repeat.dart';
import '../../widgets/bidi_text.dart';
import '../channel_alternatives.dart';
import '../channel_video_preferences.dart';
import '../connection_budget.dart';
import '../detach/detached_windows.dart';
import '../engine/engine_factory.dart' show VideoViewType;
import '../engine/player_engine.dart';
import '../multiview/multiview_handoff.dart';
import '../multiview/multiview_screen.dart';
import '../multiview/multiview_tile.dart';
import '../player_providers.dart';
import '../session/playback_controller.dart';
import 'android_picture_in_picture.dart';
import 'channel_panel.dart';
import 'paged_zapper.dart';
import 'play_request.dart';
import 'player_dialogs.dart';
import 'player_format.dart';
import 'player_overlays.dart';
import 'player_route.dart';
import 'player_session.dart';
import 'seek_accumulator.dart';
import 'sleep_timer.dart';
import 'video_output_trial.dart';

/// Playback speed multipliers offered for VOD items.
const _kVodSpeeds = [0.75, 1.0, 1.25, 1.5, 2.0];

/// Actions of the OSD and the Menu-key options list.
enum PlayerAction {
  channels,
  alternatives,

  /// Desktop live: plays the channel in a window of its own.
  detach,

  /// Desktop or Android TV live: the split screen ([MultiViewScreen]) with the channel
  /// in its first tile.
  split,
  pictureInPicture,
  audio,
  subtitles,
  aspect,
  speed,
  favorite,
  addToList,
  switchPlayer,
  videoOutput,
  sleepTimer,
  guide,
  stats,
}

/// Fullscreen player for live channels, movies and episodes.
///
/// * Video from the engine ([PlaybackController.buildView]) with the item's
///   aspect ratio (saved per channel, default from Settings).
/// * Live: channel banner, number entry, zapping (Up/Down, CH+/CH-,
///   PageUp/PageDown) within the request's list, OSD with now/next, clock
///   and Channels, Audio, Subtitles, Aspect, Favourite, Add to list, Switch
///   player, Guide, Stats.
/// * Live channel panel ([ChannelPanel]; OK, the Channels button or
///   option): the Live screen's lists and channels beside the playing
///   video. Picking a channel tunes it like a zap and makes its list the
///   zapping list ([PlayerSession.tuneTo]); Back, a click beside it or 15 s
///   without input close it.
/// * VOD: OSD with an LTR seek bar, ±10 s seeking (accelerating while held,
///   one seek 600 ms after the last press), FF/RW ±30 s, the resume prompt
///   and the next-episode countdown.
/// * Reconnect banner, failure card (Retry, Try other format, Copy report),
///   stats overlay. Back only through [PopScope]: it closes the channel
///   panel and hides the OSD first.
/// * Phones: tap toggles the OSD, double-tap seeks, landscape is forced
///   while the player is open. TVs never touch the orientation.
/// * Desktop: the window turns truly fullscreen (no title bar, over the
///   taskbar) while the player is open, unless the user last chose a
///   window; the fullscreen button, F, F11 and double clicks toggle it and
///   Escape leaves it. Moving the mouse shows the OSD; the cursor hides
///   with it. Live channels can be detached (Separate window, D) into a
///   window of their own ([DetachedWindows]): the player closes, and only
///   once its stream is stopped does the window open it. Split screen (S)
///   hands the channel over to the first tile of a [MultiViewScreen] the
///   same way. Tab never takes the keyboard away from the player, and a
///   click gives it back should it have gone elsewhere.
/// * Closing (Back, D, S) frees the player's place in the connection
///   budget at once, but its stream counts against its source until it
///   has stopped ([ConnectionDrains]), and after D or S until the window
///   or the tile has it.
/// * Phones and desktop: the OSD's top bar has a Back button.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key, required this.request});

  final PlayRequest request;

  /// The OSD hides after this long without a key press.
  static const osdTimeout = Duration(seconds: 5);

  /// The channel panel closes after this long without a key press or
  /// mouse or touch activity.
  static const panelTimeout = Duration(seconds: 15);

  /// How long the channel banner stays after zapping or opening.
  static const bannerTimeout = Duration(seconds: 4);

  /// Seek step of Left/Right (and phone double taps).
  static const seekStep = Duration(seconds: 10);

  /// Seek step of the FF/RW keys.
  static const fastSeekStep = Duration(seconds: 30);

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  late final ProviderSubscription<PlaybackController> _controllerSub;
  late final PlaybackController _controller;
  late final PlayerSession _session;
  late final SeekAccumulator _seek;
  late final AppLifecycleListener _lifecycle;

  /// Whether the engine is playing (the play/pause button follows it
  /// without rebuilding the whole screen on every position update).
  final _playing = ValueNotifier<bool>(false);
  late final Clock _clock;
  StreamSubscription<bool>? _onlineSub;

  final _rootNode = FocusNode(debugLabel: 'player');
  final _osdFirstNode = FocusNode(debugLabel: 'player:osd-first');
  final _seekBarNode = FocusNode(debugLabel: 'player:seek-bar');
  final _retryNode = FocusNode(debugLabel: 'player:retry');
  final _resumeNode = FocusNode(debugLabel: 'player:resume');
  final _nextNode = FocusNode(debugLabel: 'player:next-episode');
  final _sleepKeepNode = FocusNode(debugLabel: 'player:sleep-keep');
  final _videoTrialNode = FocusNode(debugLabel: 'player:video-trial-keep');

  late final SleepTimerController _sleepTimer;
  late final VideoOutputTrialOverride _videoTrialOverride;
  VideoOutputTrialTimer? _videoTrial;
  ExoViewType? _videoTrialTarget;
  String? _videoTrialViewLabel;
  bool _videoTrialSwitching = false;
  bool _videoTrialForChannel = false;
  PlayerItemKey? _videoTrialItem;
  bool _findingAlternatives = false;
  VoidCallback? _unregisterCompanion;
  late final PlayerSplitHandoffRegistry _splitRegistry;

  bool _osdVisible = false;

  /// The OSD shows without having taken focus (the mouse showed it): keys
  /// act as if it were hidden while focus stays on the player.
  bool _osdByMouse = false;
  bool _statsVisible = false;
  bool _bannerVisible = false;
  Timer? _osdTimer;
  Timer? _bannerTimer;

  final _panel = GlobalKey<ChannelPanelState>();
  bool _panelVisible = false;
  Timer? _panelTimer;

  /// Bumped when the panel closes or a channel is picked in it: a pick
  /// still reading its list's zapping keys is dropped.
  int _panelTuneSeq = 0;
  int _dialogs = 0;
  bool _exiting = false;

  bool _failureShown = false;
  bool _resumeShown = false;
  bool _countdownShown = false;
  bool _sleepActive = false;
  bool _sleepWarningShown = false;
  bool _videoTrialShown = false;

  ValueListenable<ZapView>? _zapPreview;
  FocusWatchdogState? _watchdog;
  bool _depsReady = false;
  bool _landscapeLocked = false;
  AndroidPictureInPicture? _pip;
  bool _inPip = false;
  bool _hidden = false;

  DateTime? _seekHeldSince;
  DateTime? _lastSeekRepeat;
  double? _doubleTapFraction;

  /// The phone player holding the landscape lock. A closing player gives
  /// the orientation back only while it still holds it, so it never undoes
  /// the lock of a player opened during its exit transition.
  static Object? _orientationOwner;

  /// The player reported as fullscreen playback (guide imports wait for it
  /// on Lite devices), with the same hand-over rule as the orientation.
  static Object? _fullscreenOwner;
  late final FullscreenPlayback _fullscreen;

  /// The connection budget's record of this player, handed over the same
  /// way.
  late final MainPlayerSource _mainPlayer;

  /// The app's streams still stopping: the one this player gives up counts
  /// there until it has stopped ([_beginExit]).
  late final ConnectionDrains _drains;

  /// The desktop window ([playerWindowProvider]); null on Android.
  WindowFullscreen? _window;

  /// This player's hold on the window's fullscreen, handed over like the
  /// orientation (also to the split screen).
  late final WindowFullscreenHold _windowHold;
  bool get _windowFullscreen => _windowHold.isOn;

  /// Mouse moves are ignored for a moment after the window changed size:
  /// Windows reports one when the window moves under a still cursor.
  bool _hoverMuted = false;
  Timer? _hoverMuteTimer;

  bool get _failed =>
      _controller.phase == PlaybackPhase.failed || _session.error != null;

  @override
  void initState() {
    super.initState();
    _clock = ref.read(clockProvider);
    _controllerSub = ref.listenManual(playbackControllerProvider, (_, _) {});
    _controller = _controllerSub.read();
    _session = PlayerSession(
      request: widget.request,
      controller: _controller,
      db: ref.read(databaseProvider),
      loadSource: ref.read(playerSourceLoaderProvider),
      settings: () => ref.read(settingsProvider),
      clock: _clock,
      onChannelPlayed: ref.read(onChannelPlayedProvider),
      log: ref.read(ringLogProvider),
    )..addListener(_onSessionChanged);
    _controller.addListener(_onControllerChanged);
    _controller.state.addListener(_onPlaybackState);
    _seek = SeekAccumulator(
      onCommit: (target) => unawaited(_controller.seek(target)),
    )..addListener(_rebuild);
    _sleepTimer = SleepTimerController(
      onExpired: _onSleepExpired,
      clock: _clock,
    )..addListener(_onSleepChanged);
    _videoTrialOverride = ref.read(videoOutputTrialOverrideProvider.notifier);
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    HardwareKeyboard.instance.addHandler(_onAnyKey);
    _onlineSub = ref.read(playerOnlineProvider)?.listen(_controller.setOnline);
    _fullscreen = ref.read(fullscreenPlaybackProvider.notifier);
    _mainPlayer = ref.read(mainPlayerSourceProvider.notifier);
    _drains = ref.read(connectionDrainsProvider.notifier);
    _fullscreenOwner = this;
    // Not while the route is being built.
    scheduleMicrotask(() {
      if (!identical(_fullscreenOwner, this)) return;
      _fullscreen.set(true);
      // Takes over from openPlayer, which held it until now.
      _mainPlayer.hold(this, widget.request.sourceId);
    });
    _window = ref.read(playerWindowProvider);
    _windowHold = WindowFullscreenHold(_window);
    if (ref.read(playerOpensFullscreenProvider)) _setWindowFullscreen(true);
    // New guide data: the banner and OSD read now/next again.
    ref.listenManual<GuideRefreshStatus>(
      guideRefreshProvider(widget.request.sourceId),
      (previous, next) {
        if (next is GuideRefreshDone && previous is! GuideRefreshDone) {
          _session.reloadGuide();
        }
      },
    );
    _splitRegistry = ref.read(playerSplitHandoffProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _exiting) return;
      _splitRegistry.register(
        this,
        PlayerSplitHandoff(
          current: () =>
              mounted && _canSplit ? _currentMultiViewChannel() : null,
          openBeside: (beside) => _splitScreen(beside: beside),
        ),
      );
    });
    _unregisterCompanion = ref
        .read(companionServiceProvider)
        .register(
          CompanionPlaybackBinding(
            request: () => _session.request,
            position: () => _controller.state.value.position,
            control: _companionControl,
            stop: _stopForCompanion,
            play: _playFromCompanion,
          ),
        );
    unawaited(_session.start());
    _bannerVisible = true;
    _bannerTimer = Timer(PlayerScreen.bannerTimeout, () {
      if (mounted) setState(() => _bannerVisible = false);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final watchdog = FocusWatchdog.maybeOf(context);
    if (watchdog != _watchdog) {
      _watchdog?.unregister(_rootNode);
      _watchdog = watchdog?..register(_rootNode);
    }
    final caps = ref.read(deviceCapsProvider);
    final mobilePip =
        !kIsWeb &&
        ref.read(targetPlatformProvider) == TargetPlatform.android &&
        FormFactorScope.of(context) == FormFactor.phone &&
        !caps.isTv &&
        caps.pictureInPicture;
    if (mobilePip) {
      _pip ??= AndroidPictureInPicture((active) {
        if (mounted && !_exiting) setState(() => _inPip = active);
      });
    } else {
      _pip?.dispose();
      _pip = null;
      _inPip = false;
    }
    if (!_depsReady) {
      _depsReady = true;
      if (FormFactorScope.of(context) == FormFactor.phone) _lockLandscape();
    }
  }

  @override
  void dispose() {
    _unregisterCompanion?.call();
    final registry = _splitRegistry;
    scheduleMicrotask(() => registry.unregister(this));
    _pip?.dispose();
    _lifecycle.dispose();
    HardwareKeyboard.instance.removeHandler(_onAnyKey);
    _osdTimer?.cancel();
    _bannerTimer?.cancel();
    _panelTimer?.cancel();
    unawaited(_onlineSub?.cancel());
    _watchdog?.unregister(_rootNode);
    _zapPreview?.removeListener(_onZapPreview);
    _session
      ..removeListener(_onSessionChanged)
      ..dispose();
    _controller.removeListener(_onControllerChanged);
    _controller.state.removeListener(_onPlaybackState);
    _playing.dispose();
    _seek.dispose();
    _sleepTimer
      ..removeListener(_onSleepChanged)
      ..dispose();
    final hadTrial = _videoTrial != null || _videoTrialTarget != null;
    _dismissVideoTrial();
    if (hadTrial) {
      final override = _videoTrialOverride;
      scheduleMicrotask(() => override.set(null));
    }
    for (final node in [
      _rootNode,
      _osdFirstNode,
      _seekBarNode,
      _retryNode,
      _resumeNode,
      _nextNode,
      _sleepKeepNode,
      _videoTrialNode,
    ]) {
      node.dispose();
    }
    _releaseOrientation();
    _releaseFullscreen(later: true);
    _setWindowFullscreen(false);
    _hoverMuteTimer?.cancel();
    _controllerSub.close();
    super.dispose();
  }

  /// Ends the fullscreen playback report (and the player's place in the
  /// connection budget) while this player holds it; [later] when the
  /// widget tree is being finalized (providers cannot change then).
  void _releaseFullscreen({bool later = false}) {
    if (!identical(_fullscreenOwner, this)) return;
    _fullscreenOwner = null;
    final fullscreen = _fullscreen;
    final mainPlayer = _mainPlayer;
    void release() {
      fullscreen.set(false);
      // Not when the next player is already on its way.
      mainPlayer.release(this);
    }

    if (later) {
      scheduleMicrotask(release);
    } else {
      release();
    }
  }

  // ---------------------------------------------------------------------
  // Platform: orientation and lifecycle.

  void _lockLandscape() {
    _landscapeLocked = true;
    _orientationOwner = this;
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
  }

  /// Gives back the orientation and system bars (on exit, or dispose when
  /// the route went away without [_exit]) unless another player took them.
  void _releaseOrientation() {
    if (!_landscapeLocked) return;
    _landscapeLocked = false;
    if (!identical(_orientationOwner, this)) return;
    _orientationOwner = null;
    unawaited(SystemChrome.setPreferredOrientations(const []));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  }

  /// Makes the desktop window fullscreen ([on]) or gives it back. Only the
  /// screen holding it gives it back ([WindowFullscreenHold]), so a closing
  /// player never undoes the fullscreen of one opened during its exit
  /// transition, nor of the split screen it handed over to.
  void _setWindowFullscreen(bool on) {
    if (!_windowHold.set(on)) return;
    _hoverMuted = true;
    _hoverMuteTimer?.cancel();
    _hoverMuteTimer = Timer(
      const Duration(milliseconds: 600),
      () => _hoverMuted = false,
    );
  }

  /// The fullscreen button, F, F11 and double clicks. The choice also
  /// decides how the next player opens.
  void _toggleWindowFullscreen() {
    if (_window == null || _exiting) return;
    _setWindowFullscreen(!_windowFullscreen);
    ref.read(playerOpensFullscreenProvider.notifier).set(_windowFullscreen);
    _restartOsdTimer();
    _rebuild();
  }

  /// Desktop: moving the mouse shows the OSD and keeps it up while the
  /// mouse moves. The keyboard stays with the player (arrows still zap):
  /// a nudged mouse must not take it.
  void _onMouseMoved() {
    if (_exiting || _cardShown || _hoverMuted) return;
    if (_panelVisible) {
      _restartPanelTimer();
      return;
    }
    if (_osdVisible) {
      _restartOsdTimer();
    } else {
      _showOsd(moveFocus: false);
    }
  }

  void _onLifecycle(AppLifecycleState state) {
    // A closing player leaves the shared controller to the next one.
    if (_exiting) return;
    // Visible Android PiP is inactive. Hidden/paused means the Activity
    // actually stopped (including a dismissed or covered PiP window).
    switch (state) {
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        _hidden = true;
        _pip?.setEligible(false);
        _session.onBackground();
        unawaited(_controller.onBackground());
      case AppLifecycleState.resumed:
        _hidden = false;
        if (_pip != null) _rebuild();
        unawaited(_controller.onForeground());
        _session.onForeground();
      case AppLifecycleState.inactive:
        break;
    }
  }

  // ---------------------------------------------------------------------
  // State changes.

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _onSessionChanged() {
    if (_exiting) return;
    if (_videoTrialItem case final item?
        when item.encode() != _session.itemKey.encode()) {
      _dismissVideoTrial();
      _videoTrialOverride.set(null);
    }
    final preview = _session.zapPreview;
    if (preview != _zapPreview) {
      _zapPreview?.removeListener(_onZapPreview);
      _zapPreview = preview?..addListener(_onZapPreview);
    }
    _syncCards();
    _rebuild();
  }

  void _onControllerChanged() {
    // The controller may already play for the next player screen.
    if (_exiting) return;
    _onPlaybackState();
    // If Exo fell back to mpv during a video-output trial, cancel the trial so
    // the viewer never confirms a broken Exo surface while seeing mpv.
    if (_videoTrial != null && _controller.engineKind != EngineKind.exo) {
      _dismissVideoTrial();
      _videoTrialOverride.set(null);
    }
    _syncCards();
    // A title that ended (without a next episode) shows its controls.
    if (!_session.isLive &&
        _controller.phase == PlaybackPhase.ended &&
        !_osdVisible &&
        !_cardShown &&
        _session.nextEpisode == null) {
      _showOsd();
      return;
    }
    _rebuild();
  }

  /// Play/Pause shows what the user meant, not the engine's momentary state
  /// (ExoPlayer is "not playing" while it rebuffers).
  void _onPlaybackState() {
    final intended = _controller.playIntended;
    if (_playing.value == intended) return;
    _playing.value = intended;
    if (_pip != null && !_exiting) _rebuild();
  }

  void _onZapPreview() {
    final p = _zapPreview?.value;
    if (p == null) return;
    if (p.pending || p.digits.isNotEmpty) {
      if (_osdVisible && p.digits.isEmpty) _hideOsd();
      _showBanner();
    }
  }

  void _onSleepChanged() {
    if (_exiting || !mounted) return;
    final active = _sleepTimer.active;
    final confirming = _sleepTimer.confirming;
    if (active == _sleepActive && confirming == _sleepWarningShown) return;
    _sleepActive = active;
    _syncCards();
    _rebuild();
  }

  void _onSleepExpired() {
    if (_exiting || !mounted) return;
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final stopped = _beginExit();
    if (stopped == null) return;
    unawaited(stopped);
    if (route != null && route.isActive) {
      navigator.popUntil((r) => identical(r, route));
      if (route.isCurrent) {
        navigator.pop();
      } else {
        navigator.removeRoute(route);
      }
    } else if (navigator.canPop()) {
      navigator.pop();
    }
  }

  /// Moves focus onto cards that appear (failure, resume prompt, next
  /// episode, sleep warning, video-output trial) and back to the player when
  /// they go.
  void _syncCards() {
    if (!mounted) return;
    final failed = _failed;
    if (failed != _failureShown) {
      _failureShown = failed;
      if (failed) {
        _closePanel();
        _hideOsd();
        _focusAfterBuild(_retryNode);
      } else {
        _focusRoot();
      }
    }
    final resume = _session.resumeOffer != null;
    if (resume != _resumeShown) {
      _resumeShown = resume;
      if (resume) {
        _hideOsd();
        _focusAfterBuild(_resumeNode);
      } else {
        _focusRoot();
      }
    }
    final countdown = _session.countdown != null;
    if (countdown != _countdownShown) {
      _countdownShown = countdown;
      if (countdown) {
        _hideOsd();
        _focusAfterBuild(_nextNode);
      } else {
        _focusRoot();
      }
    }
    final sleepWarning = _sleepTimer.confirming;
    if (sleepWarning != _sleepWarningShown) {
      _sleepWarningShown = sleepWarning;
      if (sleepWarning) {
        _closePanel();
        _hideOsd();
        _focusAfterBuild(_sleepKeepNode);
      } else {
        _focusRoot();
      }
    }
    final videoTrial = _videoTrial != null;
    if (videoTrial != _videoTrialShown) {
      _videoTrialShown = videoTrial;
      if (videoTrial) {
        _closePanel();
        _hideOsd();
        _focusAfterBuild(_videoTrialNode);
      } else {
        _focusRoot();
      }
    }
  }

  bool get _isCurrentRoute => ModalRoute.of(context)?.isCurrent ?? true;

  /// The primary button of the card on screen (failure, resume prompt,
  /// next-episode countdown, sleep warning, video-output trial), or null
  /// without a card.
  FocusNode? get _cardNode {
    if (_failed) return _retryNode;
    if (_session.resumeOffer != null) return _resumeNode;
    if (_videoTrial != null) return _videoTrialNode;
    if (_sleepTimer.confirming) return _sleepKeepNode;
    if (_session.countdown != null && _session.nextEpisode != null) {
      return _nextNode;
    }
    return null;
  }

  /// Puts focus back on the card's primary button, e.g. after a dialog
  /// closed: a card that appeared behind the dialog could not take focus.
  void _refocusCard() {
    final node = _cardNode;
    if (node == null || _exiting || !mounted) return;
    _focusAfterBuild(node);
  }

  void _focusRoot() {
    if (!mounted || !_isCurrentRoute) return;
    if (!_rootNode.hasPrimaryFocus) _rootNode.requestFocus();
  }

  void _focusAfterBuild(FocusNode node) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || node.context == null || !_isCurrentRoute) return;
        node.requestFocus();
      })
      ..ensureVisualUpdate();
  }

  // ---------------------------------------------------------------------
  // OSD, banner, stats.

  bool get _cardShown =>
      _failed ||
      _session.resumeOffer != null ||
      _session.countdown != null ||
      _sleepTimer.confirming ||
      _videoTrial != null;

  /// Shows the OSD; [moveFocus] false leaves focus on the player (the
  /// mouse showed it).
  void _showOsd({FocusNode? focus, bool moveFocus = true}) {
    if (_cardShown || _panelVisible) return;
    final target = focus ?? (_session.isLive ? _osdFirstNode : _seekBarNode);
    setState(() {
      _osdVisible = true;
      _bannerVisible = false;
    });
    _osdByMouse = !moveFocus;
    _restartOsdTimer();
    if (moveFocus) _focusAfterBuild(target);
  }

  void _hideOsd() {
    _osdTimer?.cancel();
    _osdTimer = null;
    _osdByMouse = false;
    if (!_osdVisible) return;
    if (_rootNode.hasFocus) _focusRoot();
    if (mounted) setState(() => _osdVisible = false);
  }

  /// A tap or click on the picture. A desktop click leaves the keyboard on
  /// the player, as moving the mouse does.
  void _toggleOsd() =>
      _osdVisible ? _hideOsd() : _showOsd(moveFocus: _window == null);

  void _restartOsdTimer() {
    if (!_osdVisible) return;
    _osdTimer?.cancel();
    _osdTimer = Timer(PlayerScreen.osdTimeout, _onOsdTimeout);
  }

  void _onOsdTimeout() {
    if (!mounted) return;
    final st = _controller.state.value;
    final vodPaused =
        !_session.isLive &&
        !st.playing &&
        _controller.phase != PlaybackPhase.opening;
    if (_dialogs > 0 || _seek.pending || vodPaused) {
      _restartOsdTimer();
      return;
    }
    _hideOsd();
  }

  void _showBanner([Duration duration = PlayerScreen.bannerTimeout]) {
    _bannerTimer?.cancel();
    _bannerTimer = Timer(duration, () {
      if (mounted) setState(() => _bannerVisible = false);
    });
    if (!_bannerVisible && mounted) setState(() => _bannerVisible = true);
  }

  // ---------------------------------------------------------------------
  // Channel panel.

  /// Shows the channel panel (live only) on the zapping list and the
  /// channel playing. The OSD and the banner make way; the panel moves
  /// focus in once its entries are read.
  void _openPanel() {
    if (!_session.isLive || _cardShown || _exiting || _panelVisible) return;
    // The panel opens on the channel playing: nothing tunes behind it.
    _session.cancelPendingZap();
    _hideOsd();
    _bannerTimer?.cancel();
    setState(() {
      _panelVisible = true;
      _bannerVisible = false;
    });
    _restartPanelTimer();
  }

  /// Hides the channel panel; focus inside it goes back to the player.
  void _closePanel() {
    _panelTimer?.cancel();
    _panelTimer = null;
    _panelTuneSeq++;
    if (!_panelVisible) return;
    if (_rootNode.hasFocus) _focusRoot();
    if (mounted) setState(() => _panelVisible = false);
  }

  void _restartPanelTimer() {
    if (!_panelVisible || _exiting) return;
    _panelTimer?.cancel();
    _panelTimer = Timer(PlayerScreen.panelTimeout, _onPanelTimeout);
  }

  void _onPanelTimeout() {
    if (!mounted) return;
    if (_dialogs > 0) {
      _restartPanelTimer();
      return;
    }
    _closePanel();
  }

  /// Every key restarts the panel's timer, also those its rows and columns
  /// handle themselves (they never reach [_onKey]). Never handles a key.
  bool _onAnyKey(KeyEvent event) {
    _restartPanelTimer();
    return false;
  }

  /// The list the panel opens on: the one zapping walks, else (search
  /// results) All channels.
  LiveList _panelList() {
    final request = _session.request;
    final category = request.categoryKey;
    return request.list ??
        (category != null && request.zapKeys == null
            ? LiveList.category(category)
            : const LiveList.all());
  }

  /// A channel picked in the panel plays (the same path as a zap: one
  /// connection at a time) and its list becomes the zapping list.
  Future<void> _tuneFromPanel(ChannelListSource source, LiveEntry entry) async {
    final row = entry.row;
    if (row == null || _exiting || !_panelVisible) return;
    final seq = ++_panelTuneSeq;
    final PlayRequest request;
    try {
      // The list's own zapping request (keyed lists read their channels).
      request = await source.requestFor(row);
    } on Object catch (e) {
      ref.read(ringLogProvider).warn('Player: panel channel failed: $e');
      return;
    }
    if (!mounted || _exiting || seq != _panelTuneSeq || !_panelVisible) return;
    _closePanel();
    _showBanner();
    unawaited(_session.tuneTo(request, row: row));
  }

  /// Menu (or a held OK) on a channel of the panel: favourite, Add to list.
  Future<void> _panelChannelMenu(LiveEntry entry, bool favorite) async {
    final l10n = AppLocalizations.of(context);
    final action = await _dialog(
      () => showPlayerChoiceDialog<PlayerAction>(
        context,
        title: entry.row?.name ?? l10n.commonUnavailable,
        choices: [
          PlayerChoice(
            value: PlayerAction.favorite,
            label: favorite ? l10n.liveRemoveFavorite : l10n.liveAddFavorite,
            icon: favorite ? Icons.star : Icons.star_border,
          ),
          PlayerChoice(
            value: PlayerAction.addToList,
            label: l10n.liveAddToList,
            icon: Icons.playlist_add,
          ),
        ],
      ),
    );
    if (action == null || !mounted) return;
    final s = _session;
    switch (action) {
      case PlayerAction.favorite:
        // The channel playing goes through the session (OSD star).
        if (entry.key == s.request.item.key) {
          await _toggleFavorite();
          return;
        }
        try {
          await ref
              .read(favoritesDaoProvider)
              .setFavorite(s.sourceId, ContentKind.live, entry.key, !favorite);
        } on Object catch (e) {
          ref.read(ringLogProvider).warn('Player: favourite failed: $e');
          return;
        }
        if (mounted) _showFavoriteSnack(added: !favorite);
      case PlayerAction.addToList:
        await _dialog<void>(
          () => showAddToListDialog(
            context,
            ref,
            sourceId: s.sourceId,
            channelKey: entry.key,
          ),
        );
      default:
        break;
    }
  }

  // ---------------------------------------------------------------------
  // Keys.

  static final _digitKeys = <LogicalKeyboardKey, int>{
    LogicalKeyboardKey.digit0: 0,
    LogicalKeyboardKey.digit1: 1,
    LogicalKeyboardKey.digit2: 2,
    LogicalKeyboardKey.digit3: 3,
    LogicalKeyboardKey.digit4: 4,
    LogicalKeyboardKey.digit5: 5,
    LogicalKeyboardKey.digit6: 6,
    LogicalKeyboardKey.digit7: 7,
    LogicalKeyboardKey.digit8: 8,
    LogicalKeyboardKey.digit9: 9,
    LogicalKeyboardKey.numpad0: 0,
    LogicalKeyboardKey.numpad1: 1,
    LogicalKeyboardKey.numpad2: 2,
    LogicalKeyboardKey.numpad3: 3,
    LogicalKeyboardKey.numpad4: 4,
    LogicalKeyboardKey.numpad5: 5,
    LogicalKeyboardKey.numpad6: 6,
    LogicalKeyboardKey.numpad7: 7,
    LogicalKeyboardKey.numpad8: 8,
    LogicalKeyboardKey.numpad9: 9,
  };

  static final _zapUpKeys = {
    LogicalKeyboardKey.channelUp,
    LogicalKeyboardKey.pageUp,
  };
  static final _zapDownKeys = {
    LogicalKeyboardKey.channelDown,
    LogicalKeyboardKey.pageDown,
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_exiting) return KeyEventResult.handled;
    final key = event.logicalKey;
    if (event is KeyUpEvent) {
      if (arrowDirection(key) != null) _seekHeldSince = null;
      return KeyEventResult.ignored;
    }
    final down = event is KeyDownEvent;
    _restartOsdTimer();
    final s = _session;
    final live = s.isLive;

    if (_window != null &&
        (key == LogicalKeyboardKey.f11 || key == LogicalKeyboardKey.keyF)) {
      if (down) _toggleWindowFullscreen();
      return KeyEventResult.handled;
    }
    if (_panelVisible) return _onPanelKey(event);
    // Nothing on screen takes focus while the OSD and the cards are away:
    // Tab (and Shift+Tab) would take it off the player, and none of its
    // keys would work any more.
    if (key == LogicalKeyboardKey.tab &&
        _rootNode.hasPrimaryFocus &&
        !_osdVisible &&
        !_cardShown) {
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyD && _canDetach) {
      if (down) unawaited(_detach());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyS && _canSplit) {
      if (down) unawaited(_splitScreen());
      return KeyEventResult.handled;
    }
    // Escape leaves window fullscreen (and the OSD) before it means Back.
    if (key == LogicalKeyboardKey.escape && _windowFullscreen) {
      if (down) {
        _setWindowFullscreen(false);
        _hideOsd();
        _rebuild();
      }
      return KeyEventResult.handled;
    }

    final digit = _digitKeys[key];
    if (digit != null && live) {
      if (down && !_cardShown) s.digit(digit);
      return KeyEventResult.handled;
    }
    if (live && (_zapUpKeys.contains(key) || _zapDownKeys.contains(key))) {
      if (!_cardShown && _zapAllowed(event)) {
        _zapUpKeys.contains(key) ? s.zapNext() : s.zapPrevious();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.info) {
      if (down) _onInfo();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.guide) {
      if (down) _openGuide();
      return KeyEventResult.handled;
    }
    if (key == menuKey) {
      if (down && !_cardShown) unawaited(_openOptions());
      return KeyEventResult.handled;
    }
    if (!live) {
      final media = _onMediaKey(event);
      if (media != null) return media;
    }
    if (selectKeys.contains(key) && s.enteringNumber) {
      if (down) s.commitNumber();
      return KeyEventResult.handled;
    }
    final direction = arrowDirection(key);
    // An OSD the mouse showed leaves focus on the player: keys act as if
    // it were hidden (arrows zap, OK focuses it). One opened by a key has
    // its focus on the way.
    if (_osdVisible && !(_osdByMouse && _rootNode.hasPrimaryFocus)) {
      if (!live && _seekBarNode.hasPrimaryFocus) {
        if (direction == TraversalDirection.left ||
            direction == TraversalDirection.right) {
          _seekKey(event, direction == TraversalDirection.left ? -1 : 1);
          return KeyEventResult.handled;
        }
        // Down from the full-width seek bar goes to the first button.
        if (direction == TraversalDirection.down) {
          if (down) _osdFirstNode.requestFocus();
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    }
    if (!_rootNode.hasPrimaryFocus) return KeyEventResult.ignored;
    if (_cardShown) {
      // Focus fell back to the player while a card is up (it appeared
      // behind a dialog): the D-pad and OK go to the card.
      if (direction != null || selectKeys.contains(key)) {
        if (down) _cardNode?.requestFocus();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (selectKeys.contains(key)) {
      // Live: OK opens the channel panel; an OSD the mouse showed takes
      // the keyboard instead.
      if (down) live && !_osdVisible ? _openPanel() : _showOsd();
      return KeyEventResult.handled;
    }
    if (direction != null) {
      if (live) {
        if (direction == TraversalDirection.up && _zapAllowed(event)) {
          s.zapNext();
        } else if (direction == TraversalDirection.down && _zapAllowed(event)) {
          s.zapPrevious();
        } else if (down &&
            (direction == TraversalDirection.left ||
                direction == TraversalDirection.right)) {
          _showOsd();
        }
      } else if (direction == TraversalDirection.left ||
          direction == TraversalDirection.right) {
        _seekKey(event, direction == TraversalDirection.left ? -1 : 1);
        _showOsd(focus: _seekBarNode);
      } else if (down) {
        _showOsd();
      }
      return KeyEventResult.handled;
    }
    if (!live && key == LogicalKeyboardKey.space) {
      if (down) unawaited(_controller.togglePlayPause());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Keys while the channel panel is open. The D-pad and OK move and pick
  /// in it (the app's shortcuts), Back and Escape close it through
  /// [PopScope]; zapping, numbers, Info and Menu never reach the channel
  /// playing behind it. Page Up/Down page its columns.
  KeyEventResult _onPanelKey(KeyEvent event) {
    final key = event.logicalKey;
    final down = event is KeyDownEvent;
    final primary = FocusManager.instance.primaryFocus;
    if ((primary == _rootNode || primary is FocusScopeNode) &&
        (arrowDirection(key) != null || selectKeys.contains(key))) {
      // Focus has not reached a row yet (the panel is still reading its
      // lists): the D-pad and OK take it there.
      if (down) _panel.currentState?.focusIn();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.guide) {
      if (down) _openGuide();
      return KeyEventResult.handled;
    }
    if (_digitKeys.containsKey(key) ||
        key == LogicalKeyboardKey.channelUp ||
        key == LogicalKeyboardKey.channelDown ||
        key == LogicalKeyboardKey.info ||
        key == menuKey) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Key-downs always zap; held keys zap at the throttled rate.
  bool _zapAllowed(KeyEvent event) =>
      event is KeyDownEvent || KeyRepeatThrottle.instance.stepFor(event) > 0;

  KeyEventResult? _onMediaKey(KeyEvent event) {
    final key = event.logicalKey;
    final down = event is KeyDownEvent;
    if (key == LogicalKeyboardKey.mediaPlayPause) {
      if (down) unawaited(_controller.togglePlayPause());
    } else if (key == LogicalKeyboardKey.mediaPlay) {
      if (down) unawaited(_controller.resume());
    } else if (key == LogicalKeyboardKey.mediaPause) {
      if (down) unawaited(_controller.pause());
    } else if (key == LogicalKeyboardKey.mediaFastForward ||
        key == LogicalKeyboardKey.mediaRewind) {
      if (_cardShown) return KeyEventResult.handled;
      final dir = key == LogicalKeyboardKey.mediaRewind ? -1 : 1;
      _seekKey(event, dir, step: PlayerScreen.fastSeekStep);
      if (!_osdVisible) _showOsd(focus: _seekBarNode);
    } else {
      return null;
    }
    return KeyEventResult.handled;
  }

  /// One seek press: ±[step], times 3 after a 1 s hold and 6 after 3 s.
  void _seekKey(
    KeyEvent event,
    int direction, {
    Duration step = PlayerScreen.seekStep,
  }) {
    final now = _clock.now();
    var multiplier = 1;
    if (event is KeyRepeatEvent && _seekHeldSince != null) {
      final last = _lastSeekRepeat;
      if (last != null &&
          now.difference(last) < const Duration(milliseconds: 150)) {
        return;
      }
      final held = now.difference(_seekHeldSince!);
      multiplier = held >= const Duration(seconds: 3)
          ? 6
          : held >= const Duration(seconds: 1)
          ? 3
          : 1;
    } else {
      _seekHeldSince = now;
    }
    _lastSeekRepeat = now;
    final st = _controller.state.value;
    _seek.step(
      step * (multiplier * direction),
      current: st.position,
      duration: st.duration,
    );
  }

  void _onDoubleTap() {
    final fraction = _doubleTapFraction;
    if (fraction == null || _session.isLive || _cardShown) return;
    final st = _controller.state.value;
    _seek.step(
      fraction < 0.5 ? -PlayerScreen.seekStep : PlayerScreen.seekStep,
      current: st.position,
      duration: st.duration,
    );
    if (!_osdVisible) _showOsd(focus: _seekBarNode);
  }

  // ---------------------------------------------------------------------
  // Back, guide, info.

  void _handleBack() {
    if (_exiting) return;
    if (_videoTrial != null) {
      _videoTrial!.revert();
      return;
    }
    if (_sleepTimer.confirming) {
      _sleepTimer.cancel();
      return;
    }
    if (_session.cancelNumber()) return;
    if (_session.countdown != null) {
      _session.cancelNextEpisode();
      return;
    }
    if (_panelVisible) {
      _closePanel();
      return;
    }
    if (_osdVisible) {
      _hideOsd();
      return;
    }
    if (_statsVisible) {
      setState(() => _statsVisible = false);
      return;
    }
    _exit();
  }

  /// Leaves the player. Everything that could still reach the shared
  /// controller stops first: during the exit transition a new player may
  /// already be using it.
  void _exit() {
    final stopped = _beginExit();
    if (stopped == null) return;
    unawaited(stopped);
    Navigator.of(context).pop();
  }

  /// Everything of [_exit] but closing the route. Returns when the stream
  /// is stopped (its connection closed: its stop has run, which can wait
  /// for an open still running, or the controller went with the route), or
  /// null when already exiting. The player's place in the connection
  /// budget goes at once, but its stream counts against its source until
  /// then ([ConnectionDrains]), and after that until [handedOver]
  /// completes, when given (a separate window or the split screen takes it
  /// over). [keepWindow] leaves the window fullscreen for the screen it is
  /// handed over to (the split screen).
  Future<void>? _beginExit({
    bool keepWindow = false,
    Future<void>? handedOver,
  }) {
    if (_exiting) return null;
    _unregisterCompanion?.call();
    _splitRegistry.unregister(this);
    // Nothing on screen takes a click any more (the route may only close
    // once the stream has stopped).
    setState(() {
      _exiting = true;
      _panelVisible = false;
      _osdVisible = false;
      _statsVisible = false;
    });
    _pip?.dispose();
    _session.close();
    _osdTimer?.cancel();
    _bannerTimer?.cancel();
    _panelTimer?.cancel();
    _seek.cancel();
    _sleepTimer.cancel();
    if (_videoTrial != null || _videoTrialTarget != null) {
      _dismissVideoTrial();
      _videoTrialOverride.set(null);
    }
    unawaited(_onlineSub?.cancel());
    _onlineSub = null;
    _releaseOrientation();
    final stopped = _controller.stop();
    // Before the place goes: the source is never free while it stops.
    _drains.add(
      _session.sourceId,
      handedOver == null ? stopped : stopped.whenComplete(() => handedOver),
    );
    _releaseFullscreen();
    if (!keepWindow) _setWindowFullscreen(false);
    return stopped;
  }

  /// Whether the channel can go to a window of its own.
  bool get _canDetach => _window != null && _session.isLive && !_exiting;

  bool get _canSplit {
    if (_canDetach) return true;
    final caps = ref.read(deviceCapsProvider);
    return !_exiting &&
        _session.isLive &&
        !kIsWeb &&
        ref.read(targetPlatformProvider) == TargetPlatform.android &&
        caps.isTv &&
        FormFactorScope.isTv(context) &&
        !caps.lite &&
        !ref.read(liteModeProvider) &&
        caps.avcDecoderInstances != 1;
  }

  bool get _canEnterPip =>
      _pip != null &&
      !_hidden &&
      !_exiting &&
      !_cardShown &&
      _controller.phase == PlaybackPhase.playing &&
      _controller.playIntended;

  Future<void> _enterPip() async {
    if (!_canEnterPip) return;
    // A choice dialog may just have popped, before build sees its dismissal.
    _pip!.setEligible(true);
    if (!await _pip!.enter() && mounted && !_exiting) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).playerPipUnavailable),
        ),
      );
    }
  }

  /// Opens the split screen with this channel in its first tile: the
  /// player stops its stream and closes first, and only then does the tile
  /// open the channel (a one-connection account never has two open). The
  /// stream counts against its source until the tile holds it, so nothing
  /// else (a separate window's Retry) takes the connection in between. The
  /// window stays as it is (fullscreen or not).
  MultiViewChannel _currentMultiViewChannel() {
    final s = _session;
    final row = s.channel;
    return MultiViewChannel(
      sourceId: s.sourceId,
      item: row?.toPlayable() ?? s.request.item,
      name: row?.name ?? s.title,
      logo: row?.logo,
      list: _panelList(),
    );
  }

  Future<bool> _splitScreen({MultiViewChannel? beside}) async {
    if (!mounted || !_canSplit) return false;
    final first = _currentMultiViewChannel();
    if (beside != null &&
        ((beside.sourceId == first.sourceId &&
                beside.item.key == first.item.key) ||
            !splitBesideFits(
              ref.read(connectionBudgetProvider),
              currentSourceId: first.sourceId,
              besideSourceId: beside.sourceId,
            ))) {
      return false;
    }
    ref.read(ringLogProvider).info('Player: split screen');
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final fullscreen = _windowFullscreen;
    final handedOver = Completer<void>();
    void handOver() {
      if (!handedOver.isCompleted) handedOver.complete();
    }

    // Counted while its stream stops (which can wait for an opening one to
    // finish), then until the first tile holds it.
    final stopped = _beginExit(keepWindow: true, handedOver: handedOver.future);
    if (stopped == null) return false;
    var opened = false;
    try {
      await stopped;
      // Gone meanwhile (the app is closing): its dispose gives the window
      // back.
      if (route == null || !route.isActive || !navigator.mounted) return false;
      // This player's route, whatever may have opened above it meanwhile.
      if (route.isCurrent) {
        navigator.pop();
      } else {
        navigator.removeRoute(route);
      }
      // The split screen completes it (at the latest once it is closed).
      unawaited(
        openMultiView(
          navigator,
          first: first,
          second: beside,
          pinAudioToFirst: beside != null,
          fullscreen: fullscreen,
          handedOver: handedOver,
        ).whenComplete(handOver),
      );
      opened = true;
    } finally {
      // Nothing took it over.
      if (!opened) handOver();
    }
    return opened;
  }

  /// Plays the channel in a detached window ([DetachedWindows.detach]):
  /// the player stops its stream and closes first, and only then does the
  /// window open the same stream, so a one-connection account never has
  /// two open. The stream counts against its source until the window is
  /// listed (or failed to open), so nothing else (another window's Retry)
  /// takes the connection in between. A snack bar tells when the window
  /// could not be opened (a stream a window cannot play keeps playing
  /// here), but not when it was closed on purpose while it started.
  Future<void> _detach() async {
    if (!_canDetach) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final log = ref.read(ringLogProvider);
    void failed() {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.playerDetachFailed)));
    }

    final s = _session;
    final stream = _controller.request;
    final source = s.source;
    // Nothing resolved to hand over yet (or a zap is still on its way).
    if (stream == null ||
        source == null ||
        s.error != null ||
        _controller.itemKey != s.itemKey.encode()) {
      failed();
      return;
    }
    final request = DetachRequest(
      sourceId: s.sourceId,
      channelKey: s.request.item.key,
      title: s.channel?.name ?? s.title ?? '',
      logo: s.channel?.logo,
      stream: stream,
      maxConnections: source.maxConnections,
      secrets: source.secrets,
      locale: Localizations.localeOf(context).languageCode == 'ar'
          ? 'ar'
          : 'en',
    );
    final windows = ref.read(detachedWindowsProvider.notifier);
    if (!windows.canPlay(request)) {
      failed();
      return;
    }
    log.info('Player: detaching the channel');
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    // The app's providers: the window opens after this screen is gone.
    final container = ProviderScope.containerOf(context, listen: false);
    final handedOver = Completer<void>();
    // Counted while its stream stops (which can wait for an opening one to
    // finish), then until the window is listed.
    final stopped = _beginExit(handedOver: handedOver.future);
    if (stopped == null) return;
    ProviderSubscription<List<DetachedViewer>>? listing;
    try {
      await stopped;
      // This player's route, whatever may have opened above it meanwhile.
      if (mounted && route != null && route.isActive) {
        if (route.isCurrent) {
          navigator.pop();
        } else {
          navigator.removeRoute(route);
        }
      }
      try {
        listing = listenForWindow(container, request, handedOver);
      } on StateError {
        // The app is going away (its providers are disposed).
        return;
      }
      try {
        await windows.detach(request);
      } on ViewerLaunchException catch (e) {
        if (e.closedOnPurpose) {
          log.info('Player: the separate window was closed while it started');
          return;
        }
        log.warn('Player: the separate window failed: $e');
        failed();
      } on Object catch (e) {
        log.warn('Player: the separate window failed: $e');
        failed();
      }
    } finally {
      listing?.close();
      if (!handedOver.isCompleted) handedOver.complete();
    }
  }

  /// The Guide button and key: closes the player and shows the home
  /// shell's Guide tab ([PlayerGuideScope]). A channel opened from a pushed
  /// page (no shell around it) just closes the player.
  void _openGuide() {
    if (_exiting) return;
    final open = PlayerGuideScope.maybeOf(context);
    if (open == null && !_session.isLive) return;
    _exit();
    open?.call();
  }

  void _onInfo() {
    if (_cardShown) return;
    if (_osdVisible) _hideOsd();
    _showBanner(const Duration(seconds: 5));
  }

  // ---------------------------------------------------------------------
  // Actions.

  Future<T?> _dialog<T>(Future<T?> Function() show) async {
    _dialogs++;
    try {
      return await show();
    } finally {
      _dialogs--;
      _restartOsdTimer();
      _refocusCard();
    }
  }

  Future<void> _perform(PlayerAction action) async {
    // Leaving (Detach waits for the stream to stop): nothing more opens.
    if (_exiting) return;
    switch (action) {
      case PlayerAction.channels:
        _openPanel();
      case PlayerAction.alternatives:
        await _pickAlternative();
      case PlayerAction.detach:
        await _detach();
      case PlayerAction.split:
        await _splitScreen();
      case PlayerAction.pictureInPicture:
        await _enterPip();
      case PlayerAction.audio:
        await _pickAudio();
      case PlayerAction.subtitles:
        await _pickSubtitles();
      case PlayerAction.aspect:
        await _pickAspect();
      case PlayerAction.speed:
        await _pickSpeed();
      case PlayerAction.favorite:
        await _toggleFavorite();
      case PlayerAction.addToList:
        await _dialog<void>(
          () => showAddToListDialog(
            context,
            ref,
            sourceId: _session.sourceId,
            channelKey: _session.request.item.key,
          ),
        );
      case PlayerAction.switchPlayer:
        await _session.switchEngine();
      case PlayerAction.videoOutput:
        await _pickVideoProfile();
      case PlayerAction.sleepTimer:
        await _pickSleepTimer();
      case PlayerAction.guide:
        _openGuide();
      case PlayerAction.stats:
        setState(() => _statsVisible = !_statsVisible);
    }
  }

  Future<void> _stopForCompanion() async {
    if (!mounted || _exiting) return;
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final stopped = _beginExit();
    if (stopped == null) return;
    await stopped;
    if (navigator.mounted && route != null && route.isActive) {
      if (route.isCurrent) {
        navigator.pop();
      } else {
        navigator.removeRoute(route);
      }
    }
  }

  Future<void> _playFromCompanion(PlayRequest request) async {
    if (!mounted || _exiting) return;
    if (_session.isLive &&
        request.isLive &&
        request.sourceId == _session.sourceId) {
      await _session.tuneTo(request);
      return;
    }
    final navigator = Navigator.of(context);
    await _stopForCompanion();
    if (navigator.mounted) unawaited(openPlayer(navigator.context, request));
  }

  /// "Cast to TV": picks a TV, stops playing here (the subscription
  /// serves one stream instead of two) and hands the stream to the TV,
  /// with a remote on this device.
  Future<void> _castToTv() async {
    if (!mounted || _exiting) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    StreamRequest? ready() {
      final stream = _controller.request;
      final s = _session;
      if (stream == null ||
          s.error != null ||
          _controller.itemKey != s.itemKey.encode()) {
        return null;
      }
      return stream;
    }

    if (ready() == null) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.castNothing)));
      return;
    }
    final device = await _dialog(() => showCastDevicePicker(context));
    if (device == null || !mounted || _exiting) return;
    // What plays now (a zap may have happened while the dialog was open).
    final stream = ready();
    if (stream == null) return;
    final s = _session;
    final position = _controller.state.value.position;
    final live = stream.isLive;
    final media = CastMedia(
      url: stream.url,
      title: s.title ?? stream.title ?? '',
      live: live,
      contentType: stream.isHls ? 'application/x-mpegURL' : null,
      startAt: live || position <= Duration.zero ? null : position,
      imageUrl: s.channel?.logo,
    );
    final resume = live || position <= Duration.zero
        ? s.request
        : s.request.copyWith(startAt: position);
    ref
        .read(ringLogProvider)
        .info('Player: casting to a ${device.kind.name} TV');
    final cast = ref.read(castControllerProvider.notifier);
    final navigator = Navigator.of(context);
    await _stopForCompanion();
    unawaited(cast.start(device, media, resume: resume));
    if (navigator.mounted) unawaited(navigator.push(CastRemoteScreen.route()));
  }

  Future<void> _companionControl(CompanionControl command) async {
    if (!mounted || _exiting) return;
    switch (command) {
      case CompanionControl.toggle:
        await _controller.togglePlayPause();
      case CompanionControl.previous:
        if (_session.isLive) _session.zapPrevious();
      case CompanionControl.next:
        if (_session.isLive) _session.zapNext();
      case CompanionControl.stop:
        await _stopForCompanion();
      case CompanionControl.volumeUp:
        await _controller.setVolume(_controller.volume + 0.1);
      case CompanionControl.volumeDown:
        await _controller.setVolume(_controller.volume - 0.1);
      case CompanionControl.seekForward || CompanionControl.seekBack:
        if (_session.isLive) return;
        final state = _controller.state.value;
        final delta = command == CompanionControl.seekForward ? 10000 : -10000;
        final target = (state.position.inMilliseconds + delta).clamp(
          0,
          state.duration.inMilliseconds,
        );
        await _controller.seek(Duration(milliseconds: target));
    }
  }

  Future<void> _pickAlternative() async {
    if (!_session.isLive || _exiting || _findingAlternatives) return;
    _findingAlternatives = true;
    final original = _session.itemKey.encode();
    final db = ref.read(databaseProvider);
    final l10n = AppLocalizations.of(context);
    try {
      final row =
          _session.channel ??
          await db.catalogDao.channelByKey(
            _session.sourceId,
            _session.request.item.key,
          );
      final alternatives = row == null
          ? <ChannelAlternative>[]
          : await findChannelAlternatives(
              db,
              sourceId: _session.sourceId,
              channel: row,
            );
      if (!mounted || _exiting || original != _session.itemKey.encode()) return;
      final picked = await _dialog(
        () => showPlayerChoiceDialog<ChannelAlternative>(
          context,
          title: l10n.alternativesTitle,
          message: l10n.alternativesHelp,
          emptyMessage: l10n.alternativesEmpty,
          choices: [
            for (final alt in alternatives)
              PlayerChoice(
                value: alt,
                label: '${alt.name} · ${alt.sourceName}',
                icon: Icons.live_tv,
              ),
          ],
        ),
      );
      if (picked == null ||
          !mounted ||
          _exiting ||
          original != _session.itemKey.encode()) {
        return;
      }
      final channel = await db.catalogDao.channelByKey(
        picked.sourceId,
        picked.key,
      );
      if (channel == null || !mounted || _exiting) return;
      final request = PlayRequest(
        sourceId: picked.sourceId,
        item: channel.toPlayable(),
        title: channel.name,
      );
      if (picked.sourceId == _session.sourceId) {
        await _session.tuneTo(request, row: channel);
      } else {
        // Stop and release the old source before the target's budget is checked.
        final navigator = Navigator.of(context);
        final route = ModalRoute.of(context);
        final stopped = _beginExit();
        if (stopped == null) return;
        await stopped;
        if (!navigator.mounted || route == null || !route.isActive) return;
        if (route.isCurrent) {
          navigator.pop();
        } else {
          navigator.removeRoute(route);
        }
        unawaited(openPlayer(navigator.context, request));
      }
    } on Object {
      if (mounted && !_exiting) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(l10n.commonErrorGeneric)));
      }
    } finally {
      _findingAlternatives = false;
    }
  }

  Future<void> _pickAudio() async {
    final l10n = AppLocalizations.of(context);
    final tracks = await _controller.audioTracks();
    if (!mounted) return;
    final id = await _dialog(
      () => showPlayerChoiceDialog<String>(
        context,
        title: l10n.playerAudio,
        choices: [
          for (final (i, t) in tracks.indexed)
            PlayerChoice(
              value: t.id,
              label: _trackName(l10n, t, i),
              selected: t.selected,
            ),
        ],
      ),
    );
    if (id != null) await _controller.selectAudio(id);
  }

  Future<void> _pickSubtitles() async {
    final l10n = AppLocalizations.of(context);
    if (_controller.engineKind == EngineKind.exo) {
      final switchPlayer = await _dialog(
        () => showSubtitlesNeedMpvDialog(context),
      );
      if (switchPlayer ?? false) await _session.switchEngine();
      return;
    }
    final tracks = await _controller.subtitleTracks();
    if (!mounted) return;
    const off = '\u0000off';
    final id = await _dialog(
      () => showPlayerChoiceDialog<String>(
        context,
        title: l10n.playerSubtitles,
        choices: [
          PlayerChoice(
            value: off,
            label: l10n.playerOff,
            selected: !tracks.any((t) => t.selected),
          ),
          for (final (i, t) in tracks.indexed)
            PlayerChoice(
              value: t.id,
              label: _trackName(l10n, t, i),
              selected: t.selected,
            ),
        ],
      ),
    );
    if (id == null) return;
    await _controller.selectSubtitle(id == off ? null : id);
  }

  String _trackName(AppLocalizations l10n, TrackInfo t, int index) {
    final parts = [?t.label, ?t.language, ?t.codec];
    return parts.isEmpty ? l10n.playerTrackN(index + 1) : parts.join(' · ');
  }

  Future<void> _pickAspect() async {
    final l10n = AppLocalizations.of(context);
    final current = _session.aspect;
    final mode = await _dialog(
      () => showPlayerChoiceDialog<AspectMode>(
        context,
        title: l10n.playerAspectRatio,
        choices: [
          for (final m in AspectMode.values)
            PlayerChoice(
              value: m,
              label: aspectLabel(l10n, m),
              selected: m == current,
            ),
        ],
      ),
    );
    if (mode != null) await _session.setAspect(mode);
  }

  Future<void> _pickSpeed() async {
    final l10n = AppLocalizations.of(context);
    final current = _controller.speed;
    final picked = await _dialog(
      () => showPlayerChoiceDialog<double>(
        context,
        title: l10n.playerSpeed,
        choices: [
          for (final s in _kVodSpeeds)
            PlayerChoice(
              value: s,
              label: s == 1.0 ? l10n.playerSpeedNormal : '${s}x',
              selected: (s - current).abs() < 0.01,
            ),
        ],
      ),
    );
    if (picked != null) await _controller.setSpeed(picked);
  }

  Future<void> _pickSleepTimer() async {
    final l10n = AppLocalizations.of(context);
    final currentProg = _session.isLive ? _session.nowNext?.now : null;
    final canEndOfProg =
        currentProg != null && currentProg.stop.isAfter(_clock.now());
    const offValue = 0;
    const endOfProgValue = -1;
    final picked = await _dialog(
      () => showPlayerChoiceDialog<int>(
        context,
        title: l10n.playerSleepTimer,
        choices: [
          if (_sleepTimer.active)
            PlayerChoice(
              value: offValue,
              label: l10n.playerSleepOff,
              icon: Icons.timer_off_outlined,
            ),
          for (final m in kSleepTimerMinutes)
            PlayerChoice(value: m, label: l10n.playerSleepMinutes(m)),
          if (canEndOfProg)
            PlayerChoice(
              value: endOfProgValue,
              label: l10n.playerSleepEndOfProgramme,
              selected: _sleepTimer.active && _sleepTimer.isEndOfProgramme,
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (picked == offValue) {
      _sleepTimer.cancel();
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.playerSleepCancelled),
            duration: const Duration(seconds: 2),
          ),
        );
    } else if (picked == endOfProgValue && currentProg != null) {
      if (_sleepTimer.setEndOfProgramme(currentProg.stop)) {
        messenger
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(l10n.playerSleepSetProgramme),
              duration: const Duration(seconds: 2),
            ),
          );
      }
    } else if (picked > 0) {
      _sleepTimer.setMinutes(picked);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.playerSleepSet(picked)),
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  bool get _canSwitchVideoOutput =>
      ref.read(targetPlatformProvider) == TargetPlatform.android &&
      _controller.engineKind == EngineKind.exo;

  Future<void> _pickVideoProfile() async {
    if (!_session.isLive) return _tryOtherVideoOutput();
    final l10n = AppLocalizations.of(context);
    final item = _session.itemKey;
    final picked = await _dialog(
      () => showPlayerChoiceDialog<String>(
        context,
        title: l10n.pictureTitle,
        message: l10n.pictureHelp,
        choices: [
          PlayerChoice(value: 'channel', label: l10n.pictureTryChannel),
          PlayerChoice(value: 'device', label: l10n.pictureTryDevice),
          PlayerChoice(value: 'reset', label: l10n.pictureResetChannel),
        ],
      ),
    );
    if (!mounted || _exiting || item.encode() != _session.itemKey.encode()) {
      return;
    }
    if (picked == 'reset') {
      try {
        await ref
            .read(channelVideoPreferencesProvider)
            .save(item.sourceId, item.key, null);
      } catch (_) {
        _showPictureSaveFailure();
        return;
      }
      if (!mounted || _exiting || item.encode() != _session.itemKey.encode()) {
        return;
      }
      _dismissVideoTrial();
      _videoTrialOverride.set(null);
      await _controller.recreateEngine(kind: EngineKind.exo);
    } else if (picked != null) {
      await _tryOtherVideoOutput(forChannel: picked == 'channel');
    }
  }

  Future<void> _tryOtherVideoOutput({bool forChannel = false}) async {
    if (!_canSwitchVideoOutput || _exiting || _videoTrialSwitching) return;
    _videoTrialSwitching = true;
    try {
      final l10n = AppLocalizations.of(context);
      final caps = ref.read(deviceCapsProvider);
      final settings = ref.read(settingsProvider);
      final item = _session.itemKey;
      final saved = _session.isLive
          ? await ref
                .read(channelVideoPreferencesProvider)
                .read(item.sourceId, item.key)
          : null;
      if (!mounted || _exiting || item.encode() != _session.itemKey.encode()) {
        return;
      }
      final override = ref.read(videoOutputTrialOverrideProvider);
      final effectiveView = override ?? saved;
      final effectiveSettings = effectiveView == null
          ? settings
          : settings.copyWith(exoView: effectiveView);
      final currentView = effectiveExoView(caps, effectiveSettings);
      final target = currentView == VideoViewType.textureView
          ? ExoViewType.platform
          : ExoViewType.texture;
      final viewLabel = target == ExoViewType.platform
          ? l10n.viewTypePlatform
          : l10n.viewTypeTexture;

      _dismissVideoTrial();
      _videoTrialForChannel = forChannel;
      _videoTrialItem = item;
      _videoTrialOverride.set(target);
      await _controller.recreateEngine(kind: EngineKind.exo);
      if (!mounted ||
          _exiting ||
          _controller.engineKind != EngineKind.exo ||
          item.encode() != _session.itemKey.encode()) {
        _videoTrialOverride.set(null);
        return;
      }

      late final VideoOutputTrialTimer trial;
      trial = VideoOutputTrialTimer(
        onTimeout: () => unawaited(_revertVideoOutput(trial)),
        onKeep: () => unawaited(_keepVideoOutput(trial)),
        onRevert: () => unawaited(_revertVideoOutput(trial)),
      );
      _videoTrialTarget = target;
      _videoTrialViewLabel = viewLabel;
      _videoTrial = trial;
      _syncCards();
      _rebuild();
    } finally {
      _videoTrialSwitching = false;
    }
  }

  Future<void> _keepVideoOutput(VideoOutputTrialTimer trial) async {
    if (!identical(_videoTrial, trial)) return;
    final target = _videoTrialTarget;
    final label = _videoTrialViewLabel;
    final item = _videoTrialItem;
    final forChannel = _videoTrialForChannel;
    final preferences = ref.read(channelVideoPreferencesProvider);
    final settings = ref.read(settingsProvider.notifier);
    final isLive = _session.isLive;
    _dismissVideoTrial();
    _syncCards();
    _rebuild();
    try {
      if (target != null) {
        if (forChannel && item != null) {
          await preferences.save(item.sourceId, item.key, target);
        } else {
          await settings.setExoView(target);
          if (item != null && isLive) {
            await preferences.save(item.sourceId, item.key, null);
          }
        }
      }
    } catch (_) {
      _videoTrialOverride.set(null);
      if (mounted && !_exiting) {
        _showPictureSaveFailure();
        await _controller.recreateEngine(kind: EngineKind.exo);
      }
      return;
    }
    _videoTrialOverride.set(null);
    if (!mounted || label == null) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.playerVideoOutputSwitched(label)),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _showPictureSaveFailure() {
    if (!mounted || _exiting) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).settings_saveFailed)),
    );
  }

  Future<void> _revertVideoOutput(VideoOutputTrialTimer trial) async {
    if (!identical(_videoTrial, trial)) return;
    _dismissVideoTrial();
    _videoTrialOverride.set(null);
    _syncCards();
    _rebuild();
    if (!mounted || _exiting) return;
    if (_controller.engineKind == EngineKind.exo) {
      await _controller.recreateEngine(kind: EngineKind.exo);
    }
  }

  void _dismissVideoTrial() {
    _videoTrial?.dispose();
    _videoTrial = null;
    _videoTrialTarget = null;
    _videoTrialViewLabel = null;
    _videoTrialItem = null;
    _videoTrialForChannel = false;
  }

  Future<void> _toggleFavorite() async {
    await _session.toggleFavorite();
    if (mounted) _showFavoriteSnack(added: _session.favorite);
  }

  void _showFavoriteSnack({required bool added}) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            added ? l10n.player_favoriteAdded : l10n.player_favoriteRemoved,
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _openOptions() async {
    final l10n = AppLocalizations.of(context);
    final action = await _dialog(
      () => showPlayerChoiceDialog<PlayerAction>(
        context,
        title: l10n.player_options,
        choices: [
          for (final a in _actions())
            PlayerChoice(value: a, label: _label(l10n, a), icon: _icon(a)),
        ],
      ),
    );
    if (action != null && mounted) await _perform(action);
  }

  /// The OSD's buttons and the options list, in order.
  List<PlayerAction> _actions() => [
    if (_session.isLive) PlayerAction.channels,
    if (_canDetach) ...[PlayerAction.detach, PlayerAction.split],
    if (_canEnterPip) PlayerAction.pictureInPicture,
    PlayerAction.audio,
    PlayerAction.subtitles,
    PlayerAction.aspect,
    if (!_session.isLive) PlayerAction.speed,
    if (_session.isLive) PlayerAction.favorite,
    if (_session.isLive) PlayerAction.addToList,
    PlayerAction.switchPlayer,
    if (_canSwitchVideoOutput) PlayerAction.videoOutput,
    PlayerAction.sleepTimer,
    if (_session.isLive) PlayerAction.guide,
    PlayerAction.stats,
    if (_window == null && _canSplit) PlayerAction.split,
    if (_session.isLive) PlayerAction.alternatives,
  ];

  String _label(AppLocalizations l10n, PlayerAction a) => switch (a) {
    PlayerAction.channels => l10n.playerChannels,
    PlayerAction.alternatives => l10n.alternativesTitle,
    PlayerAction.detach => l10n.playerDetach,
    PlayerAction.split => l10n.playerSplitScreen,
    PlayerAction.pictureInPicture => l10n.playerPictureInPicture,
    PlayerAction.audio => l10n.playerAudio,
    PlayerAction.subtitles => l10n.playerSubtitles,
    PlayerAction.aspect => l10n.playerAspectRatio,
    PlayerAction.speed =>
      _controller.speed == 1.0 ? l10n.playerSpeed : '${_controller.speed}x',
    PlayerAction.favorite =>
      _session.favorite ? l10n.liveRemoveFavorite : l10n.liveAddFavorite,
    PlayerAction.addToList => l10n.liveAddToList,
    PlayerAction.switchPlayer => l10n.playerSwitchPlayer,
    PlayerAction.videoOutput => l10n.playerVideoOutput,
    PlayerAction.sleepTimer => l10n.playerSleepTimer,
    PlayerAction.guide => l10n.playerGuide,
    PlayerAction.stats => l10n.playerStats,
  };

  IconData _icon(PlayerAction a) => switch (a) {
    PlayerAction.channels => Icons.list,
    PlayerAction.alternatives => Icons.swap_calls,
    PlayerAction.detach => Icons.open_in_new,
    PlayerAction.split => Icons.grid_view,
    PlayerAction.pictureInPicture => Icons.picture_in_picture_alt,
    PlayerAction.audio => Icons.audiotrack_outlined,
    PlayerAction.subtitles => Icons.subtitles_outlined,
    PlayerAction.aspect => Icons.aspect_ratio,
    PlayerAction.speed => Icons.speed,
    PlayerAction.favorite => _session.favorite ? Icons.star : Icons.star_border,
    PlayerAction.addToList => Icons.playlist_add,
    PlayerAction.switchPlayer => Icons.swap_horiz,
    PlayerAction.videoOutput => Icons.tune,
    PlayerAction.sleepTimer => Icons.bedtime_outlined,
    PlayerAction.guide => Icons.view_timeline_outlined,
    PlayerAction.stats => Icons.query_stats,
  };

  Future<void> _copyReport() async {
    final versionFuture = ref.read(appVersionProvider.future);
    String? version;
    try {
      version = await versionFuture.timeout(const Duration(seconds: 2));
    } on Object catch (_) {
      // The report works without it.
    }
    final report = await _session.buildReport(appVersion: version);
    await Clipboard.setData(ClipboardData(text: report));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).commonCopied),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  // ---------------------------------------------------------------------
  // Build.

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final formFactor = FormFactorScope.of(context);
    _pip?.setEligible(
      _canEnterPip &&
          !_panelVisible &&
          (ModalRoute.isCurrentOf(context) ?? false),
    );
    final overscan = overscanPadding(formFactor);
    final s = _session;
    final failed = _failed;
    final resume = s.resumeOffer;
    final countdown = s.countdown;
    final next = s.nextEpisode;
    final topBar = formFactor != FormFactor.tv || _window != null;
    // The OSD's top bar (Back, fullscreen) stays clickable: the stats and
    // the number badge in its corners move below it while it shows.
    final belowTopBar = EdgeInsetsDirectional.only(
      top: _osdVisible && !_cardShown && topBar
          ? OsdIconButton.size + Spacing.lg + Spacing.sm
          : 0,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        // Escape (desktop Back) goes through the PopScope too: the app maps
        // it to BackIntent, which AppFrame turns into maybePop. In window
        // fullscreen [_onKey] takes it first.
        body: Focus(
          focusNode: _rootNode,
          autofocus: true,
          // Arrows never move focus onto the invisible player itself
          // (from a card or the OSD); it is only focused on purpose.
          skipTraversal: true,
          onKeyEvent: _onKey,
          child: _mouse(
            Stack(
              fit: StackFit.expand,
              children: [
                KeyedSubtree(
                  key: const ValueKey('player-video'),
                  // A closing player stops showing the shared engine's
                  // surface (the next player may already show it).
                  child: _exiting
                      ? const ColoredBox(
                          color: Colors.black,
                          child: SizedBox.expand(),
                        )
                      : _controller.buildView(aspect: s.aspect),
                ),
                if (!_inPip) ...[
                  Positioned.fill(child: _gestures()),
                  if (!failed && resume == null)
                    ValueListenableBuilder<PlaybackState>(
                      valueListenable: _controller.state,
                      builder: (context, st, _) {
                        final phase = _controller.phase;
                        final buffering =
                            phase == PlaybackPhase.opening ||
                            (st.buffering && phase == PlaybackPhase.playing);
                        if (!buffering) return const SizedBox.shrink();
                        return const Center(
                          key: ValueKey('player-buffering'),
                          child: SizedBox.square(
                            dimension: 44,
                            child: CircularProgressIndicator(strokeWidth: 3),
                          ),
                        );
                      },
                    ),
                  if (_bannerVisible &&
                      !_osdVisible &&
                      !_cardShown &&
                      !_panelVisible)
                    Align(
                      alignment: AlignmentDirectional.bottomCenter,
                      child: Padding(
                        padding: overscan + const EdgeInsets.all(Spacing.lg),
                        child: _banner(),
                      ),
                    ),
                  if (_osdVisible && !_cardShown)
                    _osd(l10n, overscan, topBar: topBar),
                  SafeArea(
                    minimum: overscan + const EdgeInsets.all(Spacing.lg),
                    child: Stack(
                      children: [
                        Align(
                          alignment: Alignment.topCenter,
                          child: PlayerReconnectBanner(
                            status: _controller.reconnectStatus,
                          ),
                        ),
                        if (_statsVisible)
                          Align(
                            alignment: AlignmentDirectional.topStart,
                            child: Padding(
                              padding: belowTopBar,
                              child: PlayerStatsOverlay(
                                controller: _controller,
                                redactValue: _redact,
                                hdrDisplay: () {
                                  final caps = ref.read(deviceCapsProvider);
                                  return caps.hdrDisplay
                                      ? caps.hdrTypes.join(', ')
                                      : null;
                                }(),
                              ),
                            ),
                          ),
                        if (s.isLive ||
                            (_sleepTimer.active && !_sleepTimer.confirming))
                          Align(
                            alignment: AlignmentDirectional.topEnd,
                            child: Padding(
                              padding: belowTopBar,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (s.isLive) _numberBadge(),
                                  if (_sleepTimer.active &&
                                      !_sleepTimer.confirming) ...[
                                    if (s.isLive)
                                      const SizedBox(height: Spacing.xs),
                                    ListenableBuilder(
                                      listenable: _sleepTimer,
                                      builder: (context, _) => PlayerSleepBadge(
                                        remaining:
                                            _sleepTimer.remaining ??
                                            Duration.zero,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        if (_videoTrial case final trial?
                            when !failed && resume == null)
                          Center(
                            child: ListenableBuilder(
                              listenable: trial,
                              builder: (context, _) =>
                                  PlayerVideoOutputTrialCard(
                                    viewLabel: _videoTrialViewLabel ?? '',
                                    secondsLeft: trial.secondsLeft,
                                    keepNode: _videoTrialNode,
                                    onKeep: trial.keep,
                                    onRevert: trial.revert,
                                  ),
                            ),
                          ),
                        if (_sleepTimer.confirming &&
                            !failed &&
                            resume == null &&
                            _videoTrial == null)
                          Center(
                            child: ListenableBuilder(
                              listenable: _sleepTimer,
                              builder: (context, _) => PlayerSleepWarningCard(
                                seconds: _sleepTimer.warningSecondsLeft,
                                keepNode: _sleepKeepNode,
                                onKeepWatching: _sleepTimer.cancel,
                                onStopNow: _exit,
                              ),
                            ),
                          ),
                        if (countdown != null && next != null && !failed)
                          Align(
                            alignment: AlignmentDirectional.bottomEnd,
                            child: PlayerNextEpisodeCard(
                              seconds: countdown,
                              episode: next,
                              playNode: _nextNode,
                              onPlay: () => unawaited(s.playNextEpisode()),
                              onCancel: s.cancelNextEpisode,
                            ),
                          ),
                        if (resume != null && !failed)
                          Center(
                            child: PlayerResumePrompt(
                              title: s.title,
                              position: resume.position,
                              resumeNode: _resumeNode,
                              onResume: () =>
                                  unawaited(s.chooseResume(resume: true)),
                              onStartOver: () =>
                                  unawaited(s.chooseResume(resume: false)),
                            ),
                          ),
                        if (failed)
                          Center(
                            child: PlayerFailureCard(
                              message: l10n.playerPlaybackFailed,
                              details: s.error != null
                                  ? l10n.player_itemUnavailable
                                  : _redact(_controller.errorMessage ?? ''),
                              retryNode: _retryNode,
                              onRetry: () => unawaited(s.retry()),
                              onAlternatives: s.isLive
                                  ? () => unawaited(_pickAlternative())
                                  : null,
                              onTryOtherFormat: s.canTryOtherFormat
                                  ? () => unawaited(s.tryOtherFormat())
                                  : null,
                              onCopyReport: () => unawaited(_copyReport()),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_panelVisible)
                    Positioned.fill(
                      child: ChannelPanel(
                        key: _panel,
                        sourceId: s.sourceId,
                        list: _panelList(),
                        playingKey: s.request.item.key,
                        onTune: (source, entry) =>
                            unawaited(_tuneFromPanel(source, entry)),
                        onClose: _closePanel,
                        onChannelMenu: (entry, favorite) =>
                            unawaited(_panelChannelMenu(entry, favorite)),
                        onActivity: _restartPanelTimer,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Desktop: the mouse shows the OSD; the cursor hides while the OSD and
  /// cards are away.
  Widget _mouse(Widget child) {
    if (_window == null) return child;
    return MouseRegion(
      key: const ValueKey('player-mouse'),
      cursor: _osdVisible || _cardShown || _panelVisible || _exiting
          ? MouseCursor.defer
          : SystemMouseCursors.none,
      onHover: (_) => _onMouseMoved(),
      child: Listener(onPointerDown: _onPointerDown, child: child),
    );
  }

  /// A click gives the keyboard back to the player, should focus have
  /// gone elsewhere (the OSD, a card and the channel panel keep their own).
  void _onPointerDown(PointerDownEvent _) {
    if (_exiting || _rootNode.hasFocus) return;
    _focusRoot();
  }

  /// Engine errors and stats on screen: source secrets masked and no URL
  /// path at all ([hideUrlPaths]).
  String _redact(String value) =>
      hideUrlPaths(_session.source?.redactText(value) ?? redact(value));

  Widget _gestures() {
    // Desktop double clicks toggle fullscreen instead of seeking.
    final desktop = _window != null;
    final vod = !_session.isLive && !desktop;
    return LayoutBuilder(
      builder: (context, c) => GestureDetector(
        key: const ValueKey('player-gestures'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!_cardShown) _toggleOsd();
        },
        onDoubleTapDown: vod
            ? (d) => _doubleTapFraction = c.maxWidth <= 0
                  ? null
                  : d.localPosition.dx / c.maxWidth
            : null,
        onDoubleTap: desktop
            ? _toggleWindowFullscreen
            : vod
            ? _onDoubleTap
            : null,
      ),
    );
  }

  /// The live channel banner (zap target or current channel), or the VOD
  /// title.
  Widget _banner() {
    final s = _session;
    if (!s.isLive) {
      final title = s.title;
      if (title == null) return const SizedBox.shrink();
      return PlayerPanel(
        key: const ValueKey('player-banner'),
        child: BidiText(title, style: Theme.of(context).textTheme.titleLarge),
      );
    }
    final preview = s.zapPreview;
    if (preview == null) return _channelBanner(null, -1);
    return ValueListenableBuilder<ZapView>(
      valueListenable: preview,
      builder: (context, p, _) => _channelBanner(
        p.item,
        p.index,
        // The target's page is still being read: no name yet.
        loading: p.pending && p.item == null && p.digits.isEmpty,
      ),
    );
  }

  Widget _channelBanner(ZapEntry? entry, int index, {bool loading = false}) {
    final s = _session;
    if (loading) {
      return PlayerPanel(
        key: const ValueKey('player-banner'),
        maxWidth: 720,
        child: ChannelInfoRow(
          name: '',
          number: s.positionNumber(index),
          now: _clock.now(),
        ),
      );
    }
    final key = entry?.key ?? s.request.item.key;
    final current = key == s.request.item.key;
    final row = current ? (s.channel ?? s.channelFor(key)) : s.channelFor(key);
    final name = row?.name ?? (current ? s.title : null) ?? '';
    return PlayerPanel(
      key: const ValueKey('player-banner'),
      maxWidth: 720,
      child: ChannelInfoRow(
        name: name,
        number: row?.num ?? entry?.num ?? s.positionNumber(index),
        logo: row?.logo,
        nowNext: current ? s.nowNext : s.nowNextFor(key),
        now: _clock.now(),
        favorite: current && s.favorite,
      ),
    );
  }

  Widget _numberBadge() {
    final preview = _session.zapPreview;
    if (preview == null) return const SizedBox.shrink();
    return ValueListenableBuilder<ZapView>(
      valueListenable: preview,
      builder: (context, p, _) {
        if (p.digits.isEmpty) return const SizedBox.shrink();
        final item = p.item;
        final matched = item != null && _session.numberMatches(p);
        return PlayerNumberBadge(
          digits: p.digits,
          searching: p.searching,
          channelName: matched
              ? _session.channelFor(item.key)?.name ?? ''
              : null,
        );
      },
    );
  }

  /// The OSD; [topBar] adds Back (and on desktop the fullscreen button) for
  /// mouse and touch.
  Widget _osd(
    AppLocalizations l10n,
    EdgeInsets overscan, {
    required bool topBar,
  }) {
    final s = _session;
    final actions = _actions()
        .where((a) => a != PlayerAction.alternatives)
        .toList();
    final count = actions.length + (s.isLive ? 0 : 1);

    /// The row's buttons, [width] wide each.
    List<Widget> buttons(double width) {
      var first = true;
      FocusNode? firstNode() {
        if (!first) return null;
        first = false;
        return _osdFirstNode;
      }

      // Taken before the builder below runs (later, on every play/pause).
      final playNode = s.isLive ? null : firstNode();
      return [
        if (!s.isLive)
          ValueListenableBuilder<bool>(
            valueListenable: _playing,
            builder: (context, playing, _) => OsdButton(
              key: const ValueKey('player-osd-playPause'),
              focusNode: playNode,
              icon: playing ? Icons.pause : Icons.play_arrow,
              label: playing ? l10n.player_pause : l10n.vodPlay,
              width: width,
              onFocus: _restartOsdTimer,
              onSelect: () => unawaited(_controller.togglePlayPause()),
            ),
          ),
        for (final a in actions)
          OsdButton(
            key: ValueKey('player-osd-${a.name}'),
            focusNode: firstNode(),
            icon: _icon(a),
            label: _label(l10n, a),
            width: width,
            active: switch (a) {
              PlayerAction.favorite => s.favorite,
              PlayerAction.speed => _controller.speed != 1.0,
              PlayerAction.sleepTimer => _sleepTimer.active,
              PlayerAction.stats => _statsVisible,
              _ => false,
            },
            onFocus: _restartOsdTimer,
            onSelect: () => unawaited(_perform(a)),
          ),
      ];
    }

    final theme = Theme.of(context);
    final episode = s.episode;
    return Positioned.fill(
      key: const ValueKey('player-osd'),
      child: Column(
        children: [
          if (!s.isLive || topBar)
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xCC000000), Color(0x00000000)],
                ),
              ),
              padding: overscan + const EdgeInsets.all(Spacing.lg),
              child: Row(
                children: [
                  if (topBar) ...[
                    OsdIconButton(
                      key: const ValueKey('player-osd-back'),
                      icon: Icons.arrow_back,
                      label: l10n.commonBack,
                      onFocus: _restartOsdTimer,
                      onSelect: _exit,
                    ),
                    const SizedBox(width: Spacing.md),
                  ],
                  Expanded(
                    child: s.isLive
                        ? const SizedBox.shrink()
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BidiText(
                                s.title ?? '',
                                style: theme.textTheme.titleLarge,
                              ),
                              if (episode != null)
                                Text(
                                  l10n.player_episodeLabel(
                                    episode.season,
                                    episode.number,
                                  ),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                  ),
                  if (_window != null) ...[
                    const SizedBox(width: Spacing.md),
                    OsdIconButton(
                      key: const ValueKey('player-osd-fullscreen'),
                      icon: _windowFullscreen
                          ? Icons.fullscreen_exit
                          : Icons.fullscreen,
                      label: _windowFullscreen
                          ? l10n.playerExitFullscreen
                          : l10n.playerFullscreen,
                      onFocus: _restartOsdTimer,
                      onSelect: _toggleWindowFullscreen,
                    ),
                  ],
                ],
              ),
            ),
          const Spacer(),
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Color(0xE6000000), Color(0x00000000)],
              ),
            ),
            padding: overscan + const EdgeInsets.all(Spacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (s.isLive)
                  ChannelInfoRow(
                    name: s.channel?.name ?? s.title ?? '',
                    number:
                        s.channel?.num ??
                        s.positionNumber(s.zapPreview?.value.index ?? -1),
                    logo: s.channel?.logo,
                    nowNext: s.nowNext,
                    now: _clock.now(),
                    favorite: s.favorite,
                  )
                else
                  ValueListenableBuilder<PlaybackState>(
                    valueListenable: _controller.state,
                    builder: (context, st, _) => PlayerSeekBar(
                      focusNode: _seekBarNode,
                      position: st.position,
                      duration: st.duration,
                      target: _seek.target,
                      onFocus: _restartOsdTimer,
                      onSeekTo: (t) {
                        _restartOsdTimer();
                        _seek.jumpTo(t);
                      },
                    ),
                  ),
                const SizedBox(height: Spacing.md),
                // The buttons share the row (narrower down to a limit), so
                // all of them show on TV and phones.
                LayoutBuilder(
                  builder: (context, c) {
                    final width = (c.maxWidth / count - 2 * Spacing.xs)
                        .floorToDouble()
                        .clamp(OsdButton.minWidth, OsdButton.defaultWidth);
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: buttons(width)),
                    );
                  },
                ),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: Spacing.sm,
                  children: [
                    if (s.isLive)
                      TextButton.icon(
                        key: const ValueKey('player-osd-alternatives'),
                        onPressed: () => unawaited(_pickAlternative()),
                        icon: const Icon(Icons.swap_calls),
                        label: Text(l10n.alternativesTitle),
                      ),
                    TextButton.icon(
                      key: const ValueKey('player-osd-cast'),
                      onPressed: () => unawaited(_castToTv()),
                      icon: const Icon(Icons.cast),
                      label: Text(l10n.castTitle),
                    ),
                    const CompanionSendButton(),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
