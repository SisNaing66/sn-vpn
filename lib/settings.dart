class Settings {
  String lang = 'my';
  String theme = 'system'; // system, light, dark
  bool tcpPing = true;
  bool autoPing = true;
  String testUrl = 'https://google.com/generate_204';
  bool autoUpdateSubs = true;
  bool autoConnect = false;
  bool blockQuic = true;
  /// 'off', or an experimental way of sending DNS through the VPN.
  String dnsTest = 'off';
  bool fragment = false;
  String fragLength = '100-200';
  String fragInterval = '10-20';
  bool mux = false;
  int muxConcurrency = 8;
  String ipType = 'auto'; // auto, ipv4, ipv6
  String dns = '';
  int socksPort = 10807;
  bool allowLan = false;
  bool bypassLan = true;
  String directList = '';
  String blockList = '';
  List<String> bypassApps = [];

  Map<String, dynamic> toJson() => {
        'lang': lang,
        'theme': theme,
        'tcpPing': tcpPing,
        'autoPing': autoPing,
        'testUrl': testUrl,
        'autoUpdateSubs': autoUpdateSubs,
        'autoConnect': autoConnect,
        'blockQuic': blockQuic,
        'dnsTest': dnsTest,
        'fragment': fragment,
        'fragLength': fragLength,
        'fragInterval': fragInterval,
        'mux': mux,
        'muxConcurrency': muxConcurrency,
        'ipType': ipType,
        'dns': dns,
        'socksPort': socksPort,
        'allowLan': allowLan,
        'bypassLan': bypassLan,
        'directList': directList,
        'blockList': blockList,
        'bypassApps': bypassApps,
      };

  static Settings fromJson(Map<String, dynamic> j) {
    final s = Settings();
    T read<T>(String key, T fallback) => j[key] is T ? j[key] as T : fallback;
    s.lang = read('lang', s.lang);
    s.theme = read('theme', s.theme);
    s.tcpPing = read('tcpPing', s.tcpPing);
    s.autoPing = read('autoPing', s.autoPing);
    s.testUrl = read('testUrl', s.testUrl);
    s.autoUpdateSubs = read('autoUpdateSubs', s.autoUpdateSubs);
    s.autoConnect = read('autoConnect', s.autoConnect);
    s.blockQuic = read('blockQuic', s.blockQuic);
    s.dnsTest = read('dnsTest', s.dnsTest);
    s.fragment = read('fragment', s.fragment);
    s.fragLength = read('fragLength', s.fragLength);
    s.fragInterval = read('fragInterval', s.fragInterval);
    s.mux = read('mux', s.mux);
    s.muxConcurrency = read('muxConcurrency', s.muxConcurrency);
    s.ipType = read('ipType', s.ipType);
    s.dns = read('dns', s.dns);
    s.socksPort = read('socksPort', s.socksPort);
    s.allowLan = read('allowLan', s.allowLan);
    s.bypassLan = read('bypassLan', s.bypassLan);
    s.directList = read('directList', s.directList);
    s.blockList = read('blockList', s.blockList);
    s.bypassApps =
        (j['bypassApps'] as List?)?.cast<String>().toList() ?? <String>[];
    return s;
  }
}
