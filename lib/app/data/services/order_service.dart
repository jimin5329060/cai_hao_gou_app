import '../../core/network/api_client.dart';
import '../models/order.dart';

/// 订单接口服务
///
/// 封装后端用户端订单接口 `/api/v1/orders`，只负责「发请求 + 解析返回」，
/// 不持有页面状态；历史订单使用下单时的菜品名称与单价快照，不随菜品改价变化。
///
/// 接口需要登录，请求头 token 由 ApiClient 拦截器统一附加。
class OrderService {
  /// 构造订单服务
  ///
  /// [apiClient] 由 GetX 注入，全局复用同一个 Dio 实例。
  OrderService(this._apiClient);

  /// 网络客户端
  final ApiClient _apiClient;

  /// 查询当前登录用户的订单列表（按创建时间倒序，含菜品明细）
  ///
  /// [limit] 为每页条数，[offset] 为跳过的条数（从 0 开始，配合 limit 实现上拉分页）。
  /// 两者都不传时查询参数为空，后端按旧逻辑返回该用户全部订单，兼容未升级的后端。
  ///
  /// 后端返回 `list[OrderOut]`，这里逐条容错解析为 [Order]，
  /// 非对象元素直接跳过，避免单条脏数据导致整页解析失败。
  Future<List<Order>> fetchMyOrders({int? limit, int? offset}) async {
    // 仅在调用方传入分页参数时才拼查询串，避免改变旧行为
    final Map<String, dynamic>? query = (limit != null || offset != null)
        ? <String, dynamic>{
            if (limit != null) 'limit': limit,
            if (offset != null) 'offset': offset,
          }
        : null;
    final List<dynamic> data = await _apiClient.get<List<dynamic>>(
      '/orders',
      queryParameters: query,
    );
    final List<Order> orders = <Order>[];
    for (final Object? element in data) {
      if (element is Map) {
        orders.add(Order.fromJson(Map<String, dynamic>.from(element)));
      }
    }
    return orders;
  }
}
