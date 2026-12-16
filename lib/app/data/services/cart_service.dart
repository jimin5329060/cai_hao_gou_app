import '../../core/network/api_client.dart';
import '../models/cart.dart';
import '../models/order.dart';

/// 购物车接口服务
///
/// 封装后端 `/api/v1/cart/*`，只负责「发请求 + 解析返回」，
/// 不持有状态、不做刷新调度（这些由 CartController 负责）。
///
/// 所有接口都需要登录，请求头 token 由 ApiClient 拦截器统一附加。
class CartService {
  /// 构造购物车服务
  ///
  /// [apiClient] 由 GetX 注入，全局复用同一个 Dio 实例。
  CartService(this._apiClient);

  /// 网络客户端
  final ApiClient _apiClient;

  /// 查询当前账号购物车（价格与上下架状态由服务端实时对账）
  Future<Cart> fetchCart() async {
    final Map<String, dynamic> data = await _apiClient
        .get<Map<String, dynamic>>('/cart');
    return Cart.fromJson(data);
  }

  /// 加入购物车：同菜品累加数量
  ///
  /// [quantity] 本次加购数量，默认 1 份。
  Future<Cart> addItem(int dishId, {int quantity = 1}) async {
    final Map<String, dynamic> data = await _apiClient
        .post<Map<String, dynamic>>(
          '/cart/items',
          data: <String, dynamic>{
            'dish_id': dishId,
            'quantity': quantity,
          },
        );
    return Cart.fromJson(data);
  }

  /// 覆盖式设置某菜品数量（步进器直接传最终值）
  Future<Cart> setQuantity(int dishId, int quantity) async {
    final Map<String, dynamic> data = await _apiClient
        .patch<Map<String, dynamic>>(
          '/cart/items/$dishId',
          data: <String, dynamic>{'quantity': quantity},
        );
    return Cart.fromJson(data);
  }

  /// 移除某菜品（失效菜品也用这个接口清理）
  Future<Cart> removeItem(int dishId) async {
    final Map<String, dynamic> data = await _apiClient
        .delete<Map<String, dynamic>>('/cart/items/$dishId');
    return Cart.fromJson(data);
  }

  /// 清空当前账号购物车
  Future<Cart> clear() async {
    final Map<String, dynamic> data = await _apiClient
        .delete<Map<String, dynamic>>('/cart');
    return Cart.fromJson(data);
  }

  /// 从购物车结算下单
  ///
  /// 后端会重新校验菜品与价格，生成订单后在同一事务清空购物车；
  /// App 不需要再单独调用清空接口。
  /// [addressId] 为选中的收货地址 id（必填），后端校验归属并把收货信息落快照。
  Future<Order> checkout({
    required String deliveryTime,
    required int addressId,
    String? remark,
  }) async {
    final Map<String, dynamic> data = await _apiClient
        .post<Map<String, dynamic>>(
          '/cart/checkout',
          data: <String, dynamic>{
            'delivery_time': deliveryTime,
            'address_id': addressId,
            if (remark != null) 'remark': remark,
          },
        );
    return Order.fromJson(data);
  }
}
