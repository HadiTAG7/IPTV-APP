import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.dart';
import '../../widgets/bidi_text.dart';
import 'release_notes.dart';
import 'update_controller.dart';
import 'update_models.dart';
import 'update_validation.dart';

/// Opens the in-app update dialog and starts a release check when needed.
Future<void> showUpdateDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const UpdateDialog());

/// Dialog for checking official GitHub releases, showing version & release
/// notes, downloading and SHA-256-verifying the Android APK, and handling
/// explicit user confirmation + Android "Install unknown apps" permission
/// return.
class UpdateDialog extends ConsumerStatefulWidget {
  const UpdateDialog({super.key});

  @override
  ConsumerState<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends ConsumerState<UpdateDialog>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = ref.read(updateControllerProvider);
      // Start a fresh check unless a download or verified update is already
      // active so re-opening the dialog resumes where the user left off.
      if (state.phase == UpdatePhase.idle ||
          state.phase == UpdatePhase.upToDate ||
          state.phase == UpdatePhase.failed) {
        unawaited(
          ref.read(updateControllerProvider.notifier).checkForUpdates(),
        );
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(updateControllerProvider.notifier).onAppResumed());
    }
  }

  void _closeOrCancel(UpdateState state) {
    final controller = ref.read(updateControllerProvider.notifier);
    if (state.phase == UpdatePhase.checking ||
        state.phase == UpdatePhase.downloading ||
        state.phase == UpdatePhase.verifying) {
      controller.cancelDownload();
      if (state.phase == UpdatePhase.checking && mounted) {
        Navigator.of(context).pop();
      }
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(updateControllerProvider);
    final platform = ref.watch(targetPlatformProvider);
    final isAndroid = platform == TargetPlatform.android;
    final isWindows = platform == TargetPlatform.windows;
    final controller = ref.read(updateControllerProvider.notifier);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) return;
        if (state.phase == UpdatePhase.checking ||
            state.phase == UpdatePhase.downloading ||
            state.phase == UpdatePhase.verifying) {
          controller.cancelDownload();
        }
      },
      child: AlertDialog(
        key: const ValueKey('update-dialog'),
        title: Text(l10n.updateDialogTitle),
        content: SizedBox(
          width: 480,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 340),
            child: SingleChildScrollView(
              child: _buildBody(
                context,
                l10n,
                state,
                isAndroid: isAndroid,
                isWindows: isWindows,
              ),
            ),
          ),
        ),
        actions: _buildActions(
          context,
          l10n,
          state,
          controller,
          isAndroid: isAndroid,
          isWindows: isWindows,
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    UpdateState state, {
    required bool isAndroid,
    required bool isWindows,
  }) {
    final theme = Theme.of(context).textTheme;
    final installedLabel = state.installedVersion?.displayLabel;
    final release = state.release;
    final latestLabel = release?.version.displayLabel;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (installedLabel != null)
          BidiText(
            l10n.updateCurrentVersion(installedLabel),
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        if (latestLabel != null) ...[
          const SizedBox(height: Spacing.xs),
          BidiText(
            l10n.updateLatestVersion(latestLabel),
            style: theme.titleSmall?.copyWith(color: AppColors.accent),
          ),
        ],
        if (installedLabel != null || latestLabel != null)
          const SizedBox(height: Spacing.md),
        switch (state.phase) {
          UpdatePhase.idle || UpdatePhase.checking => Row(
            children: [
              const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(child: Text(l10n.updateChecking)),
            ],
          ),
          UpdatePhase.upToDate => Row(
            children: [
              const Icon(
                Icons.check_circle_outline,
                color: AppColors.success,
                size: 22,
              ),
              const SizedBox(width: Spacing.md),
              Expanded(child: Text(l10n.updateUpToDate)),
            ],
          ),
          UpdatePhase.available => _AvailableSection(
            state: state,
            isAndroid: isAndroid,
            isWindows: isWindows,
          ),
          UpdatePhase.downloading => _DownloadingSection(state: state),
          UpdatePhase.verifying => Row(
            children: [
              const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(child: Text(l10n.updateVerifying)),
            ],
          ),
          UpdatePhase.readyToInstall => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.verified_outlined,
                    color: AppColors.success,
                    size: 22,
                  ),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: Text(l10n.updateReadyTitle, style: theme.titleSmall),
                  ),
                ],
              ),
              const SizedBox(height: Spacing.sm),
              Text(
                isWindows ? l10n.updateReadyBodyWindows : l10n.updateReadyBody,
                style: theme.bodyMedium,
              ),
              if (state.permissionGrantedOnReturn) ...[
                const SizedBox(height: Spacing.sm),
                Text(
                  l10n.updatePermissionGrantedNote,
                  key: const ValueKey('update-permission-granted-note'),
                  style: theme.bodySmall?.copyWith(color: AppColors.success),
                ),
              ],
            ],
          ),
          UpdatePhase.permissionRequired => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.admin_panel_settings_outlined,
                    color: AppColors.warning,
                    size: 22,
                  ),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: Text(
                      l10n.updatePermissionTitle,
                      style: theme.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Spacing.sm),
              Text(l10n.updatePermissionBody, style: theme.bodyMedium),
              if (state.permissionSettingsUnavailable) ...[
                const SizedBox(height: Spacing.sm),
                Text(
                  l10n.updatePermissionSettingsUnavailable,
                  style: theme.bodySmall?.copyWith(color: AppColors.warning),
                ),
              ],
            ],
          ),
          UpdatePhase.launchingInstaller => Row(
            children: [
              const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(child: Text(l10n.updateLaunchingInstaller)),
            ],
          ),
          UpdatePhase.installerOpened => Row(
            children: [
              const Icon(
                Icons.system_update_alt,
                color: AppColors.accent,
                size: 22,
              ),
              const SizedBox(width: Spacing.md),
              Expanded(child: Text(l10n.updateInstallerOpenedBody)),
            ],
          ),
          UpdatePhase.failed => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline, color: AppColors.error, size: 22),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: Text(
                  _failureMessage(l10n, state.failureKind),
                  key: const ValueKey('update-error-message'),
                ),
              ),
            ],
          ),
        },
      ],
    );
  }

  List<Widget> _buildActions(
    BuildContext context,
    AppLocalizations l10n,
    UpdateState state,
    UpdateController controller, {
    required bool isAndroid,
    required bool isWindows,
  }) {
    final selfUpdates = (isAndroid || isWindows) && state.canSelfUpdate;
    Widget openPage({bool autofocus = false}) => TextButton(
      key: const ValueKey('update-open-page'),
      autofocus: autofocus,
      onPressed: () => unawaited(controller.openReleasePage()),
      child: Text(l10n.updateOpenDownloadPage),
    );
    switch (state.phase) {
      case UpdatePhase.idle:
      case UpdatePhase.checking:
        return [
          TextButton(
            key: const ValueKey('update-cancel'),
            autofocus: true,
            onPressed: () => _closeOrCancel(state),
            child: Text(l10n.commonCancel),
          ),
        ];
      case UpdatePhase.upToDate:
        return [
          TextButton(
            key: const ValueKey('update-recheck'),
            onPressed: () => unawaited(controller.checkForUpdates()),
            child: Text(l10n.updateCheckAgain),
          ),
          FilledButton(
            key: const ValueKey('update-close'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
        ];
      case UpdatePhase.available:
        return [
          TextButton(
            key: const ValueKey('update-close'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
          if (selfUpdates)
            FilledButton(
              key: const ValueKey('update-download'),
              autofocus: true,
              onPressed: () => unawaited(controller.downloadUpdate()),
              child: Text(
                isWindows
                    ? l10n.updateDownloadInstallAction
                    : l10n.updateDownloadAction,
              ),
            )
          else if (isAndroid || isWindows)
            openPage(autofocus: true),
        ];
      case UpdatePhase.downloading:
      case UpdatePhase.verifying:
        return [
          TextButton(
            key: const ValueKey('update-cancel'),
            autofocus: true,
            onPressed: () => _closeOrCancel(state),
            child: Text(l10n.commonCancel),
          ),
        ];
      case UpdatePhase.readyToInstall:
        return [
          TextButton(
            key: const ValueKey('update-close'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
          FilledButton(
            key: const ValueKey('update-install'),
            autofocus: true,
            onPressed: () => unawaited(controller.confirmAndInstall()),
            child: Text(
              isWindows
                  ? l10n.updateInstallRestartAction
                  : l10n.updateInstallAction,
            ),
          ),
        ];
      case UpdatePhase.permissionRequired:
        return [
          TextButton(
            key: const ValueKey('update-close'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          if (state.permissionSettingsOpened ||
              state.permissionSettingsUnavailable)
            TextButton(
              key: const ValueKey('update-retry-install'),
              onPressed: () => unawaited(controller.confirmAndInstall()),
              child: Text(l10n.updateInstallAction),
            ),
          FilledButton(
            key: const ValueKey('update-open-settings'),
            autofocus: true,
            onPressed: () =>
                unawaited(controller.openInstallPermissionSettings()),
            child: Text(l10n.updatePermissionSettingsAction),
          ),
        ];
      case UpdatePhase.launchingInstaller:
        return [
          TextButton(
            key: const ValueKey('update-close'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
        ];
      case UpdatePhase.installerOpened:
        return [
          TextButton(
            key: const ValueKey('update-open-installer-again'),
            onPressed: () => unawaited(controller.confirmAndInstall()),
            child: Text(l10n.updateOpenInstallerAgain),
          ),
          FilledButton(
            key: const ValueKey('update-close'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
        ];
      case UpdatePhase.failed:
        return [
          TextButton(
            key: const ValueKey('update-close'),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonClose),
          ),
          if (isAndroid || isWindows) openPage(),
          FilledButton(
            key: const ValueKey('update-retry'),
            autofocus: true,
            onPressed: () => unawaited(controller.checkForUpdates()),
            child: Text(l10n.commonRetry),
          ),
        ];
    }
  }
}

class _AvailableSection extends StatelessWidget {
  const _AvailableSection({
    required this.state,
    required this.isAndroid,
    required this.isWindows,
  });

  final UpdateState state;
  final bool isAndroid;
  final bool isWindows;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final release = state.release;
    final notes = releaseNotesFor(
      release?.body ?? '',
      arabic: Localizations.localeOf(context).languageCode == 'ar',
    );
    final asset = state.selectedAsset;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.wasCancelled) ...[
          Text(
            l10n.updateDownloadCancelled,
            key: const ValueKey('update-cancelled-note'),
            style: theme.bodySmall?.copyWith(color: AppColors.warning),
          ),
          const SizedBox(height: Spacing.sm),
        ],
        Text(l10n.updateReleaseNotes, style: theme.titleSmall),
        const SizedBox(height: Spacing.xs),
        Container(
          padding: const EdgeInsets.all(Spacing.md),
          decoration: const BoxDecoration(
            color: AppColors.surfaceHigh,
            borderRadius: Radii.mdAll,
          ),
          child: Text(
            notes.isEmpty ? l10n.updateNoReleaseNotes : notes,
            key: const ValueKey('update-release-notes'),
            style: theme.bodySmall?.copyWith(height: 1.45),
          ),
        ),
        const SizedBox(height: Spacing.md),
        if (isWindows && asset != null && state.canSelfUpdate) ...[
          BidiText(
            l10n.updatePackageInfo(asset.name, formatUpdateBytes(asset.size)),
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: Spacing.xs),
          Text(
            l10n.updateWindowsRestartNote,
            key: const ValueKey('update-windows-restart-note'),
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ] else if (isAndroid) ...[
          if (asset != null && state.canSelfUpdate)
            BidiText(
              l10n.updatePackageInfo(asset.name, formatUpdateBytes(asset.size)),
              style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
            )
          else
            Text(
              state.selectedAsset == null
                  ? l10n.updateErrorNoCompatibleAsset
                  : state.checksumAsset == null
                  ? l10n.updateErrorChecksumMissing
                  : l10n.updateErrorUnsupported,
              key: const ValueKey('update-android-unavailable-note'),
              style: theme.bodySmall?.copyWith(color: AppColors.warning),
            ),
        ] else ...[
          Text(
            l10n.updateWindowsNotice,
            key: const ValueKey('update-windows-notice'),
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: Spacing.sm),
          Text(
            l10n.updateOfficialReleasesLabel,
            style: theme.labelMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: Spacing.xxs),
          Text(
            (release?.htmlUrl ?? Uri.parse(kLatestReleaseWebUrl)).toString(),
            key: const ValueKey('update-release-url'),
            textDirection: TextDirection.ltr,
            textAlign: Directionality.of(context) == TextDirection.rtl
                ? TextAlign.right
                : TextAlign.left,
            style: theme.bodySmall?.copyWith(color: AppColors.accent),
          ),
        ],
      ],
    );
  }
}

class _DownloadingSection extends StatelessWidget {
  const _DownloadingSection({required this.state});

  final UpdateState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final progress = state.progress;
    final pct = progress == null ? null : (progress * 100).round();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.updateDownloading, style: theme.titleSmall),
        const SizedBox(height: Spacing.md),
        LinearProgressIndicator(
          key: const ValueKey('update-download-progress-bar'),
          value: progress,
          minHeight: 6,
          backgroundColor: AppColors.progressTrack,
        ),
        const SizedBox(height: Spacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: BidiText(
                state.totalBytes > 0
                    ? l10n.updateDownloadProgress(
                        formatUpdateBytes(state.receivedBytes),
                        formatUpdateBytes(state.totalBytes),
                      )
                    : formatUpdateBytes(state.receivedBytes),
                style: theme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            if (pct != null)
              Text(
                '$pct%',
                textDirection: TextDirection.ltr,
                style: theme.bodySmall?.copyWith(color: AppColors.accent),
              ),
          ],
        ),
      ],
    );
  }
}

String _failureMessage(AppLocalizations l10n, UpdateFailureKind? kind) =>
    switch (kind) {
      UpdateFailureKind.rateLimited => l10n.updateErrorRateLimited,
      UpdateFailureKind.invalidRelease => l10n.updateErrorInvalidRelease,
      UpdateFailureKind.untrustedUrl => l10n.updateErrorUntrustedUrl,
      UpdateFailureKind.noCompatibleAsset => l10n.updateErrorNoCompatibleAsset,
      UpdateFailureKind.checksumMissing => l10n.updateErrorChecksumMissing,
      UpdateFailureKind.checksumMalformed => l10n.updateErrorChecksumMalformed,
      UpdateFailureKind.checksumMismatch => l10n.updateErrorChecksumMismatch,
      UpdateFailureKind.sizeLimitExceeded => l10n.updateErrorSizeLimit,
      UpdateFailureKind.storage => l10n.updateErrorStorage,
      UpdateFailureKind.installUnsupported => l10n.updateErrorUnsupported,
      UpdateFailureKind.installPackageMismatch =>
        l10n.updateErrorPackageMismatch,
      UpdateFailureKind.installDowngrade => l10n.updateErrorDowngrade,
      UpdateFailureKind.installFailed => l10n.updateErrorInstallFailed,
      UpdateFailureKind.network || null => l10n.updateErrorNetwork,
    };
