import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/dish.dart';
import '../auth/auth_controller.dart';
import 'home_controller.dart';

/// 首页（菜品列表）
///
/// 登录后展示：顶部用户信息卡 + 菜品网格。
/// 菜品数据由 [HomeController] 提供，首次自动加载、支持下拉刷新；
/// 加载中 / 失败 / 空列表分别有对应占位，避免空白界面。
///
/// 后续「加入购物车」「菜品详情」会挂到菜品卡片上，本期先把浏览链路打通。
class HomePage extends StatelessWidget {
  /// 构造首页
  const HomePage({super.key});

  /// 构建页面
  ///
  /// 通过 Obx 监听控制器状态：列表、加载态、错误信息变化时自动重建对应区域。
  @override
  Widget build(BuildContext context) {
    final AuthController auth = Get.find<AuthController>();
    final HomeController controller = Get.find<HomeController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('菜好购'),
        actions: <Widget>[
          IconButton(
            // 退出登录：先弹确认框，避免误触
            onPressed: () => _confirmLogout(auth),
            icon: const Icon(Icons.logout_rounded, size: 20),
            tooltip: '退出登录',
          ),
        ],
      ),
      // 下拉刷新：触发控制器的 refreshDishes，完成后动画自动收起
      body: RefreshIndicator(
        onRefresh: controller.refreshDishes,
        color: AppTheme.brandGreen,
        child: CustomScrollView(
          slivers: <Widget>[
            // 顶部用户信息卡（随登录态变化刷新）
            SliverToBoxAdapter(child: _buildUserCard(auth)),
            // 区块标题
            SliverToBoxAdapter(child: _buildSectionTitle()),
            // 菜品内容区：根据加载态 / 错误态 / 空态 / 列表态切换
            _buildDishContent(controller),
          ],
        ),
      ),
    );
  }

  /// 构建顶部用户信息卡
  ///
  /// 用 Obx 监听全局登录态，昵称/手机号变化时自动刷新。
  Widget _buildUserCard(AuthController auth) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Obx(() {
        final String name = auth.currentUser.value?.displayName ?? '未登录';
        final String phone = auth.currentUser.value?.phone ?? '';
        final bool isAdmin = auth.currentUser.value?.isAdmin ?? false;
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: <Widget>[
              // 头像占位：用昵称首字展示
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.brandGreen.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  name.isNotEmpty ? name.substring(0, 1) : '菜',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.brandGreen,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAdmin ? '$phone · 管理员' : phone,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  /// 构建菜品区块标题
  Widget _buildSectionTitle() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Text(
        '今日新鲜',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }

  /// 构建菜品内容区
  ///
  /// 状态优先级：首次加载中 → 加载失败 → 空列表 → 菜品网格。
  /// 下拉刷新时不切换整页内容（保留旧列表），仅由 RefreshIndicator 提示。
  Widget _buildDishContent(HomeController controller) {
    return Obx(() {
      if (controller.isLoading.value) {
        // 首次加载：居中转圈
        return const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: CircularProgressIndicator(color: AppTheme.brandGreen),
          ),
        );
      }
      if (controller.errorMessage.value.isNotEmpty && controller.dishes.isEmpty) {
        // 加载失败且无旧数据：展示错误 + 重试按钮
        return SliverFillRemaining(
          hasScrollBody: false,
          child: _buildErrorState(controller.errorMessage.value, controller),
        );
      }
      if (controller.dishes.isEmpty) {
        // 暂无菜品
        return const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Text(
              '暂无上架菜品，下拉刷新试试',
              style: TextStyle(fontSize: 14, color: AppTheme.textSecondary),
            ),
          ),
        );
      }
      // 正常展示菜品网格
      return _buildDishGrid(controller.dishes);
    });
  }

  /// 构建菜品网格
  ///
  /// 两列瀑布式卡片，随屏幕宽度自适应（GridView 自动处理列宽）。
  Widget _buildDishGrid(List<Dish> dishes) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          // 卡片高度相对宽度比例，留出图片+文字空间
          childAspectRatio: 0.78,
        ),
        delegate: SliverChildBuilderDelegate(
          (BuildContext context, int index) => _buildDishCard(dishes[index]),
          childCount: dishes.length,
        ),
      ),
    );
  }

  /// 构建单个菜品卡片
  ///
  /// 上部图片（网络加载，失败显示占位图标），下部名称/分类/描述/价格/库存。
  Widget _buildDishCard(Dish dish) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // 菜品图片区
          Expanded(child: _buildDishImage(dish.image)),
          // 文字信息区
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  dish.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                if (dish.category != null && dish.category!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    dish.category!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      dish.priceText,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.brandGreen,
                      ),
                    ),
                    Text(
                      dish.stockText,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建菜品图片
  ///
  /// 有图片地址时用 Image.network 加载，并叠加一层浅色占位背景；
  /// 地址为 null 或加载失败时显示餐具占位图标，避免破图影响观感。
  Widget _buildDishImage(String? imageUrl) {
    final String? url = imageUrl?.trim();
    if (url == null || url.isEmpty) {
      return _buildImagePlaceholder();
    }
    return Image.network(
      url,
      width: double.infinity,
      fit: BoxFit.cover,
      // 加载中：与占位一致的浅灰底 + 转圈
      loadingBuilder: (BuildContext context, Widget child, dynamic progress) {
        if (progress == null) {
          return child;
        }
        return Container(
          color: const Color(0xFFF2F3F5),
          alignment: Alignment.center,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppTheme.brandGreen.withValues(alpha: 0.5),
          ),
        );
      },
      // 加载失败：回退到占位图标
      errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) =>
          _buildImagePlaceholder(),
    );
  }

  /// 图片占位视图
  ///
  /// 浅灰底 + 餐具图标，用于无图或图片加载失败的场景。
  Widget _buildImagePlaceholder() {
    return Container(
      color: const Color(0xFFF2F3F5),
      alignment: Alignment.center,
      child: const Icon(
        Icons.restaurant_menu_outlined,
        size: 40,
        color: AppTheme.textSecondary,
      ),
    );
  }

  /// 构建加载失败占位
  ///
  /// 展示后端返回的中文错误提示，提供「重试」按钮重新触发首次加载。
  Widget _buildErrorState(String message, HomeController controller) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: AppTheme.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: controller.loadDishes,
              child: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }

  /// 弹出退出确认框
  ///
  /// 确认后调用 [AuthController.logout]，由控制器清本地登录态并回登录页。
  void _confirmLogout(AuthController auth) {
    Get.defaultDialog<void>(
      title: '退出登录',
      middleText: '确定要退出当前账号吗？',
      textCancel: '取消',
      textConfirm: '退出',
      confirmTextColor: Colors.white,
      buttonColor: AppTheme.brandGreen,
      onConfirm: () {
        // 先关闭对话框，再执行退出，避免路由切换时弹窗残留
        Get.back<void>();
        auth.logout();
      },
    );
  }
}
