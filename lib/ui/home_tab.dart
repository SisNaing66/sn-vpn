import 'package:flutter/material.dart';

import '../i18n.dart';
import '../store.dart';
import 'connect_button.dart';
import 'theme.dart';
import 'usage_card.dart';

class HomeTab extends StatelessWidget {
  const HomeTab(this.store, {super.key, required this.openServers});
  final AppStore store;
  final VoidCallback openServers;

  @override
  Widget build(BuildContext context) {
    final s = store.status.value;
    final on = store.connected && !store.connecting;
    final busy = !on && (store.connecting || store.active);
    final server = store.current;
    final sub = store.currentSub;
    final (flag, name) = server == null
        ? ('', tr('Server မရှိသေးပါ', 'No server yet'))
        : splitFlag(server.name);
    final color = on
        ? context.good
        : busy
            ? context.warn
            : context.muted;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text(
              on
                  ? '● ${tr('ချိတ်ဆက်ပြီး', 'Connected')}'
                  : busy
                      ? '● ${tr('ချိတ်နေပါတယ်', 'Connecting')}'
                      : '● ${tr('မချိတ်ရသေးပါ', 'Not connected')}',
              style: TextStyle(color: color, height: 1.8),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: ConnectButton(
            on: on,
            busy: busy,
            onTap: () async {
              final error = await store.toggle();
              if (context.mounted) toast(context, error);
            },
          ),
        ),
        const SizedBox(height: 8),
        Text(
          on ? s.duration : '00:00:00',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w300,
            letterSpacing: 3,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 18),
        Glass(
          highlight: server != null,
          onTap: openServers,
          child: Row(
            children: [
              FlagBadge(flag),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w600)),
                    if (server != null)
                      Text(server.protocol,
                          style: TextStyle(
                              color: context.muted, fontSize: 12)),
                  ],
                ),
              ),
              if (server?.ping != null && server!.ping! > 0)
                Text('${server.ping} ms',
                    style:
                        TextStyle(color: context.pingColor(server.ping!))),
              Icon(Icons.chevron_right_rounded, color: context.muted),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Glass(
          child: Row(
            children: [
              traffic(context, Icons.south_rounded, context.good, 'Download',
                  on ? s.download : 0, on ? s.downloadSpeed : 0),
              Container(width: 1, height: 40, color: context.soft),
              const SizedBox(width: 16),
              traffic(context, Icons.north_rounded, violet, 'Upload',
                  on ? s.upload : 0, on ? s.uploadSpeed : 0),
            ],
          ),
        ),
        if (sub != null) ...[
          const SizedBox(height: 12),
          UsageCard(store, sub),
        ],
      ],
    );
  }

  /// Data used since connecting, with the current speed under it.
  Widget traffic(BuildContext context, IconData icon, Color color,
          String label, int total, int speed) =>
      Expanded(
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(color: context.muted, fontSize: 12)),
                  FittedBox(
                    child: Text(size(total),
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                  Text('${size(speed)}/s',
                      style: TextStyle(color: context.muted, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      );
}
