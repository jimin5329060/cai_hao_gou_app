/// 菜品数据模型
///
/// 对应后端 `/api/v1/dishes` 返回的 `DishOut`：
/// `{id, name, image, price, category, description, stock, is_active,
/// created_at, updated_at}`。
///
/// 只负责「数据结构 + 解析 + 展示辅助」，不含任何网络请求或业务状态，
/// 网络层由 DishService 负责，界面展示由页面/控制器负责。
class Dish {
  /// 构造菜品
  ///
  /// [id] 菜品主键；[name] 名称；[price] 单价（元）。
  /// 图片、分类、描述、库存均为可空字段（后端允许先上架后补）。
  /// [isActive] 是否上架，列表接口只返回 true 的菜品。
  /// [createdAt]/[updatedAt] 为后端记录的下架/更新时间，解析失败时为 null。
  const Dish({
    required this.id,
    required this.name,
    required this.price,
    this.image,
    this.category,
    this.description,
    this.stock,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  /// 菜品主键 ID
  final int id;

  /// 菜品名称
  final String name;

  /// 单价（元）
  final double price;

  /// 图片地址，可能为空
  final String? image;

  /// 分类，可能为空
  final String? category;

  /// 描述，可能为空
  final String? description;

  /// 库存，null 表示不限库存
  final int? stock;

  /// 是否上架（列表接口过滤后一般为 true）
  final bool isActive;

  /// 上架时间，解析失败时为 null
  final DateTime? createdAt;

  /// 更新时间，解析失败时为 null
  final DateTime? updatedAt;

  /// 价格展示文本，统一保留两位小数，如 `¥18.00`
  ///
  /// 单独抽成 getter，避免各页面各写一遍格式化逻辑导致样式不一致。
  String get priceText => '¥${price.toStringAsFixed(2)}';

  /// 库存展示文本
  ///
  /// - null：不限库存，展示「库存充足」
  /// - 0：售罄
  /// - 其他：展示具体件数
  String get stockText {
    final int? count = stock;
    if (count == null) {
      return '库存充足';
    }
    if (count <= 0) {
      return '已售罄';
    }
    return '库存 $count 份';
  }

  /// 从后端 JSON 构造菜品
  ///
  /// 后端图片/分类/描述/库存可能为 null，这里逐一做容错解析，
  /// 避免某字段类型异常导致整页解析崩溃。价格用 num 中转以兼容 int/double。
  factory Dish.fromJson(Map<String, dynamic> json) {
    return Dish(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0,
      image: json['image'] as String?,
      category: json['category'] as String?,
      description: json['description'] as String?,
      stock: (json['stock'] as num?)?.toInt(),
      isActive: json['is_active'] as bool? ?? true,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  /// 解析后端时间字符串
  ///
  /// 后端返回 ISO 8601 格式（可能带小数秒与时区），用 DateTime.tryParse 容错，
  /// 解析失败返回 null，不影响菜品其余字段展示。
  static DateTime? _parseDateTime(Object? value) {
    if (value is! String || value.isEmpty) {
      return null;
    }
    return DateTime.tryParse(value);
  }
}
