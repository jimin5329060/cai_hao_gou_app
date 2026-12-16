/// 收货地址数据模型
///
/// 对应后端 `AddressOut`（查询返回）以及 `AddressCreate` / `AddressUpdate`（提交入参）。
/// 本类只负责数据承载与展示文案，不发起网络请求、不持有状态。
///
/// 设计要点：
/// - 字段全部 final，构造用 const，符合项目其它 model 的风格；
/// - JSON 字段是后端 snake_case，Dart 字段用 camelCase，在 fromJson 中手工映射；
/// - 收货地址在下单时被后端复制成快照写入订单，因此地址本身可随时修改/删除，
///   不会影响已经提交的订单（见后端 orders.shipping_* 字段）。
class Address {
  /// 构造收货地址
  const Address({
    required this.id,
    required this.receiver,
    required this.phone,
    required this.province,
    required this.city,
    required this.district,
    required this.detail,
    this.tag,
    required this.isDefault,
    this.createdAt,
    this.updatedAt,
  });

  /// 地址 id
  final int id;

  /// 收货人姓名
  final String receiver;

  /// 收货人手机号（11 位）
  final String phone;

  /// 省 / 直辖市
  final String province;

  /// 城市
  final String city;

  /// 区 / 县
  final String district;

  /// 详细地址（街道、门牌号等）
  final String detail;

  /// 地址标签：家 / 公司 / 学校 / 其他，可空
  final String? tag;

  /// 是否默认地址
  final bool isDefault;

  /// 创建时间
  final DateTime? createdAt;

  /// 更新时间
  final DateTime? updatedAt;

  /// 省市区文本（不含详细地址），如「广东省 深圳市 南山区」
  String get regionText => '$province $city $district';

  /// 完整地址文本（省市区 + 详细地址），与后端 full_address 口径一致
  String get fullAddress => '$province$city$district$detail';

  /// 手机号脱敏展示文本（中间 4 位打码），如「138****0001」
  ///
  /// 列表页若需保护隐私可调用此 getter；当前列表直接展示完整号码以便配送联系。
  String get maskedPhone {
    if (phone.length != 11) {
      return phone;
    }
    return '${phone.substring(0, 3)}****${phone.substring(7)}';
  }

  /// 从后端 JSON 构造地址
  factory Address.fromJson(Map<String, dynamic> json) {
    return Address(
      id: (json['id'] as num?)?.toInt() ?? 0,
      receiver: json['receiver'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      province: json['province'] as String? ?? '',
      city: json['city'] as String? ?? '',
      district: json['district'] as String? ?? '',
      detail: json['detail'] as String? ?? '',
      tag: json['tag'] as String?,
      isDefault: json['is_default'] as bool? ?? false,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  /// 容错解析后端 ISO 8601 时间字符串，失败返回 null
  static DateTime? _parseDateTime(Object? value) {
    if (value is! String || value.isEmpty) {
      return null;
    }
    return DateTime.tryParse(value);
  }
}
