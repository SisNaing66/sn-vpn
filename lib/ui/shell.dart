import 'package:flutter/material.dart';

import '../store.dart';
import 'add_sheet.dart';
import 'home_tab.dart';
import 'servers_tab.dart';
import 'settings_tab.dart';
import 'theme.dart';

class Shell extends StatefulWidget {
  const Shell(this.store, {super.key});
  final AppStore store;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  static const titles = ['SN VPN', 'Servers', 'Settings'];

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      body: Stack(
        children: [
          const Positioned(top: -140, left: -120, child: _Glow(violet)),
          const Positioned(top: 220, right: -190, child: _Glow(cyan)),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 14, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: ShaderMask(
                          shaderCallback: (r) => brand.createShader(r),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              titles[tab],
                              style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                  color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Key ထည့်ရန်',
                        icon: const Icon(Icons.add_rounded),
                        onPressed: () => showAddSheet(context, store),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListenableBuilder(
                    listenable: Listenable.merge([store, store.status]),
                    builder: (context, _) => switch (tab) {
                      0 => HomeTab(store, openServers: () {
                          setState(() => tab = 1);
                        }),
                      1 => ServersTab(store),
                      _ => SettingsTab(store),
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF0F1226),
        indicatorColor: violet.withValues(alpha: 0.35),
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.shield_outlined),
              selectedIcon: Icon(Icons.shield),
              label: 'Home'),
          NavigationDestination(icon: Icon(Icons.public), label: 'Servers'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Settings'),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: 380,
          height: 380,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              color.withValues(alpha: 0.22),
              color.withValues(alpha: 0),
            ]),
          ),
        ),
      );
}
