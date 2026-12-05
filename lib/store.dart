import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_v2ray_client/flutter_v2ray.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Server {
  Server(this.link, this.fromSub);
  final String link;
  final bool fromSub;
  int? ping; // null = not tested, -1 = failed

  V2RayURL get parsed => V2ray.parseFromURL(link);
  String get name {
    try {
      final r = parsed.remark;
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
    }
    notifyListeners();
    await v2ray.initialize(
      notificationIconResourceType: 'mipmap',
      notificationIconResourceName: 'ic_launcher',
    );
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
      }),
    );
    notifyListeners();
  }

  List<String> _validLinks(String text) {
    final out = <String>[];
    for (final line in text.split(RegExp(r'\s+'))) {
      if (!line.contains('://')) continue;
      try {
        V2ray.parseFromURL(line);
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
    final links = _validLinks(text);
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

  Future<String?> toggle() async {
    if (status.value.state != 'DISCONNECTED') {
      await v2ray.stopV2Ray();
      return null;
    }
    final server = current;
    if (server == null) return 'Key အရင်ထည့်ပါ';
    try {
      if (!await v2ray.requestPermission()) return 'VPN ခွင့်ပြုချက် လိုပါတယ်';
      await v2ray.startV2Ray(
        remark: server.name,
        config: server.parsed.getFullConfiguration(),
        proxyOnly: false,
        notificationDisconnectButtonName: 'DISCONNECT',
      );
      return null;
    } catch (e) {
      return 'ချိတ်လို့ မရပါ: $e';
    }
  }

  Future<void> select(int index) async {
    final wasOn = status.value.state != 'DISCONNECTED';
    if (wasOn) await v2ray.stopV2Ray();
    selected = index;
    await _save();
    if (wasOn) await toggle();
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

  Future<void> pickFastest() async {
    if (testing || servers.isEmpty) return;
    testing = true;
    notifyListeners();
    final list = List<Server>.of(servers);
    for (final s in list) {
      try {
        s.ping = await v2ray.getServerDelay(
          config: s.parsed.getFullConfiguration(),
        );
      } catch (_) {
        s.ping = -1;
      }
      notifyListeners();
    }
    testing = false;
    final ok = list.where((s) => (s.ping ?? -1) > 0).toList()
      ..sort((a, b) => a.ping!.compareTo(b.ping!));
    final best = ok.isEmpty ? -1 : servers.indexOf(ok.first);
    if (best >= 0) {
      await select(best);
    } else {
      notifyListeners();
    }
  }
}
