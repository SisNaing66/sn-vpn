import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_v2ray_client/flutter_v2ray.dart';
import 'package:sn_vpn/config.dart';
import 'package:sn_vpn/main.dart';
import 'package:sn_vpn/net.dart';
import 'package:sn_vpn/redact.dart';
import 'package:sn_vpn/settings.dart';
import 'package:sn_vpn/store.dart';
import 'package:sn_vpn/subscription.dart';
import 'package:sn_vpn/update.dart';

const link =
    'vless://id@example.com:443?type=ws&security=tls#A%20very%20long%20server%20name%20Singapore';

void main() {
  test('flag and endpoint helpers', () {
    expect(splitFlag('Singapore🇸🇬🇸🇬'), ('🇸🇬', 'Singapore'));
    expect(splitFlag('Home'), ('', 'Home'));
    expect(
        endpointOf(
            '{"outbounds":[{"settings":{"vnext":[{"address":"a.com","port":443}]}}]}'),
        ('a.com', 443));
  });

  test('subscription decoding and name', () {
    final body = base64.encode(utf8.encode('$link\n$link'));
    expect(decodeBody(body), contains('vless://'));
    expect(
        subName({'content-disposition': 'attachment; filename="mgmg"'},
            'https://a.com/sub'),
        'mgmg');
    expect(
        subName({'profile-title': 'base64:${base64.encode(utf8.encode('Ko'))}'},
            'https://a.com'),
        'Ko');
    expect(subName({}, 'https://a.com/x'), 'a.com');
  });

  test('settings are applied to the config', () {
    final s = Settings()
      ..fragment = true
      ..mux = true
      ..blockList = 'ads.com';
    final c = jsonDecode(applySettings(configFor(link), s)) as Map;
    expect(c['outbounds'][0]['mux']['enabled'], true);
    expect(c['outbounds'][0]['streamSettings']['sockopt']['dialerProxy'],
        'fragment');
    expect(
        (c['routing']['rules'] as List)
            .firstWhere((r) => r['domain'] != null)['domain'],
        ['domain:ads.com']);
    expect(c['inbounds'][1]['port'], 10808);
  });

  test('hysteria2 keeps obfs, port hopping and a server address', () {
    final c = jsonDecode(configFor(
            'hysteria2://pw@a.com:443?sni=a.com&obfs=salamander&obfs-password=s3&mport=20000-30000#x'))
        as Map;
    final out = c['outbounds'][0];
    final stream = out['streamSettings'];
    expect(stream['finalmask']['udp'][0]['settings']['password'], 's3');
    expect(stream['finalmask']['quicParams']['udpHop']['ports'], '20000-30000');
    expect(stream['tlsSettings']['alpn'], ['h3']);
    expect(out['settings']['servers'][0], {'address': 'a.com', 'port': 443});
  });

  test('DNS goes through the VPN unless switched off', () {
    Map build(Settings s, [String l = link]) =>
        jsonDecode(applySettings(configFor(l), s)) as Map;
    bool skipsPluginRules(Map c) => (c['routing']['rules'] as List).any((r) =>
        r['outboundTag'] == 'direct' && '${r['port']}'.contains('853'));

    final on = build(Settings());
    expect(on['dns']['servers'].first['domains'], ['full:example.com']);
    expect(on['dns']['servers'].sublist(1), ['8.8.8.8', '8.8.4.4']);
    expect(on['log']['loglevel'], 'error');
    expect(skipsPluginRules(on), true);

    final ip = build(Settings()..dns = '9.9.9.9',
        'vless://id@1.2.3.4:443?security=tls#x');
    expect(ip['dns']['servers'], ['9.9.9.9']);

    final off = build(Settings()..vpnDns = false);
    expect(off['dns']['servers'], ['8.8.8.8', '8.8.4.4']);
    expect(skipsPluginRules(off), false);

    // A value saved by the 1.5 test builds doesn't decide this.
    expect(
        Settings.fromJson({'dnsTest': 'off', 'proxyDns': false}).vpnDns, true);
  });

  test('shared logs hide keys and addresses', () {
    final out = redact('dial vpn.example.com:443 (203.0.113.9) '
        'id 11111111-2222-3333-4444-555555555555 dns 8.8.8.8 '
        'vless://abc@host.net:443 proxy/dns app/dns');
    expect(out,
        'dial <domain>:443 (<ip>) id <id> dns 8.8.8.8 <link> proxy/dns app/dns');
  });

  test('shared logs hide IPv6 but keep clock times', () {
    expect(
        redact('12-06 06:37:22.696 to tcp:[2404:6800:4003:c24::5f]:443 '
            'from [fd00:1:fd00:1:fd00:1:fd00:1]:47562 [2001:db8::]:443 app/dns'),
        '12-06 06:37:22.696 to tcp:[<ipv6>]:443 '
        'from [<ipv6>]:47562 [<ipv6>]:443 app/dns');
  });

  test('QUIC is blocked only for TCP based servers', () {
    bool blocks(String link, Settings s) =>
        (jsonDecode(applySettings(configFor(link), s))['routing']['rules']
                as List)
            .any((r) => r['network'] == 'udp' && r['port'] == '443');
    expect(blocks(link, Settings()), true);
    expect(blocks(link, Settings()..blockQuic = false), false);
    expect(blocks('hysteria2://pw@a.com:443?sni=a.com#x', Settings()), false);
  });

  test('reachability needs one target to answer', () async {
    final server = await ServerSocket.bind('127.0.0.1', 0);
    final closed = await ServerSocket.bind('127.0.0.1', 0);
    final dead = ('127.0.0.1', closed.port);
    await closed.close();
    expect(await canReach([dead, ('127.0.0.1', server.port)]), true);
    expect(await canReach([dead]), false);
    await server.close();
  });

  test('shows disconnected once our VPN interface is gone', () async {
    bool? up;
    final store = AppStore()..tunnelUp = () async => up;
    void report() =>
        store.onStatus(V2RayStatus(state: 'CONNECTED', download: 5));
    report();

    // Never seen the interface: don't trust its absence.
    up = false;
    await store.checkTunnel();
    await store.checkTunnel();
    expect(store.connected, true);

    up = true;
    await store.checkTunnel();
    up = null; // can't tell
    await store.checkTunnel();
    await store.checkTunnel();
    expect(store.connected, true);

    up = false;
    await store.checkTunnel();
    expect(store.connected, true); // one miss is not enough
    await store.checkTunnel();
    expect(store.connected, false);
    report(); // stale broadcasts are ignored
    expect(store.connected, false);

    up = true;
    await store.checkTunnel();
    report();
    expect(store.connected, true);
  });

  test('does not connect without internet', () async {
    final store = AppStore()
      ..servers = [Server(link)]
      ..reach = (_) async => false;
    expect(await store.toggle(), isNotNull);
    expect(store.connecting, false);
  });

  test('update is offered only for a newer build', () {
    const body = '{"version":"9.0.0","build":99,"notes":"n"}';
    expect(parseUpdate(body)?.version, '9.0.0');
    expect(parseUpdate(body, current: 99), null);
  });

  test('version constants match pubspec', () {
    expect(File('pubspec.yaml').readAsStringSync(),
        contains('version: $appVersion+$appBuild'));
  });

  test('data saved by version 1.1 still loads', () {
    final store = AppStore()
      ..load({
        'servers': [
          {'link': link, 'sub': true}
        ],
        'selected': 0,
        'subUrl': 'https://a.com/sub',
        'total': 5,
        'tcpPing': false,
      });
    expect(store.subs.single.total, 5);
    expect(store.servers.single.subId, store.subs.single.id);
    expect(store.settings.tcpPing, false);
  });

  for (final theme in ['dark', 'light']) {
    for (final lang in ['my', 'en']) {
      testWidgets('tabs lay out on a small phone ($theme, $lang)',
          (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final sub = Sub('1', 'https://a.com/sub')
          ..name = 'a_rather_long_username_for_a_small_screen'
          ..total = 100 << 30
          ..used = 3 << 30
          ..expire = 4000000000;
        final store = AppStore()
          ..subs = [sub]
          ..servers = [Server(link, '1')..ping = 1234, Server(link)];
        store.settings
          ..theme = theme
          ..lang = lang
          ..fragment = true
          ..mux = true;
        await store.save();

        await tester.pumpWidget(SnVpnApp(store));
        expect(tester.takeException(), isNull);
        for (final tab in [Icons.public, Icons.tune]) {
          await tester.tap(find.byIcon(tab).last);
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
        }
        await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        await tester.tap(find.byIcon(Icons.add_rounded));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
