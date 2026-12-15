import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/dish.dart';
import '../../data/services/dish_service.dart';

/// 首页（菜品列表）控制器
///
/// 负责菜品列表的全部状态与刷新调度：
/// 1. [dishes]：当前展示的菜品列表，页面用 Obx 监听自动刷新
/// 2. [isLoading]：首次整页加载（显示全屏 loading）
/// 3. [isRefreshing]：下拉刷新（显示 RefreshIndicator 转圈，保留旧列表）
/// 4. [errorMessage]：加载失败提示，页面据此展示「重试」态
///
/// 后续接入 MQTT 时，只需在收到 dish/update 消息后调用 [refreshDishes] 即可，
/// 刷新逻辑集中在这里，页面与通知源都无需改动。
class HomeController extends GetxController {
  /// 构造控制器
  ///
  /// [dishService] 由 InitialBinding 注入。
  HomeController(this._dishService);

  /// 菜品接口服务
  final DishService _dishService;

  /// 当前菜品列表
  final RxList<Dish> dishes = <Dish>[].obs;

  /// 是否首次整页加载中
  final RxBool isLoading = false.obs;

  /// 是否下拉刷新中
  final RxBool isRefreshing = false.obs;

  /// 加载失败提示（为空表示无错误）
  final RxString errorMessage = ''.obs;

  /// 控制器就绪后自动拉取一次菜品
  ///
  /// GetX 在页面 build 完成后调用，适合发起首次网络请求。
  @override
  void onReady() {
    super.onReady();
    loadDishes();
  }

  /// 首次加载菜品
  ///
  /// 打开整页 loading，清空上一次的错误提示，成功后替换列表。
  /// 供 onReady 与页面的「重试」按钮调用。
  Future<void> loadDishes() async {
    isLoading.value = true;
    errorMessage.value = '';
    await _fetch();
    isLoading.value = false;
  }

  /// 下拉刷新菜品
  ///
  /// 与首次加载不同：不显示整页 loading，保留旧列表直到新数据返回，
  /// 这样刷新过程中用户仍能看到内容（RefreshIndicator 自带转圈提示）。
  /// 返回 Future 供 RefreshIndicator 等待刷新完成后收起动画。
  Future<void> refreshDishes() async {
    isRefreshing.value = true;
    await _fetch();
    isRefreshing.value = false;
  }

  /// 统一的拉取逻辑
  ///
  /// 调用 DishService 拉列表，成功覆盖 [dishes] 并清空错误；
  /// 失败（含网络异常、接口异常）时把中文提示写入 [errorMessage]，
  /// 由页面决定展示重试还是空态。无论成败都不抛出异常，避免刷新流程被中断。
  Future<void> _fetch() async {
    try {
      final List<Dish> result = await _dishService.listDishes();
      dishes.assignAll(result);
      errorMessage.value = '';
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } catch (_) {
      // 兜底：非接口异常（如返回结构异常）统一给一条可重试的提示
      errorMessage.value = '加载菜品失败，请下拉重试';
    }
  }
}
