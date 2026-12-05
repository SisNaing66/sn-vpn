import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../i18n.dart';
import '../store.dart';
import 'theme.dart';

Future<void> showAddSheet(BuildContext context, AppStore store) async {
  final message = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AddSheet(store),
  );
  if (context.mounted) toast(context, message);
}

class _AddSheet extends StatefulWidget {
  const _AddSheet(this.store);
  final AppStore store;

  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  final input = TextEditingController();
  bool busy = false;

  Future<void> add(String text) async {
    if (text.trim().isEmpty || busy) return;
    setState(() => busy = true);
    final message = await widget.store.add(text);
    if (mounted) Navigator.pop(context, message);
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Widget option(IconData icon, String label, VoidCallback onTap) => Expanded(
        child: Glass(
          onTap: onTap,
          child: Column(
            children: [
              Icon(icon, size: 34, color: context.accent),
              const SizedBox(height: 8),
              Text(label),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        children: [
          Row(
            children: [
              option(Icons.content_paste_rounded, 'Clipboard', () async {
                final data = await Clipboard.getData('text/plain');
                await add(data?.text ?? '');
              }),
              const SizedBox(width: 12),
              option(Icons.qr_code_scanner_rounded, 'QR Code', () async {
                final code = await Navigator.push<String>(context,
                    MaterialPageRoute(builder: (_) => const ScanPage()));
                if (code != null) await add(code);
              }),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: input,
            minLines: 1,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: 'Subscription link / key / WireGuard config',
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: busy ? null : () => add(input.text),
            style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 52)),
            child: Text(busy
                ? tr('ခဏစောင့်ပါ...', 'Please wait...')
                : tr('ထည့်မယ်', 'Add')),
          ),
        ],
      ),
    );
  }
}

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  bool done = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('QR Code')),
      body: MobileScanner(
        onDetect: (capture) {
          final value = capture.barcodes.firstOrNull?.rawValue;
          if (done || value == null) return;
          done = true;
          Navigator.pop(context, value);
        },
      ),
    );
  }
}
