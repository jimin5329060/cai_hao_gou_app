import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/user_avatar.dart';
import '../../data/models/dish.dart';
import '../auth/auth_controller.dart';
import '../cart/cart_controller.dart';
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
      // 退出登录已移到「我的」页面，首页只保留品牌标题
      appBar: AppBar(title: const Text('菜好购')),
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
      padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 8.h),
      child: Obx(() {
        final String name = auth.currentUser.value?.displayName ?? '未登录';
        final String phone = auth.currentUser.value?.phone ?? '';
        final bool isAdmin = auth.currentUser.value?.isAdmin ?? false;
        return Container(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 20.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
          ),
          child: Row(
            children: <Widget>[
              // 头像：有头像地址显示上传的头像，否则用昵称首字占位
              UserAvatar(
                name: name,
                avatarUrl: auth.currentUser.value?.avatar,
                size: 52,
              ),
              SizedBox(width: 14.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      isAdmin ? '$phone · 管理员' : phone,
                      style: TextStyle(
                        fontSize: 13.sp,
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
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 8.h),
      child: Text(
        '今日新鲜',
        style: TextStyle(
          fontSize: 16.sp,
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
      if (controller.errorMessage.value.isNotEmpty &&
          controller.dishes.isEmpty) {
        // 加载失败且无旧数据：展示错误 + 重试按钮
        return SliverFillRemaining(
          hasScrollBody: false,
          child: _buildErrorState(controller.errorMessage.value, controller),
        );
      }
      if (controller.dishes.isEmpty) {
        // 暂无菜品
        return SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Text(
              '暂无上架菜品，下拉刷新试试',
              style: TextStyle(
                fontSize: 14.sp,
                color: AppTheme.textSecondary,
              ),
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
      padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 24.h),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12.w,
          mainAxisSpacing: 12.h,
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
  /// 上部图片（网络加载，失败显示占位图标），下部名称/分类与克重/
  /// 带单位的价格/库存。
  Widget _buildDishCard(Dish dish) {
    // 副标题行：分类与克重合并展示，例如「蔬菜 · 约300g/份」
    final String subtitle = <String>[
      if (dish.category != null && dish.category!.trim().isNotEmpty)
        dish.category!.trim(),
      if (dish.specText.isNotEmpty) dish.specText,
    ].join(' · ');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // 菜品图片区
          Expanded(child: _buildDishImage(dish.image)),
          // 文字信息区
          Padding(
            padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 12.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  dish.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                if (subtitle.isNotEmpty) ...<Widget>[
                  SizedBox(height: 4.h),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
                SizedBox(height: 8.h),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    // 价格 + 单位（如 ¥40.00/斤）：空间不足时等比缩小而不是省略截断，
                    // 确保「多少钱」始终完整显示，不被右侧库存文字挤成 "¥40.00..."
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          dish.priceWithUnitText,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.brandGreen,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Text(
                      dish.stockText,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10.h),
                _buildCartControl(dish),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建菜品卡片底部的加购/数量控件
  ///
  /// 数量来自服务端购物车，由 CartController 的响应式列表驱动；
  /// 请求进行中禁用按钮防止重复提交；已售罄或达到库存上限时禁用加购。
  Widget _buildCartControl(Dish dish) {
    final CartController cart = Get.find<CartController>();

    return Obx(() {
      final int quantity = cart.quantityOf(dish.id);
      final bool busy = cart.isMutating.value;
      final bool soldOut = dish.stock != null && dish.stock! <= 0;

      if (quantity == 0) {
        return SizedBox(
          width: double.infinity,
          height: 30.h,
          child: FilledButton.tonal(
            onPressed: busy || soldOut ? null : () => _addToCart(cart, dish),
            style: FilledButton.styleFrom(
              padding: EdgeInsets.symmetric(vertical: 4.h),
              textStyle: TextStyle(fontSize: 12.sp),
            ),
            child: Text(soldOut ? '已售罄' : '加入购物车'),
          ),
        );
      }

      final bool reachedStock = dish.stock != null && quantity >= dish.stock!;
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          _cartCircleButton(
            icon: Icons.remove_circle_outline,
            enabled: !busy,
            onTap: () => _changeCartQuantity(cart, dish.id, quantity - 1),
          ),
          Text(
            '$quantity',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          _cartCircleButton(
            icon: Icons.add_circle_outline,
            enabled: !busy && !reachedStock,
            onTap: () => _changeCartQuantity(cart, dish.id, quantity + 1),
          ),
        ],
      );
    });
  }

  /// 购物车步进器的圆形小按钮
  Widget _cartCircleButton({
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 30.w,
      height: 30.w,
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        icon: Icon(icon, size: 22.r, color: AppTheme.brandGreen),
        onPressed: enabled ? onTap : null,
      ),
    );
  }

  /// 加购一份并提示失败原因
  Future<void> _addToCart(CartController cart, Dish dish) async {
    final String? error = await cart.addDish(dish);
    if (error != null) {
      Get.snackbar('加购失败', error);
    }
  }

  /// 修改数量；减到 0 时控制器会自动转为移除
  Future<void> _changeCartQuantity(
    CartController cart,
    int dishId,
    int quantity,
  ) async {
    final String? error = await cart.setQuantity(dishId, quantity);
    if (error != null) {
      Get.snackbar('操作失败', error);
    }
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
      errorBuilder:
          (BuildContext context, Object error, StackTrace? stackTrace) =>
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
      child: Icon(
        Icons.restaurant_menu_outlined,
        size: 40.r,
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
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.cloud_off_outlined,
              size: 48.r,
              color: AppTheme.textSecondary,
            ),
            SizedBox(height: 12.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.sp,
                color: AppTheme.textSecondary,
              ),
            ),
            SizedBox(height: 16.h),
            FilledButton(
              onPressed: controller.loadDishes,
              child: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }
}
