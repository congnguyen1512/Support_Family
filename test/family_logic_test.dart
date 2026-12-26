import 'package:family_guard/core/services/kid_reminder_notification_scheduler.dart';
import 'package:family_guard/features/camera/data/saved_camera.dart';
import 'package:family_guard/features/location_tracking/domain/entities/user_location.dart';
import 'package:family_guard/features/safe_zone/domain/entities/safe_zone.dart';
import 'package:family_guard/features/tracking/domain/day_route.dart';
import 'package:family_guard/features/tracking/presentation/screens/member_tracking/member_tracking_models.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('Chuông nhắc', () {
    // 2026-12-26 là thứ Bảy.
    final now = DateTime(2026, 12, 26, 9);

    test('hằng ngày: giờ đã qua thì sang ngày mai', () {
      final alarm = ReminderNotificationScheduler.alarmsFor(
        const ReminderNotificationItem(id: 1, title: 'A', reminderTime: '08:00'),
        now,
      ).single;
      expect(alarm.at, DateTime(2026, 12, 27, 8));
      expect(alarm.repeat, DateTimeComponents.time);
    });

    test('hằng tuần: mỗi thứ một chuông riêng', () {
      final alarms = ReminderNotificationScheduler.alarmsFor(
        const ReminderNotificationItem(
          id: 1,
          title: 'A',
          reminderTime: '10:00',
          scheduleType: 'weekly',
          weekdays: [1, 6],
        ),
        now,
      );
      expect(alarms.map((a) => a.at), [
        DateTime(2026, 12, 28, 10),
        DateTime(2026, 12, 26, 10),
      ]);
      expect(alarms.map((a) => a.notificationId).toSet(), hasLength(2));
    });

    test('một lần: đã qua thì không đặt', () {
      ReminderNotificationItem once(String date) => ReminderNotificationItem(
        id: 1,
        title: 'A',
        reminderTime: '08:00',
        scheduleType: 'once',
        scheduleDate: date,
      );
      expect(
        ReminderNotificationScheduler.alarmsFor(once('2026-12-26'), now),
        isEmpty,
      );
      expect(
        ReminderNotificationScheduler.alarmsFor(once('2026-12-30'), now)
            .single
            .repeat,
        isNull,
      );
    });

    test('hai nguồn trùng id không ghi đè nhau', () {
      int idOf(ReminderSource source) =>
          ReminderNotificationScheduler.alarmsFor(
            ReminderNotificationItem(
              id: 5,
              title: 'A',
              reminderTime: '10:00',
              source: source,
            ),
            now,
          ).single.notificationId;
      expect(idOf(ReminderSource.family), isNot(idOf(ReminderSource.kid)));
    });
  });

  group('Lộ trình', () {
    final start = DateTime(2026, 12, 26, 8);
    TrackingPoint at(double lat, int minute) => TrackingPoint(
      position: LatLng(lat, 106.7),
      time: start.add(Duration(minutes: minute)),
    );

    test('không có điểm nào thì trống', () {
      expect(DayRoute.fromPoints(const []).isEmpty, isTrue);
    });

    test('GPS rung khi đứng yên không tính quãng đường', () {
      final route = DayRoute.fromPoints([
        at(10.7700, 0),
        at(10.7701, 10),
        at(10.7700, 20),
      ]);
      expect(route.distanceMeters, 0);
      expect(route.stopCount, 1);
    });

    test('tính quãng đường và vị trí giữa đường', () {
      final route = DayRoute.fromPoints([at(10.78, 10), at(10.77, 0)]);
      expect(route.distanceMeters, closeTo(1106, 10));
      expect(route.positionAt(0.5).latitude, closeTo(10.775, 0.0001));
    });
  });

  group('Vùng an toàn của thành viên', () {
    SafeZone zone({bool active = true}) => SafeZone(
      id: '1',
      name: 'Nhà',
      latitude: 10.77,
      longitude: 106.7,
      radius: 200,
      isActive: active,
      recipientIds: const ['na'],
    );
    MemberZoneState stateAt(double? lat, List<SafeZone> zones) =>
        MemberZoneStatus.resolve(
          memberId: 'na',
          location: lat == null
              ? null
              : UserLocation(uid: 'na', latitude: lat, longitude: 106.7),
          zones: zones,
        ).state;

    test('trạng thái theo vị trí thật', () {
      expect(stateAt(10.77, [zone()]), MemberZoneState.inside);
      expect(stateAt(10.80, [zone()]), MemberZoneState.outside);
      expect(stateAt(10.77, [zone(active: false)]), MemberZoneState.noZone);
      expect(stateAt(null, [zone()]), MemberZoneState.noLocation);
    });
  });

  test('camera: kiểm tra địa chỉ và không hiện mật khẩu', () {
    expect(SavedCamera.isValidUrl('rtsp://10.0.0.5:554/live'), isTrue);
    expect(SavedCamera.isValidUrl('http://10.0.0.5'), isFalse);
    expect(
      const SavedCamera(name: 'A', url: 'rtsp://user:pw@10.0.0.5:554/live')
          .displayAddress,
      '10.0.0.5:554',
    );
  });
}
