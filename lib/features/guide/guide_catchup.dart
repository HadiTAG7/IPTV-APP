// Xtream catch-up / archive eligibility and playback request helpers.
import '../../core/db/app_db.dart';
import '../../epg/epg_models.dart';
import '../../player/ui/play_request.dart';
import '../../sources/models.dart';

/// Catch-up availability of one programme on a channel at a point in time.
enum CatchupStatus {
  /// Past programme within the channel's Xtream archive window; playable now.
  available,

  /// Past programme on an Xtream catch-up channel, but older than its archive
  /// window.
  expired,

  /// Not eligible for catch-up (live/future programme, non-Xtream source, or
  /// channel has no archive).
  unavailable,
}

/// Whether [channel] on a [sourceKind] source advertises Xtream catch-up with
/// a positive archive window.
bool channelSupportsXtreamCatchup(SourceKind sourceKind, ChannelRow channel) =>
    sourceKind == SourceKind.xtream &&
    channel.catchupMode == 'xc' &&
    channel.catchupDays > 0;

/// Earliest programme start instant covered by [channel]'s archive window at
/// [now], or null when [channel] has no Xtream catch-up.
DateTime? catchupWindowStart(
  SourceKind sourceKind,
  ChannelRow channel,
  DateTime now,
) {
  if (!channelSupportsXtreamCatchup(sourceKind, channel)) return null;
  final days = channel.catchupDays.clamp(1, kMaxCatchupWindowDays);
  return now.toUtc().subtract(Duration(days: days));
}

/// Effective catch-up archive status of [programme] on [channel] at [now].
CatchupStatus catchupStatusOf({
  required SourceKind sourceKind,
  required ChannelRow channel,
  required EpgProgramme? programme,
  required DateTime now,
}) {
  if (programme == null || !channelSupportsXtreamCatchup(sourceKind, channel)) {
    return CatchupStatus.unavailable;
  }
  // Only completed programmes with positive duration can be played from archive.
  if (programme.stop.isAfter(now) || !programme.stop.isAfter(programme.start)) {
    return CatchupStatus.unavailable;
  }
  final cutoff = catchupWindowStart(sourceKind, channel, now)!;
  return programme.start.isBefore(cutoff)
      ? CatchupStatus.expired
      : CatchupStatus.available;
}

/// Whether [programme] on [channel] can be played via Xtream catch-up at [now].
bool canPlayCatchup({
  required SourceKind sourceKind,
  required ChannelRow channel,
  required EpgProgramme? programme,
  required DateTime now,
}) =>
    catchupStatusOf(
      sourceKind: sourceKind,
      channel: channel,
      programme: programme,
      now: now,
    ) ==
    CatchupStatus.available;

/// Duration of [programme] rounded up to whole minutes (clamped 1 min .. 24 h)
/// for Xtream `/timeshift/...` URLs.
int catchupDurationMinutes(EpgProgramme programme) {
  final seconds = programme.stop.difference(programme.start).inSeconds;
  if (seconds <= 0) return 1;
  return ((seconds + 59) ~/ 60).clamp(1, 24 * 60);
}

/// Builds a [PlayRequest] for Xtream catch-up playback of a past [programme].
PlayRequest guideCatchupPlayRequest({
  required int sourceId,
  required ChannelRow channel,
  required EpgProgramme programme,
}) {
  final durationMin = catchupDurationMinutes(programme);
  final title = programme.title.trim().isEmpty
      ? channel.name
      : '\u2068${programme.title}\u2069 · \u2068${channel.name}\u2069';
  return PlayRequest(
    sourceId: sourceId,
    item: PlayableRef(
      kind: PlayableKind.live,
      key: channel.key,
      headers: channel.headers,
      title: programme.title,
      catchupStart: programme.start.toUtc(),
      catchupDurationMin: durationMin,
    ),
    title: title,
  );
}
