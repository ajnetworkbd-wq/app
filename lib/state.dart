import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'olt_service.dart';

class AlertItem {
  final Olt olt;
  final Onu onu;
  AlertItem(this.olt, this.onu);
}

class AppState extends ChangeNotifier {
  List<Olt> olts = [];
  List<RouterCfg> routers = [];
  final Map<String, List<Onu>> onus = {};
  final Set<String> loading = {};
  final Map<String, String> errors = {};
  Timer? _timer;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    olts = (jsonDecode(p.getString('olts') ?? '[]') as List).map((e) => Olt.fromJson(e)).toList();
    routers = (jsonDecode(p.getString('routers') ?? '[]') as List).map((e) => RouterCfg.fromJson(e)).toList();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('olts', jsonEncode(olts.map((e) => e.toJson()).toList()));
    await p.setString('routers', jsonEncode(routers.map((e) => e.toJson()).toList()));
  }

  void startAutoRefresh() {
    refreshAll();
    _timer ??= Timer.periodic(const Duration(minutes: 1), (_) => refreshAll());
  }

  Future<void> addOlt(Olt o) async {
    olts.add(o);
    await _save();
    notifyListeners();
    refresh(o);
  }

  Future<void> removeOlt(Olt o) async {
    olts.removeWhere((e) => e.id == o.id);
    onus.remove(o.id);
    await _save();
    notifyListeners();
  }

  Future<void> addRouter(RouterCfg r) async {
    routers.add(r);
    await _save();
    notifyListeners();
  }

  Future<void> removeRouter(RouterCfg r) async {
    routers.removeWhere((e) => e.id == r.id);
    await _save();
    notifyListeners();
  }

  Future<void> refresh(Olt o) async {
    loading.add(o.id);
    errors.remove(o.id);
    notifyListeners();
    try {
      onus[o.id] = await OltService.of(o).fetchOnus(o);
    } catch (e) {
      errors[o.id] = e.toString();
    }
    loading.remove(o.id);
    notifyListeners();
  }

  Future<void> refreshAll() => Future.wait(olts.map(refresh));

  List<AlertItem> get alerts => [
        for (final o in olts)
          for (final u in onus[o.id] ?? const <Onu>[])
            if (u.isAlert) AlertItem(o, u)
      ];

  int onlineCount(Olt o) => (onus[o.id] ?? []).where((u) => u.status == OnuStatus.online).length;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
