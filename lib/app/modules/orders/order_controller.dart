import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/order.dart';
import '../../data/services/order_service.dart';

/// 「我的订单」控制器（全局常驻单例）
///
/// 职责：
/// 1. 保存当前登录用户的订单列表 [orders]、加载态 [isLoading] 与错误提示 [errorMessage]
/// 2. 提供 [loadOrders] 拉取/刷新订单列表（页面首次进入、下拉刷新、结算成功后调用）
/// 3. 响应登录态变化：切换账号或退出登录时清空旧账号订单，避免串号展示
///
/// 订单数据来自服务端，App 不缓存到本地；订单状态由管理端修改后，
/// 用户重新进入订单页或下拉刷新即可看到最新状态。
class OrderController extends GetxController {
  /// 构造控制器
  ///
  /// [service] 由 InitialBinding 注入。
  OrderController(this._service);

  /// 订单接口服务
  final OrderService _service;

  /// 当前账号的订单列表（后端按创建时间倒序返回）
  final RxList<Order> orders = <Order>[].obs;

  /// 是否正在加载订单列表
  final RxBool isLoading = false.obs;

  /// 最近一次加载失败提示（为空表示无错误）
  final RxString errorMessage = ''.obs;

  /// 登录态变化回调
  ///
  /// 由 InitialBinding 用 ever 监听 AuthController.currentUser 后调用：
  /// 退出登录或切换账号时清空旧账号订单与错误提示，
  /// 下次进入「我的订单」时会重新向服务端拉取当前账号数据。
  void onUserChanged(dynamic user) {
    orders.clear();
    errorMessage.value = '';
    isLoading.value = false;
  }

  /// 拉取当前登录用户的订单列表
  ///
  /// 失败时写入中文错误提示，不抛出异常，避免 RefreshIndicator 等流程中断；
  /// 已有旧列表时保留旧数据，仅展示错误提示由页面自行决定。
  Future<void> loadOrders() async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final List<Order> result = await _service.fetchMyOrders();
      orders.assignAll(result);
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } catch (_) {
      errorMessage.value = '加载订单失败，请稍后重试';
    } finally {
      isLoading.value = false;
    }
  }
}
