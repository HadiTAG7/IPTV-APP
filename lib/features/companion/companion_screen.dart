import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import '../../l10n/gen/app_localizations.dart';
import 'companion_protocol.dart';
import 'companion_service.dart';

/// Home destination. Pairing is opt-in and survives navigation to the player.
class CompanionScreen extends ConsumerWidget {
  const CompanionScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(companionServiceProvider);
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final uri = service.server.pairingUri;
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              l10n.companionTitle,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(l10n.companionNetworkNotice),
            const SizedBox(height: 16),
            if (uri != null) ...[
              Center(
                child: SizedBox.square(
                  dimension: 220,
                  child: Semantics(
                    label: l10n.companionScan,
                    image: true,
                    child: ExcludeSemantics(
                      child: PrettyQrView.data(
                        data: uri.toString(),
                        decoration: const PrettyQrDecoration(
                          background: Colors.white,
                          quietZone: PrettyQrQuietZone.standard,
                          shape: PrettyQrSquaresSymbol(color: Colors.black),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(l10n.companionScan),
              Text(l10n.companionExpires),
              const SizedBox(height: 8),
              SelectableText(uri.toString()),
              Wrap(
                spacing: 12,
                children: [
                  TextButton.icon(
                    onPressed: () =>
                        Clipboard.setData(ClipboardData(text: uri.toString())),
                    icon: const Icon(Icons.copy),
                    label: Text(l10n.companionCopy),
                  ),
                  TextButton.icon(
                    onPressed: service.busy ? null : () => service.stop(),
                    icon: const Icon(Icons.link_off),
                    label: Text(l10n.companionDisable),
                  ),
                ],
              ),
            ] else
              FilledButton.icon(
                onPressed: service.busy
                    ? null
                    : () => _run(context, service.start),
                icon: const Icon(Icons.qr_code),
                label: Text(l10n.companionEnable),
              ),
            const Divider(height: 36),
            Text(
              l10n.companionDevices,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(l10n.companionHandoffNotice),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _addPeer(context, service),
              icon: const Icon(Icons.add_link),
              label: Text(l10n.companionAddDevice),
            ),
            if (service.peers.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(l10n.companionNoDevices),
              ),
            for (final peer in service.peers)
              ListTile(
                leading: const Icon(Icons.devices),
                title: Text(peer.authority),
                trailing: IconButton(
                  tooltip: l10n.companionRemoveDevice,
                  icon: const Icon(Icons.close),
                  onPressed: () => service.removePeer(peer),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Add to the fullscreen player's action bar. Reads the live registered
/// session at invocation, including the channel reached by zapping.
class CompanionSendButton extends ConsumerWidget {
  const CompanionSendButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    tooltip: AppLocalizations.of(context).companionSend,
    icon: const Icon(Icons.send_to_mobile),
    onPressed: () =>
        showCompanionSendDialog(context, ref.read(companionServiceProvider)),
  );
}

Future<void> showCompanionSendDialog(
  BuildContext context,
  CompanionService service,
) => showDialog<void>(
  context: context,
  builder: (_) => _SendDialog(service: service),
);

class _SendDialog extends StatefulWidget {
  const _SendDialog({required this.service});
  final CompanionService service;
  @override
  State<_SendDialog> createState() => _SendDialogState();
}

class _SendDialogState extends State<_SendDialog> {
  bool sending = false;
  String? message;
  Future<void> _send(Uri peer) async {
    setState(() {
      sending = true;
      message = null;
    });
    try {
      await widget.service.sendCurrent(peer);
      if (mounted) {
        setState(() => message = AppLocalizations.of(context).companionSent);
      }
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => message = _errorText(AppLocalizations.of(context), error),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !sending,
      child: AlertDialog(
        title: Text(l10n.companionSend),
        content: SizedBox(
          width: 400,
          child: ListenableBuilder(
            listenable: widget.service,
            builder: (context, _) => SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.companionHandoffNotice),
                  const SizedBox(height: 16),
                  if (sending) ...[
                    const LinearProgressIndicator(),
                    Text(l10n.companionWaiting),
                  ],
                  if (message != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(message!, semanticsLabel: message),
                    ),
                  for (final peer in widget.service.peers)
                    ListTile(
                      leading: const Icon(Icons.devices),
                      title: Text(peer.authority),
                      enabled: !sending,
                      onTap: sending ? null : () => _send(peer),
                    ),
                  if (widget.service.peers.isEmpty)
                    Text(l10n.companionNoDevices),
                  TextButton.icon(
                    onPressed: sending
                        ? null
                        : () => _addPeer(context, widget.service),
                    icon: const Icon(Icons.add_link),
                    label: Text(l10n.companionAddDevice),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: sending ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
        ],
      ),
    );
  }
}

Future<void> _addPeer(BuildContext context, CompanionService service) async {
  final text = await showDialog<String>(
    context: context,
    builder: (_) => const _PairDialog(),
  );
  if (text != null && context.mounted) {
    await _run(context, () async => service.addPeer(text));
  }
}

class _PairDialog extends StatefulWidget {
  const _PairDialog();
  @override
  State<_PairDialog> createState() => _PairDialogState();
}

class _PairDialogState extends State<_PairDialog> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.companionAddDevice),
      content: SizedBox(
        width: 430,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.companionPairInstructions),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              maxLength: 200,
              autocorrect: false,
              enableSuggestions: false,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: l10n.companionPairLink),
              onSubmitted: (value) => Navigator.of(context).pop(value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(controller.text),
          child: Text(l10n.companionAddDevice),
        ),
      ],
    );
  }
}

Future<void> _run(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } on Object catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_errorText(AppLocalizations.of(context), error)),
        ),
      );
    }
  }
}

String _errorText(AppLocalizations l10n, Object error) => switch (error) {
  CompanionException(code: 'account' || 'syncRequired' || 'missingSource') =>
    l10n.companionAccountRequired,
  CompanionException(code: 'declined') => l10n.companionDeclined,
  CompanionException(code: 'missingItem' || 'catchupUnsupported') =>
    l10n.companionMissingItem,
  CompanionException(code: 'connections') => l10n.companionConnections,
  _ => l10n.companionFailed,
};
