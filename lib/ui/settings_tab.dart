import 'package:flutter/material.dart';

import '../store.dart';
import 'theme.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab(this.store, {super.key});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Glass(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ping အမျိုးအစား',
                  style: TextStyle(height: 1.8, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('TCP')),
                  ButtonSegment(value: false, label: Text('Real delay')),
                ],
                selected: {store.tcpPing},
                onSelectionChanged: store.testing
                    ? null
                    : (v) => store.setTcpPing(v.first),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Glass(
          onTap: store.subUrl.isEmpty
              ? null
              : () async {
                  final m = await store.loadSubscription(store.subUrl);
                  if (context.mounted) toast(context, m);
                },
          child: Row(
            children: [
              Icon(Icons.sync_rounded,
                  color: store.subUrl.isEmpty ? muted : cyan),
              const SizedBox(width: 14),
              const Expanded(child: Text('Subscription update လုပ်မယ်')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Glass(
          onTap: () async {
            final yes = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                content: const Text('Server အားလုံး ဖျက်မှာလား?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('မဖျက်ပါ')),
                  TextButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('ဖျက်မယ်')),
                ],
              ),
            );
            if (yes == true) await store.clear();
          },
          child: const Row(
            children: [
              Icon(Icons.delete_forever_outlined, color: rose),
              SizedBox(width: 14),
              Expanded(child: Text('အားလုံး ဖျက်မယ်')),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text('SN VPN 1.1.0',
            textAlign: TextAlign.center, style: TextStyle(color: muted)),
      ],
    );
  }
}
