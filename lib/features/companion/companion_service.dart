import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/account_controller.dart';
import '../../app/app.dart' show navigatorKeyProvider;
import '../../app/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../player/connection_budget.dart';
import '../../player/ui/play_request.dart';
import '../../player/ui/player_route.dart';
import 'companion_catalog.dart';
import 'companion_protocol.dart';

enum CompanionControl {
  toggle,
  previous,
  next,
  stop,
  volumeUp,
  volumeDown,
  seekForward,
  seekBack,
}

/// Register the current player screen and remove it on dispose. [stop] MUST
/// await the engine's actual stop/close and cancel pending tune/reconnect work.
/// [play] replaces the current item (including source/VOD changes), respecting
/// the normal connection budget. It must not stack a second active player.
class CompanionPlaybackBinding {
  const CompanionPlaybackBinding({
    required this.request,
    required this.position,
    required this.control,
    required this.stop,
    required this.play,
  });
  final PlayRequest Function() request;
  final Duration Function() position;
  final Future<void> Function(CompanionControl) control;
  final Future<void> Function() stop;
  final Future<void> Function(PlayRequest) play;
}

final companionServiceProvider = Provider<CompanionService>((ref) {
  final account = ref.watch(accountControllerProvider);
  final navigator = ref.watch(navigatorKeyProvider);
  final service = CompanionService(
    catalog: CompanionCatalog(
      ref.watch(databaseProvider),
      ref.watch(sourceRepositoryProvider),
    ),
    accountId: () => account.companionAccountId,
    proof: account.companionProof,
    context: () => navigator.currentContext,
    fits: (source) =>
        ref.read(connectionBudgetProvider).without(player: true).fits(source),
    open: (request) async {
      final context = navigator.currentContext;
      if (context == null || !context.mounted) {
        throw const CompanionException('unavailable');
      }
      // openPlayer's future lasts for the entire route, not until playback.
      unawaited(openPlayer(context, request));
    },
  );
  final subscription = account.views.listen((_) => service.accountChanged());
  ref.onDispose(() {
    unawaited(subscription.cancel());
    service.dispose();
  });
  return service;
});

class CompanionService extends ChangeNotifier with WidgetsBindingObserver {
  CompanionService({
    required this.catalog,
    required this.accountId,
    required this.proof,
    required this.context,
    required this.fits,
    required this.open,
  }) {
    _account = accountId();
    server = CompanionServer(
      remote: _remote,
      accountId: accountId,
      proof: proof,
      prepare: _prepare,
      commit: _commit,
    );
    sender = CompanionSender(accountId: accountId, proof: proof);
    WidgetsBinding.instance.addObserver(this);
  }
  final CompanionCatalog catalog;
  final String? Function() accountId;
  final CompanionProof proof;
  final BuildContext? Function() context;
  final bool Function(int source) fits;
  final Future<void> Function(PlayRequest) open;
  late final CompanionServer server;
  late final CompanionSender sender;
  CompanionPlaybackBinding? _playback;
  String? _account;
  bool _disposed = false;
  bool busy = false;
  Timer? _expiry;
  final List<Uri> _peers = [];
  List<Uri> get peers => List.unmodifiable(_peers);
  DialogRoute<bool>? _approval;
  int _epoch = 0;
  Completer<bool>? _mount;
  PlayRequest? _mountRequest;
  bool get hasPlayback => _playback != null;

  VoidCallback register(CompanionPlaybackBinding binding) {
    _playback = binding;
    final target = _mountRequest;
    if (target != null && _sameItem(binding.request(), target)) {
      if (_mount?.isCompleted == false) _mount!.complete(true);
      _mount = null;
      _mountRequest = null;
    }
    // Registration is called from player initState: never notify during build.
    return () {
      if (identical(_playback, binding)) _playback = null;
    };
  }

  void addPeer(String text) {
    final uri = parseCompanionPairing(text);
    _peers.removeWhere((p) => p.origin == uri.origin);
    if (_peers.length >= 8) _peers.removeAt(0);
    _peers.add(uri);
    notifyListeners();
  }

  void removePeer(Uri peer) {
    _peers.remove(peer);
    notifyListeners();
  }

  Future<void> start() async {
    if (busy || _disposed) return;
    busy = true;
    notifyListeners();
    try {
      await server.start();
      _expiry?.cancel();
      _expiry = Timer(server.lifetime, () => unawaited(stop()));
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> stop() async {
    _epoch++;
    _expiry?.cancel();
    catalog.clear();
    if (_mount?.isCompleted == false) _mount!.complete(false);
    _mount = null;
    _mountRequest = null;
    _dismissApproval();
    await server.close();
    if (!_disposed) notifyListeners();
  }

  void accountChanged() {
    final next = accountId();
    if (_account == next) return;
    _account = next;
    _peers.clear();
    unawaited(stop());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _peers.clear();
      unawaited(stop());
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _peers.clear();
    unawaited(stop());
    super.dispose();
  }

  Future<Map<String, Object?>> _remote(Map<String, Object?> request) async {
    final epoch = _epoch;
    final action = request['action'];
    if (action == 'sources') return {'sources': await catalog.sourceList()};
    if (action == 'state') {
      return {
        'active': hasPlayback,
        'title': _playback?.request().displayTitle ?? '',
      };
    }
    if (action == 'moveList') {
      final source = request['source'];
      final id = request['listId'];
      final direction = request['direction'];
      final expected = request['expected'];
      if (source is! int ||
          source <= 0 ||
          id is! int ||
          direction is! int ||
          expected is! List ||
          expected.length > 500 ||
          expected.any((e) => e is! int)) {
        throw const CompanionException('invalid');
      }
      return {
        'lists': await catalog.moveList(
          source,
          id,
          direction,
          expected.cast<int>(),
        ),
      };
    }
    if (action == 'lists' || action == 'channels') {
      final source = request['source'];
      if (source is! int || source <= 0) {
        throw const CompanionException('invalid');
      }
      if (action == 'lists') return {'lists': await catalog.lists(source)};
      final list = request['list'];
      final query = request['query'];
      final offset = request['offset'];
      if (list is! String ||
          list.length > 300 ||
          query is! String ||
          offset is! int) {
        throw const CompanionException('invalid');
      }
      return catalog.channels(source, list, query, offset);
    }
    if (action == 'control') {
      final name = request['control'];
      final command = CompanionControl.values
          .where((c) => c.name == name)
          .firstOrNull;
      final playback = _playback;
      if (command == null || playback == null) {
        throw const CompanionException('unavailable');
      }
      if (epoch != _epoch) throw const CompanionException('expired');
      await playback.control(command);
      return {'ok': true};
    }
    if (action == 'tune') {
      final handle = request['handle'];
      if (handle is! String || handle.length != 43) {
        throw const CompanionException('invalid');
      }
      await _play(catalog.requestFor(handle));
      return {'ok': true};
    }
    throw const CompanionException('invalid');
  }

  Future<void> _play(PlayRequest request) async {
    if (_mount != null) throw const CompanionException('busy');
    if (!fits(request.sourceId)) throw const CompanionException('connections');
    final ready = _mount = Completer<bool>();
    _mountRequest = request;
    try {
      final playback = _playback;
      if (playback == null) {
        await open(request);
      } else {
        await playback.play(request);
      }
      final current = _playback;
      if (current != null &&
          _sameItem(current.request(), request) &&
          !ready.isCompleted) {
        ready.complete(true);
      }
      if (!await ready.future.timeout(const Duration(seconds: 10))) {
        throw const CompanionException('expired');
      }
    } finally {
      // On timeout fail closed: another request cannot stack behind a route
      // that is still mounting. Registration or Stop/re-pair releases it.
      if (ready.isCompleted && identical(_mount, ready)) {
        _mount = null;
        _mountRequest = null;
      }
    }
  }

  bool _sameItem(PlayRequest a, PlayRequest b) =>
      a.sourceId == b.sourceId && a.kind == b.kind && a.item.key == b.item.key;

  Future<bool> _prepare(CompanionHandoff item) async {
    final epoch = _epoch;
    final elapsed = Stopwatch()..start();
    final request = await catalog
        .resolve(item)
        .timeout(const Duration(seconds: 15));
    if (!fits(request.sourceId)) throw const CompanionException('connections');
    final ctx = context();
    if (ctx == null || !ctx.mounted || epoch != _epoch || !server.running) {
      return false;
    }
    final l10n = AppLocalizations.of(ctx);
    final route = DialogRoute<bool>(
      context: ctx,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        title: Text(l10n.companionAcceptTitle),
        content: Text(
          '${request.displayTitle ?? l10n.companionTitle}\n\n${l10n.companionAcceptMessage}',
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.companionAccept),
          ),
        ],
      ),
    );
    _approval = route;
    final timer = Timer(const Duration(seconds: 40) - elapsed.elapsed, () {
      if (identical(_approval, route)) _dismissApproval();
    });
    try {
      return await Navigator.of(ctx).push(route) == true && epoch == _epoch;
    } finally {
      timer.cancel();
      if (identical(_approval, route)) _approval = null;
    }
  }

  void _dismissApproval() {
    final route = _approval;
    _approval = null;
    if (route != null && route.isActive) {
      route.navigator?.removeRoute(route, false);
    }
  }

  Future<void> _commit(CompanionHandoff item) async {
    final epoch = _epoch;
    final uid = accountId();
    final request = await catalog.resolve(item);
    if (epoch != _epoch || uid == null || accountId() != uid) {
      throw const CompanionException('expired');
    }
    // [play] handles the receiving screen's own stop/replace. The signed
    // sender commit is sent only after its stream has fully stopped.
    await _play(request);
  }

  Future<void> sendCurrent(Uri peer) async {
    final binding = _playback;
    final epoch = _epoch;
    if (binding == null || accountId() == null) {
      throw const CompanionException('account');
    }
    final request = binding.request();
    final item = await catalog.describe(request, binding.position());
    var finalPosition = binding.position();
    await sender.send(
      peer,
      item,
      () async {
        final current = binding.request();
        if (epoch != _epoch ||
            !identical(binding, _playback) ||
            current.sourceId != request.sourceId ||
            current.kind != request.kind ||
            current.item.key != request.item.key) {
          throw const CompanionException('changed');
        }
        finalPosition = binding.position();
        await binding.stop();
      },
      position: () => finalPosition,
      isCurrent: () => !_disposed && epoch == _epoch,
    );
  }
}
