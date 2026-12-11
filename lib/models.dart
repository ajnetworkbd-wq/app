class Olt {
  final String id, name, host, username, password, vendor, mode, command;
  final int port;
  Olt({
    required this.id,
    required this.name,
    required this.host,
    this.port = 23,
    this.username = 'admin',
    this.password = '',
    this.vendor = 'Generic',
    this.mode = 'demo', // 'demo' or 'telnet'
    this.command = 'show onu info',
  });

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'host': host, 'port': port,
        'username': username, 'password': password, 'vendor': vendor,
        'mode': mode, 'command': command,
      };

  factory Olt.fromJson(Map<String, dynamic> j) => Olt(
        id: j['id'], name: j['name'], host: j['host'], port: j['port'] ?? 23,
        username: j['username'] ?? 'admin', password: j['password'] ?? '',
        vendor: j['vendor'] ?? 'Generic', mode: j['mode'] ?? 'demo',
        command: j['command'] ?? 'show onu info',
      );
}

enum OnuStatus { online, offline, los }

class Onu {
  final String port, mac, name;
  final OnuStatus status;
  final double? rx; // dBm
  const Onu({required this.port, required this.mac, required this.name, required this.status, this.rx});

  static const weakLimit = -27.0;
  bool get weak => rx != null && rx! < weakLimit;
  bool get isAlert => status == OnuStatus.los || weak;
}

class RouterCfg {
  final String id, name, host, username, password;
  final int port;
  RouterCfg({
    required this.id, required this.name, required this.host,
    this.port = 8728, this.username = 'admin', this.password = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'host': host, 'port': port,
        'username': username, 'password': password,
      };

  factory RouterCfg.fromJson(Map<String, dynamic> j) => RouterCfg(
        id: j['id'], name: j['name'], host: j['host'], port: j['port'] ?? 8728,
        username: j['username'] ?? 'admin', password: j['password'] ?? '',
      );
}
