import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'models.dart';

/// Minimal RouterOS API client (port 8728). Enable it in MikroTik: /ip service enable api
class MikroTikApi {
  final RouterCfg cfg;
  MikroTikApi(this.cfg);

  Socket? _sock;
  final List<int> _buf = [];
  Completer<void>? _wait;

  Future<void> _connect() async {
    _sock = await Socket.connect(cfg.host, cfg.port, timeout: const Duration(seconds: 8));
    _sock!.listen((d) {
      _buf.addAll(d);
      _wait?.complete();
      _wait = null;
    }, onError: (_) {});
    await _send(['/login', '=name=${cfg.username}', '=password=${cfg.password}']);
  }

  Future<List<int>> _take(int n) async {
    while (_buf.length < n) {
      _wait = Completer<void>();
      await _wait!.future.timeout(const Duration(seconds: 8));
    }
    final r = _buf.sublist(0, n);
    _buf.removeRange(0, n);
    return r;
  }

  List<int> _encLen(int n) {
    if (n < 0x80) return [n];
    if (n < 0x4000) return [(n >> 8) | 0x80, n & 0xFF];
    if (n < 0x200000) return [(n >> 16) | 0xC0, (n >> 8) & 0xFF, n & 0xFF];
    return [(n >> 24) | 0xE0, (n >> 16) & 0xFF, (n >> 8) & 0xFF, n & 0xFF];
  }

  Future<int> _readLen() async {
    final b = (await _take(1))[0];
    if (b < 0x80) return b;
    if (b < 0xC0) return ((b & 0x3F) << 8) | (await _take(1))[0];
    if (b < 0xE0) {
      final r = await _take(2);
      return ((b & 0x1F) << 16) | (r[0] << 8) | r[1];
    }
    final r = await _take(3);
    return ((b & 0x0F) << 24) | (r[0] << 16) | (r[1] << 8) | r[2];
  }

  /// Sends a sentence and returns all "!re" rows as maps.
  Future<List<Map<String, String>>> _send(List<String> words) async {
    final out = <int>[];
    for (final w in words) {
      final b = utf8.encode(w);
      out..addAll(_encLen(b.length))..addAll(b);
    }
    out.add(0);
    _sock!.add(out);

    final rows = <Map<String, String>>[];
    while (true) {
      final sentence = <String>[];
      while (true) {
        final len = await _readLen();
        if (len == 0) break;
        sentence.add(utf8.decode(await _take(len)));
      }
      if (sentence.isEmpty) continue;
      final type = sentence.first;
      if (type == '!trap' || type == '!fatal') {
        throw Exception(sentence.skip(1).join(' '));
      }
      if (type == '!re') {
        final m = <String, String>{};
        for (final w in sentence.skip(1)) {
          final i = w.indexOf('=', 1);
          if (w.startsWith('=') && i > 0) m[w.substring(1, i)] = w.substring(i + 1);
        }
        rows.add(m);
      }
      if (type == '!done') return rows;
    }
  }

  Future<T> _run<T>(Future<T> Function() job) async {
    await _connect();
    try {
      return await job();
    } finally {
      _sock?.destroy();
    }
  }

  Future<Map<String, String>> resource() =>
      _run(() async => (await _send(['/system/resource/print'])).first);

  Future<List<Map<String, String>>> interfaces() =>
      _run(() => _send(['/interface/print']));
}
