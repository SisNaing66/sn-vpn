import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

class SubResult {
  SubResult(this.body, this.headers);
  final String body;
  final Map<String, String> headers;
}

/// Plain text or base64 subscription body to plain text.
String decodeBody(String raw) {
  var body = raw.replaceAll('﻿', '').trim();
  if (body.contains('://')) return body;
  try {
    body = utf8.decode(
      base64.decode(base64.normalize(body.replaceAll(RegExp(r'\s'), ''))),
      allowMalformed: true,
    );
  } catch (_) {}
  return body;
}

/// The user or profile name a panel sends with the subscription.
String subName(Map<String, String> headers, String url) {
  final disposition = headers['content-disposition'] ?? '';
  final file = RegExp('filename\\*?=(?:UTF-8\'\')?"?([^";]+)"?',
          caseSensitive: false)
      .firstMatch(disposition)
      ?.group(1);
  for (var value in [file, headers['profile-title']]) {
    if (value == null || value.trim().isEmpty) continue;
    try {
      value = value.startsWith('base64:')
          ? utf8.decode(base64.decode(base64.normalize(value.substring(7))))
          : Uri.decodeComponent(value);
    } catch (_) {}
    return value!.trim();
  }
  return Uri.tryParse(url)?.host ?? 'Subscription';
}

Map<String, int> userInfo(String? header) {
  final info = <String, int>{};
  for (final part in (header ?? '').split(';')) {
    final kv = part.split('=');
    if (kv.length == 2) {
      info[kv[0].trim()] = num.tryParse(kv[1].trim())?.toInt() ?? 0;
    }
  }
  return info;
}

/// Downloads a subscription. The app is excluded from its own VPN, so
/// [proxyPort] lets a blocked address be reached through the tunnel.
Future<SubResult> fetchSubscription(String url, {int? proxyPort}) async {
  Object error = 'no response';
  for (final proxy in [null, if (proxyPort != null) proxyPort]) {
    for (final agent in ['SNVPN/1.0', 'v2rayNG/1.10.0']) {
      final inner = HttpClient();
      if (proxy != null) inner.findProxy = (_) => 'PROXY 127.0.0.1:$proxy';
      final client = IOClient(inner);
      try {
        final res = await client.get(Uri.parse(url), headers: {
          'User-Agent': agent
        }).timeout(const Duration(seconds: 20));
        if (res.statusCode == 200 && decodeBody(res.body).contains('://')) {
          return SubResult(decodeBody(res.body), res.headers);
        }
        error = res.statusCode == 200
            ? 'no servers in response'
            : 'HTTP ${res.statusCode}';
      } on http.ClientException catch (e) {
        error = e.message;
        break;
      } catch (e) {
        error = e;
        break; // network problem: another user agent won't help
      } finally {
        client.close();
      }
    }
  }
  throw error;
}
