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
      // 旧数据未返回 unit/weight_g 时按「份」兜底，价格带单位展示
      expect(dish.unit, '份');
      expect(dish.weightG, isNull);
      expect(dish.priceWithUnitText, '¥18.00/份');
      expect(dish.specText, '');
      expect(dish.stockText, '库存 30 份');
    });

    test('按斤售卖：价格带单位展示且固定 500g/斤', () {
      final Dish dish = Dish.fromJson(<String, dynamic>{
        'id': 13,
        'name': '土鸡蛋',
        'price': 18,
        'unit': '斤',
        'weight_g': 500,
        'stock': 30,
      });

      expect(dish.unit, '斤');
      expect(dish.weightG, 500);
      expect(dish.priceWithUnitText, '¥18.00/斤');
      expect(dish.specText, '500g/斤');
      expect(dish.stockText, '库存 30 斤');
    });

    test('按份售卖且填写克重时展示约多少克', () {
      final Dish dish = Dish.fromJson(<String, dynamic>{
        'id': 14,
        'name': '小青菜',
        'price': 5.5,
        'unit': '份',
        'weight_g': 300,
        'stock': 20,
      });

      expect(dish.priceWithUnitText, '¥5.50/份');
      expect(dish.specText, '约300g/份');
      expect(dish.stockText, '库存 20 份');
    });

    test('单位为斤但克重缺失时仍按 1 斤=500g 兜底展示', () {
      final Dish dish = Dish.fromJson(<String, dynamic>{
        'id': 15,
        'name': '土豆',
        'price': 3,
        'unit': '斤',
        'weight_g': null,
      });

      expect(dish.specText, '500g/斤');
    });

    test('单位空白或克重非法时安全兜底为按份展示', () {
      final Dish dish = Dish.fromJson(<String, dynamic>{
        'id': 16,
        'name': '老菜品',
        'price': 12,
        'unit': '  ',
        'weight_g': 0,
        'stock': 5,
      });

      expect(dish.unit, '份');
      expect(dish.priceWithUnitText, '¥12.00/份');
      // 克重非法（0）时不展示克重信息
      expect(dish.specText, '');
      expect(dish.stockText, '库存 5 份');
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
