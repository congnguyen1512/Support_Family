import 'package:family_guard/core/widgets/app_map_layer.dart';
import 'package:family_guard/features/tracking/data/member_tracking_loader.dart';
import 'package:family_guard/features/tracking/domain/day_route.dart';
import 'package:family_guard/features/tracking/presentation/screens/member_tracking/member_tracking_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';

/// Bản đồ nhỏ trong màn chi tiết: lộ trình hôm nay và vị trí mới nhất.
class MemberRouteMap extends StatefulWidget {
  const MemberRouteMap({
    super.key,
    required this.args,
    required this.onLocateTap,
  });

  final MemberTrackingArgs args;
  final VoidCallback onLocateTap;

  @override
  State<MemberRouteMap> createState() => _MemberRouteMapState();
}

class _MemberRouteMapState extends State<MemberRouteMap> {
  DayRoute? _route;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MemberRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.args.position != widget.args.position) {
      _load();
    }
  }

  Future<void> _load() async {
    if (widget.args.invitationPending) {
      return;
    }
    try {
      final route = await MemberTrackingLoader.loadDay(
        widget.args.memberId,
        DateTime.now(),
      );
      if (mounted) {
        setState(() => _route = route);
      }
    } catch (_) {
      // Vẫn hiện vị trí mới nhất khi không tải được lịch sử.
    }
  }

  @override
  Widget build(BuildContext context) {
    final position = widget.args.position;
    if (position == null) {
      return const RouteEmptyMessage(
        message: 'Thành viên này chưa chia sẻ vị trí nào.',
      );
    }

    final path = _route?.path ?? const <LatLng>[];
    return Stack(
      children: [
        Positioned.fill(
          child: FlutterMap(
            key: ValueKey(position),
            options: MapOptions(
              initialCenter: position,
              initialZoom: 15,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.pinchZoom,
              ),
            ),
            children: [
              const AppMapLayer(),
              if (path.length > 1)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: path,
                      color: const Color(0xFF26C6C9),
                      strokeWidth: 5,
                      borderColor: Colors.white,
                      borderStrokeWidth: 1.5,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: position,
                    width: 28,
                    height: 28,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF14B8C0),
                          width: 5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Positioned(
          left: 16,
          top: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              widget.args.lastActive,
              style: GoogleFonts.beVietnamPro(
                color: const Color(0xFF006A6A),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 24,
          child: Material(
            color: const Color(0xFF007F84),
            shape: const CircleBorder(),
            elevation: 3,
            child: InkWell(
              onTap: widget.onLocateTap,
              customBorder: const CircleBorder(),
              child: const SizedBox(
                width: 56,
                height: 56,
                child: Icon(
                  Icons.my_location_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class RouteEmptyMessage extends StatelessWidget {
  const RouteEmptyMessage({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF2F5F7),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_off_outlined,
                size: 36,
                color: Color(0xFF94A3B8),
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.beVietnamPro(
                  color: const Color(0xFF64748B),
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
