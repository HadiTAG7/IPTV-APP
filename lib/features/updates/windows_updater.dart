// In-app update on Windows: the verified release zip is unpacked next to
// the download, then a small PowerShell script waits for the app to close,
// copies the new files over the installed ones and starts the app again.
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../core/log/ring_log.dart';
import 'update_installer.dart';

/// Runs a process (Process.run / Process.start in tests).
typedef UpdateProcessRunner = Future<ProcessResult> Function(
  String exe,
  List<String> args,
);
typedef UpdateProcessStarter = Future<void> Function(
  String exe,
  List<String> args,
);

/// Applies a verified `iptv-player-windows-x64.zip`.
class WindowsUpdateApplier {
  WindowsUpdateApplier({
    String? executablePath,
    UpdateProcessRunner? run,
    UpdateProcessStarter? startDetached,
    void Function()? exitApp,
    int? processId,
    RingLog? log,
  }) : executablePath = executablePath ?? Platform.resolvedExecutable,
       _run = run ?? ((exe, args) => Process.run(exe, args)),
       _start =
           startDetached ??
           ((exe, args) async {
             await Process.start(exe, args, mode: ProcessStartMode.detached);
           }),
       _exit = exitApp ?? (() => exit(0)),
       _pid = processId ?? pid,
       _log = log ?? RingLog.instance;

  /// The running app's `.exe`; its folder is the one updated.
  final String executablePath;
  final UpdateProcessRunner _run;
  final UpdateProcessStarter _start;
  final void Function() _exit;
  final int _pid;
  final RingLog _log;

  Directory get installDir => File(executablePath).parent;
  String get exeName => executablePath.split(RegExp(r'[\\/]')).last;

  /// Whether the app may replace its own files (a portable copy in a
  /// folder the user can write to; not a protected folder such as
  /// Program Files).
  Future<bool> isSupported() async {
    final probe = File(
      '${installDir.path}${Platform.pathSeparator}.update-probe-$_pid',
    );
    try {
      await probe.writeAsString('ok', flush: true);
      await probe.delete();
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// Unpacks [zipPath], checks it holds this app, then hands over to the
  /// update script and closes the app.
  Future<InstallLaunchResult> apply(String zipPath) async {
    final zip = File(zipPath);
    if (!zipPath.toLowerCase().endsWith('.zip') || !await zip.exists()) {
      return const InstallLaunchResult(InstallLaunchStatus.invalidFile);
    }
    final stage = Directory('${zip.parent.path}${Platform.pathSeparator}stage');
    try {
      if (await stage.exists()) await stage.delete(recursive: true);
      await stage.create(recursive: true);
    } on FileSystemException catch (e) {
      return InstallLaunchResult(
        InstallLaunchStatus.failed,
        message: e.message,
      );
    }
    if (!await _unpack(zip.path, stage.path)) {
      _log.warn('Update: could not unpack the release');
      return const InstallLaunchResult(
        InstallLaunchStatus.invalidFile,
        message: 'unpack failed',
      );
    }
    final newExe = File('${stage.path}${Platform.pathSeparator}$exeName');
    if (!await newExe.exists()) {
      _log.warn('Update: the release does not hold $exeName');
      return const InstallLaunchResult(InstallLaunchStatus.packageMismatch);
    }
    final script = File(
      '${zip.parent.path}${Platform.pathSeparator}apply-update.ps1',
    );
    await script.writeAsString(kWindowsApplyScript, flush: true);
    _log.info('Update: closing to install the new version');
    try {
      await _start('powershell.exe', [
        '-NoProfile',
        '-NonInteractive',
        '-ExecutionPolicy',
        'Bypass',
        '-WindowStyle',
        'Hidden',
        '-File',
        script.path,
        '-AppPid',
        '$_pid',
        '-Stage',
        stage.path,
        '-Target',
        installDir.path,
        '-Exe',
        exeName,
      ]);
    } on Object catch (e) {
      return InstallLaunchResult(InstallLaunchStatus.failed, message: '$e');
    }
    _exit();
    return const InstallLaunchResult(InstallLaunchStatus.launched);
  }

  /// Windows' own `tar` (it refuses entries outside the folder), else
  /// PowerShell's Expand-Archive (which refuses them too).
  Future<bool> _unpack(String zip, String into) async {
    try {
      // Windows' bsdtar (another tar on PATH may not read zip files).
      final root = Platform.environment['SystemRoot'] ?? r'C:\Windows';
      final tar = await _run('$root\\System32\\tar.exe', [
        '-xf',
        zip,
        '-C',
        into,
      ]);
      if (tar.exitCode == 0) return true;
    } on Object {
      // No tar on this Windows: PowerShell below.
    }
    String quoted(String s) => "'${s.replaceAll("'", "''")}'";
    try {
      final ps = await _run('powershell.exe', [
        '-NoProfile',
        '-NonInteractive',
        '-ExecutionPolicy',
        'Bypass',
        '-Command',
        'Expand-Archive -LiteralPath ${quoted(zip)} '
            '-DestinationPath ${quoted(into)} -Force',
      ]);
      return ps.exitCode == 0;
    } on Object {
      return false;
    }
  }
}

/// Waits for the app to exit, copies the new files over the old ones
/// (retrying while Windows still holds them) and starts the app; the old
/// version starts again if copying fails.
@visibleForTesting
const kWindowsApplyScript = r'''
param(
  [int]$AppPid,
  [string]$Stage,
  [string]$Target,
  [string]$Exe
)
$log = Join-Path (Split-Path -Parent $Stage) 'apply-update.log'
"start $(Get-Date -Format o)" | Out-File -FilePath $log -Encoding utf8
try { Wait-Process -Id $AppPid -Timeout 60 -ErrorAction SilentlyContinue } catch {}
Start-Sleep -Milliseconds 700
$ok = $false
for ($i = 0; $i -lt 15 -and -not $ok; $i++) {
  & robocopy $Stage $Target /E /R:2 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
  if ($LASTEXITCODE -lt 8) { $ok = $true } else { Start-Sleep -Seconds 1 }
}
"copied=$ok code=$LASTEXITCODE" | Out-File -FilePath $log -Append -Encoding utf8
Start-Process -FilePath (Join-Path $Target $Exe) -WorkingDirectory $Target
if ($ok) { Remove-Item -LiteralPath $Stage -Recurse -Force -ErrorAction SilentlyContinue }
''';
