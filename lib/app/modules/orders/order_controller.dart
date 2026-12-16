import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/order.dart';
import '../../data/services/order_service.dart';

/// 「我的订单」控制器（全局常驻单例）
///
/// 职责：
/// 1. 保存当前登录用户的订单列表 [orders]、分页状态（每页 [pageSize] 条、
///    是否还有更多 [hasMore]、上拉加载中 [isLoadingMore]、上拉失败提示 [loadMoreError]）
/// 2. 提供 [loadOrders] 拉取/刷新第一页订单（页面首次进入、下拉刷新、结算成功后调用）
/// 3. 提供 [loadMore] 上拉加载下一页订单并追加去重
/// 4. 响应登录态变化：切换账号或退出登录时清空旧账号订单与分页状态，避免串号展示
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

  /// 每页加载的订单条数（下拉刷新与上拉加载都按这个数量请求）
  static const int pageSize = 10;

  /// 当前账号的订单列表（后端按创建时间倒序返回）
  final RxList<Order> orders = <Order>[].obs;

  /// 是否正在加载第一页（首次进入/下拉刷新，上拉加载期间不会置为 true）
  final RxBool isLoading = false.obs;

  /// 是否正在上拉加载更多（区别于 [isLoading]，用于底部 footer 展示动效提示）
  final RxBool isLoadingMore = false.obs;

  /// 是否还有下一页可加载（本页返回条数不足 [pageSize] 即视为已到底）
  final RxBool hasMore = true.obs;

  /// 是否已经完成过至少一次第一页加载（用于区分「首次进入整页加载」与「空列表下拉刷新」）
  final RxBool hasLoaded = false.obs;

  /// 最近一次第一页加载失败提示（为空表示无错误）
  final RxString errorMessage = ''.obs;

  /// 最近一次上拉加载失败提示（为空表示无错误，用于底部 footer 展示重试）
  final RxString loadMoreError = ''.obs;

  /// 登录态变化回调
  ///
  /// 由 InitialBinding 用 ever 监听 AuthController.currentUser 后调用：
  /// 退出登录或切换账号时清空旧账号订单、错误提示与分页状态，
  /// 下次进入「我的订单」时会重新向服务端拉取当前账号数据。
  void onUserChanged(dynamic user) {
    orders.clear();
    errorMessage.value = '';
    loadMoreError.value = '';
    isLoading.value = false;
    isLoadingMore.value = false;
    hasMore.value = true;
    hasLoaded.value = false;
  }

  /// 拉取当前登录用户的第一页订单（页面首次进入 / 下拉刷新）
  ///
  /// 请求 `limit=pageSize&offset=0`，成功后整体替换 [orders] 并按返回条数判断是否还有更多。
  /// [reset] 为 true 表示进入页面时的整页刷新：先清空内存里的旧列表（可能包含上次上拉加载的
  /// 多页数据），并重置 hasLoaded 让页面展示整页动效加载态，确保进入后只展示本次的第一页 10 条；
  /// 下拉刷新时 [reset] 为 false，保留旧列表直到响应返回，避免列表闪空。
  /// 失败时写入中文错误提示，不抛出异常，避免刷新动效流程中断。
  Future<void> loadOrders({bool reset = false}) async {
    if (reset) {
      orders.clear();
      hasLoaded.value = false;
      hasMore.value = true;
    }
    isLoading.value = true;
    errorMessage.value = '';
    loadMoreError.value = '';
    try {
      final List<Order> result = await _service.fetchMyOrders(
        limit: pageSize,
        offset: 0,
      );
      orders.assignAll(result);
      // 返回条数达到一页说明后面可能还有数据；不足一页则已到底
      hasMore.value = result.length >= pageSize;
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } catch (_) {
      errorMessage.value = '加载订单失败，请稍后重试';
    } finally {
      isLoading.value = false;
      hasLoaded.value = true;
    }
  }

  /// 上拉加载下一页订单
  ///
  /// 以下情况直接忽略：正在加载第一页、正在加载更多、已无更多数据、列表为空。
  /// 以当前已加载条数作为 offset 请求下一页，并按订单 id 去重后追加，
  /// 避免翻页期间有新订单插入导致重复展示。
  /// 失败时仅写入 [loadMoreError]，已加载的数据保持不动，用户可点击 footer 重试。
  Future<void> loadMore() async {
    if (isLoading.value || isLoadingMore.value || !hasMore.value) {
      return;
    }
    if (orders.isEmpty) {
      return;
    }
    isLoadingMore.value = true;
    loadMoreError.value = '';
    try {
      final List<Order> result = await _service.fetchMyOrders(
        limit: pageSize,
        offset: orders.length,
      );
      // 已有订单 id 集合，用于去重（防止翻页期间数据位移带来重复项）
      final Set<int> existingIds = orders.map((Order o) => o.id).toSet();
      final List<Order> appended = <Order>[
        for (final Order order in result)
          if (existingIds.add(order.id)) order,
      ];
      orders.addAll(appended);
      // 返回条数达到一页且确实有新数据才认为还有下一页；
      // 若本页全是重复项（例如后端尚未升级分页、重复返回同一批数据）则视为已到底，
      // 避免一直显示「上拉加载更多」并重复请求。
      hasMore.value = result.length >= pageSize && appended.isNotEmpty;
    } on ApiException catch (error) {
      loadMoreError.value = error.message;
    } catch (_) {
      loadMoreError.value = '加载更多订单失败，请点击重试';
    } finally {
      isLoadingMore.value = false;
    }
  }
}
