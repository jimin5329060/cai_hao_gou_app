import 'package:changhaogou/app/data/models/address.dart';
import 'package:changhaogou/app/data/models/order.dart';
import 'package:changhaogou/app/data/models/regions.dart';
import 'package:flutter_test/flutter_test.dart';

/// 单元测试：收货地址模型、内置省市区数据与订单收货快照
///
/// 覆盖：地址 JSON 解析、完整地址/脱敏手机号展示、省市区三级取值一致性、
/// 订单快照字段解析与历史订单空值兜底。
void main() {
  group('收货地址模型', () {
    test('解析后端 JSON 并提供完整地址与默认标记', () {
      final Address address = Address.fromJson(<String, dynamic>{
        'id': 7,
        'receiver': '张三',
        'phone': '13800138000',
        'province': '广东省',
        'city': '深圳市',
        'district': '南山区',
        'detail': '科技园1号',
        'tag': '公司',
        'is_default': true,
        'created_at': '2026-12-15T10:00:00',
        'updated_at': '2026-12-15T10:00:00',
      });

      expect(address.id, 7);
      expect(address.receiver, '张三');
      expect(address.isDefault, isTrue);
      expect(address.tag, '公司');
      expect(address.regionText, '广东省 深圳市 南山区');
      expect(address.fullAddress, '广东省深圳市南山区科技园1号');
      expect(address.maskedPhone, '138****8000');
    });

    test('字段缺失时安全兜底，不抛异常', () {
      final Address address = Address.fromJson(<String, dynamic>{});
      expect(address.id, 0);
      expect(address.receiver, '');
      expect(address.isDefault, isFalse);
      expect(address.tag, isNull);
      expect(address.createdAt, isNull);
    });

    test('手机号非 11 位时脱敏不再打码', () {
      final Address address = Address.fromJson(<String, dynamic>{
        'phone': '1234',
      });
      expect(address.maskedPhone, '1234');
    });
  });

  group('内置省市区数据', () {
    test('包含直辖市与常见省份', () {
      expect(RegionData.provinces, contains('北京市'));
      expect(RegionData.provinces, contains('广东省'));
      expect(RegionData.provinces, contains('浙江省'));
    });

    test('三级联动取值一致', () {
      expect(RegionData.citiesOf('广东省'), contains('深圳市'));
      expect(
        RegionData.districtsOf('广东省', '深圳市'),
        contains('南山区'),
      );
    });

    test('未知省/市返回空列表', () {
      expect(RegionData.citiesOf('不存在的省'), isEmpty);
      expect(RegionData.districtsOf('广东省', '不存在的市'), isEmpty);
    });

    test('每个省至少有一个城市，每个城市至少有一个区县', () {
      for (final String province in RegionData.provinces) {
        final List<String> cities = RegionData.citiesOf(province);
        expect(cities, isNotEmpty, reason: '$province 应至少有 1 个城市');
        for (final String city in cities) {
          expect(
            RegionData.districtsOf(province, city),
            isNotEmpty,
            reason: '$province-$city 应至少有 1 个区县',
          );
        }
      }
    });
  });

  group('订单收货快照', () {
    test('解析新订单的收货地址快照', () {
      final Order order = Order.fromJson(<String, dynamic>{
        'id': 1,
        'user_id': 3,
        'total_amount': 12.5,
        'delivery_time': '今天 18:00-19:00',
        'status': 'PENDING',
        'pay_status': 'UNPAID',
        'shipping_receiver': '李四',
        'shipping_phone': '13900139000',
        'shipping_address': '广东省广州市天河区体育西路2号',
        'items': <dynamic>[],
      });
      expect(order.shippingReceiver, '李四');
      expect(order.shippingPhone, '13900139000');
      expect(order.shippingAddress, '广东省广州市天河区体育西路2号');
    });

    test('历史订单缺少快照字段时兜底为空串', () {
      final Order order = Order.fromJson(<String, dynamic>{
        'id': 2,
        'user_id': 3,
        'total_amount': 8.0,
        'delivery_time': 'x',
        'status': 'COMPLETED',
        'pay_status': 'UNPAID',
      });
      expect(order.shippingReceiver, '');
      expect(order.shippingPhone, '');
      expect(order.shippingAddress, '');
    });
  });
}
