import 'dart:convert';

import 'package:flutter_v2ray_client/flutter_v2ray.dart';

import 'settings.dart';
import 'wireguard.dart';

/// Xray JSON for any supported link. Throws if the link is invalid.
String configFor(String link) => isWireGuardLink(link)
    ? wireGuardConfig(link)
    : V2ray.parseFromURL(link).getFullConfiguration();

List<String> splitList(String text) => text
    .split(RegExp(r'[\s,]+'))
    .map((e) => e.trim())
    .where((e) => e.isNotEmpty)
    .toList();

const _privateIps = [
  '10.0.0.0/8',
  '172.16.0.0/12',
  '192.168.0.0/16',
  '127.0.0.0/8',
  '169.254.0.0/16',
  'fc00::/7',
  'fe80::/10',
];

final _isIp = RegExp(r'^(\d{1,3}(\.\d{1,3}){3}|[0-9a-fA-F:]*:[0-9a-fA-F:]+)(/\d+)?$');

/// Applies the user's settings to a config.
String applySettings(String config, Settings s) {
  final map = jsonDecode(config) as Map<String, dynamic>;
  final outbounds = map['outbounds'] as List;
  final proxy = outbounds.first as Map<String, dynamic>;
  final protocol = '${proxy['protocol']}';

  final inbound = (map['inbounds'] as List).first as Map<String, dynamic>;
  inbound['port'] = s.socksPort;
  inbound['listen'] = s.allowLan ? '0.0.0.0' : '127.0.0.1';
  // Local HTTP proxy, used to update subscriptions through the VPN.
  (map['inbounds'] as List).add({
    'tag': 'in_http',
    'protocol': 'http',
    'listen': inbound['listen'],
    'port': s.socksPort + 1,
  });

  final tcpBased = const ['vless', 'vmess', 'trojan', 'shadowsocks', 'socks']
      .contains(protocol);
  if (tcpBased) {
    final stream = Map<String, dynamic>.from(
        proxy['streamSettings'] as Map? ?? {'network': 'tcp'});
    final sockopt =
        Map<String, dynamic>.from(stream['sockopt'] as Map? ?? {});
    if (s.ipType != 'auto') {
      sockopt['domainStrategy'] = s.ipType == 'ipv4' ? 'UseIPv4' : 'UseIPv6';
    }
    final secure = const ['tls', 'reality'].contains(stream['security']);
    if (s.fragment && secure) {
      sockopt['dialerProxy'] = 'fragment';
      outbounds.add({
        'tag': 'fragment',
        'protocol': 'freedom',
        'settings': {
          'fragment': {
            'packets': 'tlshello',
            'length': s.fragLength,
            'interval': s.fragInterval,
          }
        },
      });
    }
    if (sockopt.isNotEmpty) stream['sockopt'] = sockopt;
    proxy['streamSettings'] = stream;

    // Mux can't be combined with XTLS flow.
    final vnext = (proxy['settings'] as Map)['vnext'] as List?;
    final flow = vnext == null
        ? ''
        : '${((vnext.first as Map)['users'] as List?)?.first['flow'] ?? ''}';
    if (s.mux && flow.isEmpty) {
      proxy['mux'] = {'enabled': true, 'concurrency': s.muxConcurrency};
    }
  }

  final dns = splitList(s.dns);
  if (dns.isNotEmpty) map['dns'] = {'servers': dns};

  final rules = <Map<String, dynamic>>[];
  void rule(String list, String tag) {
    final items = splitList(list);
    final ips = items.where(_isIp.hasMatch).toList();
    final domains = items
        .where((e) => !_isIp.hasMatch(e))
        .map((e) => e.contains(':') ? e : 'domain:$e')
        .toList();
    if (ips.isNotEmpty) {
      rules.add({'type': 'field', 'ip': ips, 'outboundTag': tag});
    }
    if (domains.isNotEmpty) {
      rules.add({'type': 'field', 'domain': domains, 'outboundTag': tag});
    }
  }

  rule(s.blockList, 'blackhole');
  rule(s.directList, 'direct');
  if (s.bypassLan) {
    rules.add({'type': 'field', 'ip': _privateIps, 'outboundTag': 'direct'});
  }
  if (!outbounds.any((o) => o['tag'] == 'blackhole')) {
    outbounds.add({'tag': 'blackhole', 'protocol': 'blackhole'});
  }
  final routing =
      Map<String, dynamic>.from(map['routing'] as Map? ?? <String, dynamic>{});
  routing['rules'] = [...rules, ...(routing['rules'] as List? ?? [])];
  map['routing'] = routing;
  return jsonEncode(map);
}
