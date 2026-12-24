import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/cart_item.dart';
import '../../routes/app_routes.dart';
import 'cart_controller.dart';

/// 购物车页面（底部导航第 2 个 Tab）
///
/// 展示服务端购物车：增减数量、移除、清空、小计/合计、失效菜品提示。
/// 有失效菜品（下架或已删除）时禁止结算，先让用户移除。
class CartPage extends StatelessWidget {
  /// 构造购物车页面
  const CartPage({super.key});

  /// 构建页面
  @override
  Widget build(BuildContext context) {
    final CartController controller = Get.find<CartController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('购物车'),
        actions: <Widget>[
          // 空车时不显示「清空」按钮
          Obx(() {
            if (controller.items.isEmpty) {
              return const SizedBox.shrink();
            }
            return TextButton(
              onPressed: controller.isMutating.value
                  ? null
                  : () => _confirmClear(controller),
              child: const Text('清空'),
            );
          }),
        ],
      ),
      // body 始终保持固定的 Column 结构，状态变化只替换 Expanded 内部内容，
      // 避免 Obx 在 IndexedStack 中频繁替换根布局导致渲染对象失配。
      body: Column(
        children: <Widget>[
          Expanded(
            child: Obx(() {
              // 首次加载且无旧数据：整页 loading
              if (controller.isLoading.value && controller.items.isEmpty) {
                return const Center(
                  child: CircularProgressIndicator(color: AppTheme.brandGreen),
                );
              }
              // 加载失败且无数据：错误提示 + 重试
              if (controller.errorMessage.value.isNotEmpty &&
                  controller.items.isEmpty) {
                return _buildErrorState(controller);
              }
              // 空车
              if (controller.items.isEmpty) {
                return _buildEmptyState();
              }
              // 正常：条目列表（底部结算栏独立于列表）
              return ListView.separated(
                padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
                itemCount: controller.items.length,
                separatorBuilder: (BuildContext context, int index) =>
                    SizedBox(height: 10.h),
                itemBuilder: (BuildContext context, int index) =>
                    _buildItem(context, controller.items[index], controller),
              );
            }),
          ),
          // 空车时隐藏底部结算栏；有数据时展示合计与去结算
          Obx(() {
            if (controller.items.isEmpty) {
              return const SizedBox.shrink();
            }
            return _buildCheckoutBar(context, controller);
          }),
        ],
      ),
    );
  }

  /// 构建单条购物车条目
  ///
  /// 失效条目展示灰底提示与移除按钮；正常条目展示图片、价格、步进器与小计。
  Widget _buildItem(
    BuildContext context,
    CartItem item,
    CartController controller,
  ) {
    if (item.invalid || item.dish == null) {
      return _buildInvalidItem(context, item, controller);
    }

    final int? stock = item.dish!.stock;
    final bool reachedStock = stock != null && item.quantity >= stock;

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // 菜品图片：加载失败时用占位图标，避免破图
          ClipRRect(
            borderRadius: BorderRadius.circular(8.r),
            child: SizedBox(
              width: 76.w,
              height: 76.w,
              child:
                  item.dish!.image == null || item.dish!.image!.trim().isEmpty
                  ? _imagePlaceholder()
                  : Image.network(
                      item.dish!.image!,
                      fit: BoxFit.cover,
                      errorBuilder:
                          (
                            BuildContext context,
                            Object error,
                            StackTrace? stack,
                          ) => _imagePlaceholder(),
                    ),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.dish!.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  item.priceWithUnitText,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppTheme.textSecondary,
                  ),
                ),
                if (item.specText.isNotEmpty) ...<Widget>[
                  SizedBox(height: 2.h),
                  Text(
                    item.specText,
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
                SizedBox(height: 8.h),
                Row(
                  children: <Widget>[
                    _stepperButton(
                      icon: Icons.remove_circle_outline,
                      enabled: !controller.isMutating.value,
                      onTap: () => _changeQuantity(controller, item, -1),
                    ),
                    SizedBox(width: 6.w),
                    Text(
                      '${item.quantity}',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    SizedBox(width: 6.w),
                    _stepperButton(
                      icon: Icons.add_circle_outline,
                      // 库存可空表示不限；达到库存时禁用「+」
                      enabled: !controller.isMutating.value && !reachedStock,
                      onTap: () => _changeQuantity(controller, item, 1),
                    ),
                    SizedBox(width: 8.w),
                    // 小计放 Expanded + FittedBox：空间不足时等比缩小，
                    // 极窄屏/大字号下也不会把这一行横向撑破
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          item.lineTotalText,
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.brandGreen,
                          ),
                        ),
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

  /// 构建失效菜品条目（下架 / 已删除）
  Widget _buildInvalidItem(
    BuildContext context,
    CartItem item,
    CartController controller,
  ) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.remove_shopping_cart_outlined,
            size: 28.r,
            color: AppTheme.textSecondary,
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.dish?.name ?? '菜品 #${item.dishId}',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppTheme.textSecondary,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  item.invalidHint,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            color: AppTheme.textSecondary,
            onPressed: controller.isMutating.value
                ? null
                : () => _remove(controller, item.dishId),
          ),
        ],
      ),
    );
  }

  /// 步进器圆形按钮
  Widget _stepperButton({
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

  /// 图片占位视图
  Widget _imagePlaceholder() {
    return Container(
      color: const Color(0xFFF2F3F5),
      alignment: Alignment.center,
      child: Icon(
        Icons.restaurant_menu_outlined,
        size: 28.r,
        color: AppTheme.textSecondary,
      ),
    );
  }

  /// 改数量：减到 0 时控制器会自动转为移除
  Future<void> _changeQuantity(
    CartController controller,
    CartItem item,
    int delta,
  ) async {
    final String? error = await controller.setQuantity(
      item.dishId,
      item.quantity + delta,
    );
    if (error != null) {
      Get.snackbar('操作失败', error);
    }
  }

  /// 移除条目
  Future<void> _remove(CartController controller, int dishId) async {
    final String? error = await controller.removeItem(dishId);
    if (error != null) {
      Get.snackbar('移除失败', error);
    }
  }

  /// 清空购物车二次确认
  void _confirmClear(CartController controller) {
    Get.dialog<void>(
      AlertDialog(
        title: const Text('清空购物车'),
        content: const Text('确定要清空当前购物车吗？'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Get.back<void>(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              Get.back<void>();
              _clear(controller);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 执行清空
  Future<void> _clear(CartController controller) async {
    final String? error = await controller.clearCart();
    if (error != null) {
      Get.snackbar('清空失败', error);
    }
  }

  /// 空车占位
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.shopping_cart_outlined,
              size: 64.r,
              color: AppTheme.textSecondary,
            ),
            SizedBox(height: 12.h),
            Text(
              '购物车还是空的',
              style: TextStyle(fontSize: 16.sp, color: AppTheme.textPrimary),
            ),
            SizedBox(height: 8.h),
            Text(
              '去首页挑点新鲜的吧',
              style: TextStyle(fontSize: 13.sp, color: AppTheme.textSecondary),
            ),
            SizedBox(height: 20.h),
            FilledButton(
              onPressed: () => Get.offAllNamed(AppRoutes.home),
              child: const Text('去逛逛'),
            ),
          ],
        ),
      ),
    );
  }

  /// 加载失败占位
  Widget _buildErrorState(CartController controller) {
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
              controller.errorMessage.value,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.sp, color: AppTheme.textSecondary),
            ),
            SizedBox(height: 16.h),
            FilledButton(
              onPressed: controller.loadCart,
              child: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }

  /// 底部合计与结算按钮
  Widget _buildCheckoutBar(BuildContext context, CartController controller) {
    return SafeArea(
      // body 上方已有 AppBar，这里只需要处理底部安全区
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 12.h),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: Offset(0, -2.h),
            ),
          ],
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Obx(() {
                    if (controller.hasInvalid) {
                      return Text(
                        '有 ${controller.invalidCount.value} 件失效菜品，请先移除',
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      );
                    }
                    return Text(
                      AppConfig.isIntegrationBuild
                          ? '接口联调数据 · 不产生真实交易'
                          : '共 ${controller.totalQuantity.value} 件',
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: AppTheme.textSecondary,
                      ),
                    );
                  }),
                  Obx(
                    () => Text(
                      AppConfig.isIntegrationBuild
                          ? '测试数据合计 ${controller.totalAmountText}'
                          : '合计 ${controller.totalAmountText}',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.brandGreen,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Obx(
              () => FilledButton(
                onPressed:
                    controller.isEmpty ||
                        controller.hasInvalid ||
                        controller.isMutating.value
                    ? null
                    : () => Get.toNamed(AppRoutes.checkout),
                child: Text(AppConfig.isIntegrationBuild ? '提交测试订单' : '去结算'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
