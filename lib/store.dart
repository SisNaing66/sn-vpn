import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_v2ray_client/flutter_v2ray.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'wireguard.dart';

/// Xray JSON for any supported link. Throws if the link is invalid.
String configFor(String link) => isWireGuardLink(link)
    ? wireGuardConfig(link)
    : V2ray.parseFromURL(link).getFullConfiguration();

/// Server host and port taken from an Xray config.
(String, int)? endpointOf(String config) {
  final settings = (jsonDecode(config) as Map)['outbounds'][0]['settings'];
  if (settings is! Map) return null;
  final list = settings['vnext'] ?? settings['servers'];
  final first = list is List && list.isNotEmpty ? list.first : settings;
  final host = first['address'];
  final port = int.tryParse('${first['port']}');
  return host is String && port != null ? (host, port) : null;
}

/// Splits "Singapore 🇸🇬" into the flag and the plain name.
(String, String) splitFlag(String name) {
  final flag = RegExp(r'[\u{1F1E6}-\u{1F1FF}]{2}', unicode: true);
  final first = flag.firstMatch(name)?.group(0) ?? '';
  final rest = name.replaceAll(flag, '').trim();
  return (first, rest.isEmpty ? 'Server' : rest);
}

class Server {
  Server(this.link, this.fromSub);
  final String link;
  final bool fromSub;
  int? ping; // null = not tested, -1 = failed

  String get config => configFor(link);

  String get name {
    if (isWireGuardLink(link)) return wireGuardName(link);
    try {
      final r = V2ray.parseFromURL(link).remark;
      return r.isEmpty ? 'Server' : r;
    } catch (_) {
      return 'Server';
    }
  }

  String get protocol => link.split('://').first.toUpperCase();
}

class AppStore extends ChangeNotifier {
  final status = ValueNotifier<V2RayStatus>(V2RayStatus());
  late final V2ray v2ray = V2ray(onStatusChanged: (s) => status.value = s);

  List<Server> servers = [];
  int selected = 0;
  String subUrl = '';
  int used = 0, total = 0, expire = 0;
  bool testing = false;
  bool connecting = false;
  bool tcpPing = true;
  late SharedPreferences _prefs;

  Server? get current =>
      selected >= 0 && selected < servers.length ? servers[selected] : null;

  bool get connected => status.value.state == 'CONNECTED';

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs.getString('data');
    if (raw != null) {
      final d = jsonDecode(raw) as Map<String, dynamic>;
      servers = (d['servers'] as List)
          .map((e) => Server(e['link'] as String, e['sub'] as bool))
          .toList();
      selected = d['selected'] as int;
      subUrl = d['subUrl'] as String;
      used = d['used'] as int;
      total = d['total'] as int;
      expire = d['expire'] as int;
      tcpPing = d['tcpPing'] as bool? ?? true;
    }
    notifyListeners();
    await v2ray.initialize(
      notificationIconResourceType: 'mipmap',
      notificationIconResourceName: 'ic_launcher',
    );
    // Ask now, so this dialog never overlaps the VPN permission dialog.
    await Permission.notification.request();
  }

  Future<void> _save() async {
    await _prefs.setString(
      'data',
      jsonEncode({
        'servers': [
          for (final s in servers) {'link': s.link, 'sub': s.fromSub}
        ],
        'selected': selected,
        'subUrl': subUrl,
        'used': used,
        'total': total,
        'expire': expire,
        'tcpPing': tcpPing,
      }),
    );
    notifyListeners();
  }

  List<String> _validLinks(String text) {
    final out = <String>[];
    for (final line in text.split(RegExp(r'\s+'))) {
      if (!line.contains('://')) continue;
      try {
        configFor(line);
        out.add(line);
      } catch (_) {}
    }
    return out;
  }

  /// Accepts share links or a subscription URL. Returns a message for the user.
  Future<String> add(String input) async {
    final text = input.trim();
    if (text.startsWith('http://') || text.startsWith('https://')) {
      return loadSubscription(text);
    }
    final List<String> links;
    if (isWireGuardConf(text)) {
      try {
        links = [wireGuardConfToLink(text)];
      } catch (_) {
        return 'WireGuard config မမှန်ပါ';
      }
    } else {
      links = _validLinks(text);
    }
    if (links.isEmpty) return 'Key မမှန်ပါ';
    for (final l in links) {
      if (!servers.any((s) => s.link == l)) servers.add(Server(l, false));
    }
    await _save();
    return 'Server ${links.length} ခု ထည့်ပြီးပါပြီ';
  }

  Future<String> loadSubscription(String url) async {
    try {
      final res = await http.get(Uri.parse(url), headers: {
        'User-Agent': 'SNVPN/1.0'
      }).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return 'Subscription error ${res.statusCode}';

      var body = res.body.trim();
      if (!body.contains('://')) {
        body = utf8.decode(base64.decode(base64.normalize(
          body.replaceAll(RegExp(r'\s'), ''),
        )));
      }
      final links = _validLinks(body);
      if (links.isEmpty) return 'Subscription ထဲမှာ server မတွေ့ပါ';

      final previous = current?.link;
      servers = [
        ...servers.where((s) => !s.fromSub),
        ...links.map((l) => Server(l, true)),
      ];
      final i = servers.indexWhere((s) => s.link == previous);
      selected = i < 0 ? 0 : i;
      subUrl = url;

      final info = <String, int>{};
      for (final part
          in (res.headers['subscription-userinfo'] ?? '').split(';')) {
        final kv = part.split('=');
        if (kv.length == 2) info[kv[0].trim()] = int.tryParse(kv[1].trim()) ?? 0;
      }
      used = (info['upload'] ?? 0) + (info['download'] ?? 0);
      total = info['total'] ?? 0;
      expire = info['expire'] ?? 0;

      await _save();
      return 'Server ${links.length} ခု ရပါပြီ';
    } catch (_) {
      return 'Subscription ယူလို့ မရပါ';
    }
  }

  bool get active => status.value.state != 'DISCONNECTED';

  /// Connect or disconnect. Returns an error message, or null.
  Future<String?> toggle() async {
    if (connecting) return null; // ignore repeated taps
    if (active) {
      await v2ray.stopV2Ray();
      return null;
    }
    return _connect(restart: false);
  }

  /// Selects a server; reconnects to it when the VPN is already on.
  Future<String?> select(int index) async {
    if (connecting || index == selected) return null;
    final wasOn = active;
    selected = index;
    await _save();
    return wasOn ? _connect(restart: true) : null;
  }

  Future<String?> _connect({required bool restart}) async {
    final server = current;
    if (server == null) return 'Key အရင်ထည့်ပါ';
    connecting = true;
    notifyListeners();
    try {
      if (restart) {
        await v2ray.stopV2Ray();
        // Starting before the old service has fully stopped does nothing.
        for (var i = 0; i < 40 && active; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        await Future<void>.delayed(const Duration(milliseconds: 700));
      }
      if (!await v2ray.requestPermission()) return 'VPN ခွင့်ပြုချက် လိုပါတယ်';
      await v2ray.startV2Ray(
        remark: server.name,
        config: server.config,
        proxyOnly: false,
        notificationDisconnectButtonName: 'DISCONNECT',
      );
      return null;
    } on PlatformException catch (e) {
      if (e.code == 'ALREADY_ACTIVE') {
        return 'App ကို အပြီးပိတ်ပြီး ပြန်ဖွင့်ပါ';
      }
      return 'ချိတ်လို့ မရပါ: ${e.message}';
    } catch (e) {
      return 'ချိတ်လို့ မရပါ: $e';
    } finally {
      connecting = false;
      notifyListeners();
    }
  }

  Future<void> remove(int index) async {
    final keep = current?.link;
    servers.removeAt(index);
    final i = servers.indexWhere((s) => s.link == keep);
    selected = i < 0 ? 0 : i;
    await _save();
  }

  Future<void> clear() async {
    await v2ray.stopV2Ray();
    servers = [];
    selected = 0;
    subUrl = '';
    used = total = expire = 0;
    await _save();
  }

  Future<void> setTcpPing(bool value) async {
    tcpPing = value;
    for (final s in servers) {
      s.ping = null;
    }
    await _save();
  }

  /// Time to open a TCP connection. The app is excluded from its own VPN,
  /// so this is measured directly even while connected.
  Future<int?> _tcpDelay(Server server) async {
    // UDP protocols can't be measured this way.
    if (isWireGuardLink(server.link) || server.link.startsWith('hy')) {
      return null;
    }
    try {
      final end = endpointOf(server.config);
      if (end == null) return null;
      final ip = (await InternetAddress.lookup(end.$1)).first;
      final watch = Stopwatch()..start();
      final socket = await Socket.connect(ip, end.$2,
          timeout: const Duration(seconds: 3));
      final ms = watch.elapsedMilliseconds;
      socket.destroy();
      return ms < 1 ? 1 : ms;
    } catch (_) {
      return null;
    }
  }

  Future<void> _measure(Server s) async {
    try {
      s.ping = (tcpPing ? await _tcpDelay(s) : null) ??
          await v2ray.getServerDelay(config: s.config);
    } catch (_) {
      s.ping = -1;
    }
    notifyListeners();
  }

  Future<void> testAll() async {
    if (testing || servers.isEmpty) return;
    testing = true;
    for (final s in servers) {
      s.ping = null;
    }
    notifyListeners();
    final list = List<Server>.of(servers);
    if (tcpPing) {
      await Future.wait(list.map(_measure));
    } else {
      for (final s in list) {
        await _measure(s);
      }
    }
    testing = false;
    notifyListeners();
  }

  Future<String?> pickFastest() async {
    if (testing) return null;
    await testAll();
    final ok = servers.where((s) => (s.ping ?? -1) > 0).toList()
      ..sort((a, b) => a.ping!.compareTo(b.ping!));
    if (ok.isEmpty) return 'Ping ရတဲ့ server မရှိပါ';
    return select(servers.indexOf(ok.first));
  }
}
