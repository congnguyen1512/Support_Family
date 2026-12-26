/// "Vừa xong", "5 phút trước"... hoặc "Chưa cập nhật" khi không có dữ liệu.
String relativeTimeLabel(DateTime? time, {DateTime? now}) {
  if (time == null) {
    return 'Chưa cập nhật';
  }
  final difference = (now ?? DateTime.now()).difference(time);
  if (difference.inMinutes < 1) {
    return 'Vừa xong';
  }
  if (difference.inHours < 1) {
    return '${difference.inMinutes} phút trước';
  }
  if (difference.inDays < 1) {
    return '${difference.inHours} giờ trước';
  }
  return '${difference.inDays} ngày trước';
}
