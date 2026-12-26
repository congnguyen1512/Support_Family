import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart' as vt;

/// Kiểu bản đồ người dùng chọn được từ nút lớp bản đồ.
enum AppMapStyle {
  detailed('Chi tiết', 'Đầy đủ tòa nhà, công viên, địa điểm', 'liberty'),
  street('Đường phố', 'Đường nổi bật, dễ nhìn khi đi lại', 'bright'),
  light('Tối giản', 'Nền sáng, làm nổi vị trí thành viên', 'positron');

  const AppMapStyle(this.label, this.description, this._name);

  final String label;
  final String description;
  final String _name;

  String get _url => 'https://tiles.openfreemap.org/styles/$_name';
}

/// Mở bảng chọn kiểu bản đồ, áp dụng cho mọi bản đồ trong app.
Future<void> showMapStylePicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final style in AppMapStyle.values)
            ListTile(
              title: Text(style.label),
              subtitle: Text(style.description),
              trailing: AppMapLayer.styleNotifier.value == style
                  ? const Icon(Icons.check_rounded, color: Color(0xFF00ACB2))
                  : null,
              onTap: () {
                AppMapLayer.styleNotifier.value = style;
                Navigator.pop(sheetContext);
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Lớp nền bản đồ dùng chung cho mọi `FlutterMap` trong app.
///
/// Dùng bản đồ vector của OpenFreeMap (miễn phí, không cần API key). Khi không
/// tải được style thì tạm dùng ảnh OpenStreetMap để bản đồ không bị trống.
/// Muốn đổi kiểu hoặc nhà cung cấp chỉ cần sửa [AppMapStyle].
class AppMapLayer extends StatefulWidget {
  const AppMapLayer({super.key});

  static final styleNotifier = ValueNotifier(AppMapStyle.detailed);

  static const _fallbackTileUrl =
      'https://tile.openstreetmap.de/{z}/{x}/{y}.png';
  static const _packageName = 'com.example.family_guard';

  static final Map<AppMapStyle, vt.Style> _styles = {};
  static final Map<AppMapStyle, Future<vt.Style>> _pending = {};

  /// Style được giữ suốt vòng đời app và dùng chung giữa các màn hình,
  /// nên không gọi `dispose` ở từng màn hình.
  static Future<vt.Style> _loadStyle(AppMapStyle style) {
    return _pending[style] ??= _readStyle(style);
  }

  static Future<vt.Style> _readStyle(AppMapStyle style) async {
    try {
      return _styles[style] = await vt.StyleReader(
        uri: style._url,
        language: 'vi',
        headers: const {'User-Agent': _packageName},
      ).read().timeout(const Duration(seconds: 15));
    } catch (_) {
      _pending.remove(style)?.ignore(); // Cho phép thử lại ở lần mở bản đồ sau.
      rethrow;
    }
  }

  @override
  State<AppMapLayer> createState() => _AppMapLayerState();
}

class _AppMapLayerState extends State<AppMapLayer> {
  vt.Style? _style;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    AppMapLayer.styleNotifier.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AppMapLayer.styleNotifier.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final selected = AppMapLayer.styleNotifier.value;
    final cached = AppMapLayer._styles[selected];
    if (cached != null) {
      setState(() => _style = cached);
      return;
    }
    try {
      // Kiểu cũ vẫn hiện cho tới khi kiểu mới tải xong.
      final style = await AppMapLayer._loadStyle(selected);
      if (mounted && AppMapLayer.styleNotifier.value == selected) {
        setState(() => _style = style);
      }
    } catch (error) {
      debugPrint('Không tải được kiểu bản đồ: $error');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = _style;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (style != null)
          vt.VectorTileLayer(
            key: ObjectKey(style),
            theme: style.theme,
            tileProviders: style.providers,
            rasterSources: style.rasterSources,
            sprites: style.sprites,
            glyphs: style.glyphs,
          )
        else if (_failed)
          TileLayer(
            urlTemplate: AppMapLayer._fallbackTileUrl,
            userAgentPackageName: AppMapLayer._packageName,
            maxNativeZoom: 19,
          ),
        _Attribution(vector: style != null),
      ],
    );
  }
}

/// Ghi nguồn dữ liệu, bắt buộc theo giấy phép của OpenStreetMap/OpenFreeMap.
class _Attribution extends StatelessWidget {
  const _Attribution({required this.vector});

  final bool vector;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomRight,
        child: ColoredBox(
          color: const Color(0xB3FFFFFF),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            child: Text(
              vector
                  ? 'OpenFreeMap © OpenMapTiles © OpenStreetMap'
                  : '© OpenStreetMap',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 8, color: Color(0xFF475569)),
            ),
          ),
        ),
      ),
    );
  }
}
