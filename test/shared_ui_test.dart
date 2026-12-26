import 'dart:async';

import 'package:family_guard/core/widgets/app_animated_nav_bar.dart';
import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:family_guard/features/member_management/domain/entities/relationship.dart';
import 'package:family_guard/features/member_management/domain/repositories/member_management_repository.dart';
import 'package:family_guard/features/member_management/domain/usecases/get_relationships_usecase.dart';
import 'package:family_guard/features/safe_zone/data/datasources/safe_zone_service.dart';
import 'package:family_guard/features/safe_zone/domain/entities/safe_zone.dart';
import 'package:family_guard/features/safe_zone/domain/repositories/safe_zone_repository.dart';
import 'package:family_guard/features/safe_zone/domain/usecases/create_safe_zone_usecase.dart';
import 'package:family_guard/features/safe_zone/domain/usecases/delete_safe_zone_usecase.dart';
import 'package:family_guard/features/safe_zone/domain/usecases/get_safe_zones_usecase.dart';
import 'package:family_guard/features/safe_zone/domain/usecases/update_safe_zone_usecase.dart';
import 'package:family_guard/features/safe_zone/presentation/widgets/safe_zone_active_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Máy chủ giả: mỗi lần lưu chỉ xong khi bài test cho phép.
class _SlowZones implements SafeZoneRepository {
  final zones = [
    SafeZone(id: '1', name: 'Nhà', recipientIds: const ['na'], isActive: true),
    SafeZone(
      id: '2',
      name: 'Trường học',
      recipientIds: const ['na'],
      isActive: true,
    ),
    SafeZone(id: '3', name: 'Khác', recipientIds: const ['bo'], isActive: true),
  ];
  final saves = <(SafeZone, Completer<SafeZone>)>[];

  @override
  Future<List<SafeZone>> getSafeZones() async => zones;

  @override
  Future<SafeZone> updateSafeZone(SafeZone zone) {
    final completer = Completer<SafeZone>();
    saves.add((zone, completer));
    return completer.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMembers implements MemberManagementRepository {
  @override
  Future<List<Relationship>> getRelationships() async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('số vùng đang bật', () {
    late _SlowZones repository;
    late SafeZoneService service;

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(480, 1040);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      repository = _SlowZones();
      service = SafeZoneService(
        getSafeZonesUseCase: GetSafeZonesUseCase(repository),
        createSafeZoneUseCase: CreateSafeZoneUseCase(repository),
        updateSafeZoneUseCase: UpdateSafeZoneUseCase(repository),
        deleteSafeZoneUseCase: DeleteSafeZoneUseCase(repository),
        getRelationshipsUseCase: GetRelationshipsUseCase(_FakeMembers()),
      );
      await service.initialize();
      await tester.pumpWidget(
        MaterialApp(
          home: SafeZoneProvider(
            service: service,
            child: const SafeZoneMemberScreen(
              member: {'id': 'na', 'name': 'Bé Na', 'avatar': 'B'},
            ),
          ),
        ),
      );
      await tester.pump();
    }

    // Kiểu bản đồ hết giờ tải sau 15 giây; chờ cho xong trước khi kết thúc.
    Future<void> finish(WidgetTester tester) =>
        tester.pump(const Duration(seconds: 20));

    Finder count(int n) => find.text('$n vùng an toàn đang bật');

    testWidgets('đổi ngay, trước khi máy chủ trả lời', (tester) async {
      await open(tester);
      expect(count(2), findsOneWidget);

      unawaited(service.toggleZone('1'));
      await tester.pump();
      expect(repository.saves.single.$2.isCompleted, isFalse);
      expect(count(1), findsOneWidget);

      repository.saves.single.$2.complete(repository.saves.single.$1);
      await tester.pump();
      expect(count(1), findsOneWidget);
      await finish(tester);
    });

    testWidgets('bấm nhanh hai lần không bị nhảy số', (tester) async {
      await open(tester);
      unawaited(service.toggleZone('1'));
      unawaited(service.toggleZone('1'));
      await tester.pump();
      expect(count(2), findsOneWidget);

      repository.saves[0].$2.complete(repository.saves[0].$1);
      await tester.pump();
      expect(count(2), findsOneWidget);
      expect(repository.saves, hasLength(2));
      expect(repository.saves[1].$1.isActive, isTrue);
      repository.saves[1].$2.complete(repository.saves[1].$1);
      await tester.pump();
      expect(count(2), findsOneWidget);
      await finish(tester);
    });

    testWidgets('lưu lỗi thì trả lại số cũ', (tester) async {
      await open(tester);
      unawaited(service.toggleZone('1'));
      await tester.pump();
      expect(count(1), findsOneWidget);

      repository.saves.single.$2.completeError(Exception('mất mạng'));
      await tester.pump();
      await tester.pump();
      expect(count(2), findsOneWidget);
      await finish(tester);
    });
  });

  group('header', () {
    testWidgets('tiêu đề ở giữa và cùng cỡ chữ, có hay không có nút phải', (
      tester,
    ) async {
      for (final trailing in [
        null,
        AppHeaderAction(icon: Icons.add, tooltip: 'Thêm', onTap: () {}),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: AppBackHeaderBar(title: 'Tiêu đề', trailing: trailing),
            ),
          ),
        );
        final title = find.text('Tiêu đề');
        expect(tester.getCenter(title).dx, closeTo(400, 1));
        expect(tester.widget<Text>(title).style!.fontSize, 18);
      }
    });

    testWidgets('tiêu đề quá dài không tràn', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBackHeaderBar(
              title: 'Lịch hoạt động vùng an toàn của cả gia đình',
              trailing: TextButton(
                onPressed: () {},
                child: const Text('Xác nhận (12)'),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('vòng tròn của thanh dưới trượt qua lại giữa các ô', (
    tester,
  ) async {
    late BuildContext pageContext;
    Widget page(int index) => Builder(
      builder: (context) {
        pageContext = context;
        return Scaffold(
          bottomNavigationBar: AppAnimatedNavBar(
            currentIndex: index,
            style: const AppNavBarStyle(
              margin: EdgeInsets.zero,
              padding: EdgeInsets.zero,
              radius: 24,
              itemSize: 48,
              iconSize: 21,
            ),
            items: [
              for (var i = 0; i < 4; i++)
                AppNavBarItem(
                  icon: Icons.circle_outlined,
                  activeIcon: Icons.circle,
                  label: 'Tab $i',
                  onTap: () {},
                ),
            ],
          ),
        );
      },
    );

    double circleX() => tester
        .getCenter(
          find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).color ==
                    const Color(0xFF0FAEB3),
          ),
        )
        .dx;

    await tester.pumpWidget(MaterialApp(home: page(0)));
    expect(circleX(), closeTo(100, 1));

    unawaited(
      Navigator.of(pageContext).push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 380),
          pageBuilder: (_, _, _) => page(3),
        ),
      ),
    );
    await tester.pump();
    var last = 99.0;
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      expect(circleX(), greaterThanOrEqualTo(last));
      last = circleX();
    }
    expect(last, greaterThan(400));
    await tester.pumpAndSettle();
    expect(circleX(), closeTo(700, 1));

    Navigator.of(pageContext).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(circleX(), inExclusiveRange(100, 700));
    await tester.pumpAndSettle();
    expect(circleX(), closeTo(100, 1));
  });
}
