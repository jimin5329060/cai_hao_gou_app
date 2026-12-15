import 'cart_item.dart';

/// 整个购物车数据模型
///
/// 对应后端 `CartOut`：
/// `{items, total_quantity, total_amount, invalid_count}`。
///
/// 汇总金额与件数由后端按「有效菜品」实时计算，App 只做展示，
/// 避免本地缓存价格与服务端下单价不一致。
class Cart {
  /// 构造购物车
  ///
  /// [items] 条目列表；[totalQuantity] 有效菜品总件数；
  /// [totalAmount] 有效菜品合计金额；[invalidCount] 失效条目数。
  const Cart({
    required this.items,
    this.totalQuantity = 0,
    this.totalAmount = 0,
    this.invalidCount = 0,
  });

  /// 购物车条目
  final List<CartItem> items;

  /// 有效菜品总件数
  final int totalQuantity;

  /// 有效菜品合计金额
  final double totalAmount;

  /// 失效条目数，> 0 时应提示用户先移除再结算
  final int invalidCount;

  /// 是否为空车
  bool get isEmpty => items.isEmpty;

  /// 合计金额展示文本
  String get totalAmountText => '¥${totalAmount.toStringAsFixed(2)}';

  /// 构造空购物车（本地状态清空 / 退出登录时使用）
  factory Cart.empty() => const Cart(items: <CartItem>[]);

  /// 从后端 JSON 构造购物车
  ///
  /// items 字段异常时退化为空列表，避免整页解析崩溃。
  factory Cart.fromJson(Map<String, dynamic> json) {
    final Object? rawItems = json['items'];
    final List<CartItem> items = <CartItem>[];
    if (rawItems is List) {
      for (final Object? element in rawItems) {
        if (element is Map) {
          items.add(CartItem.fromJson(Map<String, dynamic>.from(element)));
        }
      }
    }
    return Cart(
      items: items,
      totalQuantity: (json['total_quantity'] as num?)?.toInt() ?? 0,
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      invalidCount: (json['invalid_count'] as num?)?.toInt() ?? 0,
    );
  }
}
