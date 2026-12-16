import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_loading_indicator.dart';
import '../../data/models/order.dart';
import '../../routes/app_routes.dart';
import 'order_controller.dart';

/// 「我的订单」页面
///
/// 展示当前登录用户提交过的订单（按时间倒序，分页加载，每页 10 条）：
/// 订单号、状态、菜品明细快照、收货信息快照（收货人/电话/地址）、
/// 送达时间、备注、下单时间与合计金额；
/// 已取消订单额外醒目展示管理端填写的拒单原因。
/// 交互：下拉刷新重置第一页，上拉到底部自动加载下一页；
/// 下拉/上拉指示区统一使用「动效 logo + 文字描述」的品牌动效指示器。
/// 订单状态由管理端处理，刷新后可看到最新状态。
class OrderListPage extends StatefulWidget {
  /// 构造我的订单页面
  const OrderListPage({super.key});

  /// 创建页面状态
  @override
  State<OrderListPage> createState() => _OrderListPageState();
}

/// 我的订单页面状态
class _OrderListPageState extends State<OrderListPage> {
  /// 首次进入页面时清空旧缓存并拉取第一页订单（只加载 10 条）
  ///
  /// OrderController 是全局常驻单例，可能残留上次浏览时上拉加载的多页数据，
  /// 因此传 reset: true 先清空并展示整页动效加载态，保证进入页面只展示第一页；
  /// 同时保证结算成功后或管理端改状态后进入页面看到的是最新数据。
  @override
  void initState() {
    super.initState();
    Get.find<OrderController>().loadOrders(reset: true);
  }

  /// 滚动通知处理：用户明确上拉越过列表底部时触发加载下一页
  ///
  /// 只响应手指拖拽产生的事件（dragDetails 非空），普通惯性滑到底部不会自动加载；
  /// 同时兼容两种滚动物理：
  /// - 回弹物理（BouncingScrollPhysics）：越过底部时 pixels 会超过 maxScrollExtent，
  ///   通过 ScrollUpdateNotification 判断超出距离达到 24 像素后触发；
  /// - 钳制物理（ClampingScrollPhysics）：拖拽到边界继续拉会发出 OverscrollNotification，
  ///   根据 overscroll > 0 触发。
  /// 这样用户需先滑到底部看到「上拉加载更多订单」的动效提示，再继续上拉才加载。
  /// 是否可加载（未在加载、还有更多、非空列表）由 OrderController.loadMore 内部判断。
  bool _onScrollNotification(
    ScrollNotification notification,
    OrderController controller,
  ) {
    if (notification.depth != 0) {
      return false;
    }
    if (notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null &&
        notification.metrics.extentAfter <= 0 &&
        notification.metrics.pixels - notification.metrics.maxScrollExtent >= 24) {
      controller.loadMore();
    } else if (notification is OverscrollNotification &&
        notification.dragDetails != null &&
        notification.metrics.extentAfter <= 0 &&
        notification.overscroll > 0) {
      controller.loadMore();
    }
    return false;
  }

  /// 构建页面
  @override
  Widget build(BuildContext context) {
    final OrderController controller = Get.find<OrderController>();

    return Scaffold(
      appBar: AppBar(title: const Text('我的订单')),
      body: Obx(() {
        // 首次加载且无旧数据：整页「动效 logo + 文字」加载态
        if (controller.isLoading.value &&
            !controller.hasLoaded.value &&
            controller.orders.isEmpty) {
          return const Center(
            child: BrandLoadingIndicator(text: '正在加载订单…', logoSize: 44),
          );
        }
        // 加载失败且无数据：错误提示 + 重试
        if (controller.errorMessage.value.isNotEmpty &&
            controller.orders.isEmpty) {
          return _buildErrorState(controller);
        }
        // 暂无订单
        if (controller.orders.isEmpty) {
          return _buildEmptyState(controller);
        }
        // 正常：分页订单列表（下拉刷新第一页 + 上拉加载下一页）
        return _buildOrderList(controller);
      }),
    );
  }

  /// 构建订单分页列表
  ///
  /// 使用 CustomScrollView 组合：
  /// - 顶部 CupertinoSliverRefreshControl：下拉刷新，指示区展示动效 logo + 文字；
  /// - 中间 SliverList：订单卡片；
  /// - 底部 SliverToBoxAdapter：上拉加载更多 footer（加载中/失败重试/没有更多）。
  Widget _buildOrderList(OrderController controller) {
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) =>
          _onScrollNotification(notification, controller),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: <Widget>[
          _buildRefreshSlot(controller),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
            sliver: SliverList.builder(
              itemCount: controller.orders.length,
              itemBuilder: (BuildContext context, int index) => Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: _buildOrderCard(controller.orders[index]),
              ),
            ),
          ),
          SliverToBoxAdapter(child: _buildLoadMoreFooter(controller)),
        ],
      ),
    );
  }

  /// 构建下拉刷新 sliver
  ///
  /// [CupertinoSliverRefreshControl] 支持自定义刷新指示区 builder，
  /// 用它把默认菊花替换为「动效 logo + 文字描述」的 [BrandLoadingIndicator]。
  Widget _buildRefreshSlot(OrderController controller) {
    return CupertinoSliverRefreshControl(
      onRefresh: controller.loadOrders,
      refreshTriggerPullDistance: 72.h,
      refreshIndicatorExtent: 56.h,
      builder: (
        BuildContext context,
        RefreshIndicatorMode refreshState,
        double pulledExtent,
        double refreshTriggerPullDistance,
        double refreshIndicatorExtent,
      ) {
        return _buildRefreshIndicator(
          refreshState,
          pulledExtent,
          refreshTriggerPullDistance,
        );
      },
    );
  }

  /// 根据下拉状态生成刷新指示区内容（动效 logo + 对应阶段的文字描述）
  ///
  /// - 未拉够阈值：文字「下拉刷新订单」，logo 静态；
  /// - 拉够阈值/松手待刷新：文字「松手刷新订单」，logo 开始动效；
  /// - 正在刷新：文字「正在刷新订单…」，logo 持续动效；
  /// - 刷新完成回弹：文字「刷新完成」，logo 静态。
  Widget _buildRefreshIndicator(
    RefreshIndicatorMode refreshState,
    double pulledExtent,
    double refreshTriggerPullDistance,
  ) {
    final bool armed = pulledExtent >= refreshTriggerPullDistance;
    String text;
    bool animate;
    switch (refreshState) {
      case RefreshIndicatorMode.inactive:
        text = '下拉刷新订单';
        animate = false;
      case RefreshIndicatorMode.drag:
        text = armed ? '松手刷新订单' : '下拉刷新订单';
        animate = armed;
      case RefreshIndicatorMode.armed:
        text = '松手刷新订单';
        animate = true;
      case RefreshIndicatorMode.refresh:
        text = '正在刷新订单…';
        animate = true;
      case RefreshIndicatorMode.done:
        text = '刷新完成';
        animate = false;
    }
    return Center(
      child: BrandLoadingIndicator(
        text: text,
        logoSize: 26,
        animate: animate,
        compact: true,
      ),
    );
  }

  /// 构建列表底部的上拉加载更多 footer（动效 logo + 文字描述）
  ///
  /// 四种状态：
  /// - 正在加载更多：动效 logo +「正在加载更多订单…」；
  /// - 加载失败：静态 logo + 错误文案，整块可点击重试；
  /// - 已无更多：静态 logo +「没有更多订单了」；
  /// - 还有更多：动效 logo +「上拉加载更多订单」，也支持点击触发加载。
  Widget _buildLoadMoreFooter(OrderController controller) {
    final Widget content;
    if (controller.isLoadingMore.value) {
      content = const BrandLoadingIndicator(
        text: '正在加载更多订单…',
        logoSize: 30,
      );
    } else if (controller.loadMoreError.value.isNotEmpty) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: controller.loadMore,
        child: BrandLoadingIndicator(
          text: controller.loadMoreError.value,
          logoSize: 30,
          animate: false,
        ),
      );
    } else if (!controller.hasMore.value) {
      content = const BrandLoadingIndicator(
        text: '没有更多订单了',
        logoSize: 26,
        animate: false,
        compact: true,
      );
    } else {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: controller.loadMore,
        child: const BrandLoadingIndicator(
          text: '上拉加载更多订单',
          logoSize: 26,
          animate: true,
          compact: true,
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 18.h),
      child: Center(child: content),
    );
  }

  /// 构建单个订单卡片
  ///
  /// 顶部为订单号与状态标签，中间展示菜品明细快照，
  /// 底部展示送达时间、备注（如有）、下单时间与合计金额。
  Widget _buildOrderCard(Order order) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // 订单号 + 状态标签
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '订单 #${order.id}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              _buildStatusTag(order),
            ],
          ),
          // 已取消订单：在明细上方醒目展示管理端填写的拒单原因
          if (order.hasCancelReason) ...<Widget>[
            SizedBox(height: 10.h),
            _buildCancelReasonBanner(order.cancelReasonText),
          ],
          SizedBox(height: 10.h),
          // 菜品明细（下单时的名称与单价快照）
          if (order.items.isEmpty)
            Text(
              '暂无菜品明细',
              style: TextStyle(
                fontSize: 12.sp,
                color: AppTheme.textSecondary,
              ),
            )
          else
            for (final OrderLine line in order.items)
              Padding(
                padding: EdgeInsets.only(bottom: 4.h),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${line.dishName} ×${line.quantity}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      line.lineTotalText,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
          SizedBox(height: 6.h),
          Divider(height: 1, thickness: 1, color: const Color(0xFFF2F3F5)),
          SizedBox(height: 8.h),
          // 收货信息（下单时的地址快照，地址后续改动不影响这里）
          if (order.shippingReceiver.isNotEmpty)
            _buildInfoRow(
              '收货人',
              '${order.shippingReceiver}  ${order.shippingPhone}',
            ),
          if (order.shippingAddress.isNotEmpty)
            _buildInfoRow('收货地址', order.shippingAddress),
          _buildInfoRow('送达时间', order.deliveryTime),
          if (order.remark != null && order.remark!.trim().isNotEmpty)
            _buildInfoRow('备注', order.remark!.trim()),
          SizedBox(height: 8.h),
          // 下单时间 + 合计金额
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Text(
                  order.createdAtText.isEmpty
                      ? ''
                      : '下单时间 ${order.createdAtText}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                '合计 ${order.totalAmountText}',
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.brandGreen,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建拒单原因提示条（已取消订单专用）。
  ///
  /// 使用浅红背景 + 红色图标/文字，让用户在一张订单卡片中一眼看到被拒原因；
  /// 原因文本允许多行展示，避免长原因被截断。
  Widget _buildCancelReasonBanner(String reason) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: const Color(0xFFFFCCC0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.info_outline,
            size: 16.r,
            color: const Color(0xFFF53F3F),
          ),
          SizedBox(width: 6.w),
          Expanded(
            child: Text(
              '拒单原因：$reason',
              style: TextStyle(
                fontSize: 12.sp,
                height: 1.5,
                color: const Color(0xFFF53F3F),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建订单信息行（左侧灰色标签 + 右侧内容）
  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 4.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 12.sp,
              color: AppTheme.textSecondary,
            ),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.sp,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建订单状态标签
  ///
  /// 不同状态使用不同主题色，背景为对应颜色的浅色透明态。
  Widget _buildStatusTag(Order order) {
    final Color color = _statusColor(order.status);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        order.statusLabel,
        style: TextStyle(
          fontSize: 11.sp,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  /// 根据订单状态返回对应的主题色
  Color _statusColor(String status) {
    switch (status) {
      case 'PENDING':
        return const Color(0xFFFA8C16);
      case 'ACCEPTED':
        return const Color(0xFF1677FF);
      case 'PREPARING':
        return const Color(0xFF722ED1);
      case 'DELIVERING':
        return AppTheme.brandGreen;
      case 'COMPLETED':
        return const Color(0xFF52C41A);
      case 'CANCELLED':
        return AppTheme.textSecondary;
      default:
        return AppTheme.textSecondary;
    }
  }

  /// 构建可下拉刷新的占位页
  ///
  /// 空列表/加载失败时也要支持下拉刷新：用 CustomScrollView +
  /// CupertinoSliverRefreshControl（与正常列表共用同一套动效 logo 刷新指示区），
  /// SliverFillRemaining 撑满剩余高度让占位内容居中且始终可滚动。
  Widget _buildRefreshablePlaceholder(
    OrderController controller,
    Widget child,
  ) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: <Widget>[
        _buildRefreshSlot(controller),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 32.w),
              child: child,
            ),
          ),
        ),
      ],
    );
  }

  /// 空订单占位
  Widget _buildEmptyState(OrderController controller) {
    return _buildRefreshablePlaceholder(
      controller,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.receipt_long_outlined,
            size: 64.r,
            color: AppTheme.textSecondary,
          ),
          SizedBox(height: 12.h),
          Text(
            '还没有订单',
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
    );
  }

  /// 加载失败占位
  Widget _buildErrorState(OrderController controller) {
    return _buildRefreshablePlaceholder(
      controller,
      Column(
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
            onPressed: controller.loadOrders,
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }
}
