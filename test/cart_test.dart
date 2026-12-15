import 'package:changhaogou/app/data/models/cart.dart';
import 'package:changhaogou/app/data/models/order.dart';
import 'package:changhaogou/app/modules/cart/delivery_slots.dart';
import 'package:flutter_test/flutter_test.dart';

/// 单元测试：服务端购物车相关模型与时段生成
///
/// 覆盖：有效/失效条目解析、空车容错、订单结果解析、送达时段过滤规则。
void main() {
  group('购物车模型', () {
    test('解析有效条目与失效条目并保留后端汇总', () {
      final Cart cart = Cart.fromJson(<String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'dish_id': 1,
            'quantity': 3,
            'dish': <String, dynamic>{
              'id': 1,
              'name': '青菜',
              'price': 10.0,
              'unit': '份',
              'is_active': true,
              'created_at': '2026-12-15T10:00:00',
              'updated_at': '2026-12-15T10:00:00',
            },
            'invalid': false,
            'invalid_reason': null,
            'line_total': 30.0,
          },
          <String, dynamic>{
            'dish_id': 2,
            'quantity': 1,
            'dish': null,
            'invalid': true,
            'invalid_reason': '菜品已下架',
            'line_total': 0.0,
          },
        ],
        'total_quantity': 3,
        'total_amount': 30.0,
        'invalid_count': 1,
      });

      expect(cart.items.length, 2);
      expect(cart.items.first.dish?.name, '青菜');
      expect(cart.items.first.lineTotalText, '¥30.00');
      expect(cart.items.last.invalid, isTrue);
      expect(cart.items.last.invalidHint, '菜品已下架');
      expect(cart.totalQuantity, 3);
      expect(cart.totalAmountText, '¥30.00');
      expect(cart.invalidCount, 1);
    });

    test('items 缺失时退化为空车而不抛异常', () {
      final Cart cart = Cart.fromJson(<String, dynamic>{'items': null});
      expect(cart.isEmpty, isTrue);
      expect(cart.totalAmount, 0);
    });
  });

  group('下单结果模型', () {
    test('解析订单主信息与明细快照', () {
      final Order order = Order.fromJson(<String, dynamic>{
        'id': 88,
        'user_id': 7,
        'total_amount': 30.0,
        'delivery_time': '2026-12-16 18:00-19:00',
        'remark': '少放辣',
        'status': 'PENDING',
        'pay_status': 'UNPAID',
        'created_at': '2026-12-15T10:00:00',
        'updated_at': '2026-12-15T10:00:00',
        'items': <dynamic>[
          <String, dynamic>{
            'id': 1,
            'dish_id': 1,
            'dish_name': '青菜',
            'unit_price': 10.0,
            'quantity': 3,
          },
        ],
      });

      expect(order.id, 88);
      expect(order.totalAmountText, '¥30.00');
      expect(order.deliveryTime, '2026-12-16 18:00-19:00');
      expect(order.items.single.dishName, '青菜');
      expect(order.items.single.quantity, 3);
    });

    test('解析拒单原因：已取消订单展示原因且不影响下单备注', () {
      final Order order = Order.fromJson(<String, dynamic>{
        'id': 99,
        'user_id': 7,
        'total_amount': 30.0,
        'delivery_time': '2026-12-16 18:00-19:00',
        'remark': '少放辣',
        'status': 'CANCELLED',
        'pay_status': 'UNPAID',
        'cancel_reason': '  库存不足  ',
      });

      expect(order.remark, '少放辣');
      expect(order.cancelReason, '  库存不足  ');
      expect(order.hasCancelReason, isTrue);
      expect(order.cancelReasonText, '库存不足');
    });

    test('非取消状态即使带有原因字段也不展示', () {
      final Order order = Order.fromJson(<String, dynamic>{
        'id': 100,
        'user_id': 7,
        'total_amount': 10.0,
        'delivery_time': '2026-12-16 18:00-19:00',
        'status': 'PENDING',
        'pay_status': 'UNPAID',
        'cancel_reason': '历史脏数据',
      });

      expect(order.hasCancelReason, isFalse);
    });
  });

  group('送达时段生成', () {
    test('过滤今天开始时间早于当前时间加一小时的时段', () {
      final List<DeliverySlot> slots = DeliverySlots.build(
        now: DateTime(2026, 12, 15, 17, 30),
      );

      expect(
        slots.any((DeliverySlot slot) => slot.label == '今天 18:00-19:00'),
        isFalse,
      );
      expect(slots.first.label, '今天 19:00-20:00');
      expect(slots.first.value, '2026-12-15 19:00-20:00');
      expect(slots.last.label, '明天 20:00-21:00');
    });

    test('今天没有可用时段时从明天开始', () {
      final List<DeliverySlot> slots = DeliverySlots.build(
        now: DateTime(2026, 12, 15, 23, 0),
      );

      expect(slots.first.label, '明天 09:00-10:00');
      expect(slots.first.value, '2026-12-16 09:00-10:00');
    });
  });
}
