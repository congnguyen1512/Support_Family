import 'package:family_guard/core/routes/app_routes.dart';
import 'package:family_guard/core/theme/app_colors.dart';
import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:family_guard/core/widgets/app_map_layer.dart';
import 'package:family_guard/features/safe_zone/data/datasources/safe_zone_service.dart';
import 'package:family_guard/features/safe_zone/domain/entities/safe_zone.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Chỉnh sửa vùng an toàn có id được truyền qua tham số của route.
class SafeZoneEditScreen extends StatefulWidget {
  const SafeZoneEditScreen({super.key});

  @override
  State<SafeZoneEditScreen> createState() => _SafeZoneEditScreenState();
}

class _SafeZoneEditScreenState extends State<SafeZoneEditScreen> {
  static const _teal = Color(0xFF00ACB2);
  static const _minRadius = 100.0;
  static const _maxRadius = 5000.0;

  final _nameController = TextEditingController();
  final _mapController = MapController();

  /// Bản gốc của vùng đang sửa; null khi chưa tải được.
  SafeZone? _zone;
  late LatLng _center;
  late double _radius;
  late bool _isActive;
  bool _isSaving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Danh sách vùng có thể tải xong sau khi mở màn hình. Khi đã có vùng thì
    // không nạp lại, để không ghi đè nội dung người dùng đang sửa.
    final service = SafeZoneProvider.of(context);
    if (_zone != null) {
      return;
    }
    final id = ModalRoute.of(context)?.settings.arguments;
    final zone = id is String ? service.getZone(id) : null;
    if (zone == null) {
      return;
    }
    _zone = zone;
    _nameController.text = zone.name;
    _center = LatLng(zone.latitude, zone.longitude);
    _radius = zone.radius;
    _isActive = zone.isActive;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  String _formatRadius(double metres) => metres >= 1000
      ? '${(metres / 1000).toStringAsFixed(1)}km'
      : '${metres.round()}m';

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? const Color(0xFFEF4444) : _teal,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _save() async {
    final zone = _zone;
    if (zone == null || _isSaving) {
      return;
    }
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showMessage('Vui lòng nhập tên vùng', isError: true);
      return;
    }

    setState(() => _isSaving = true);
    final updated = await SafeZoneProvider.read(context).updateZone(
      zone.copyWith(
        name: name,
        latitude: _center.latitude,
        longitude: _center.longitude,
        radius: _radius,
        isActive: _isActive,
      ),
    );
    if (!mounted) {
      return;
    }
    setState(() => _isSaving = false);
    if (updated == null) {
      _showMessage(
        'Chưa lưu được vùng an toàn. Vui lòng thử lại.',
        isError: true,
      );
      return;
    }
    _showMessage('Đã lưu "$name"');
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final deleted = await Navigator.of(
      context,
    ).pushNamed(AppRoutes.safeZoneDeleteConfirm, arguments: _zone!.id);
    if (deleted == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasZone = _zone != null;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBackHeaderBar(
        title: 'Sửa vùng an toàn',
        trailing: hasZone
            ? TextButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Lưu',
                        softWrap: false,
                        style: TextStyle(
                          color: _teal,
                          fontSize: 16,
                          fontFamily: 'BeVietnamPro',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              )
            : null,
      ),
      body: hasZone
          ? Column(
              children: [
                Expanded(child: _buildMap()),
                _buildPanel(),
              ],
            )
          : const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Không tìm thấy vùng an toàn này. Có thể vùng đã bị xóa.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'BeVietnamPro'),
                ),
              ),
            ),
    );
  }

  Widget _buildMap() {
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCameraFit: CameraFit.coordinates(
              coordinates: [
                for (final bearing in const [0.0, 90.0, 180.0, -90.0])
                  const Distance().offset(_center, _radius, bearing),
              ],
              padding: const EdgeInsets.all(40),
            ),
            onTap: (_, point) => setState(() => _center = point),
          ),
          children: [
            const AppMapLayer(),
            CircleLayer(
              circles: [
                CircleMarker(
                  point: _center,
                  radius: _radius,
                  useRadiusInMeter: true,
                  color: const Color(0x4C00ACB2),
                  borderColor: _teal,
                  borderStrokeWidth: 2,
                ),
              ],
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: _center,
                  width: 40,
                  height: 40,
                  alignment: Alignment.topCenter,
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: _teal,
                    size: 40,
                  ),
                ),
              ],
            ),
          ],
        ),
        Positioned(
          left: 16,
          right: 16,
          top: 12,
          child: IgnorePointer(
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Chạm vào bản đồ để đổi tâm vùng',
                  style: TextStyle(
                    color: Color(0xFF374151),
                    fontSize: 12,
                    fontFamily: 'BeVietnamPro',
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 24,
          child: FloatingActionButton.small(
            heroTag: null,
            tooltip: 'Về giữa vùng',
            backgroundColor: Colors.white,
            foregroundColor: _teal,
            onPressed: () =>
                _mapController.move(_center, _mapController.camera.zoom),
            child: const Icon(Icons.center_focus_strong_rounded),
          ),
        ),
      ],
    );
  }

  Widget _buildPanel() {
    const labelStyle = TextStyle(
      color: Color(0xFF374151),
      fontSize: 14,
      fontFamily: 'BeVietnamPro',
    );
    const hintStyle = TextStyle(
      color: Color(0xFF9CA3AF),
      fontSize: 10,
      fontFamily: 'BeVietnamPro',
      fontWeight: FontWeight.w500,
    );

    return Material(
      color: Colors.white,
      elevation: 12,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Tên vùng'),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Bán kính vùng an toàn', style: labelStyle),
                  Text(
                    _formatRadius(_radius),
                    style: const TextStyle(
                      color: _teal,
                      fontSize: 16,
                      fontFamily: 'BeVietnamPro',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _radius.clamp(_minRadius, _maxRadius),
                min: _minRadius,
                max: _maxRadius,
                divisions: 98,
                activeColor: _teal,
                onChanged: (value) => setState(() => _radius = value),
              ),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('100m', style: hintStyle),
                  Text('5km', style: hintStyle),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeTrackColor: _teal,
                secondary: const Icon(Icons.shield_rounded, color: _teal),
                title: const Text('Trạng thái hoạt động', style: labelStyle),
                value: _isActive,
                onChanged: (value) => setState(() => _isActive = value),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _isSaving ? null : _delete,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFEF4444),
                  side: const BorderSide(width: 2, color: Color(0xFFFEE2E2)),
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                label: const Text('Xóa vùng an toàn'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
