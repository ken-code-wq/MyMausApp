import 'dart:convert';
import 'dart:isolate';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:webcrypto/webcrypto.dart';

import 'protocol.dart';

/// A bounded, encrypted copy of recently opened conversations. The paired
/// credential scopes the copy, so a new pairing cannot read an old snapshot.
class OfflineChats {
  OfflineChats(this.storage);

  final FlutterSecureStorage storage;
  Future<void> _pending = Future.value();

  Future<String> _key(Connection connection) async {
    final digest = await Hash.sha256.digestBytes(
      utf8.encode('${connection.origin}\u0000${connection.token}'),
    );
    return 'mymaus.offline.v1.${base64Url.encode(digest)}';
  }

  Future<Json?> read(Connection connection) async {
    try {
      await _pending;
      final raw = await storage.read(key: await _key(connection));
      return raw == null ? null : object(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  static String? _encodeBounded(Json snapshot) {
    final raw = jsonEncode(snapshot);
    return utf8.encode(raw).length > 512 * 1024 ? null : raw;
  }

  static bool _isLikelyLarge(Json snapshot) {
    var items = 0;
    final threads = snapshot['threads'];
    if (threads is Map) {
      for (final value in threads.values) {
        if (value is Map && value['rows'] is List) {
          items += (value['rows'] as List).length;
          if (items >= 40) return true;
        }
      }
    }
    return false;
  }

  void write(Connection connection, Json snapshot) {
    final large = _isLikelyLarge(snapshot);
    final encoded = large ? null : _encodeBounded(snapshot);
    if (!large && encoded == null) return;
    _pending = _pending
        .then((_) async {
          final raw = encoded ?? await Isolate.run(() => _encodeBounded(snapshot));
          if (raw == null) return;
          await storage.write(key: await _key(connection), value: raw);
        })
        .catchError((Object _) {});
  }

  Future<void> remove(Connection connection) {
    _pending = _pending
        .then((_) async {
          await storage.delete(key: await _key(connection));
        })
        .catchError((Object _) {});
    return _pending;
  }
}
