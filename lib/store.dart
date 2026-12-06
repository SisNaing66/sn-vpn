import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_v2ray_client/flutter_v2ray.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'i18n.dart';
import 'net.dart';
import 'settings.dart';
import 'subscription.dart';
import 'update.dart';
import 'wireguard.dart';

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

class Sub {
  Sub(this.id, this.url);
  final String id;
  String url;
  String name = 'Subscription';
  bool customName = false;
  int used = 0, total = 0, expire = 0, updated = 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        'name': name,
        'customName': customName,
        'used': used,
        'total': total,
        'expire': expire,
        'updated': updated,
      };

  static Sub fromJson(Map<String, dynamic> j) =>
      Sub(j['id'] as String, j['url'] as String)
        ..name = j['name'] as String? ?? 'Subscription'
        ..customName = j['customName'] as bool? ?? false
        ..used = j['used'] as int? ?? 0
        ..total = j['total'] as int? ?? 0
        ..expire = j['expire'] as int? ?? 0
        ..updated = j['updated'] as int? ?? 0;
}

class Server {
  Server(this.link, [this.subId]);
  final String link;
  final String? subId;
  int? ping; // null = not tested, -1 = failed

  late final String name = _name();
  String _name() {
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
  late final V2ray v2ray = V2ray(onStatusChanged: onStatus);
  Future<bool?> Function() tunnelUp = hasTunnel;
  bool _tunSeen = false; // this phone can show us the VPN interface
  bool _lost = false; // the VPN was taken away from us
  int _misses = 0;

  void onStatus(V2RayStatus s) => status.value = _lost ? V2RayStatus() : s;

  /// The plugin keeps reporting "connected" after another VPN app takes over,
  /// so look for our own interface.
  Future<void> checkTunnel() async {
    if (connecting || (!connected && !_lost)) {
      _misses = 0;
      return;
    }
    final up = await tunnelUp();
    if (up == true) {
      if (!_tunSeen) await _prefs?.setBool('tunSeen', true);
      _tunSeen = true;
      _lost = false;
      _misses = 0;
      return;
    }
    // Never judge by an interface we have not once been able to see.
    if (up == null || _lost || !_tunSeen || connecting || !connected) return;
    if (++_misses < 2) return;
    _misses = 0;
    _lost = true;
    status.value = V2RayStatus();
    notifyListeners();
    try {
      await v2ray.stopV2Ray();
    } catch (_) {}
  }


  Settings settings = Settings();
  List<Server> servers = [];
  List<Sub> subs = [];
  int selected = 0;
  bool connecting = false;
  bool testing = false;
  final refreshing = <String>{};
  SharedPreferences? _prefs;
  AppUpdate? update;
  int _checked = 0;
  Future<bool> Function(List<(String, int)>) reach = canReach;
  final _queue = <Server>[];
  Future<void>? _work;

  Server? get current =>
      selected >= 0 && selected < servers.length ? servers[selected] : null;

  /// Subscription of the selected server, otherwise the first one.
  Sub? get currentSub {
    for (final s in subs) {
      if (s.id == current?.subId) return s;
    }
    return subs.isEmpty ? null : subs.first;
  }

  bool get connected => status.value.state == 'CONNECTED';
  bool get active => status.value.state != 'DISCONNECTED';

  /// The local HTTP proxy, usable only while connected.
  int? get proxyPort => connected ? settings.socksPort + 1 : null;

  /// Looks for a newer APK. Throws when the release can't be reached.
  Future<AppUpdate?> checkUpdate() async {
    final found = await fetchUpdate(proxyPort: proxyPort);
    _checked = DateTime.now().millisecondsSinceEpoch;
    update = found;
    notifyListeners();
    return found;
  }

  /// Quiet check, at most once every six hours.
  Future<void> autoCheckUpdate() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _checked < 6 * 60 * 60 * 1000) return;
    try {
      await checkUpdate();
    } catch (_) {}
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    final raw = prefs.getString('data');
    if (raw != null) load(jsonDecode(raw) as Map<String, dynamic>);
    notifyListeners();
    await v2ray.initialize(
      notificationIconResourceType: 'drawable',
      notificationIconResourceName: 'ic_stat',
    );
    // Ask now, so this dialog never overlaps the VPN permission dialog.
    await Permission.notification.request();
    unawaited(autoCheckUpdate());
    _tunSeen = _prefs?.getBool('tunSeen') ?? false;
    Timer.periodic(const Duration(seconds: 2), (_) => checkTunnel());
    if (settings.autoUpdateSubs) await refreshAll();
    if (settings.autoConnect && !active && current != null) await toggle();
  }

  /// Reads saved data, including the format used before version 1.2.
  void load(Map<String, dynamic> d) {
    settings = Settings.fromJson(
        d['settings'] as Map<String, dynamic>? ?? {'tcpPing': d['tcpPing']});
    appLang = settings.lang;
    subs = [
      for (final s in d['subs'] as List? ?? [])
        Sub.fromJson(s as Map<String, dynamic>)
    ];
    final oldUrl = d['subUrl'] as String? ?? '';
    if (d['subs'] == null && oldUrl.isNotEmpty) {
      subs = [
        Sub('old', oldUrl)
          ..name = subName(const {}, oldUrl)
          ..used = d['used'] as int? ?? 0
          ..total = d['total'] as int? ?? 0
          ..expire = d['expire'] as int? ?? 0
      ];
    }
    servers = [
      for (final e in d['servers'] as List? ?? [])
        Server(
          e['link'] as String,
          e['subId'] as String? ?? (e['sub'] == true ? 'old' : null),
        )
    ];
    selected = d['selected'] as int? ?? 0;
  }

  Future<void> save() async {
    appLang = settings.lang;
    notifyListeners();
    await _prefs?.setString(
      'data',
      jsonEncode({
        'settings': settings.toJson(),
        'subs': [for (final s in subs) s.toJson()],
        'servers': [
          for (final s in servers) {'link': s.link, 'subId': s.subId}
        ],
        'selected': selected,
      }),
    );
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

  /// Accepts share links, a WireGuard config or a subscription URL.
  Future<String> add(String input) async {
    final text = input.trim();
    if (text.startsWith('http://') || text.startsWith('https://')) {
      final existing = subs.where((s) => s.url == text);
      final sub = existing.isNotEmpty
          ? existing.first
          : Sub('${DateTime.now().microsecondsSinceEpoch}', text);
      return refresh(sub);
    }
    final List<String> links;
    if (isWireGuardConf(text)) {
      try {
        links = [wireGuardConfToLink(text)];
      } catch (_) {
        return tr('WireGuard config မမှန်ပါ', 'Invalid WireGuard config');
      }
    } else {
      links = _validLinks(text);
    }
    if (links.isEmpty) return tr('Key မမှန်ပါ', 'Invalid key');
    final added = [
      for (final l in links)
        if (!servers.any((s) => s.link == l)) Server(l)
    ];
    servers.addAll(added);
    await save();
    if (settings.autoPing) unawaited(test(added));
    return tr('Server ${links.length} ခု ထည့်ပြီးပါပြီ',
        'Added ${links.length} server(s)');
  }

  /// Downloads [sub] and replaces its servers. Adds it when new.
  Future<String> refresh(Sub sub, {String? url}) async {
    if (!refreshing.add(sub.id)) return tr('ခဏစောင့်ပါ', 'Please wait');
    notifyListeners();
    try {
      final target = url ?? sub.url;
      final result = await fetchSubscription(target,
          proxyPort: connected ? settings.socksPort + 1 : null);
      final links = _validLinks(result.body).toSet();
      if (links.isEmpty) {
        return tr('Subscription ထဲမှာ server မတွေ့ပါ',
            'No servers in this subscription');
      }
      final selectedLink = current?.link;
      final old = {
        for (final s in servers)
          if (s.subId == sub.id) s.link: s.ping
      };
      final fresh = [
        for (final l in links) Server(l, sub.id)..ping = old[l]
      ];
      final at = servers.indexWhere((s) => s.subId == sub.id);
      servers.removeWhere((s) => s.subId == sub.id);
      servers.insertAll(at < 0 ? servers.length : at, fresh);
      _reselect(selectedLink);

      final info = userInfo(result.headers['subscription-userinfo']);
      sub
        ..url = target
        ..used = (info['upload'] ?? 0) + (info['download'] ?? 0)
        ..total = info['total'] ?? 0
        ..expire = info['expire'] ?? 0
        ..updated = DateTime.now().millisecondsSinceEpoch;
      if (!sub.customName) sub.name = subName(result.headers, target);
      if (!subs.contains(sub)) subs.add(sub);
      await save();
      if (settings.autoPing) {
        unawaited(test(fresh.where((s) => s.ping == null).toList()));
      }
      return tr('Server ${links.length} ခု ရပါပြီ',
          'Got ${links.length} server(s)');
    } catch (e) {
      final hint = connected
          ? ''
          : tr('\nVPN ချိတ်ပြီး ပြန်စမ်းကြည့်ပါ',
              '\nTry again with the VPN connected');
      return '${tr('Subscription ယူလို့ မရပါ', 'Could not load subscription')}: $e$hint';
    } finally {
      refreshing.remove(sub.id);
      notifyListeners();
    }
  }

  Future<void> refreshAll() async {
    for (final s in List<Sub>.of(subs)) {
      await refresh(s);
    }
  }

  void _reselect(String? link) {
    final i = servers.indexWhere((s) => s.link == link);
    selected = i < 0 ? 0 : i;
  }

  Future<String> editSub(Sub sub, String name, String url) async {
    if (name.isNotEmpty && name != sub.name) {
      sub
        ..name = name
        ..customName = true;
      await save();
    }
    if (url.isNotEmpty && url != sub.url) return refresh(sub, url: url);
    return tr('သိမ်းပြီးပါပြီ', 'Saved');
  }

  Future<void> removeSub(Sub sub) async {
    final link = current?.link;
    final losesCurrent = current?.subId == sub.id;
    if (losesCurrent && active) await v2ray.stopV2Ray();
    servers.removeWhere((s) => s.subId == sub.id);
    subs.remove(sub);
    _reselect(link);
    await save();
  }

  Future<void> removeServer(Server server) async {
    final link = current?.link;
    if (identical(server, current) && active) await v2ray.stopV2Ray();
    servers.remove(server);
    _reselect(link);
    await save();
  }

  Future<String> editServer(Server server, String link) async {
    final text = link.trim();
    try {
      configFor(text);
    } catch (_) {
      return tr('Key မမှန်ပါ', 'Invalid key');
    }
    final i = servers.indexOf(server);
    if (i < 0) return tr('Server မရှိတော့ပါ', 'Server no longer exists');
    servers[i] = Server(text, server.subId);
    await save();
    if (settings.autoPing) unawaited(test([servers[i]]));
    return tr('သိမ်းပြီးပါပြီ', 'Saved');
  }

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
  Future<String?> select(Server server) async {
    final index = servers.indexOf(server);
    if (connecting || index < 0 || index == selected) return null;
    final wasOn = active;
    selected = index;
    await save();
    return wasOn ? _connect(restart: true) : null;
  }

  Future<String?> _connect({required bool restart}) async {
    final server = current;
    if (server == null) return tr('Key အရင်ထည့်ပါ', 'Add a key first');
    connecting = true;
    notifyListeners();
    try {
      if (!restart && !await reach([..._endpoint(server), ...probes])) {
        return tr('အင်တာနက် မရှိပါ။ Wi-Fi / Mobile data ကို စစ်ပါ',
            'No internet. Check Wi-Fi or mobile data');
      }
      _lost = false;
      _misses = 0;
      if (restart) {
        await v2ray.stopV2Ray();
        // Starting before the old service has fully stopped does nothing.
        for (var i = 0; i < 40 && active; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        await Future<void>.delayed(const Duration(milliseconds: 700));
      }
      if (!await v2ray.requestPermission()) {
        return tr('VPN ခွင့်ပြုချက် လိုပါတယ်', 'VPN permission is required');
      }
      await v2ray.startV2Ray(
        remark: server.name,
        config: applySettings(configFor(server.link), settings),
        blockedApps: settings.bypassApps,
        proxyOnly: false,
        notificationDisconnectButtonName: 'DISCONNECT',
      );
      return null;
    } on PlatformException catch (e) {
      if (e.code == 'ALREADY_ACTIVE') {
        return tr('App ကို အပြီးပိတ်ပြီး ပြန်ဖွင့်ပါ',
            'Close the app completely and reopen it');
      }
      return '${tr('ချိတ်လို့ မရပါ', 'Could not connect')}: ${e.message}';
    } catch (e) {
      return '${tr('ချိတ်လို့ မရပါ', 'Could not connect')}: $e';
    } finally {
      connecting = false;
      notifyListeners();
    }
  }

  /// The server's address, when it can be probed over TCP.
  List<(String, int)> _endpoint(Server server) {
    if (isWireGuardLink(server.link) || server.link.startsWith('hy')) return [];
    try {
      final end = endpointOf(configFor(server.link));
      return end == null ? [] : [end];
    } catch (_) {
      return [];
    }
  }

  /// Time to open a TCP connection. The app is excluded from its own VPN,
  /// so this is measured directly even while connected.
  Future<int?> _tcpDelay(Server server) async {
    // UDP protocols can't be measured this way.
    if (isWireGuardLink(server.link) || server.link.startsWith('hy')) {
      return null;
    }
    try {
      final end = endpointOf(configFor(server.link));
      if (end == null) return null;
      final ip = (await InternetAddress.lookup(end.$1)
              .timeout(const Duration(seconds: 3)))
          .first;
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
      s.ping = (settings.tcpPing ? await _tcpDelay(s) : null) ??
          await v2ray.getServerDelay(
            config: applySettings(configFor(s.link), settings),
            url: settings.testUrl,
          );
    } catch (_) {
      s.ping = -1;
    }
    notifyListeners();
  }

  /// Pings the given servers, a few at a time.
  Future<void> test(List<Server> list) {
    if (list.isEmpty) return _work ?? Future<void>.value();
    for (final s in list) {
      s.ping = null;
      if (!_queue.contains(s)) _queue.add(s);
    }
    return _work ??= _drain();
  }

  Future<void> _drain() async {
    testing = true;
    notifyListeners();
    while (_queue.isNotEmpty) {
      final n = _queue.length < 8 ? _queue.length : 8;
      final batch = _queue.sublist(0, n);
      _queue.removeRange(0, n);
      await Future.wait(batch.map(_measure));
    }
    testing = false;
    _work = null;
    notifyListeners();
  }

  Future<String?> pickFastest() async {
    await test(List<Server>.of(servers));
    final ok = servers.where((s) => (s.ping ?? -1) > 0).toList()
      ..sort((a, b) => a.ping!.compareTo(b.ping!));
    if (ok.isEmpty) {
      return tr('Ping ရတဲ့ server မရှိပါ', 'No server answered the ping');
    }
    return select(ok.first);
  }

  Future<void> resetSettings() async {
    settings = Settings()
      ..lang = settings.lang
      ..theme = settings.theme;
    await save();
  }

  Future<void> clear() async {
    if (active) await v2ray.stopV2Ray();
    servers = [];
    subs = [];
    selected = 0;
    await save();
  }
}
