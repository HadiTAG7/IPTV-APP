import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../../core/net/lan_input_server.dart'
    show findLanAddress, LanNoNetworkException;
import 'companion_web.dart';

String companionNonce() =>
    base64UrlEncode(List.generate(32, (_) => Random.secure().nextInt(256)))
        .replaceAll('=', '');

bool companionEqual(String a, String b) {
  var difference = a.length ^ b.length;
  for (var i = 0; i < a.length; i++) {
    difference |= a.codeUnitAt(i) ^ (i < b.length ? b.codeUnitAt(i) : 0);
  }
  return difference == 0;
}

String companionItemId(String key) =>
    sha256.convert(utf8.encode(key)).toString();

/// All wire fields are identities, never playable URLs or source credentials.
class CompanionHandoff {
  const CompanionHandoff({
    required this.source,
    required this.item,
    required this.kind,
    required this.positionMs,
    this.series,
  });
  final String source;
  final String item;
  final String kind;
  final int positionMs;
  final String? series;
  Map<String, Object?> toJson() => {
    'source': source,
    'item': item,
    'kind': kind,
    'positionMs': positionMs,
    if (series != null) 'series': series,
  };
  factory CompanionHandoff.fromJson(Map<String, Object?> json) {
    final source = json['source'];
    final item = json['item'];
    final kind = json['kind'];
    final position = json['positionMs'];
    final series = json['series'];
    if (source is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(source) ||
        item is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(item) ||
        !['live', 'movie', 'episode'].contains(kind) ||
        position is! int ||
        position < 0 ||
        position > 604800000 ||
        series != null &&
            (series is! String ||
                !RegExp(r'^[a-f0-9]{64}$').hasMatch(series))) {
      throw const CompanionException('invalid');
    }
    return CompanionHandoff(
      source: source,
      item: item,
      kind: kind as String,
      positionMs: kind == 'live' ? 0 : position,
      series: series as String?,
    );
  }
}

class CompanionException implements Exception {
  const CompanionException(this.code);
  final String code;
  @override
  String toString() => 'CompanionException($code)';
}

typedef CompanionProof = Future<String> Function(String message);

/// A deliberately in-memory pairing. Restart, sign-out, expiry or Stop revokes
/// the QR and every browser/device that holds it.
class CompanionServer {
  CompanionServer({
    required this.remote,
    required this.accountId,
    required this.proof,
    required this.prepare,
    required this.commit,
    this.lifetime = const Duration(hours: 2),
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;
  final Future<Map<String, Object?>> Function(Map<String, Object?> request)
  remote;
  final String? Function() accountId;
  final CompanionProof proof;

  /// Resolve locally and ask on the receiving screen. Return false on decline.
  final Future<bool> Function(CompanionHandoff item) prepare;

  /// Must await stopping any old local stream, and respect connection budgets.
  final Future<void> Function(CompanionHandoff item) commit;
  final Duration lifetime;
  final DateTime Function() now;
  HttpServer? _server;
  Timer? _expiry;
  String? _token;
  Uri? _origin;
  DateTime? expiresAt;
  final _used = <String, DateTime>{};
  final _pending = <String, (CompanionHandoff, DateTime, String)>{};
  bool _preparing = false;
  bool _mutating = false;
  int _inFlight = 0;
  int _generation = 0;
  Uri? get pairingUri =>
      _token == null ? null : _origin!.replace(fragment: _token);
  bool get running => _server != null && expiresAt!.isAfter(now());

  Future<void> start({InternetAddress? address}) async {
    await close();
    final generation = _generation;
    final bind = address ?? await findLanAddress();
    if (bind == null ||
        !isCompanionLanAddress(bind) && !(address != null && bind.isLoopback)) {
      throw const LanNoNetworkException();
    }
    final server = await HttpServer.bind(bind, 0);
    if (generation != _generation) {
      await server.close(force: true);
      return;
    }
    _server = server;
    _token = companionNonce();
    _origin = Uri(
      scheme: 'http',
      host: bind.address,
      port: server.port,
      path: '/',
    );
    expiresAt = now().add(lifetime);
    _expiry = Timer(lifetime, () => unawaited(close()));
    server.listen((r) => unawaited(_handle(r)), onError: (Object _) {});
  }

  Future<void> close() async {
    _generation++;
    _expiry?.cancel();
    _expiry = null;
    _token = null;
    _pending.clear();
    _used.clear();
    final server = _server;
    _server = null;
    await server?.close(force: true);
  }

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    response.headers
      ..set('Cache-Control', 'no-store')
      ..set('Referrer-Policy', 'no-referrer')
      ..set('X-Content-Type-Options', 'nosniff')
      ..set('X-Frame-Options', 'DENY');
    final generation = _generation;
    var counted = false;
    try {
      if (!running || request.headers.value('host') != _origin!.authority) {
        throw const CompanionException('expired');
      }
      final origin = request.headers.value('origin');
      if (origin != null && origin != _origin!.origin) {
        throw const CompanionException('forbidden');
      }
      if (_inFlight >= 8) throw const CompanionException('busy');
      _inFlight++;
      counted = true;
      if (request.method == 'GET' && request.uri.path == '/') {
        response.headers
          ..contentType = ContentType.html
          ..set(
            'Content-Security-Policy',
            "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'",
          );
        response.write(companionWebHtml);
        return;
      }
      if (request.method != 'POST' ||
          !companionEqual(
            request.headers.value('authorization') ?? '',
            'Bearer $_token',
          )) {
        throw const CompanionException('forbidden');
      }
      if (request.headers.contentType?.mimeType != 'application/json') {
        throw const CompanionException('invalid');
      }
      if (request.contentLength > 16384) {
        throw const CompanionException('tooLarge');
      }
      final body = await _readJson(request);
      _pending.removeWhere((_, value) => !value.$2.isAfter(now()));
      Map<String, Object?> result;
      if (request.uri.path == '/remote') {
        if (origin != _origin!.origin) {
          throw const CompanionException('forbidden');
        }
        if (_mutating || _preparing || _pending.isNotEmpty) {
          throw const CompanionException('busy');
        }
        _mutating = true;
        try {
          result = await remote(body);
        } finally {
          _mutating = false;
        }
      } else if (request.uri.path == '/handoff/prepare' ||
          request.uri.path == '/handoff/commit') {
        final uid = accountId();
        final nonce = body['nonce'];
        final stamp = body['timestamp'];
        final signed = body['proof'];
        final payload = body['payload'];
        _used.removeWhere((_, expiry) => !expiry.isAfter(now()));
        _pending.removeWhere((_, value) => !value.$2.isAfter(now()));
        if (uid == null ||
            body['account'] != uid ||
            nonce is! String ||
            !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(nonce) ||
            stamp is! int ||
            (now().millisecondsSinceEpoch - stamp).abs() > 60000 ||
            signed is! String ||
            signed.length != 64 ||
            payload is! Map<String, Object?> ||
            _used.containsKey(nonce) ||
            _used.length >= 256) {
          throw const CompanionException('account');
        }
        // Reserve before awaiting cloud reads: concurrent copies cannot replay.
        _used[nonce] = now().add(const Duration(minutes: 2));
        final message = proofMessage(
          request.uri.path,
          _token!,
          uid,
          nonce,
          stamp,
          payload,
        );
        if (!companionEqual(await proof(message), signed) ||
            accountId() != uid ||
            generation != _generation) {
          throw const CompanionException('account');
        }
        if (request.uri.path == '/handoff/prepare') {
          if (_preparing || _pending.isNotEmpty || _mutating) {
            throw const CompanionException('busy');
          }
          _preparing = true;
          try {
            final item = CompanionHandoff.fromJson(payload);
            final accepted = await prepare(item)
                .timeout(const Duration(seconds: 45), onTimeout: () => false);
            if (!accepted || generation != _generation || accountId() != uid) {
              throw const CompanionException('declined');
            }
            final id = companionNonce();
            _pending[id] = (item, now().add(const Duration(minutes: 2)), uid);
            result = {'id': id, 'proof': await proof('accepted:$message:$id')};
          } finally {
            _preparing = false;
          }
        } else {
          final id = payload['id'];
          final pending = _pending.remove(id); // Consume before any playback.
          if (pending == null ||
              !pending.$2.isAfter(now()) ||
              pending.$3 != uid ||
              _mutating) {
            throw const CompanionException('expired');
          }
          _mutating = true;
          try {
            final item = CompanionHandoff.fromJson({
              ...pending.$1.toJson(),
              'positionMs': payload['positionMs'],
            });
            await commit(item);
            result = {'ok': true};
          } finally {
            _mutating = false;
          }
        }
      } else {
        throw const CompanionException('invalid');
      }
      if (generation != _generation) throw const CompanionException('expired');
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode(result));
    } on Object catch (e) {
      response.statusCode = e is CompanionException && e.code == 'forbidden'
          ? 403
          : 400;
      response.headers.contentType = ContentType.json;
      response.write(
        jsonEncode({'error': e is CompanionException ? e.code : 'unavailable'}),
      );
    } finally {
      if (counted) _inFlight--;
      try {
        await response.close();
      } on Object {
        /* Client disconnected. */
      }
    }
  }
}

String proofMessage(
  String path,
  String token,
  String uid,
  String nonce,
  int stamp,
  Map<String, Object?> payload,
) => jsonEncode([1, path, token, uid, nonce, stamp, _canonical(payload)]);
Object? _canonical(Object? value) => value is Map<String, Object?>
    ? {
        for (final key in value.keys.toList()..sort())
          key: _canonical(value[key]),
      }
    : value is List
    ? value.map(_canonical).toList()
    : value;

Future<Map<String, Object?>> _readJson(Stream<List<int>> stream) async {
  final bytes = <int>[];
  final iterator = StreamIterator(stream);
  final elapsed = Stopwatch()..start();
  try {
    while (true) {
      final remaining = const Duration(seconds: 5) - elapsed.elapsed;
      if (remaining <= Duration.zero) throw const CompanionException('timeout');
      if (!await iterator.moveNext().timeout(remaining)) break;
      final chunk = iterator.current;
      if (bytes.length + chunk.length > 16384) {
        throw const CompanionException('tooLarge');
      }
      bytes.addAll(chunk);
    }
  } finally {
    await iterator.cancel();
  }
  final data = jsonDecode(utf8.decode(bytes));
  if (data is! Map<String, Object?>) throw const CompanionException('invalid');
  return data;
}

/// Accept only explicit LAN IPv4 literals; never use pairing as a DNS/SSRF proxy.
Uri parseCompanionPairing(String text) {
  final uri = Uri.tryParse(text.trim());
  final ip = uri == null ? null : InternetAddress.tryParse(uri.host);
  final local = ip != null && isCompanionLanAddress(ip);
  if (uri == null ||
      uri.scheme != 'http' ||
      !local ||
      uri.userInfo.isNotEmpty ||
      uri.path != '/' ||
      uri.hasQuery ||
      !uri.hasPort ||
      !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(uri.fragment)) {
    throw const CompanionException('invalidPairing');
  }
  return uri;
}

bool isCompanionLanAddress(InternetAddress ip) {
  final bytes = ip.rawAddress;
  return bytes.length == 4 &&
      (bytes[0] == 10 ||
          bytes[0] == 192 && bytes[1] == 168 ||
          bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31);
}

class CompanionSender {
  CompanionSender({required this.accountId, required this.proof});
  final String? Function() accountId;
  final CompanionProof proof;
  bool _busy = false;

  Future<void> send(
    Uri pairing,
    CompanionHandoff item,
    Future<void> Function() stop, {
    Duration Function()? position,
    bool Function()? isCurrent,
  }) async {
    if (_busy) throw const CompanionException('busy');
    _busy = true;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final uid = accountId();
      if (uid == null) throw const CompanionException('account');
      final prepare = await _signed(
        '/handoff/prepare',
        pairing,
        uid,
        item.toJson(),
      );
      final accepted = await _post(
        client,
        pairing,
        '/handoff/prepare',
        prepare.$1,
      );
      final id = accepted['id'];
      if (id is! String ||
          id.length != 43 ||
          accepted['proof'] is! String ||
          !companionEqual(
            await proof('accepted:${prepare.$2}:$id'),
            accepted['proof'] as String,
          ) ||
          accountId() != uid) {
        throw const CompanionException('account');
      }
      if (isCurrent != null && !isCurrent()) {
        throw const CompanionException('expired');
      }
      await stop();
      if (accountId() != uid) throw const CompanionException('account');
      final commit = await _signed('/handoff/commit', pairing, uid, {
        'id': id,
        'positionMs': item.kind == 'live'
            ? 0
            : position?.call().inMilliseconds ?? item.positionMs,
      });
      if (isCurrent != null && !isCurrent()) {
        throw const CompanionException('expired');
      }
      await _post(client, pairing, '/handoff/commit', commit.$1);
      // Never resume automatically on uncertain delivery: receiver may be open.
    } finally {
      client.close(force: true);
      _busy = false;
    }
  }

  Future<(Map<String, Object?>, String)> _signed(
    String path,
    Uri pairing,
    String uid,
    Map<String, Object?> payload,
  ) async {
    final nonce = companionNonce();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final message = proofMessage(
      path,
      pairing.fragment,
      uid,
      nonce,
      timestamp,
      payload,
    );
    return (
      {
        'account': uid,
        'nonce': nonce,
        'timestamp': timestamp,
        'payload': payload,
        'proof': await proof(message),
      },
      message,
    );
  }

  Future<Map<String, Object?>> _post(
    HttpClient client,
    Uri pairing,
    String path,
    Map<String, Object?> body,
  ) async {
    final request = await client
        .postUrl(pairing.replace(path: path, fragment: ''))
        .timeout(const Duration(seconds: 5));
    request.followRedirects = false;
    request.headers
      ..contentType = ContentType.json
      ..set('Authorization', 'Bearer ${pairing.fragment}');
    request.write(jsonEncode(body));
    final response = await request.close().timeout(const Duration(seconds: 60));
    final result = await _readJson(response);
    if (response.statusCode != 200 || result.containsKey('error')) {
      throw CompanionException(
        result['error'] is String ? result['error'] as String : 'unavailable',
      );
    }
    return result;
  }
}
