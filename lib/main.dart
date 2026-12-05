import 'package:flutter/material.dart';

import 'store.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';

final store = AppStore();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  store.init();
  runApp(SnVpnApp(store));
}

class SnVpnApp extends StatelessWidget {
  const SnVpnApp(this.store, {super.key});
  final AppStore store;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'SN VPN',
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        home: Shell(store),
      );
}
