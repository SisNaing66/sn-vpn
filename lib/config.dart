import 'dart:convert';

import 'package:flutter_v2ray_client/flutter_v2ray.dart';

import 'settings.dart';
import 'wireguard.dart';

/// Xray JSON for any supported link. Throws if the link is invalid.
String configFor(String link) {
  if (isWireGuardLink(link)) return wireGuardConfig(link);
  final config = V2ray.parseFromURL(link).getFullConfiguration();
  return link.toLowerCase().startsWith('hy')
      ? _fixHysteria(config, Uri.parse(link))
      : config;
}

/// Adds what the plugin's Hysteria parser leaves out.
String _fixHysteria(String config, Uri uri) {
  final map = jsonDecode(config) as Map<String, dynamic>;
  final proxy = (map['outbounds'] as List).first as Map<String, dynamic>;
  final settings = proxy['settings'] as Map<String, dynamic>;
  final stream = proxy['streamSettings'] as Map<String, dynamic>;
  final query = uri.queryParameters;

  final tls = Map<String, dynamic>.from(
      stream['tlsSettings'] as Map? ?? <String, dynamic>{});
  tls['alpn'] = splitList(query['alpn'] ?? 'h3');
  stream['tlsSettings'] = tls;

  final mask = Map<String, dynamic>.from(
      stream['finalmask'] as Map? ?? <String, dynamic>{});
  final password = query['obfs-password'] ?? '';
  if (query['obfs'] == 'salamander' && password.isNotEmpty) {
    final udp = List<dynamic>.from(mask['udp'] as List? ?? []);
    if (!udp.any((m) => m is Map && m['type'] == 'salamander')) {
      udp.add({
        'type': 'salamander',
        'settings': {'password': password},
      });
    }
    mask['udp'] = udp;
  }
  final ports = query['mport'] ?? '';
  if (ports.isNotEmpty) {
    final quic = Map<String, dynamic>.from(
        mask['quicParams'] as Map? ?? <String, dynamic>{});
    quic.putIfAbsent('udpHop', () => {'ports': ports});
    mask['quicParams'] = quic;
  }
  if (mask.isNotEmpty) stream['finalmask'] = mask;

  // Xray ignores this; the Android plugin needs it to accept the config.
  settings['servers'] = [
    {'address': settings['address'], 'port': settings['port']}
  ];
  return jsonEncode(map);
}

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

/// Experimental: DNS goes through the VPN. With [tcp] the core answers the
/// phone's queries itself over TCP; otherwise the UDP packets are just proxied.
void _dnsThroughVpn(Map<String, dynamic> map, List<dynamic> outbounds,
    List<Map<String, dynamic>> rules, List<String> custom,
    {required bool tcp}) {
  final settings = (outbounds.first as Map)['settings'] as Map;
  final list = settings['vnext'] ?? settings['servers'];
  final first = list is List && list.isNotEmpty ? list.first as Map : settings;
  final host = first['address'];
  final servers = custom.isEmpty ? const ['8.8.8.8', '8.8.4.4'] : custom;

  map['dns'] = {
    'servers': [
      // The proxy server's own name must be looked up outside the proxy,
      // or connecting would wait on itself.
      if (host is String && !_isIp.hasMatch(host))
        {
          'address': 'localhost',
          'domains': ['full:$host'],
          'skipFallback': true,
        },
      for (final d in servers)
        tcp && _isIp.hasMatch(d) && !d.contains(':') ? 'tcp://$d' : d,
    ],
  };
  if (tcp) {
    outbounds.add({'tag': 'dns-out', 'protocol': 'dns'});
    rules.add({
      'type': 'field',
      'inboundTag': ['tun'], // the inbound the Android plugin adds
      'port': '53',
      'outboundTag': 'dns-out',
    });
  }
  // Never matches. The plugin looks for a "direct" rule on port 853 and,
  // finding none, adds rules that send all DNS around the VPN.
  rules.add({
    'type': 'field',
    'inboundTag': ['unused'],
    'port': '853',
    'outboundTag': 'direct',
  });
}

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

  final rules = <Map<String, dynamic>>[];
  final dns = splitList(s.dns);
  if (s.dnsTest == 'off') {
    if (dns.isNotEmpty) map['dns'] = {'servers': dns};
  } else {
    _dnsThroughVpn(map, outbounds, rules, dns, tcp: s.dnsTest == 'tcp');
    // So the Logs page has something to show while testing.
    map['log'] = {'loglevel': 'info'};
  }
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
  // QUIC (UDP 443) is slow when carried over a TCP proxy, so refuse it and
  // let apps fall back to TCP. Hysteria and WireGuard carry UDP natively.
  if (s.blockQuic && tcpBased) {
    rules.add({
      'type': 'field',
      'network': 'udp',
      'port': '443',
      'outboundTag': 'blackhole',
    });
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
