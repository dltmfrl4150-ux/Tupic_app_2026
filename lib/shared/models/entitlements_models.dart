/// Server-authoritative plan snapshot from GET /api/me/entitlements.
class EntitlementsSnapshot {
  const EntitlementsSnapshot({
    required this.uid,
    required this.plan,
    required this.monthKey,
    required this.usageTimezone,
    required this.playlistImportsPerMonth,
    required this.maxVideosPerImport,
    required this.playlistImportsUsed,
    required this.playlistImportsRemaining,
    this.planMutableByClient = false,
  });

  final String uid;
  final String plan;
  final String monthKey;
  final String usageTimezone;
  final int playlistImportsPerMonth;
  final int maxVideosPerImport;
  final int playlistImportsUsed;
  final int playlistImportsRemaining;
  final bool planMutableByClient;

  factory EntitlementsSnapshot.fromJson(Map<String, dynamic> json) {
    int asInt(dynamic v) => v is int
        ? v
        : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
    final limits = json['limits'];
    final usage = json['usage'];
    final limitsMap = limits is Map
        ? Map<String, dynamic>.from(limits)
        : const <String, dynamic>{};
    final usageMap = usage is Map
        ? Map<String, dynamic>.from(usage)
        : const <String, dynamic>{};
    return EntitlementsSnapshot(
      uid: json['uid'] is String ? json['uid'] as String : '',
      plan: json['plan'] is String ? json['plan'] as String : 'FREE',
      monthKey: json['monthKey'] is String ? json['monthKey'] as String : '',
      usageTimezone: json['usageTimezone'] is String
          ? json['usageTimezone'] as String
          : 'Asia/Seoul',
      playlistImportsPerMonth: asInt(limitsMap['playlistImportsPerMonth']),
      maxVideosPerImport: asInt(limitsMap['maxVideosPerImport']),
      playlistImportsUsed: asInt(usageMap['playlistImportsUsed']),
      playlistImportsRemaining: asInt(usageMap['playlistImportsRemaining']),
      planMutableByClient: json['planMutableByClient'] == true,
    );
  }
}
