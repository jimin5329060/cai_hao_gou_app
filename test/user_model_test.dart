import 'package:changhaogou/app/data/models/user.dart';
import 'package:flutter_test/flutter_test.dart';

/// 单元测试：用户模型解析与展示规则
///
/// 登录后所有界面都依赖这份数据，字段缺失或昵称为空时的表现必须有确定行为。
void main() {
  group('User', () {
    test('解析后端 /auth/me 的标准返回', () {
      final User user = User.fromJson(<String, dynamic>{
        'id': 1,
        'phone': '13800000001',
        'nickname': '小菜',
        'role': 'user',
      });

      expect(user.id, 1);
      expect(user.phone, '13800000001');
      expect(user.nickname, '小菜');
      expect(user.avatar, isNull);
      expect(user.displayName, '小菜');
      expect(user.isAdmin, isFalse);
    });

    test('昵称为 null 时用手机号作为展示名', () {
      final User user = User.fromJson(<String, dynamic>{
        'id': 2,
        'phone': '13900000000',
        'nickname': null,
        'role': 'admin',
      });

      expect(user.displayName, '13900000000');
      expect(user.isAdmin, isTrue);
    });

    test('解析头像字段并在 toJson 往返中保留', () {
      const User original = User(
        id: 4,
        phone: '13600000000',
        nickname: '小好',
        avatar: 'http://oss.example/avatars/demo.png',
        role: 'user',
      );

      final User restored = User.fromJson(original.toJson());
      expect(restored.avatar, 'http://oss.example/avatars/demo.png');
    });

    test('toJson 与 fromJson 往返保持一致', () {
      const User original = User(
        id: 3,
        phone: '13700000000',
        nickname: '阿菜',
        role: 'user',
      );

      final User restored = User.fromJson(original.toJson());
      expect(restored.id, original.id);
      expect(restored.phone, original.phone);
      expect(restored.nickname, original.nickname);
      expect(restored.role, original.role);
    });
  });
}
