import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'models.dart';

abstract class OltService {
  Future<List<Onu>> fetchOnus(Olt olt);
  static OltService of(Olt o) => o.mode == 'telnet' ? TelnetOltService() : DemoOltService();
}

/// Fake data so you can test the UI without a real OLT.
class DemoOltService implements OltService {
  @override
  Future<List<Onu>> fetchOnus(Olt olt) async {
    await Future.delayed(const Duration(milliseconds: 400));
    final r = Random(olt.id.hashCode ^ DateTime.now().minute);
    return List.generate(24, (i) {
      final roll = r.nextInt(100);
      final st = roll < 80 ? OnuStatus.online : roll < 92 ? OnuStatus.offline : OnuStatus.los;
      return Onu(
        port: '0/${1 + i ~/ 8}:${i % 8 + 1}',
        mac: '00:1A:2B:3C:${(i + 16).toRadixString(16)}:${(i * 7 % 256).toRadixString(16).padLeft(2, '0')}',
        name: 'Customer ${i + 1}',
        status: st,
        rx: st == OnuStatus.online ? -(14 + r.nextDouble() * 16) : null,
      );
    });
  }
}

/// Generic Telnet reader. Every OLT brand prints a different table, so
/// edit [_row] and the command (in Add OLT screen) to match your device.
class TelnetOltService implements OltService {
  // port  mac  status  [rx]
  static final _row = RegExp(
      r'(\d+/\d+[:/]\d+)\s+([0-9A-Fa-f]{2}(?:[:.-]?[0-9A-Fa-f]{2}){5})\s+(\w+)(?:\s+(-?\d+(?:\.\d+)?))?');

  @override
  Future<List<Onu>> fetchOnus(Olt olt) async {
    final sock = await Socket.connect(olt.host, olt.port, timeout: const Duration(seconds: 8));
    final buf = StringBuffer();
    sock.listen((d) {
      final out = <int>[];
      for (var i = 0; i < d.length; i++) {
        if (d[i] == 255 && i + 2 < d.length) {
          final c = d[i + 1];
          if (c == 251 || c == 252) sock.add([255, 254, d[i + 2]]); // refuse options
          if (c == 253 || c == 254) sock.add([255, 252, d[i + 2]]);
          i += 2;
        } else {
          out.add(d[i]);
        }
      }
      buf.write(latin1.decode(out, allowInvalid: true));
    }, onError: (_) {});

    Future<void> waitFor(String s) async {
      final end = DateTime.now().add(const Duration(seconds: 6));
      while (!buf.toString().toLowerCase().contains(s) && DateTime.now().isBefore(end)) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
    }

    try {
      await waitFor('ogin');
      buf.clear();
      sock.write('${olt.username}\r\n');
      await waitFor('assword');
      buf.clear();
      sock.write('${olt.password}\r\n');
      await Future.delayed(const Duration(seconds: 1));
      buf.clear();
      sock.write('terminal length 0\r\n');
      await Future.delayed(const Duration(milliseconds: 500));
      buf.clear();
      sock.write('${olt.command}\r\n');
      await Future.delayed(const Duration(seconds: 3));
      return _parse(buf.toString());
    } finally {
      sock.destroy();
    }
  }

  List<Onu> _parse(String text) {
    final list = <Onu>[];
    for (final m in _row.allMatches(text)) {
      final s = m.group(3)!.toLowerCase();
      final st = s.contains('los')
          ? OnuStatus.los
          : (s == 'online' || s == 'up' || s == 'working' || s == 'active')
              ? OnuStatus.online
              : OnuStatus.offline;
      list.add(Onu(
        port: m.group(1)!, mac: m.group(2)!, name: 'ONU ${m.group(1)}',
        status: st, rx: m.group(4) == null ? null : double.tryParse(m.group(4)!),
      ));
    }
    return list;
  }
}
