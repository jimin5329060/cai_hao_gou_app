import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/order.dart';
import '../../routes/app_routes.dart';
import 'order_controller.dart';

/// 「我的订单」页面
///
/// 展示当前登录用户提交过的全部订单（按时间倒序）：
/// 订单号、状态、菜品明细快照、送达时间、备注、下单时间与合计金额；
/// 已取消订单额外醒目展示管理端填写的拒单原因。
/// 支持下拉刷新；订单状态由管理端处理，刷新后可看到最新状态。
class OrderListPage extends StatefulWidget {
  /// 构造我的订单页面
  const OrderListPage({super.key});

  /// 创建页面状态
  @override
  State<OrderListPage> createState() => _OrderListPageState();
}

/// 我的订单页面状态
class _OrderListPageState extends State<OrderListPage> {
  /// 首次进入页面时主动拉取一次订单列表
  ///
  /// OrderController 是全局常驻单例，页面每次打开都重新拉取，
  /// 保证结算成功后或管理端改状态后进入页面看到的是最新数据。
  @override
  void initState() {
    super.initState();
    Get.find<OrderController>().loadOrders();
  }

  /// 构建页面
  @override
  Widget build(BuildContext context) {
    final OrderController controller = Get.find<OrderController>();

    return Scaffold(
      appBar: AppBar(title: const Text('我的订单')),
      body: Obx(() {
        // 首次加载且无旧数据：整页 loading
        if (controller.isLoading.value && controller.orders.isEmpty) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.brandGreen),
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
        // 正常：订单列表（支持下拉刷新）
        return RefreshIndicator(
          onRefresh: controller.loadOrders,
          color: AppTheme.brandGreen,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
            itemCount: controller.orders.length,
            separatorBuilder: (BuildContext context, int index) =>
                SizedBox(height: 12.h),
            itemBuilder: (BuildContext context, int index) =>
                _buildOrderCard(controller.orders[index]),
          ),
        );
      }),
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
  /// 空列表/加载失败时也要支持下拉刷新，所以用撑满高度的 ListView 包裹内容。
  Widget _buildRefreshablePlaceholder(
    OrderController controller,
    Widget child,
  ) {
    return RefreshIndicator(
      onRefresh: controller.loadOrders,
      color: AppTheme.brandGreen,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(32.w, 140.h, 32.w, 24.h),
        children: <Widget>[child],
      ),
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
