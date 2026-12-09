// "Cast to TV": finds the TVs on the local network: Google Cast devices
// by mDNS (`_googlecast._tcp`) and DLNA media renderers by SSDP.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:multicast_dns/multicast_dns.dart';

import 'cast_models.dart';
import 'dlna_client.dart';

/// How long a search listens for answers.
const kCastSearchTime = Duration(seconds: 4);

/// Finds TVs; [search] reports each one once, as it answers.
abstract interface class CastDiscovery {
  Stream<CastDevice> search({Duration duration = kCastSearchTime});
}

/// Whether [address] is on a private network (only local TVs are used).
bool isLocalAddress(InternetAddress address) {
  if (address.isLoopback || address.isLinkLocal) return true;
  if (address.type != InternetAddressType.IPv4) return false;
  final b = address.rawAddress;
  return b[0] == 10 ||
      (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
      (b[0] == 192 && b[1] == 168) ||
      (b[0] == 100 && b[1] >= 64 && b[1] <= 127);
}

/// The Android Wi-Fi drops multicast unless a lock is held.
class _MulticastLock {
  static const _channel = MethodChannel('app/cast');

  static Future<void> acquire() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('acquireMulticast');
    } on Object {
      // Older builds without the channel: search anyway.
    }
  }

  static Future<void> release() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('releaseMulticast');
    } on Object {
      // Nothing held.
    }
  }
}

/// The real network search: Google Cast and DLNA at the same time.
class NetworkCastDiscovery implements CastDiscovery {
  NetworkCastDiscovery({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 3),
              receiveTimeout: const Duration(seconds: 4),
              responseType: ResponseType.plain,
            ),
          );

  final Dio _dio;

  @override
  Stream<CastDevice> search({Duration duration = kCastSearchTime}) {
    final out = StreamController<CastDevice>();
    final seen = <String>{};
    void add(CastDevice d) {
      if (out.isClosed) return;
      if (seen.add('${d.kind.name}:${d.id}')) out.add(d);
    }

    Future<void> run() async {
      await _MulticastLock.acquire();
      try {
        await Future.wait([
          _searchCast(duration, add).catchError((_) {}),
          _searchDlna(duration, add).catchError((_) {}),
        ]);
      } finally {
        await _MulticastLock.release();
        await out.close();
      }
    }

    unawaited(run());
    return out.stream;
  }

  Future<void> _searchCast(
    Duration duration,
    void Function(CastDevice) add,
  ) async {
    final client = MDnsClient(
      rawDatagramSocketFactory:
          (host, port, {reuseAddress = true, reusePort = true, ttl = 1}) =>
              RawDatagramSocket.bind(
                host,
                port,
                reuseAddress: true,
                // Not supported on Windows.
                reusePort: reusePort && !Platform.isWindows,
                ttl: ttl,
              ),
    );
    await client.start();
    try {
      const service = '_googlecast._tcp.local';
      final pending = <Future<void>>[];
      await for (final ptr
          in client
              .lookup<PtrResourceRecord>(
                ResourceRecordQuery.serverPointer(service),
                timeout: duration,
              )
              .handleError((_) {})) {
        pending.add(_resolveCast(client, ptr.domainName, add));
      }
      await Future.wait(pending);
    } finally {
      client.stop();
    }
  }

  Future<void> _resolveCast(
    MDnsClient client,
    String name,
    void Function(CastDevice) add,
  ) async {
    const wait = Duration(seconds: 2);
    final srv = await _first(
      client.lookup<SrvResourceRecord>(
        ResourceRecordQuery.service(name),
        timeout: wait,
      ),
    );
    if (srv == null) return;
    final txt = await _first(
      client.lookup<TxtResourceRecord>(
        ResourceRecordQuery.text(name),
        timeout: wait,
      ),
    );
    final ip = await _first(
      client.lookup<IPAddressResourceRecord>(
        ResourceRecordQuery.addressIPv4(srv.target),
        timeout: wait,
      ),
    );
    if (ip == null || !isLocalAddress(ip.address)) return;
    final fields = parseCastTxt(txt?.text ?? '');
    add(
      CastDevice(
        kind: CastKind.chromecast,
        id: fields['id'] ?? name,
        name: fields['fn'] ?? name.split('.').first,
        host: ip.address.address,
        port: srv.port,
        model: fields['md'],
      ),
    );
  }

  Future<void> _searchDlna(
    Duration duration,
    void Function(CastDevice) add,
  ) async {
    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    final locations = <Uri>{};
    final pending = <Future<void>>[];
    final done = Completer<void>();
    final sub = socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final packet = socket.receive();
      if (packet == null) return;
      final location = parseSsdpLocation(
        utf8.decode(packet.data, allowMalformed: true),
        packet.address,
      );
      if (location != null && locations.add(location)) {
        pending.add(_describe(location, add));
      }
    });
    const message =
        'M-SEARCH * HTTP/1.1\r\n'
        'HOST: 239.255.255.250:1900\r\n'
        'MAN: "ssdp:discover"\r\n'
        'MX: 2\r\n'
        'ST: urn:schemas-upnp-org:device:MediaRenderer:1\r\n'
        '\r\n';
    final target = InternetAddress('239.255.255.250');
    for (var i = 0; i < 2; i++) {
      socket.send(utf8.encode(message), target, 1900);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    Timer(duration, () {
      if (!done.isCompleted) done.complete();
    });
    await done.future;
    await sub.cancel();
    socket.close();
    await Future.wait(pending);
  }

  Future<void> _describe(Uri location, void Function(CastDevice) add) async {
    try {
      final response = await _dio.getUri<String>(location);
      final device = parseDlnaDescription(response.data ?? '', location);
      if (device != null) add(device);
    } on Object {
      // Not a renderer we can use.
    }
  }
}

/// The first answer of [answers], or null when none came (or it failed).
Future<T?> _first<T>(Stream<T> answers) async {
  try {
    await for (final a in answers) {
      return a;
    }
  } on Object {
    // No answer.
  }
  return null;
}

/// `key=value` entries of a Cast TXT record (`fn` is the name, `md` the
/// model, `id` the device id).
@visibleForTesting
Map<String, String> parseCastTxt(String text) {
  final out = <String, String>{};
  for (final entry in text.split(RegExp(r'[\n\r]'))) {
    final eq = entry.indexOf('=');
    if (eq <= 0) continue;
    out[entry.substring(0, eq).trim()] = entry.substring(eq + 1).trim();
  }
  return out;
}

/// The description URL of an SSDP answer from [from], or null. The URL
/// must point at the device that answered (and be on the local network),
/// so an answer cannot send the app elsewhere.
@visibleForTesting
Uri? parseSsdpLocation(String response, InternetAddress from) {
  if (!isLocalAddress(from)) return null;
  for (final line in response.split('\n')) {
    final colon = line.indexOf(':');
    if (colon <= 0) continue;
    if (line.substring(0, colon).trim().toLowerCase() != 'location') continue;
    final uri = Uri.tryParse(line.substring(colon + 1).trim());
    if (uri == null || uri.scheme != 'http' || uri.host != from.address) {
      return null;
    }
    return uri;
  }
  return null;
}
