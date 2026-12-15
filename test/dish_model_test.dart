import 'package:changhaogou/app/data/models/dish.dart';
import 'package:flutter_test/flutter_test.dart';

/// 单元测试：菜品模型解析与展示规则
///
/// 菜品列表所有界面都依赖这份数据，字段缺失（图片/分类/库存为 null）
/// 以及价格/库存展示必须有确定行为，避免真机上出现空白或崩溃。
void main() {
  group('Dish.fromJson', () {
    test('解析后端 /dishes 的标准返回（含时间）', () {
      final Dish dish = Dish.fromJson(<String, dynamic>{
        'id': 12,
        'name': '新鲜西红柿',
        'image': 'http://134.175.61.58:9000/changhaogou/tomato.jpg',
        'price': 18,
        'category': '蔬菜',
        'description': '当日采摘',
        'stock': 30,
        'is_active': true,
        'created_at': '2026-12-14T10:00:00',
        'updated_at': '2026-12-15T09:00:00',
      });

      expect(dish.id, 12);
      expect(dish.name, '新鲜西红柿');
      expect(dish.price, 18.0);
      expect(dish.category, '蔬菜');
      expect(dish.stock, 30);
      expect(dish.isActive, isTrue);
      expect(dish.createdAt, DateTime.parse('2026-12-14T10:00:00'));
      expect(dish.priceText, '¥18.00');
      expect(dish.stockText, '库存 30 份');
    });

    test('可空字段为 null 时给出安全兜底', () {
      final Dish dish = Dish.fromJson(<String, dynamic>{
        'id': 1,
        'name': '测试菜',
        'price': 9.5,
      });

      expect(dish.image, isNull);
      expect(dish.category, isNull);
      expect(dish.description, isNull);
      // stock 缺省视为不限库存
      expect(dish.stock, isNull);
      expect(dish.stockText, '库存充足');
      // is_active 缺省按上架处理
      expect(dish.isActive, isTrue);
      expect(dish.priceText, '¥9.50');
    });

    test('价格用 num 中转，兼容后端返回 int 的情况', () {
      final Dish dish = Dish.fromJson(<String, dynamic>{
        'id': 2,
        'name': '整数价格菜',
        'price': 20,
        'stock': 0,
      });

      expect(dish.price, isA<double>());
      expect(dish.price, 20.0);
      expect(dish.stockText, '已售罄');
    });

    test('时间字段格式非法时不抛异常、置为 null', () {
      final Dish dish = Dish.fromJson(<String, dynamic>{
        'id': 3,
        'name': '坏时间菜',
        'price': 5,
        'created_at': 'not-a-date',
      });

      expect(dish.createdAt, isNull);
    });
  });
}
