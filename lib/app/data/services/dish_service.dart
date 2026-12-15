import '../../core/network/api_client.dart';
import '../models/dish.dart';

/// 菜品接口服务
///
/// 封装后端 `/api/v1/dishes` 的读取，只负责「发请求 + 解析返回」，
/// 不持有列表状态、不做刷新调度（这些由 HomeController 决定）。
///
/// 该接口无需登录即可访问（浏览菜单不强制登录），
/// 因此不依赖 TokenStorage，直接走 ApiClient 即可。
class DishService {
  /// 构造菜品服务
  ///
  /// [apiClient] 由 GetX 注入，全局复用同一个 Dio 实例。
  DishService(this._apiClient);

  /// 网络客户端
  final ApiClient _apiClient;

  /// 获取全部已上架菜品
  ///
  /// 调用 `GET /api/v1/dishes`，后端按上架时间倒序返回 `List[DishOut]`。
  /// 这里把每个 JSON 元素解析为 [Dish]；失败时由 [ApiClient] 抛出 ApiException，
  /// 交给调用方（Controller）统一处理并提示用户。
  Future<List<Dish>> listDishes() async {
    final List<dynamic> data = await _apiClient.get<List<dynamic>>('/dishes');
    return data
        .whereType<Map<String, dynamic>>()
        .map((Map<String, dynamic> json) => Dish.fromJson(json))
        .toList();
  }
}
