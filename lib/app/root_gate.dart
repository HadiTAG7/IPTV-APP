import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/live/live_actions.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../player/ui/play_request.dart';
import '../widgets/states.dart';
import 'home_shell.dart';
import 'providers.dart';

/// First screen: onboarding while there is no source (or while onboarding
/// holds the screen, see [onboardingHoldProvider]), else the home shell.
///
/// Sources are watched, so saving the first source switches to the shell
/// and deleting the last one returns to onboarding. Routes pushed on top
/// (e.g. an import progress page) stay where they are. The shell is shown
/// only once the saved active source is known
/// ([activeSourceReadyProvider]), so it never starts on the wrong one.
class RootGate extends ConsumerStatefulWidget {
  const RootGate({super.key});

  @override
  ConsumerState<RootGate> createState() => _RootGateState();
}

class _RootGateState extends ConsumerState<RootGate> {
  bool _checkedStartup = false;

  Future<void> _playLastChannel(int sourceId) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final log = ref.read(ringLogProvider);
    try {
      final channels = await ref
          .read(recentDaoProvider)
          .recentChannels(sourceId, limit: 1);
      if (!mounted ||
          channels.isEmpty ||
          ModalRoute.of(context)?.isCurrent != true ||
          ref.read(activeSourceIdProvider) != sourceId ||
          !ref.read(settingsProvider).playLastChannelOnStart) {
        return;
      }
      final request = PlayRequest(
        sourceId: sourceId,
        item: channels.first.toPlayable(),
      );
      final gate = ref.read(playGateProvider);
      await gate.run(() => playLiveChannel(context, ref, request));
    } on Object catch (e, st) {
      log.error('Opening the last channel failed', e, st);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sources = ref.watch(sourcesProvider);
    final hold = ref.watch(onboardingHoldProvider);
    final ready = ref.watch(activeSourceReadyProvider);
    final list = sources.value;
    if (list == null || !ready) {
      return Scaffold(
        body: sources.hasError
            ? ErrorView(onRetry: () => ref.invalidate(sourcesProvider))
            : const LoadingView(),
      );
    }
    if (!_checkedStartup) {
      _checkedStartup = true;
      final id = ref.read(activeSourceIdProvider);
      if (!hold &&
          id != null &&
          ref.read(settingsProvider).playLastChannelOnStart) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => unawaited(_playLastChannel(id)),
        );
      }
    }
    if (list.isEmpty || hold) {
      return const Scaffold(
        key: ValueKey('onboarding'),
        body: SafeArea(child: OnboardingScreen()),
      );
    }
    return const HomeShell(key: ValueKey('home'));
  }
}
