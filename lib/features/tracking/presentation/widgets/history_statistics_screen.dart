import 'package:flutter/material.dart';
import 'package:family_guard/core/utils/responsive/responsive.dart';
import 'package:family_guard/core/theme/theme.dart';
import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/features/tracking/data/datasources/health_tracking_remote_data_source.dart';
import 'package:family_guard/features/tracking/data/models/health_activity_log_model.dart';

class HistoryStatisticsScreen extends StatefulWidget {
  const HistoryStatisticsScreen({super.key});

  @override
  State<HistoryStatisticsScreen> createState() => _HistoryStatisticsScreenState();
}

class _HistoryStatisticsScreenState extends State<HistoryStatisticsScreen> {
  static final _dataSource = HealthTrackingRemoteDataSourceImpl();

  /// Người thân đã liên kết và chính mình.
  List<({String? uid, String name})> _members = const [
    (uid: null, name: 'Tôi'),
  ];
  List<HealthActivityLogModel> _logs = const [];
  bool _loading = true;
  String? _error;
  int _request = 0;

  static const _months = [
    'Tháng 1', 'Tháng 2', 'Tháng 3', 'Tháng 4',
    'Tháng 5', 'Tháng 6', 'Tháng 7', 'Tháng 8',
    'Tháng 9', 'Tháng 10', 'Tháng 11', 'Tháng 12',
  ];

  late ({String? uid, String name}) selectedMember;
  late int _selectedMonthIndex;
  late int _selectedYear;

  String get selectedMonth => '${_months[_selectedMonthIndex]}, $_selectedYear';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonthIndex = now.month - 1;
    _selectedYear = now.year;
    selectedMember = _members.first;
    _loadRealMembers();
  }

  Future<void> _loadRealMembers() async {
    try {
      final relationships = await AppDependencies.instance
          .getRelationshipsUseCase();
      final members = <({String? uid, String name})>[
        for (final item in relationships)
          if (item.processing == 'xacnhan' &&
              (item.relationUser?.name.trim() ?? '').isNotEmpty)
            (uid: item.relationId, name: item.relationUser!.name.trim()),
        (uid: null, name: 'Tôi'),
      ];
      if (mounted) {
        setState(() {
          _members = members;
          selectedMember = members.first;
        });
      }
    } catch (error) {
      debugPrint('Không tải được danh sách thành viên: $error');
    }
    await _loadMonth();
  }

  Future<void> _loadMonth() async {
    if (!mounted) {
      return;
    }
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    List<HealthActivityLogModel> logs = const [];
    String? failure;
    try {
      logs = await _dataSource.getMonth(
        memberUid: selectedMember.uid,
        year: _selectedYear,
        month: _selectedMonthIndex + 1,
      );
    } catch (error) {
      debugPrint('Không tải được thống kê: $error');
      failure = 'Không tải được thống kê.';
    }
    // Bỏ kết quả cũ nếu đã chọn tháng hoặc người khác.
    if (mounted && request == _request) {
      setState(() {
        _logs = logs;
        _error = failure;
        _loading = false;
      });
    }
  }

  int _count(String status) =>
      _logs.where((log) => log.status == status).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment(0.50, -0.00),
            end: Alignment(0.50, 1.00),
            colors: [AppColors.kPrimaryLight, AppColors.background],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _buildFilters(),
                      _buildStatisticsGrid(),
                      _buildCalendar(),
                      _buildRecentActivity(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return const AppBackHeaderBar(title: 'Lịch sử & Thống kê');
  }

  Widget _buildFilters() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: _showMemberPicker,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: ShapeDecoration(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(
                      width: 1,
                      color: Color(0x3300ACB2),
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  shadows: const [
                    BoxShadow(
                      color: Color(0x0C000000),
                      blurRadius: 2,
                      offset: Offset(0, 1),
                      spreadRadius: 0,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                      child: Text(
                        selectedMember.name.characters.first.toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        selectedMember.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFF0C1D1A),
                          fontSize: ResponsiveHelper.sp(context, 14),
                          fontFamily: 'BeVietnamPro',
                          fontWeight: FontWeight.w500,
                          height: 1.43,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _showMonthPicker,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: ShapeDecoration(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  side: const BorderSide(
                    width: 1,
                    color: Color(0x3300ACB2),
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                shadows: const [
                  BoxShadow(
                    color: Color(0x0C000000),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                    spreadRadius: 0,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today,
                    color: AppColors.primary,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    selectedMonth,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF0C1D1A),
                      fontSize: ResponsiveHelper.sp(context, 14),
                      fontFamily: 'BeVietnamPro',
                      fontWeight: FontWeight.w500,
                      height: 1.43,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showMemberPicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            const Text(
              'Chọn thành viên',
              style: TextStyle(
                fontFamily: 'BeVietnamPro',
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: Color(0xFF0C1D1A),
              ),
            ),
            const SizedBox(height: 8),
            ..._members.map((m) => ListTile(
              leading: CircleAvatar(
                backgroundColor: m == selectedMember
                    ? AppColors.primary
                    : const Color(0xFFE5E7EB),
                child: Text(
                  m.name.characters.first.toUpperCase(),
                  style: TextStyle(
                    color: m == selectedMember ? Colors.white : const Color(0xFF6B7280),
                    fontFamily: 'BeVietnamPro',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              title: Text(
                m.name,
                style: TextStyle(
                  fontFamily: 'BeVietnamPro',
                  fontWeight: m == selectedMember ? FontWeight.w700 : FontWeight.w400,
                  color: const Color(0xFF0C1D1A),
                ),
              ),
              trailing: m == selectedMember
                  ? const Icon(Icons.check_circle, color: AppColors.primary)
                  : null,
              onTap: () {
                setState(() => selectedMember = m);
                Navigator.pop(context);
                _loadMonth();
              },
            )),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _showMonthPicker() {
    int tempMonth = _selectedMonthIndex;
    int tempYear = _selectedYear;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: () => setSheetState(() => tempYear--),
                      child: const Icon(Icons.chevron_left, color: AppColors.primary),
                    ),
                    Text(
                      '$tempYear',
                      style: const TextStyle(
                        fontFamily: 'BeVietnamPro',
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: Color(0xFF0C1D1A),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setSheetState(() => tempYear++),
                      child: const Icon(Icons.chevron_right, color: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.2,
                  ),
                  itemCount: 12,
                  itemBuilder: (_, i) {
                    final isSel = i == tempMonth;
                    return GestureDetector(
                      onTap: () => setSheetState(() => tempMonth = i),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSel ? AppColors.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSel ? AppColors.primary : const Color(0xFFE5E7EB),
                          ),
                        ),
                        child: Text(
                          'Th ${i + 1}',
                          style: TextStyle(
                            fontFamily: 'BeVietnamPro',
                            fontWeight: isSel ? FontWeight.w700 : FontWeight.w400,
                            fontSize: 13,
                            color: isSel ? Colors.white : const Color(0xFF0C1D1A),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _selectedMonthIndex = tempMonth;
                        _selectedYear = tempYear;
                      });
                      Navigator.pop(ctx);
                      _loadMonth();
                    },
                    child: const Text('Xác nhận'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatisticsGrid() {
    final onTime = _count('completed');
    final late = _count('late');
    final missed = _count('missed');
    final total = onTime + late + missed;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: ResponsiveHelper.horizontalPadding(context)),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'Hoàn thành',
                  '${onTime + late}',
                  Icons.check_circle,
                  const Color(0xFFDCFCE7),
                  const Color(0xFF22C55E),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  'Bỏ lỡ',
                  '$missed',
                  Icons.cancel,
                  const Color(0xFFFEE2E2),
                  const Color(0xFFEF4444),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'Đúng giờ',
                  total == 0 ? '--' : '${(onTime * 100 / total).round()}%',
                  Icons.access_time,
                  const Color(0xFFDBEAFE),
                  const Color(0xFF3B82F6),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  'Làm trễ',
                  '$late',
                  Icons.schedule,
                  const Color(0xFFFEF9C3),
                  const Color(0xFFEAB308),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color bgColor, Color iconColor) {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          side: const BorderSide(
            width: 1,
            color: Color(0x1900ACB2),
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        shadows: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 2,
            offset: Offset(0, 1),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: ResponsiveHelper.sp(context, 12),
                  fontFamily: 'BeVietnamPro',
                  fontWeight: FontWeight.w500,
                  height: 1.33,
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: ShapeDecoration(
                  color: bgColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9999),
                  ),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: const Color(0xFF0C1D1A),
              fontSize: ResponsiveHelper.sp(context, 24),
              fontFamily: 'BeVietnamPro',
              fontWeight: FontWeight.w700,
              height: 1.33,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar() {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.all(16),
      padding: EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          side: const BorderSide(
            width: 1,
            color: Color(0x1900ACB2),
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        shadows: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 2,
            offset: Offset(0, 1),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                selectedMonth,
                style: TextStyle(
                  color: Color(0xFF0C1D1A),
                  fontSize: ResponsiveHelper.sp(context, 14),
                  fontFamily: 'BeVietnamPro',
                  fontWeight: FontWeight.w700,
                  height: 1.43,
                ),
              ),
              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        if (_selectedMonthIndex == 0) {
                          _selectedMonthIndex = 11;
                          _selectedYear--;
                        } else {
                          _selectedMonthIndex--;
                        }
                      });
                      _loadMonth();
                    },
                    child: Icon(
                      Icons.chevron_left,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        if (_selectedMonthIndex == 11) {
                          _selectedMonthIndex = 0;
                          _selectedYear++;
                        } else {
                          _selectedMonthIndex++;
                        }
                      });
                      _loadMonth();
                    },
                    child: Icon(
                      Icons.chevron_right,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildWeekdayHeaders(),
          const SizedBox(height: 8),
          _buildCalendarDays(),
        ],
      ),
    );
  }

  Widget _buildWeekdayHeaders() {
    const weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: weekdays.map((day) => Expanded(
        child: Text(
          day,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFF9CA3AF),
            fontSize: ResponsiveHelper.sp(context, 10),
            fontFamily: 'BeVietnamPro',
            fontWeight: FontWeight.w700,
            height: 1.50,
          ),
        ),
      )).toList(),
    );
  }

  static Color _statusColor(String status) => switch (status) {
    'completed' => const Color(0xFF22C55E),
    'late' => const Color(0xFFEAB308),
    _ => const Color(0xFFEF4444),
  };

  Widget _buildCalendarDays() {
    final first = DateTime(_selectedYear, _selectedMonthIndex + 1);
    final leading = first.weekday - 1;
    final dayCount = DateUtils.getDaysInMonth(first.year, first.month);
    final today = DateTime.now();
    return Column(
      children: [
        for (var cell = 0; cell < leading + dayCount; cell += 7)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (var offset = 0; offset < 7; offset++)
                  Expanded(
                    child: _buildDay(
                      cell + offset - leading + 1,
                      dayCount,
                      DateUtils.isSameMonth(first, today) ? today.day : 0,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildDay(int day, int dayCount, int today) {
    if (day < 1 || day > dayCount) {
      return const SizedBox(height: 38);
    }
    final statuses = {
      for (final log in _logs)
        if (log.scheduledAt.day == day && log.status != 'pending') log.status,
    };
    final isToday = day == today;
    return SizedBox(
      height: 38,
      child: Column(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: isToday
                ? const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  )
                : null,
            child: Text(
              '$day',
              style: TextStyle(
                color: isToday ? Colors.white : const Color(0xFF0C1D1A),
                fontSize: ResponsiveHelper.sp(context, 14),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final status in ['completed', 'late', 'missed'])
                if (statuses.contains(status))
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: _statusColor(status),
                      shape: BoxShape.circle,
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivity() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hoạt động trong tháng',
            style: TextStyle(
              color: const Color(0xFF0C1D1A),
              fontSize: ResponsiveHelper.sp(context, 16),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_error != null)
            Row(
              children: [
                Expanded(child: Text(_error!)),
                TextButton(onPressed: _loadMonth, child: const Text('Thử lại')),
              ],
            )
          else if (_logs.isEmpty)
            const Text('Chưa có lần nhắc nào trong tháng này.'),
          for (final log in _logs.take(20)) ...[
            _buildActivityItem(
              log.title,
              '${'${log.scheduledAt.hour}'.padLeft(2, '0')}:'
                  '${'${log.scheduledAt.minute}'.padLeft(2, '0')} • '
                  '${log.scheduledAt.day}/${log.scheduledAt.month}',
              switch (log.status) {
                'completed' => 'Hoàn thành',
                'late' => 'Làm trễ',
                'missed' => 'Bỏ lỡ',
                _ => 'Đang chờ',
              },
              _statusColor(log.status),
              _statusColor(log.status).withValues(alpha: 0.12),
              const Color(0xFF334155),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _buildActivityItem(
    String title,
    String time,
    String status,
    Color borderColor,
    Color statusBgColor,
    Color statusTextColor,
  ) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: borderColor.withValues(alpha: 0.25),
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        shadows: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 2,
            offset: Offset(0, 1),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: Color(0xFF0C1D1A),
                    fontSize: ResponsiveHelper.sp(context, 14),
                    fontFamily: 'BeVietnamPro',
                    fontWeight: FontWeight.w600,
                    height: 1.43,
                  ),
                ),
                Text(
                  time,
                  style: TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: ResponsiveHelper.sp(context, 12),
                    fontFamily: 'BeVietnamPro',
                    fontWeight: FontWeight.w400,
                    height: 1.33,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: ShapeDecoration(
              color: statusBgColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9999),
              ),
            ),
            child: Text(
              status,
              style: TextStyle(
                color: statusTextColor,
                fontSize: ResponsiveHelper.sp(context, 10),
                fontFamily: 'BeVietnamPro',
                fontWeight: FontWeight.w700,
                height: 1.50,
              ),
            ),
          ),
        ],
      ),
    );
  }
}


