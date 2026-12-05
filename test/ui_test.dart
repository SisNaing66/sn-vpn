import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sn_vpn/main.dart';
import 'package:sn_vpn/store.dart';

void main() {
  test('flag and endpoint helpers', () {
    expect(splitFlag('Singapore🇸🇬🇸🇬'), ('🇸🇬', 'Singapore'));
    expect(splitFlag('Home'), ('', 'Home'));
    expect(
        endpointOf(
            '{"outbounds":[{"settings":{"vnext":[{"address":"a.com","port":443}]}}]}'),
        ('a.com', 443));
  });

  testWidgets('every tab lays out on a small phone', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = AppStore()
      ..servers = [
        Server(
            'vless://id@example.com:443?type=tcp#A%20very%20long%20server%20name%20Singapore',
            true)
          ..ping = 1234,
      ]
      ..total = 100 << 30
      ..used = 3 << 30
      ..expire = 4000000000;

    await tester.pumpWidget(SnVpnApp(store));
    expect(tester.takeException(), isNull);
    for (final tab in [Icons.public, Icons.tune]) {
      await tester.tap(find.byIcon(tab).last);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
