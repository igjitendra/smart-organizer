import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'store_sync_codec.dart';

/// Exception thrown by [StoreLanSyncClient] when LAN sync fails or is rejected.
class StoreLanSyncException implements Exception {
  final String message;
  final int? statusCode;

  /// Creates a [StoreLanSyncException] with an optional HTTP [statusCode].
  const StoreLanSyncException(this.message, {this.statusCode});

  @override
  String toString() => statusCode == null
      ? 'StoreLanSyncException: $message'
      : 'StoreLanSyncException($statusCode): $message';
}

/// Live activity entry recorded by [StoreLanSyncServer] for UI status logs.
class StoreLanSyncLogEntry {
  final int timestampMs;
  final String remoteAddress;
  final String message;
  final bool isError;
  final int addedItems;
  final int addedMovements;

  /// Creates an immutable [StoreLanSyncLogEntry].
  const StoreLanSyncLogEntry({
    required this.timestampMs,
    required this.remoteAddress,
    required this.message,
    this.isError = false,
    this.addedItems = 0,
    this.addedMovements = 0,
  });
}

/// Local HTTP server enabling peer-to-peer Wi-Fi/Hotspot sync for a single store.
class StoreLanSyncServer {
  static const int _maxPayloadBytes = 16 * 1024 * 1024;
  static const int _maxDecompressedBytes = 32 * 1024 * 1024;
  static const int _maxHistory = 100;

  final HttpServer _server;
  final String storeId;
  final String storeName;
  final List<String> hosts;
  final String token;
  final FutureOr<StoreSyncBundle> Function(StoreSyncBundle incoming)
  _onExchange;

  final StreamController<StoreLanSyncLogEntry> _logController =
      StreamController<StoreLanSyncLogEntry>.broadcast();
  final List<StoreLanSyncLogEntry> _history = <StoreLanSyncLogEntry>[];
  Future<void> _exchangeQueue = Future<void>.value();
  bool _closed = false;

  StoreLanSyncServer._({
    required HttpServer server,
    required this.storeId,
    required this.storeName,
    required this.hosts,
    required this.token,
    required FutureOr<StoreSyncBundle> Function(StoreSyncBundle incoming)
    onExchange,
  }) : _server = server,
       _onExchange = onExchange {
    _server.listen(_handleRequest, onError: _handleServerError);
  }

  /// Bound TCP port of the running HTTP server.
  int get port => _server.port;

  /// Whether the server is actively accepting requests.
  bool get isRunning => !_closed;

  /// Connection descriptor for generating a `so-sync://` QR payload.
  StoreLiveSyncEndpoint get endpoint => StoreLiveSyncEndpoint(
    hosts: hosts,
    port: port,
    token: token,
    storeId: storeId,
    storeName: storeName,
  );

  /// Encoded `so-sync://` QR payload for this running sync server.
  String get qrPayload => StoreSyncCodec.encodeLiveSyncQr(endpoint);

  /// Broadcast stream of live server sync and auth log entries.
  Stream<StoreLanSyncLogEntry> get logs => _logController.stream;

  /// Recent log entries recorded since server startup.
  List<StoreLanSyncLogEntry> get recentLogs =>
      List<StoreLanSyncLogEntry>.unmodifiable(_history);

  /// Starts a local LAN sync server for [storeId] with bearer token authentication.
  ///
  /// When [advertisedHosts] is omitted, non-loopback binds automatically discover
  /// private IPv4 Wi-Fi/Hotspot interfaces via [discoverCandidateHosts].
  static Future<StoreLanSyncServer> start({
    required String storeId,
    String storeName = '',
    required FutureOr<StoreSyncBundle> Function(StoreSyncBundle incoming)
    onExchange,
    InternetAddress? bindAddress,
    int port = 0,
    String? token,
    List<String>? advertisedHosts,
  }) async {
    if (storeId.trim().isEmpty) {
      throw ArgumentError('storeId cannot be empty.');
    }

    final effectiveBind = bindAddress ?? InternetAddress.anyIPv4;
    final effectiveToken = (token != null && token.trim().isNotEmpty)
        ? token.trim()
        : generateToken();

    final List<String> resolvedHosts;
    if (advertisedHosts != null) {
      resolvedHosts = List<String>.unmodifiable(
        advertisedHosts
            .map((h) => h.trim())
            .where((h) => h.isNotEmpty)
            .toList(growable: false),
      );
    } else if (effectiveBind.isLoopback) {
      resolvedHosts = List<String>.unmodifiable(<String>[
        effectiveBind.address,
      ]);
    } else {
      resolvedHosts = await discoverCandidateHosts();
    }

    final httpServer = await HttpServer.bind(effectiveBind, port);
    final server = StoreLanSyncServer._(
      server: httpServer,
      storeId: storeId,
      storeName: storeName,
      hosts: resolvedHosts,
      token: effectiveToken,
      onExchange: onExchange,
    );
    server._recordLog(
      remoteAddress: effectiveBind.address,
      message:
          'LAN sync server listening on port ${httpServer.port} (${resolvedHosts.isEmpty ? "no Wi-Fi/Hotspot IP" : resolvedHosts.join(", ")})',
    );
    return server;
  }

  /// Discovers local private IPv4 hosts ordered with Wi-Fi/Hotspot priority.
  static Future<List<String>> discoverCandidateHosts() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );

    final candidates = <_ScoredHost>[];
    for (final iface in interfaces) {
      final ifaceName = iface.name.toLowerCase();
      if (_isExcludedInterface(ifaceName)) continue;

      for (final addr in iface.addresses) {
        if (addr.isLoopback || addr.isLinkLocal) continue;
        final ip = addr.address;
        if (!_isPrivateIpv4(ip)) continue;
        candidates.add(
          _ScoredHost(
            ip: ip,
            score: _scoreCandidate(ifaceName: ifaceName, ip: ip),
          ),
        );
      }
    }

    candidates.sort((a, b) {
      final byScore = a.score.compareTo(b.score);
      return byScore != 0 ? byScore : a.ip.compareTo(b.ip);
    });

    final unique = LinkedHashSet<String>();
    for (final candidate in candidates) {
      unique.add(candidate.ip);
    }
    return List<String>.unmodifiable(unique);
  }

  /// Generates a URL-safe cryptographically random sync token.
  static String generateToken([int byteLength = 24]) {
    final random = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// Stops the HTTP server and closes the log stream.
  Future<void> stop() async {
    if (_closed) return;
    _closed = true;
    await _server.close(force: true);
    await _logController.close();
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final remoteIp = request.connectionInfo?.remoteAddress.address ?? 'unknown';
    try {
      if (request.method == 'GET' && request.uri.path == '/health') {
        await _writeJson(request.response, HttpStatus.ok, <String, dynamic>{
          'ok': true,
          'storeId': storeId,
          'storeName': storeName,
        });
        return;
      }

      if (request.method == 'POST' && request.uri.path == '/sync') {
        if (!_isAuthorized(request.headers)) {
          _recordLog(
            remoteAddress: remoteIp,
            message: 'Rejected unauthorized sync attempt',
            isError: true,
          );
          await _writeJson(
            request.response,
            HttpStatus.unauthorized,
            const <String, dynamic>{'error': 'unauthorized'},
          );
          return;
        }

        final incoming = await _readIncomingBundle(request);
        if (incoming == null) {
          _recordLog(
            remoteAddress: remoteIp,
            message: 'Rejected malformed sync payload',
            isError: true,
          );
          await _writeJson(
            request.response,
            HttpStatus.badRequest,
            const <String, dynamic>{'error': 'invalid_bundle'},
          );
          return;
        }

        if (incoming.store.storeId != storeId) {
          _recordLog(
            remoteAddress: remoteIp,
            message:
                'Rejected store mismatch (${incoming.store.storeId} != $storeId)',
            isError: true,
          );
          await _writeJson(
            request.response,
            HttpStatus.conflict,
            <String, dynamic>{
              'error': 'store_mismatch',
              'expectedStoreId': storeId,
              'receivedStoreId': incoming.store.storeId,
            },
          );
          return;
        }

        final responseBundle = await _enqueueExchange(
          () => _onExchange(incoming),
        );
        _recordLog(
          remoteAddress: remoteIp,
          message:
              'Synced with $remoteIp (${incoming.items.length} peer items, ${incoming.movements.length} peer movements)',
          addedItems: responseBundle.items.length,
          addedMovements: responseBundle.movements.length,
        );
        await _writeJson(
          request.response,
          HttpStatus.ok,
          responseBundle.toMap(),
        );
        return;
      }

      await _writeJson(
        request.response,
        HttpStatus.notFound,
        const <String, dynamic>{'error': 'not_found'},
      );
    } catch (error) {
      _recordLog(
        remoteAddress: remoteIp,
        message: 'Sync handler error: $error',
        isError: true,
      );
      try {
        await _writeJson(
          request.response,
          HttpStatus.internalServerError,
          const <String, dynamic>{'error': 'internal_error'},
        );
      } catch (_) {}
    }
  }

  Future<StoreSyncBundle> _enqueueExchange(
    FutureOr<StoreSyncBundle> Function() task,
  ) {
    final completer = Completer<StoreSyncBundle>();
    _exchangeQueue = _exchangeQueue.then((_) async {
      try {
        final result = await task();
        completer.complete(result);
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  Future<StoreSyncBundle?> _readIncomingBundle(HttpRequest request) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in request) {
      if (builder.length + chunk.length > _maxPayloadBytes) {
        return null;
      }
      builder.add(chunk);
    }
    try {
      final rawBytes = builder.takeBytes();
      final encoding = request.headers.value(HttpHeaders.contentEncodingHeader);
      final List<int>? bytes =
          (encoding != null && encoding.toLowerCase().contains('gzip'))
          ? _decodeGzipBounded(rawBytes)
          : rawBytes;
      if (bytes == null) return null;
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map) return null;
      if (decoded['store'] is! Map) return null;
      final bundle = StoreSyncBundle.fromMap(decoded);
      if (bundle.store.storeId.trim().isEmpty) return null;
      return bundle;
    } catch (_) {
      return null;
    }
  }

  static List<int>? _decodeGzipBounded(List<int> compressed) {
    final out = BytesBuilder(copy: false);
    var exceeded = false;
    final sink = ByteConversionSink.withCallback((List<int> chunk) {
      if (out.length + chunk.length > _maxDecompressedBytes) {
        exceeded = true;
        return;
      }
      out.add(chunk);
    });
    final decoderSink = gzip.decoder.startChunkedConversion(sink);
    decoderSink.add(compressed);
    decoderSink.close();
    if (exceeded) return null;
    return out.takeBytes();
  }

  bool _isAuthorized(HttpHeaders headers) {
    final authHeader = headers.value(HttpHeaders.authorizationHeader);
    if (authHeader != null) {
      final trimmed = authHeader.trim();
      if (trimmed.length > 7 &&
          trimmed.substring(0, 7).toLowerCase() == 'bearer ') {
        final candidate = trimmed.substring(7).trim();
        if (_constantTimeEquals(candidate, token)) return true;
      }
    }
    final customHeader = headers.value('x-sync-token');
    if (customHeader != null &&
        _constantTimeEquals(customHeader.trim(), token)) {
      return true;
    }
    return false;
  }

  void _handleServerError(Object error) {
    _recordLog(
      remoteAddress: 'server',
      message: 'Socket error: $error',
      isError: true,
    );
  }

  void _recordLog({
    required String remoteAddress,
    required String message,
    bool isError = false,
    int addedItems = 0,
    int addedMovements = 0,
  }) {
    final entry = StoreLanSyncLogEntry(
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      remoteAddress: remoteAddress,
      message: message,
      isError: isError,
      addedItems: addedItems,
      addedMovements: addedMovements,
    );
    _history.add(entry);
    if (_history.length > _maxHistory) {
      _history.removeAt(0);
    }
    if (!_closed && !_logController.isClosed) {
      _logController.add(entry);
    }
  }

  static Future<void> _writeJson(
    HttpResponse response,
    int statusCode,
    Map<String, dynamic> body,
  ) async {
    response.statusCode = statusCode;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    await response.close();
  }

  static bool _constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    if (aBytes.length != bBytes.length) return false;
    var diff = 0;
    for (var i = 0; i < aBytes.length; i++) {
      diff |= aBytes[i] ^ bBytes[i];
    }
    return diff == 0;
  }

  static bool _isExcludedInterface(String lowerName) {
    const excludedPrefixes = <String>[
      'lo',
      'tun',
      'tap',
      'ppp',
      'rmnet',
      'ccmni',
      'dummy',
      'veth',
      'docker',
    ];
    for (final prefix in excludedPrefixes) {
      if (lowerName.startsWith(prefix)) return true;
    }
    return false;
  }

  static bool _isPrivateIpv4(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    final a = int.tryParse(parts[0]);
    final b = int.tryParse(parts[1]);
    final c = int.tryParse(parts[2]);
    final d = int.tryParse(parts[3]);
    if (a == null || b == null || c == null || d == null) return false;
    if (a < 0 ||
        a > 255 ||
        b < 0 ||
        b > 255 ||
        c < 0 ||
        c > 255 ||
        d < 0 ||
        d > 255) {
      return false;
    }
    if (a == 10) return true;
    if (a == 192 && b == 168) return true;
    if (a == 172 && b >= 16 && b <= 31) return true;
    return false;
  }

  static int _scoreCandidate({required String ifaceName, required String ip}) {
    var ifaceRank = 20;
    if (ifaceName.startsWith('wlan') ||
        ifaceName.startsWith('ap') ||
        ifaceName.startsWith('swlan') ||
        ifaceName.startsWith('softap') ||
        ifaceName.contains('wifi') ||
        ifaceName.startsWith('p2p')) {
      ifaceRank = 0;
    } else if (ifaceName.startsWith('en') ||
        ifaceName.startsWith('eth') ||
        ifaceName.startsWith('rndis') ||
        ifaceName.startsWith('usb')) {
      ifaceRank = 10;
    }

    var subnetRank = 3;
    if (ip.startsWith('192.168.43.')) {
      subnetRank = 0;
    } else if (ip.startsWith('192.168.')) {
      subnetRank = 1;
    } else if (ip.startsWith('172.')) {
      subnetRank = 2;
    }
    return ifaceRank + subnetRank;
  }
}

class _ScoredHost {
  final String ip;
  final int score;

  const _ScoredHost({required this.ip, required this.score});
}

/// HTTP client for exchanging [StoreSyncBundle] payloads with a peer [StoreLanSyncServer].
abstract final class StoreLanSyncClient {
  /// Exchanging [localBundle] across candidate hosts in [endpoint] until one succeeds.
  ///
  /// Fails immediately on HTTP authentication/validation rejections (`401`/`400`/`409`).
  static Future<StoreSyncBundle> syncWithEndpoint({
    required StoreLiveSyncEndpoint endpoint,
    required StoreSyncBundle localBundle,
    Duration timeout = const Duration(seconds: 6),
    bool compressRequest = false,
  }) async {
    if (endpoint.hosts.isEmpty) {
      throw const StoreLanSyncException(
        'Live sync endpoint does not contain any reachable host addresses.',
      );
    }

    StoreLanSyncException? lastNetworkError;
    for (final host in endpoint.hosts) {
      try {
        return await syncWithHost(
          host: host,
          port: endpoint.port,
          token: endpoint.token,
          localBundle: localBundle,
          timeout: timeout,
          compressRequest: compressRequest,
        );
      } on StoreLanSyncException catch (error) {
        if (error.statusCode != null) rethrow;
        lastNetworkError = error;
      }
    }

    throw lastNetworkError ??
        const StoreLanSyncException('Unable to reach any LAN sync host.');
  }

  /// Sends [localBundle] to `http://<host>:<port>/sync` and returns the peer's merged bundle.
  static Future<StoreSyncBundle> syncWithHost({
    required String host,
    required int port,
    required String token,
    required StoreSyncBundle localBundle,
    Duration timeout = const Duration(seconds: 6),
    bool compressRequest = false,
  }) async {
    final cleanHost = _sanitizeHost(host);
    if (cleanHost.isEmpty || port <= 0 || port > 65535) {
      throw const StoreLanSyncException('Invalid LAN sync host or port.');
    }

    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri(
        scheme: 'http',
        host: cleanHost,
        port: port,
        path: '/sync',
      );
      final request = await client.postUrl(uri).timeout(timeout);
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.set('x-sync-token', token);

      final jsonBytes = utf8.encode(jsonEncode(localBundle.toMap()));
      if (compressRequest) {
        request.headers.set(HttpHeaders.contentEncodingHeader, 'gzip');
        request.add(gzip.encode(jsonBytes));
      } else {
        request.add(jsonBytes);
      }

      final response = await request.close().timeout(timeout);
      final responseBytes = await response
          .fold<BytesBuilder>(
            BytesBuilder(copy: false),
            (builder, chunk) => builder..add(chunk),
          )
          .timeout(timeout);

      final bodyText = utf8.decode(responseBytes.takeBytes());
      if (response.statusCode != HttpStatus.ok) {
        throw StoreLanSyncException(
          'Peer rejected sync (${response.statusCode}): $bodyText',
          statusCode: response.statusCode,
        );
      }

      final decoded = jsonDecode(bodyText);
      if (decoded is! Map || decoded['store'] is! Map) {
        throw const StoreLanSyncException(
          'Peer returned an invalid sync bundle response.',
        );
      }
      final remoteBundle = StoreSyncBundle.fromMap(decoded);
      if (remoteBundle.store.storeId.trim().isEmpty) {
        throw const StoreLanSyncException(
          'Peer returned a sync bundle without storeId.',
        );
      }
      return remoteBundle;
    } on StoreLanSyncException {
      rethrow;
    } on TimeoutException {
      throw StoreLanSyncException('Timed out connecting to $cleanHost:$port.');
    } on SocketException catch (error) {
      throw StoreLanSyncException(
        'Could not connect to $cleanHost:$port (${error.message}).',
      );
    } on HttpException catch (error) {
      throw StoreLanSyncException(
        'HTTP error communicating with $cleanHost:$port (${error.message}).',
      );
    } on IOException catch (error) {
      throw StoreLanSyncException(
        'I/O error communicating with $cleanHost:$port ($error).',
      );
    } on FormatException catch (error) {
      throw StoreLanSyncException(
        'Invalid JSON received from $cleanHost:$port (${error.message}).',
      );
    } finally {
      client.close(force: true);
    }
  }

  static String _sanitizeHost(String raw) {
    var trimmed = raw.trim();
    if (trimmed.startsWith('http://')) {
      trimmed = trimmed.substring(7);
    } else if (trimmed.startsWith('https://')) {
      trimmed = trimmed.substring(8);
    }
    final slashIndex = trimmed.indexOf('/');
    if (slashIndex != -1) {
      trimmed = trimmed.substring(0, slashIndex);
    }
    return trimmed.trim();
  }
}
