import 'dart:convert';

/// WireGuard support (the plugin's parser has none).
/// Stored form: wireguard://PRIVATEKEY@host:port?publickey=..&address=..#name

bool isWireGuardLink(String s) {
  final l = s.toLowerCase();
  return l.startsWith('wireguard://') || l.startsWith('wg://');
}

bool isWireGuardConf(String s) =>
    s.toLowerCase().contains('[interface]') &&
    s.toLowerCase().contains('[peer]');

/// Converts the text of a .conf file to a wireguard:// link.
String wireGuardConfToLink(String conf) {
  final values = <String, List<String>>{};
  var section = '';
  for (var line in const LineSplitter().convert(conf)) {
    line = line.split('#').first.trim();
    if (line.startsWith('[')) {
      section = line.toLowerCase();
      continue;
    }
    final i = line.indexOf('=');
    if (i < 0) continue;
    final key = '$section${line.substring(0, i).trim().toLowerCase()}';
    values.putIfAbsent(key, () => []).add(line.substring(i + 1).trim());
  }
  String get(String key) => values[key]?.join(',') ?? '';

  final private = get('[interface]privatekey');
  final endpoint = get('[peer]endpoint');
  final query = {
    'publickey': get('[peer]publickey'),
    'presharedkey': get('[peer]presharedkey'),
    'address': get('[interface]address'),
    'mtu': get('[interface]mtu'),
    'reserved': get('[interface]reserved').isNotEmpty
        ? get('[interface]reserved')
        : get('[peer]reserved'),
    'keepalive': get('[peer]persistentkeepalive'),
  }
      .entries
      .where((e) => e.value.isNotEmpty)
      .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
      .join('&');
  final link =
      'wireguard://${Uri.encodeComponent(private)}@$endpoint?$query#WireGuard';
  wireGuardConfig(link); // throws if something required is missing
  return link;
}

String wireGuardName(String link) {
  final i = link.indexOf('#');
  if (i < 0 || i == link.length - 1) return 'WireGuard';
  final raw = link.substring(i + 1);
  try {
    return Uri.decodeComponent(raw);
  } catch (_) {
    return raw;
  }
}

/// Builds the Xray JSON. Throws FormatException on an invalid link.
String wireGuardConfig(String link) {
  var rest = link.substring(link.indexOf('://') + 3).split('#').first;
  final q = rest.indexOf('?');
  final query = q < 0 ? '' : rest.substring(q + 1);
  if (q >= 0) rest = rest.substring(0, q);

  // Keys may contain '/', so split by hand instead of using Uri.parse.
  final at = rest.lastIndexOf('@');
  if (at <= 0) throw const FormatException('private key missing');
  final private = Uri.decodeComponent(rest.substring(0, at));
  var hostPort = rest.substring(at + 1);
  if (hostPort.endsWith('/')) {
    hostPort = hostPort.substring(0, hostPort.length - 1);
  }
  final colon = hostPort.lastIndexOf(':');
  final port = colon < 0 ? null : int.tryParse(hostPort.substring(colon + 1));
  if (colon <= 0 || port == null) {
    throw const FormatException('endpoint missing');
  }

  final p = <String, String>{};
  for (final part in query.split('&')) {
    final i = part.indexOf('=');
    if (i > 0) {
      p[part.substring(0, i).toLowerCase()] =
          Uri.decodeComponent(part.substring(i + 1));
    }
  }
  List<String> list(String? v) => (v ?? '')
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  final public = p['publickey'] ?? '';
  if (public.isEmpty) throw const FormatException('public key missing');
  final address = list(p['address'] ?? p['ip']);
  final reserved = list(p['reserved']).map(int.tryParse).toList();
  final psk = p['presharedkey'] ?? '';

  return jsonEncode({
    'log': {'loglevel': 'error'},
    'inbounds': [
      {
        'tag': 'in_proxy',
        'listen': '127.0.0.1',
        'port': 10807,
        'protocol': 'socks',
        'settings': {'auth': 'noauth', 'udp': true},
      }
    ],
    'outbounds': [
      {
        'tag': 'proxy',
        'protocol': 'wireguard',
        'settings': {
          'secretKey': private,
          'address': address.isEmpty ? ['172.16.0.2/32'] : address,
          'peers': [
            {
              'publicKey': public,
              if (psk.isNotEmpty) 'preSharedKey': psk,
              'endpoint': hostPort,
              'keepAlive': int.tryParse(p['keepalive'] ?? '') ?? 25,
              'allowedIPs': ['0.0.0.0/0', '::/0'],
            }
          ],
          'mtu': int.tryParse(p['mtu'] ?? '') ?? 1280,
          if (reserved.length == 3 && !reserved.contains(null))
            'reserved': reserved,
          'noKernelTun': true,
          // Xray ignores this; the Android plugin needs it to accept the config.
          'servers': [
            {'address': hostPort.substring(0, colon), 'port': port}
          ],
        },
      },
      {'tag': 'direct', 'protocol': 'freedom'},
      {'tag': 'blackhole', 'protocol': 'blackhole'},
    ],
    'dns': {
      'servers': ['1.1.1.1', '8.8.8.8']
    },
    'routing': {'domainStrategy': 'AsIs', 'rules': []},
  });
}
