import 'package:family_guard/core/constants/app_routes.dart';
import 'package:family_guard/features/member_management/domain/repositories/member_management_repository.dart';
import 'package:family_guard/features/member_management/domain/entities/relationship.dart';
import 'package:family_guard/features/member_management/domain/usecases/get_relationships_usecase.dart';
import 'package:family_guard/features/safe_zone/data/datasources/safe_zone_service.dart';
import 'package:family_guard/features/safe_zone/domain/entities/safe_zone.dart';
import 'package:family_guard/features/safe_zone/domain/repositories/safe_zone_repository.dart';
import 'package:family_guard/features/safe_zone/domain/usecases/create_safe_zone_usecase.dart';
import 'package:family_guard/features/safe_zone/domain/usecases/delete_safe_zone_usecase.dart';
import 'package:family_guard/features/safe_zone/domain/usecases/get_safe_zones_usecase.dart';
import 'package:family_guard/features/safe_zone/domain/usecases/update_safe_zone_usecase.dart';
import 'package:family_guard/features/safe_zone/presentation/widgets/safe_zone_delete_confirm_screen.dart';
import 'package:family_guard/features/safe_zone/presentation/widgets/safe_zone_edit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeZones implements SafeZoneRepository {
  final zones = [
    SafeZone(id: '1', name: 'Nhà'),
    SafeZone(id: '2', name: 'Trường học'),
  ];
  final updated = <SafeZone>[];
  final deleted = <String>[];

  @override
  Future<List<SafeZone>> getSafeZones() async => zones;

  @override
  Future<SafeZone> updateSafeZone(SafeZone zone) async {
    updated.add(zone);
    return zone;
  }

  @override
  Future<SafeZone> deleteSafeZone(String id) async {
    deleted.add(id);
    return zones.firstWhere((zone) => zone.id == id);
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
  late _FakeZones repository;

  Future<void> openSecondZone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(480, 1040);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repository = _FakeZones();
    final service = SafeZoneService(
      getSafeZonesUseCase: GetSafeZonesUseCase(repository),
      createSafeZoneUseCase: CreateSafeZoneUseCase(repository),
      updateSafeZoneUseCase: UpdateSafeZoneUseCase(repository),
      deleteSafeZoneUseCase: DeleteSafeZoneUseCase(repository),
      getRelationshipsUseCase: GetRelationshipsUseCase(_FakeMembers()),
    );
    await service.initialize();
    await tester.pumpWidget(
      SafeZoneProvider(
        service: service,
        child: MaterialApp(
          routes: {
            '/edit': (_) => const SafeZoneEditScreen(),
            AppRoutes.safeZoneDeleteConfirm: (_) =>
                const SafeZoneDeleteConfirmScreen(),
          },
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  Navigator.pushNamed(context, '/edit', arguments: '2'),
              child: const Text('mở'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('mở'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  // Bản đồ có hẹn giờ chờ mạng; đợi hết để test kết thúc sạch.
  Future<void> finish(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 20));

  testWidgets('Lưu gửi thay đổi của đúng vùng', (tester) async {
    await openSecondZone(tester);
    await tester.enterText(find.byType(TextField).first, 'Trường mới');
    await tester.tap(find.text('Lưu'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(repository.updated.single.id, '2');
    expect(repository.updated.single.name, 'Trường mới');
    await finish(tester);
  });

  testWidgets('Xóa đúng vùng đang mở', (tester) async {
    await openSecondZone(tester);
    await tester.tap(find.textContaining('Xóa').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Trường học'), findsWidgets);
    expect(repository.deleted, isEmpty);

    await tester.tap(find.text('Xóa vùng').last);
    await tester.pump(const Duration(seconds: 1));
    expect(repository.deleted, ['2']);
    await finish(tester);
  });
}
