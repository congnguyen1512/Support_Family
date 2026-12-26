import 'package:latlong2/latlong.dart';

/// Một điểm vị trí đã được máy chủ ghi lại.
class TrackingPoint {
  const TrackingPoint({
    required this.position,
    required this.time,
    this.placeLabel,
    this.accuracy,
  });

  final LatLng position;
  final DateTime time;
  final String? placeLabel;
  final double? accuracy;

  String get label =>
      placeLabel ??
      '${position.latitude.toStringAsFixed(5)}, '
          '${position.longitude.toStringAsFixed(5)}';
}

class RouteEvent {
  const RouteEvent({
    required this.timeLabel,
    required this.title,
    this.highlighted = false,
  });

  final String timeLabel;
  final String title;
  final bool highlighted;
}

/// Lộ trình một ngày, tính từ lịch sử vị trí thật.
class DayRoute {
  const DayRoute._({
    required this.points,
    required this.path,
    required this.distanceMeters,
    required this.stopCount,
    required this.movingTime,
    required this.events,
  });

  /// GPS đứng yên vẫn lệch vài mét, nên dịch chuyển nhỏ hơn mức này không tính.
  static const _jitterMeters = 25.0;
  static const _maxAccuracyMeters = 500.0;
  static const _stopRadiusMeters = 100.0;
  static const _minimumStop = Duration(minutes: 10);
  static const _distance = Distance(roundResult: false);

  final List<TrackingPoint> points;
  final List<LatLng> path;
  final double distanceMeters;
  final int stopCount;
  final Duration movingTime;
  final List<RouteEvent> events;

  bool get isEmpty => points.isEmpty;

  Duration get totalTime =>
      isEmpty ? Duration.zero : points.last.time.difference(points.first.time);

  String get distanceLabel => distanceMeters < 1000
      ? '${distanceMeters.round()} m'
      : '${(distanceMeters / 1000).toStringAsFixed(1)} km';

  String get durationLabel => durationText(totalTime);

  String get averageSpeedLabel {
    if (distanceMeters < 100 || movingTime.inMinutes < 1) {
      return '--';
    }
    final kmh = distanceMeters / 1000 / (movingTime.inSeconds / 3600);
    return '${kmh.toStringAsFixed(1)} km/h';
  }

  factory DayRoute.fromPoints(List<TrackingPoint> raw) {
    final points =
        raw.where((p) => (p.accuracy ?? 0) <= _maxAccuracyMeters).toList()
          ..sort((a, b) => a.time.compareTo(b.time));
    if (points.isEmpty) {
      return const DayRoute._(
        points: [],
        path: [],
        distanceMeters: 0,
        stopCount: 0,
        movingTime: Duration.zero,
        events: [],
      );
    }

    final path = [points.first.position];
    var meters = 0.0;
    for (final point in points.skip(1)) {
      final step = _distance(path.last, point.position);
      if (step >= _jitterMeters) {
        meters += step;
        path.add(point.position);
      }
    }

    final stops = <(int, int)>[];
    var index = 0;
    while (index < points.length) {
      var end = index;
      while (end + 1 < points.length &&
          _distance(points[index].position, points[end + 1].position) <=
              _stopRadiusMeters) {
        end++;
      }
      if (points[end].time.difference(points[index].time) >= _minimumStop) {
        stops.add((index, end));
        index = end + 1;
      } else {
        index++;
      }
    }

    var stopped = Duration.zero;
    final entries = <(DateTime, String)>[];
    if (stops.isEmpty || stops.first.$1 > 0) {
      entries.add((points.first.time, 'Bắt đầu tại ${points.first.label}'));
    }
    for (final (start, end) in stops) {
      final stay = points[end].time.difference(points[start].time);
      stopped += stay;
      entries.add((
        points[start].time,
        'Ở ${points[start].label} (${durationText(stay)})',
      ));
    }
    final endsInStop = stops.isNotEmpty && stops.last.$2 == points.length - 1;
    if (!endsInStop && points.length > 1) {
      entries.add((points.last.time, 'Vị trí cuối: ${points.last.label}'));
    }

    return DayRoute._(
      points: points,
      path: path,
      distanceMeters: meters,
      stopCount: stops.length,
      movingTime: points.last.time.difference(points.first.time) - stopped,
      events: [
        for (var i = 0; i < entries.length; i++)
          RouteEvent(
            timeLabel: clockText(entries[i].$1),
            title: entries[i].$2,
            highlighted: i == entries.length - 1,
          ),
      ],
    );
  }

  DateTime timeAt(double progress) => points.first.time.add(
    Duration(
      milliseconds: (totalTime.inMilliseconds * progress.clamp(0.0, 1.0))
          .round(),
    ),
  );

  LatLng positionAt(double progress) {
    final time = timeAt(progress);
    for (var i = 1; i < points.length; i++) {
      if (!points[i].time.isBefore(time)) {
        final begin = points[i - 1];
        final end = points[i];
        final span = end.time.difference(begin.time).inMilliseconds;
        final part = span == 0
            ? 1.0
            : time.difference(begin.time).inMilliseconds / span;
        return LatLng(
          begin.position.latitude +
              (end.position.latitude - begin.position.latitude) * part,
          begin.position.longitude +
              (end.position.longitude - begin.position.longitude) * part,
        );
      }
    }
    return points.last.position;
  }

  static String clockText(DateTime time) {
    final local = time.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  static String durationText(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    if (hours == 0) {
      return '$minutes phút';
    }
    return minutes == 0 ? '$hours giờ' : '$hours giờ $minutes phút';
  }
}
