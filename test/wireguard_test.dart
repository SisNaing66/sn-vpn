import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sn_vpn/wireguard.dart';

Map settings(String link) =>
    (jsonDecode(wireGuardConfig(link)) as Map)['outbounds'][0]['settings']
        as Map;

void main() {
  test('conf file converts, keys with + / = survive', () {
    final s = settings(wireGuardConfToLink('''
[Interface]
PrivateKey = aa+bb/cc=
Address = 10.0.0.2/32
Address = fd00::2/128
[Peer]
PublicKey = dd+ee/ff=
Endpoint = example.com:51820
'''));
    expect(s['secretKey'], 'aa+bb/cc=');
    expect(s['address'], ['10.0.0.2/32', 'fd00::2/128']);
    expect(s['peers'][0]['publicKey'], 'dd+ee/ff=');
    expect(s['peers'][0]['endpoint'], 'example.com:51820');
    expect(s['servers'][0]['port'], 51820);
  });

  test('share link with reserved', () {
    final s = settings(
        'wireguard://k%3D@1.2.3.4:2408?publickey=p%3D&reserved=1,2,3#My%20WG');
    expect(s['secretKey'], 'k=');
    expect(s['reserved'], [1, 2, 3]);
    expect(wireGuardName('wireguard://k@h:1?publickey=p#My%20WG'), 'My WG');
  });

  test('invalid link throws', () {
    expect(() => wireGuardConfig('wireguard://nokey'), throwsFormatException);
  });
}
