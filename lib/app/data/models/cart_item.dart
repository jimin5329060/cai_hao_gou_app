import 'dish.dart';

/// 购物车条目数据模型
///
/// 对应后端 `CartItemOut`：
/// `{dish_id, quantity, dish, invalid, invalid_reason, line_total}`。
///
/// 重要：服务端购物车只存 dishId + quantity，菜品名称/单价/图片都是
/// [dish] 里的实时数据。菜品下架或被删除时 [dish] 为 null，
/// 此时用 [invalidReason] 提示用户，且不允许随单结算。
class CartItem {
  /// 构造购物车条目
  ///
  /// [dishId] 菜品 id；[quantity] 数量；[dish] 实时菜品信息（可空）；
  /// [invalid] 是否失效；[invalidReason] 失效文案；[lineTotal] 小计金额。
  const CartItem({
    required this.dishId,
    required this.quantity,
    this.dish,
    this.invalid = false,
    this.invalidReason,
    this.lineTotal = 0,
  });

  /// 菜品 id
  final int dishId;

  /// 数量
  final int quantity;

  /// 实时菜品信息；失效菜品为 null
  final Dish? dish;

  /// 是否失效（下架 / 菜品已不存在）
  final bool invalid;

  /// 失效原因文案
  final String? invalidReason;

  /// 小计金额（实时单价 × 数量，失效条目为 0）
  final double lineTotal;

  /// 小计展示文本，如 `¥30.00`
  String get lineTotalText => '¥${lineTotal.toStringAsFixed(2)}';

  /// 菜品名称；失效时给一条可展示的兜底文案
  String get displayName => dish?.name ?? '菜品已失效';

  /// 带单位的价格文本；失效时返回空串，页面不展示
  String get priceWithUnitText => dish?.priceWithUnitText ?? '';

  /// 克重文本；失效时返回空串
  String get specText => dish?.specText ?? '';

  /// 失效提示文案
  String get invalidHint => invalidReason ?? '菜品已失效';

  /// 从后端 JSON 构造购物车条目
  ///
  /// 后端 dish 字段可能为 null，这里做容错；num 统一转 double，
  /// 兼容后端返回 int 金额的情况。
  factory CartItem.fromJson(Map<String, dynamic> json) {
    final Object? rawDish = json['dish'];
    Dish? dish;
    if (rawDish is Map) {
      dish = Dish.fromJson(Map<String, dynamic>.from(rawDish));
    }
    return CartItem(
      dishId: (json['dish_id'] as num?)?.toInt() ?? 0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      dish: dish,
      invalid: json['invalid'] as bool? ?? false,
      invalidReason: json['invalid_reason'] as String?,
      lineTotal: (json['line_total'] as num?)?.toDouble() ?? 0,
    );
  }
}
