import 'package:flutter/material.dart';

import '../store.dart';
import 'connect_button.dart';
import 'theme.dart';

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
    final (flag, name) =
        server == null ? ('', 'Server မရှိသေးပါ') : splitFlag(server.name);
    final color = on
        ? mint
        : busy
            ? amber
            : muted;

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
                  ? '● ချိတ်ဆက်ပြီး'
                  : busy
                      ? '● ချိတ်နေပါတယ်'
                      : '● မချိတ်ရသေးပါ',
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
                          style:
                              const TextStyle(color: muted, fontSize: 12)),
                  ],
                ),
              ),
              if (server?.ping != null && server!.ping! > 0)
                Text('${server.ping} ms',
                    style: TextStyle(color: pingColor(server.ping!))),
              const Icon(Icons.chevron_right_rounded, color: muted),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Glass(
          child: Row(
            children: [
              speed(Icons.south_rounded, mint, 'Download',
                  on ? s.downloadSpeed : 0),
              Container(
                  width: 1,
                  height: 40,
                  color: Colors.white.withValues(alpha: 0.1)),
              const SizedBox(width: 16),
              speed(Icons.north_rounded, violet, 'Upload',
                  on ? s.uploadSpeed : 0),
            ],
          ),
        ),
        if (store.total > 0 || store.expire > 0) ...[
          const SizedBox(height: 12),
          usage(),
        ],
      ],
    );
  }

  Widget speed(IconData icon, Color color, String label, int value) => Expanded(
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(color: muted, fontSize: 12)),
                  FittedBox(
                    child: Text('${size(value)}/s',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget usage() {
    final left = store.expire > 0
        ? DateTime.fromMillisecondsSinceEpoch(store.expire * 1000)
            .difference(DateTime.now())
        : null;
    return Glass(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                    '${size(store.used)} / ${store.total > 0 ? size(store.total) : '∞'}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              if (left != null)
                Text(
                    left.isNegative
                        ? 'သက်တမ်းကုန်ပါပြီ'
                        : '${left.inDays} ရက် ကျန်',
                    style: TextStyle(
                        color: left.inDays < 3 ? rose : muted, height: 1.8)),
            ],
          ),
          if (store.total > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                minHeight: 8,
                value: (store.used / store.total).clamp(0.0, 1.0),
                backgroundColor: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
