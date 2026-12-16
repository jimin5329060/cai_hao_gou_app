import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/cart.dart';
import '../../data/models/cart_item.dart';
import '../../data/models/dish.dart';
import '../../data/models/order.dart';
import '../../data/services/cart_service.dart';

/// 购物车控制器（全局常驻单例）
///
/// 职责：
/// 1. 保存当前账号购物车状态 [items] 与后端实时汇总（件数/金额/失效数）
/// 2. 加购、改数量、删除、清空、结算的请求调度与错误提示
/// 3. 响应登录态变化：登录后自动拉取该账号购物车，退出登录后清空本地状态
///
/// 购物车数据存服务端，本地只保留当前展示用的副本；同一账号换设备也能看到。
class CartController extends GetxController {
  /// 构造控制器
  ///
  /// [service] 由 InitialBinding 注入。
  CartController(this._service);

  /// 购物车接口服务
  final CartService _service;

  /// 当前购物车条目
  final RxList<CartItem> items = <CartItem>[].obs;

  /// 有效菜品总件数（用于底部导航角标）
  final RxInt totalQuantity = 0.obs;

  /// 有效菜品合计金额
  final RxDouble totalAmount = 0.0.obs;

  /// 失效条目数（下架或菜品已不存在）
  final RxInt invalidCount = 0.obs;

  /// 是否整页加载中
  final RxBool isLoading = false.obs;

  /// 是否有增删改请求正在进行（防止重复点击）
  final RxBool isMutating = false.obs;

  /// 最近一次错误提示（为空表示无错误）
  final RxString errorMessage = ''.obs;

  /// 最近一次结算成功的订单（结算页读取后弹成功提示）
  final Rx<Order?> lastOrder = Rx<Order?>(null);

  /// 是否有失效菜品
  bool get hasInvalid => invalidCount.value > 0;

  /// 是否空车
  bool get isEmpty => items.isEmpty;

  /// 合计金额展示文本（供购物车页/结算页直接显示）
  String get totalAmountText => '¥${totalAmount.value.toStringAsFixed(2)}';

  /// 读取某菜品在当前购物车中的数量，没有则返回 0
  ///
  /// 在 GetX 的 Obx 中调用会监听 items 变化，首页卡片数量可实时刷新。
  int quantityOf(int dishId) {
    for (final CartItem item in items) {
      if (item.dishId == dishId) {
        return item.quantity;
      }
    }
    return 0;
  }

  /// 登录态变化回调
  ///
  /// 由 InitialBinding 用 ever 监听 AuthController.currentUser 后调用：
  /// - 用户为 null（退出登录/清除登录态）：清空本地购物车副本；
  /// - 用户非 null（登录/注册/冷启动恢复）：拉取该账号的购物车。
  /// 服务端按账号隔离，不清服务端数据，换回账号仍能看到原购物车。
  void onUserChanged(dynamic user) {
    lastOrder.value = null;
    if (user == null) {
      _apply(Cart.empty());
      errorMessage.value = '';
      return;
    }
    loadCart();
  }

  /// 拉取当前账号购物车
  ///
  /// 失败时写入中文提示，不抛异常，避免刷新流程中断。
  Future<void> loadCart() async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final Cart cart = await _service.fetchCart();
      _apply(cart);
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } catch (_) {
      errorMessage.value = '加载购物车失败，请稍后重试';
    } finally {
      isLoading.value = false;
    }
  }

  /// 加购一份菜品
  ///
  /// 返回 null 表示成功；返回字符串为可直接展示的中文错误提示。
  /// 同一菜品服务端会累加数量，库存不足时由后端拒绝。
  Future<String?> addDish(Dish dish) async {
    if (isMutating.value) {
      return null;
    }
    isMutating.value = true;
    try {
      final Cart cart = await _service.addItem(dish.id);
      _apply(cart);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '加入购物车失败，请稍后重试';
    } finally {
      isMutating.value = false;
    }
  }

  /// 覆盖式设置菜品数量（首页/购物车页步进器共用）
  ///
  /// [quantity] 为最终数量；<= 0 时视为移除该菜品。
  Future<String?> setQuantity(int dishId, int quantity) async {
    if (quantity <= 0) {
      return removeItem(dishId);
    }
    if (isMutating.value) {
      return null;
    }
    isMutating.value = true;
    try {
      final Cart cart = await _service.setQuantity(dishId, quantity);
      _apply(cart);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '修改数量失败，请稍后重试';
    } finally {
      isMutating.value = false;
    }
  }

  /// 移除某菜品（包括已下架的失效菜品）
  Future<String?> removeItem(int dishId) async {
    if (isMutating.value) {
      return null;
    }
    isMutating.value = true;
    try {
      final Cart cart = await _service.removeItem(dishId);
      _apply(cart);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '移除失败，请稍后重试';
    } finally {
      isMutating.value = false;
    }
  }

  /// 清空当前账号购物车
  Future<String?> clearCart() async {
    if (isMutating.value) {
      return null;
    }
    isMutating.value = true;
    try {
      final Cart cart = await _service.clear();
      _apply(cart);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '清空失败，请稍后重试';
    } finally {
      isMutating.value = false;
    }
  }

  /// 从购物车结算下单
  ///
  /// 后端在同一事务里生成订单并清空购物车；这里成功后直接把本地副本置空。
  /// 返回 null 表示成功，可通过 [lastOrder] 读取订单号与金额。
  /// [addressId] 为选中的收货地址 id（必填，由结算页校验后传入）。
  Future<String?> checkout({
    required String deliveryTime,
    required int addressId,
    String? remark,
  }) async {
    if (isMutating.value) {
      return null;
    }
    isMutating.value = true;
    try {
      final Order order = await _service.checkout(
        deliveryTime: deliveryTime,
        addressId: addressId,
        remark: remark,
      );
      lastOrder.value = order;
      _apply(Cart.empty());
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '下单失败，请稍后重试';
    } finally {
      isMutating.value = false;
    }
  }

  /// 用服务端返回的购物车覆盖本地状态
  void _apply(Cart cart) {
    items.assignAll(cart.items);
    totalQuantity.value = cart.totalQuantity;
    totalAmount.value = cart.totalAmount;
    invalidCount.value = cart.invalidCount;
    errorMessage.value = '';
  }
}
