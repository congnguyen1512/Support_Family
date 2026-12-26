import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/core/network/api_client.dart';
import 'package:family_guard/core/network/api_endpoints.dart';
import 'package:flutter/material.dart';

/// Năm mức cảm xúc; [score] là số lưu trên máy chủ.
enum Mood {
  veryHappy(5, 'Rất vui', Icons.sentiment_very_satisfied, Color(0xFF22C55E)),
  happy(4, 'Vui', Icons.sentiment_satisfied, Color(0xFF84CC16)),
  neutral(3, 'Bình thường', Icons.sentiment_neutral, Color(0xFFEAB308)),
  sad(2, 'Buồn', Icons.sentiment_dissatisfied, Color(0xFFF97316)),
  stressed(
    1,
    'Căng thẳng',
    Icons.sentiment_very_dissatisfied,
    Color(0xFFEF4444),
  );

  const Mood(this.score, this.label, this.icon, this.color);

  final int score;
  final String label;
  final IconData icon;
  final Color color;

  bool get needsAttention => score <= 2;

  static Mood ofScore(int score) =>
      values.firstWhere((mood) => mood.score == score, orElse: () => neutral);
}

class MoodEntry {
  const MoodEntry({
    required this.date,
    required this.mood,
    this.note,
    this.updatedAt,
  });

  factory MoodEntry.fromJson(Map<String, dynamic> json) => MoodEntry(
    date: DateTime.parse(json['mood_date'] as String),
    mood: Mood.ofScore((json['mood'] as num).toInt()),
    note: json['note'] as String?,
    updatedAt: DateTime.tryParse(
      json['updated_at']?.toString() ?? '',
    )?.toLocal(),
  );

  final DateTime date;
  final Mood mood;
  final String? note;
  final DateTime? updatedAt;

  bool get isToday => DateUtils.isSameDay(date, DateTime.now());
}

class MemberMood {
  const MemberMood({
    required this.uid,
    required this.name,
    this.avatarUrl,
    this.latest,
  });

  factory MemberMood.fromJson(Map<String, dynamic> json) {
    final latest = json['latest'];
    final name = json['name']?.toString().trim() ?? '';
    return MemberMood(
      uid: json['uid'] as String,
      name: name.isEmpty ? 'Thành viên' : name,
      avatarUrl: json['avata'] as String?,
      latest: latest is Map
          ? MoodEntry.fromJson(Map<String, dynamic>.from(latest))
          : null,
    );
  }

  final String uid;
  final String name;
  final String? avatarUrl;
  final MoodEntry? latest;
}

class MoodRepository {
  const MoodRepository();

  ApiClient get _api => AppDependencies.instance.apiClient;

  Future<void> saveToday(Mood mood, {String? note}) => _api.put(
    ApiEndpoints.moodToday,
    body: {'mood': mood.score, 'note': note},
  );

  Future<List<MemberMood>> family() async => [
    for (final item in await _api.get(ApiEndpoints.moodFamily) as List)
      MemberMood.fromJson(Map<String, dynamic>.from(item as Map)),
  ];

  /// Bỏ trống [memberUid] để lấy của chính mình.
  Future<List<MoodEntry>> history({String? memberUid, int days = 7}) async => [
    for (final item
        in await _api.get(
              ApiEndpoints.moods,
              queryParameters: {'days': '$days', 'member_uid': ?memberUid},
            )
            as List)
      MoodEntry.fromJson(Map<String, dynamic>.from(item as Map)),
  ];
}
