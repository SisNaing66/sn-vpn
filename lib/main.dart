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
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'SN VPN',
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.light),
          darkTheme: appTheme(Brightness.dark),
          themeMode: switch (store.settings.theme) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          home: Shell(store),
        ),
      );
}
