/// 用户信息模型
///
/// 对应后端 `/api/v1/auth/me` 返回的 `UserOut`：
/// `{id, phone, nickname, avatar, role}`。不含密码等敏感字段。
class User {
  /// 构造用户信息
  const User({
    required this.id,
    required this.phone,
    required this.role,
    this.nickname,
    this.avatar,
  });

  /// 用户主键 ID
  final int id;

  /// 手机号（登录账号）
  final String phone;

  /// 昵称，可能为空
  final String? nickname;

  /// 头像地址（对象存储返回的 URL），未上传头像时为空
  final String? avatar;

  /// 角色：`user` 普通用户 / `admin` 管理员
  final String role;

  /// 界面展示名：有昵称用昵称，否则回退到手机号
  String get displayName {
    final String? name = nickname;
    if (name != null && name.isNotEmpty) {
      return name;
    }
    return phone;
  }

  /// 是否为管理员（后续管理端入口会用到）
  bool get isAdmin => role == 'admin';

  /// 从后端 JSON 构造用户
  ///
  /// 对可选字段做兜底，避免后端字段缺失导致解析崩溃。
  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as int,
      phone: json['phone'] as String? ?? '',
      nickname: json['nickname'] as String?,
      avatar: json['avatar'] as String?,
      role: json['role'] as String? ?? 'user',
    );
  }

  /// 序列化为 JSON，用于写入本地缓存
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'phone': phone,
      'nickname': nickname,
      'avatar': avatar,
      'role': role,
    };
  }
}
