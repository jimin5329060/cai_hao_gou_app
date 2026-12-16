/// 订单明细数据模型
///
/// 对应后端 `OrderItemOut`（下单时的菜品名称/单价快照）。
class OrderLine {
  /// 构造订单明细
  const OrderLine({
    required this.id,
    required this.dishId,
    required this.dishName,
    required this.unitPrice,
    required this.quantity,
  });

  /// 明细 id
  final int id;

  /// 菜品 id
  final int dishId;

  /// 下单时菜品名称快照
  final String dishName;

  /// 下单时单价快照
  final double unitPrice;

  /// 数量
  final int quantity;

  /// 该明细行小计展示文本（下单时单价快照 × 数量）
  String get lineTotalText => '¥${(unitPrice * quantity).toStringAsFixed(2)}';

  /// 从 JSON 构造订单明细
  factory OrderLine.fromJson(Map<String, dynamic> json) {
    return OrderLine(
      id: (json['id'] as num?)?.toInt() ?? 0,
      dishId: (json['dish_id'] as num?)?.toInt() ?? 0,
      dishName: json['dish_name'] as String? ?? '',
      unitPrice: (json['unit_price'] as num?)?.toDouble() ?? 0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 下单结果模型
///
/// 对应后端 `OrderOut`。本期结算成功后用 [id] 与 [totalAmount]
/// 给用户「下单成功」提示；订单列表是后续功能，这里只解析必要字段。
class Order {
  /// 构造订单
  const Order({
    required this.id,
    required this.userId,
    required this.totalAmount,
    required this.deliveryTime,
    this.orderNo = '',
    this.remark,
    this.cancelReason,
    this.shippingReceiver = '',
    this.shippingPhone = '',
    this.shippingAddress = '',
    required this.status,
    required this.payStatus,
    this.createdAt,
    this.updatedAt,
    this.items = const <OrderLine>[],
  });

  /// 订单 id
  final int id;

  /// 订单号（北京时间当天日期 + 当日序号，如 202612160001）
  ///
  /// 历史订单或后端尚未回填时为空串，展示时用自增 id 兜底。
  final String orderNo;

  /// 界面展示用的订单号：优先订单号，为空时回退到自增 id
  String get displayNo => orderNo.isNotEmpty ? orderNo : '$id';

  /// 下单用户 id
  final int userId;

  /// 订单总金额
  final double totalAmount;

  /// 送达时间
  final String deliveryTime;

  /// 备注（用户下单时填写的送达备注）
  final String? remark;

  /// 取消/拒单原因（管理端取消订单时填写，仅 CANCELLED 订单有值）
  final String? cancelReason;

  /// 收货人姓名（下单时的地址快照）
  final String shippingReceiver;

  /// 收货人手机号（下单时的地址快照）
  final String shippingPhone;

  /// 完整收货地址文本（下单时的地址快照）
  final String shippingAddress;

  /// 订单状态（PENDING 等 6 态）
  final String status;

  /// 支付状态（本期占位 UNPAID）
  final String payStatus;

  /// 创建时间
  final DateTime? createdAt;

  /// 更新时间
  final DateTime? updatedAt;

  /// 订单明细
  final List<OrderLine> items;

  /// 合计金额展示文本
  String get totalAmountText => '¥${totalAmount.toStringAsFixed(2)}';

  /// 订单状态中文展示文案
  ///
  /// 后端 6 态与需求文档一致，未知状态原样返回，避免界面显示空白。
  String get statusLabel {
    switch (status) {
      case 'PENDING':
        return '待处理';
      case 'ACCEPTED':
        return '已接单';
      case 'PREPARING':
        return '备货中';
      case 'DELIVERING':
        return '配送中';
      case 'COMPLETED':
        return '已完成';
      case 'CANCELLED':
        return '已取消';
      default:
        return status;
    }
  }

  /// 是否存在需要展示的拒单原因。
  ///
  /// 仅当订单为「已取消」且原因去空格后非空时返回 true，
  /// 避免普通订单因历史脏数据误展示原因。
  bool get hasCancelReason =>
      status == 'CANCELLED' &&
      cancelReason != null &&
      cancelReason!.trim().isNotEmpty;

  /// 拒单原因去空格后的展示文本（无原因时为空串）
  String get cancelReasonText => (cancelReason ?? '').trim();

  /// 下单时间展示文本（如 `2026-12-15 18:30`），解析失败时返回空串
  String get createdAtText {
    final DateTime? time = createdAt;
    if (time == null) {
      return '';
    }
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  /// 从后端 JSON 构造订单
  factory Order.fromJson(Map<String, dynamic> json) {
    final Object? rawItems = json['items'];
    final List<OrderLine> items = <OrderLine>[];
    if (rawItems is List) {
      for (final Object? element in rawItems) {
        if (element is Map) {
          items.add(OrderLine.fromJson(Map<String, dynamic>.from(element)));
        }
      }
    }
    return Order(
      id: (json['id'] as num?)?.toInt() ?? 0,
      orderNo: json['order_no'] as String? ?? '',
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      deliveryTime: json['delivery_time'] as String? ?? '',
      remark: json['remark'] as String?,
      cancelReason: json['cancel_reason'] as String?,
      shippingReceiver: json['shipping_receiver'] as String? ?? '',
      shippingPhone: json['shipping_phone'] as String? ?? '',
      shippingAddress: json['shipping_address'] as String? ?? '',
      status: json['status'] as String? ?? 'PENDING',
      payStatus: json['pay_status'] as String? ?? 'UNPAID',
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
      items: items,
    );
  }

  /// 容错解析后端 ISO 8601 时间字符串
  static DateTime? _parseDateTime(Object? value) {
    if (value is! String || value.isEmpty) {
      return null;
    }
    return DateTime.tryParse(value);
  }
}
