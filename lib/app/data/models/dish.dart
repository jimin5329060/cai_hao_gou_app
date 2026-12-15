/// 菜品数据模型
///
/// 对应后端 `/api/v1/dishes` 返回的 `DishOut`：
/// `{id, name, image, price, unit, weight_g, category, description, stock,
/// is_active, created_at, updated_at}`。
///
/// 只负责「数据结构 + 解析 + 展示辅助」，不含任何网络请求或业务状态，
/// 网络层由 DishService 负责，界面展示由页面/控制器负责。
class Dish {
  /// 构造菜品
  ///
  /// [id] 菜品主键；[name] 名称；[price] 单价（元）。
  /// [unit] 售卖单位（份/斤/盒等），默认「份」；[weightG] 每单位净含量（克），
  /// 可空；单位为「斤」时按 1 斤 = 500 克展示。
  /// 图片、分类、描述、库存均为可空字段（后端允许先上架后补）。
  /// [isActive] 是否上架，列表接口只返回 true 的菜品。
  /// [createdAt]/[updatedAt] 为后端记录的下架/更新时间，解析失败时为 null。
  const Dish({
    required this.id,
    required this.name,
    required this.price,
    this.unit = '份',
    this.weightG,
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

  /// 售卖单位（如 份 / 斤 / 盒），后端缺省或空串时兜底为「份」
  final String unit;

  /// 每单位净含量（克），null 表示管理端未填写
  final int? weightG;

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

  /// 带售卖单位的价格展示文本，如 `¥18.00/斤`、`¥5.00/份`
  ///
  /// 对应管理端「单位 + 价格」的设置，让用户一眼看清多少钱一份/一斤。
  String get priceWithUnitText => '$priceText/$unit';

  /// 克重展示文本，用于告诉用户「这个是多少克」
  ///
  /// - 单位为「斤」：1 斤固定等于 500 克，始终展示 `500g/斤`；
  /// - 其他单位且填写了正整数克重：展示 `约300g/份`；
  /// - 未填写或克重非法：返回空串，卡片不展示克重行，避免出现 `约nullg`。
  String get specText {
    if (unit == '斤') {
      return '500g/斤';
    }
    final int? grams = weightG;
    if (grams == null || grams <= 0) {
      return '';
    }
    return '约${grams}g/$unit';
  }

  /// 库存展示文本
  ///
  /// - null：不限库存，展示「库存充足」
  /// - 0：售罄
  /// - 其他：展示具体数量 + 售卖单位（旧数据单位兜底为「份」）
  String get stockText {
    final int? count = stock;
    if (count == null) {
      return '库存充足';
    }
    if (count <= 0) {
      return '已售罄';
    }
    return '库存 $count $unit';
  }

  /// 从后端 JSON 构造菜品
  ///
  /// 后端图片/分类/描述/库存可能为 null，这里逐一做容错解析，
  /// 避免某字段类型异常导致整页解析崩溃。价格用 num 中转以兼容 int/double；
  /// 单位缺失时按「份」兜底，保证旧版后端数据仍可正常展示。
  factory Dish.fromJson(Map<String, dynamic> json) {
    return Dish(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0,
      unit: _parseUnit(json['unit']),
      weightG: (json['weight_g'] as num?)?.toInt(),
      image: json['image'] as String?,
      category: json['category'] as String?,
      description: json['description'] as String?,
      stock: (json['stock'] as num?)?.toInt(),
      isActive: json['is_active'] as bool? ?? true,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  /// 解析售卖单位
  ///
  /// 后端历史数据可能不返回 unit 字段，或返回空白/非字符串，
  /// 这里统一兜底为「份」，与后端迁移默认值保持一致。
  static String _parseUnit(Object? value) {
    if (value is! String) {
      return '份';
    }
    final String trimmed = value.trim();
    return trimmed.isEmpty ? '份' : trimmed;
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
