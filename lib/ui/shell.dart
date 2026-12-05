import 'package:flutter/material.dart';

import '../i18n.dart';
import '../store.dart';
import 'add_sheet.dart';
import 'home_tab.dart';
import 'servers_tab.dart';
import 'settings_tab.dart';
import 'theme.dart';
import 'update_dialog.dart';

class Shell extends StatefulWidget {
  const Shell(this.store, {super.key});
  final AppStore store;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int tab = 0;
  int offered = 0; // update build already shown

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(_offerUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerUpdate());
  }

  /// Shows a newly found update once.
  void _offerUpdate() {
    final update = widget.store.update;
    if (!mounted || update == null || update.build == offered) return;
    offered = update.build;
    // The Settings button opens its own dialog.
    if (tab != 2) showUpdateDialog(context, widget.store, update);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store.removeListener(_offerUpdate);
    super.dispose();
  }

  /// Keeps data use and expiry current when the user returns to the app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final store = widget.store;
    if (state != AppLifecycleState.resumed) return;
    store.autoCheckUpdate();
    if (!store.settings.autoUpdateSubs) return;
    final old = DateTime.now().millisecondsSinceEpoch - 10 * 60 * 1000;
    for (final sub in store.subs.where((s) => s.updated < old).toList()) {
      store.refresh(sub);
    }
  }

  static const titles = ['SN VPN', 'Servers', 'Settings'];

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      body: Stack(
        children: [
          Positioned(
              top: -140,
              left: -120,
              child: _Glow(context.isDark ? violet : blue)),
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
                          shaderCallback: (r) =>
                            (context.isDark ? brand : sky).createShader(r),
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
                        tooltip: tr('Key ထည့်ရန်', 'Add key'),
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
        backgroundColor:
            context.isDark ? const Color(0xFF0F1226) : Colors.white,
        indicatorColor: (context.isDark ? violet : blue)
            .withValues(alpha: context.isDark ? 0.35 : 0.15),
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.shield_outlined),
              selectedIcon: Icon(Icons.shield_rounded),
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
