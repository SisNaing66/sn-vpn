import 'package:flutter/material.dart';

import '../i18n.dart';
import '../store.dart';
import '../update.dart';
import 'pages.dart';
import 'theme.dart';
import 'update_dialog.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab(this.store, {super.key});
  final AppStore store;

  /// Saves a change; connection settings need a reconnect to take effect.
  Future<void> change(BuildContext context, VoidCallback edit,
      {bool tunnel = false}) async {
    edit();
    await store.save();
    if (tunnel && store.active && context.mounted) {
      toast(
          context,
          tr('VPN ကို ဖြုတ်ပြီး ပြန်ချိတ်မှ အကျိုးသက်ရောက်ပါမယ်',
              'Reconnect the VPN to apply'));
    }
  }

  Future<void> edit(BuildContext context, String title,
      List<(String, String)> fields, void Function(List<String>) apply,
      {bool tunnel = true}) async {
    final v = await askText(context, title, fields);
    if (v != null && context.mounted) {
      await change(context, () => apply(v), tunnel: tunnel);
    }
  }

  Widget section(BuildContext context, String title, List<Widget> children) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
            child: Text(title,
                style: TextStyle(
                    color: context.accent,
                    fontWeight: FontWeight.w700,
                    height: 1.8)),
          ),
          Glass(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: children)),
        ],
      );

  Widget link(BuildContext context, IconData icon, String title,
          VoidCallback onTap, {String? value}) =>
      ListTile(
        leading: Icon(icon, color: context.muted),
        title: Text(title),
        subtitle: value == null
            ? null
            : Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.muted)),
        trailing: Icon(Icons.chevron_right_rounded, color: context.muted),
        onTap: onTap,
      );

  Widget toggle(BuildContext context, String title, bool value,
          void Function(bool) apply, {bool tunnel = false, String? hint}) =>
      SwitchListTile(
        title: Text(title),
        subtitle: hint == null
            ? null
            : Text(hint,
                style: TextStyle(color: context.muted, fontSize: 12)),
        value: value,
        onChanged: (v) => change(context, () => apply(v), tunnel: tunnel),
      );

  Widget choice(BuildContext context, String title, String value,
          Map<String, String> options, void Function(String) apply,
          {bool tunnel = false}) =>
      ListTile(
        title: Text(title),
        trailing: DropdownButton<String>(
          value: value,
          underline: const SizedBox(),
          items: [
            for (final o in options.entries)
              DropdownMenuItem(value: o.key, child: Text(o.value)),
          ],
          onChanged: (v) {
            if (v != null) change(context, () => apply(v), tunnel: tunnel);
          },
        ),
      );

  void open(BuildContext context, Widget page) => Navigator.push(
      context, MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final s = store.settings;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        section(context, tr('အသွင်အပြင်', 'Appearance'), [
          choice(context, tr('ဘာသာစကား', 'Language'), s.lang,
              {'my': 'မြန်မာ', 'en': 'English'}, (v) => s.lang = v),
          choice(
              context,
              'Theme',
              s.theme,
              {'system': 'Auto', 'light': 'Light', 'dark': 'Dark'},
              (v) => s.theme = v),
        ]),
        section(context, tr('Tunnel', 'Tunnel'), [
          link(context, Icons.alt_route, 'Routing',
              () => open(context, RoutingPage(store))),
          link(
              context,
              Icons.apps,
              tr('App အလိုက် Proxy', 'Per-app proxy'),
              () => open(context, AppsPage(store)),
              value: tr('VPN မသုံးမယ့် app ${s.bypassApps.length} ခု',
                  '${s.bypassApps.length} app(s) skip the VPN')),
          toggle(context, tr('QUIC ပိတ်', 'Block QUIC'), s.blockQuic,
              (v) => s.blockQuic = v,
              tunnel: true,
              hint: tr('FB / YouTube လေးရင် ဖွင့်ထားပါ',
                  'Keep on if Facebook or YouTube lag')),
          toggle(context, 'Fragment', s.fragment, (v) => s.fragment = v,
              tunnel: true, hint: 'TLS / Reality'),
          if (s.fragment)
            link(
                context,
                Icons.content_cut,
                'Fragment length / interval',
                () => edit(context, 'Fragment', [
                      ('Length', s.fragLength),
                      ('Interval (ms)', s.fragInterval),
                    ], (v) {
                      final range = RegExp(r'^\d+(-\d+)?$');
                      if (range.hasMatch(v[0])) s.fragLength = v[0];
                      if (range.hasMatch(v[1])) s.fragInterval = v[1];
                    }),
                value: '${s.fragLength} / ${s.fragInterval}'),
          toggle(context, 'Mux', s.mux, (v) => s.mux = v, tunnel: true),
          if (s.mux)
            choice(
                context,
                'Mux concurrency',
                '${s.muxConcurrency}',
                {for (final n in [4, 8, 16, 32]) '$n': '$n'},
                (v) => s.muxConcurrency = int.parse(v),
                tunnel: true),
          choice(
              context,
              tr('IP အမျိုးအစား', 'Preferred IP type'),
              s.ipType,
              {'auto': 'Auto', 'ipv4': 'IPv4', 'ipv6': 'IPv6'},
              (v) => s.ipType = v,
              tunnel: true),
          choice(
              context,
              tr('DNS စမ်းသပ်ချက်', 'DNS test'),
              s.dnsTest,
              {
                'off': tr('ပိတ် (ပုံမှန်)', 'Off (normal)'),
                'udp': tr('နည်း A', 'Method A'),
                'tcp': tr('နည်း B', 'Method B'),
              },
              (v) => s.dnsTest = v,
              tunnel: true),
          link(
              context,
              Icons.dns_outlined,
              'DNS',
              () => edit(context, 'DNS', [('1.1.1.1, 8.8.8.8', s.dns)],
                  (v) => s.dns = v[0]),
              value: s.dns.isEmpty ? 'Default' : s.dns),
          link(
              context,
              Icons.input,
              'Inbound port',
              () => edit(context, 'SOCKS port', [('Port', '${s.socksPort}')],
                      (v) {
                    final p = int.tryParse(v[0]);
                    if (p != null && p >= 1024 && p < 65535) s.socksPort = p;
                  }),
              value: 'SOCKS ${s.socksPort} · HTTP ${s.socksPort + 1}'),
          toggle(context, tr('LAN ကနေ ချိတ်ခွင့်', 'Allow LAN connections'),
              s.allowLan, (v) => s.allowLan = v,
              tunnel: true,
              hint: tr('Password မပါပါ။ ယုံရတဲ့ Wi-Fi မှာပဲ ဖွင့်ပါ',
                  'No password. Only on a Wi-Fi you trust')),
        ]),
        section(context, 'Subscription', [
          toggle(
              context,
              tr('App ဖွင့်တိုင်း update', 'Update when the app opens'),
              s.autoUpdateSubs,
              (v) => s.autoUpdateSubs = v),
          link(context, Icons.sync, tr('အခု update လုပ်မယ်', 'Update now'),
              () async {
            await store.refreshAll();
            if (context.mounted) {
              toast(context, tr('စစ်ပြီးပါပြီ', 'Done'));
            }
          }),
        ]),
        section(context, 'Ping', [
          choice(
              context,
              tr('အမျိုးအစား', 'Type'),
              s.tcpPing ? 'tcp' : 'real',
              {'tcp': 'TCP', 'real': 'Real delay'},
              (v) => s.tcpPing = v == 'tcp'),
          toggle(
              context,
              tr('ထည့်တာနဲ့ အလိုလို စစ်', 'Test after adding'),
              s.autoPing,
              (v) => s.autoPing = v),
          link(
              context,
              Icons.link,
              'Real delay URL',
              () => edit(context, 'URL', [('URL', s.testUrl)], (v) {
                    if (v[0].startsWith('http')) s.testUrl = v[0];
                  }, tunnel: false),
              value: s.testUrl),
        ]),
        section(context, tr('အခြား', 'Other'), [
          link(context, Icons.system_update,
              tr('Update စစ်မယ်', 'Check for update'), () async {
            try {
              final found = await store.checkUpdate();
              if (!context.mounted) return;
              if (found == null) {
                toast(
                    context,
                    tr('နောက်ဆုံး version ဖြစ်ပါတယ်',
                        'You have the latest version'));
              } else {
                await showUpdateDialog(context, store, found);
              }
            } catch (_) {
              if (context.mounted) {
                toast(context,
                    tr('Update စစ်လို့ မရပါ', 'Could not check for updates'));
              }
            }
          }, value: store.update == null ? null : 'v${store.update!.version}'),
          toggle(
              context,
              tr('App ဖွင့်တာနဲ့ ချိတ်', 'Connect when the app opens'),
              s.autoConnect,
              (v) => s.autoConnect = v),
          link(context, Icons.bar_chart, tr('စာရင်းအင်း', 'Statistics'),
              () => open(context, StatsPage(store))),
          link(context, Icons.article_outlined, 'Logs',
              () => open(context, LogsPage(store))),
          link(context, Icons.help_outline, 'FAQ',
              () => open(context, const FaqPage())),
          link(context, Icons.restart_alt, tr('Settings ကို reset', 'Reset settings'),
              () async {
            if (await confirm(context,
                tr('Settings ကို မူလအတိုင်း ပြန်ထားမှာလား?', 'Reset all settings?'))) {
              await store.resetSettings();
            }
          }),
          link(context, Icons.delete_forever_outlined,
              tr('Server အားလုံး ဖျက်', 'Delete all servers'), () async {
            if (await confirm(context,
                tr('Server အားလုံး ဖျက်မှာလား?', 'Delete every server?'))) {
              await store.clear();
            }
          }),
        ]),
        const SizedBox(height: 20),
        Text('SN VPN $appVersion',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted)),
      ],
    );
  }
}
