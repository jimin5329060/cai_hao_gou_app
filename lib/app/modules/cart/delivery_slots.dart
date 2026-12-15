/// 一个可选送达时段
///
/// [label] 给用户看的短文案（如「今天 18:00-19:00」）；
/// [value] 提交给后端的字符串（如「2026-12-15 18:00-19:00」）。
class DeliverySlot {
  /// 构造送达时段
  const DeliverySlot({required this.label, required this.value});

  /// 展示文案
  final String label;

  /// 提交值
  final String value;

  @override
  String toString() => '$label ($value)';
}

/// 送达时段生成器
///
/// 规则（极简 MVP）：
/// - 可选今天和明天，每小时一个时段，营业时间 09:00 - 21:00；
/// - 今天的时段若开始时间早于「当前时间 + 1 小时」则跳过，避免用户
///   选到马上就要送达、厨房来不及备货的时段；
/// - 若今天已无可用时段，则只展示明天的时段。
///
/// 生成结果直接喂给结算页的 DropdownButtonFormField。
class DeliverySlots {
  // 私有构造：只提供静态方法
  DeliverySlots._();

  /// 最早可选小时（含）
  static const int _firstHour = 9;

  /// 最晚开始小时（含）：20:00-21:00 是最后一个时段
  static const int _lastStartHour = 20;

  /// 生成可选时段
  ///
  /// [now] 便于单测注入固定时间；不传时取当前本地时间。
  ///
  /// Returns:
  ///     按时间正序排列的时段列表；正常情况下至少有明天的 12 个时段。
  static List<DeliverySlot> build({DateTime? now}) {
    final DateTime current = now ?? DateTime.now();
    final List<DeliverySlot> slots = <DeliverySlot>[];

    // 今天：跳过开始时间 <= 当前时间 + 1 小时的时段
    final DateTime earliest = current.add(const Duration(hours: 1));
    for (int hour = _firstHour; hour <= _lastStartHour; hour++) {
      final DateTime start = DateTime(
        current.year,
        current.month,
        current.day,
        hour,
      );
      if (!start.isAfter(earliest)) {
        continue;
      }
      slots.add(_buildSlot(dayOffset: 0, hour: hour, base: current, dayLabel: '今天'));
    }

    // 明天：全部营业时段都可选
    for (int hour = _firstHour; hour <= _lastStartHour; hour++) {
      slots.add(_buildSlot(dayOffset: 1, hour: hour, base: current, dayLabel: '明天'));
    }

    return slots;
  }

  /// 构造单个时段（今天用相对文案，明天同理，日期用真实日历值）
  static DeliverySlot _buildSlot({
    required int dayOffset,
    required int hour,
    required DateTime base,
    required String dayLabel,
  }) {
    final DateTime date = DateTime(base.year, base.month, base.day + dayOffset);
    final String dateText =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    final String start = hour.toString().padLeft(2, '0');
    final String end = (hour + 1).toString().padLeft(2, '0');
    return DeliverySlot(
      label: '$dayLabel $start:00-$end:00',
      value: '$dateText $start:00-$end:00',
    );
  }
}
