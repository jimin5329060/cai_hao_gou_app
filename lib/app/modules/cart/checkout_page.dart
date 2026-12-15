import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/cart_item.dart';
import '../../routes/app_routes.dart';
import 'cart_controller.dart';
import 'delivery_slots.dart';

/// 确认订单 / 结算页
///
/// 从购物车进入，让用户选择送达时段（下拉）、填写备注（最多 300 字），
/// 确认菜品清单与合计后提交。提交走 CartController.checkout，
/// 后端在同一事务里生成订单并清空购物车。
class CheckoutPage extends StatefulWidget {
  /// 构造结算页
  const CheckoutPage({super.key});

  /// 创建结算页状态
  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

/// 结算页状态
class _CheckoutPageState extends State<CheckoutPage> {
  /// 可选送达时段（按当前时间生成，今天过早的时段会被过滤）
  final List<DeliverySlot> _slots = DeliverySlots.build();

  /// 当前选中的时段提交值
  late String _selectedSlot;

  /// 备注输入框控制器
  final TextEditingController _remarkController = TextEditingController();

  /// 初始化默认选中第一个可选时段
  @override
  void initState() {
    super.initState();
    _selectedSlot = _slots.first.value;
  }

  /// 释放输入框控制器
  @override
  void dispose() {
    _remarkController.dispose();
    super.dispose();
  }

  /// 构建页面
  @override
  Widget build(BuildContext context) {
    final CartController cart = Get.find<CartController>();

    return Scaffold(
      appBar: AppBar(title: const Text('确认订单')),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildSectionTitle('送达时间'),
            _buildSlotDropdown(),
            SizedBox(height: 16.h),
            _buildSectionTitle('菜品清单'),
            _buildDishList(cart),
            SizedBox(height: 16.h),
            _buildSectionTitle('备注（选填）'),
            _buildRemarkField(),
            SizedBox(height: 16.h),
            _buildTotalCard(cart),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
          child: Obx(() => FilledButton(
                onPressed: cart.isMutating.value
                    ? null
                    : () => _submit(cart),
                style: FilledButton.styleFrom(
                  minimumSize: Size(double.infinity, 48.h),
                ),
                child: const Text('提交订单'),
              )),
        ),
      ),
    );
  }

  /// 区块标题
  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }

  /// 送达时间段下拉框
  Widget _buildSlotDropdown() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: DropdownButtonFormField<String>(
        initialValue: _selectedSlot,
        decoration: const InputDecoration(
          border: InputBorder.none,
          filled: false,
          contentPadding: EdgeInsets.zero,
        ),
        isExpanded: true,
        items: _slots
            .map(
              (DeliverySlot slot) => DropdownMenuItem<String>(
                value: slot.value,
                child: Text(
                  slot.label,
                  style: TextStyle(fontSize: 14.sp, color: AppTheme.textPrimary),
                ),
              ),
            )
            .toList(),
        onChanged: (String? value) {
          if (value != null) {
            setState(() {
              _selectedSlot = value;
            });
          }
        },
      ),
    );
  }

  /// 菜品清单（只展示有效菜品，失效项应在购物车页先移除）
  Widget _buildDishList(CartController cart) {
    return Obx(() {
      final List<Widget> rows = cart.items
          .where((CartItem item) => !item.invalid && item.dish != null)
          .map(
            (CartItem item) => Padding(
              padding: EdgeInsets.symmetric(vertical: 8.h),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.dish!.name,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '×${item.quantity}',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Text(
                    item.lineTotalText,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList();

      return Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows.isEmpty
              ? <Widget>[
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 16.h),
                    child: Text(
                      '购物车中没有可结算的菜品',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ]
              : rows,
        ),
      );
    });
  }

  /// 备注输入框（最多 300 字，与后端校验一致）
  Widget _buildRemarkField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: TextField(
        controller: _remarkController,
        maxLines: 3,
        maxLength: 300,
        decoration: const InputDecoration(
          hintText: '如：少放辣、送到门口请联系我（选填）',
          border: InputBorder.none,
          contentPadding: EdgeInsets.all(12),
        ),
        style: TextStyle(fontSize: 14.sp, color: AppTheme.textPrimary),
      ),
    );
  }

  /// 合计金额卡片
  Widget _buildTotalCard(CartController cart) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Obx(() => Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '合计（${cart.totalQuantity.value} 件）',
                style: TextStyle(fontSize: 14.sp, color: AppTheme.textPrimary),
              ),
              Text(
                cart.totalAmountText,
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.brandGreen,
                ),
              ),
            ],
          )),
    );
  }

  /// 提交订单
  ///
  /// 成功后弹窗展示订单号与金额，用户确认后进入「我的订单」列表
  /// 查看刚提交的订单；原结算页被替换，返回键回到主框架首页。
  Future<void> _submit(CartController cart) async {
    final String remark = _remarkController.text.trim();
    final String? error = await cart.checkout(
      deliveryTime: _selectedSlot,
      remark: remark.isEmpty ? null : remark,
    );
    if (error != null) {
      Get.snackbar('下单失败', error);
      return;
    }

    final int orderId = cart.lastOrder.value?.id ?? 0;
    final String amount = cart.lastOrder.value?.totalAmountText ?? '';
    Get.dialog<void>(
      AlertDialog(
        title: const Text('下单成功'),
        content: Text('订单号 #$orderId\n合计 $amount'),
        actions: <Widget>[
          FilledButton(
            onPressed: () {
              Get.back<void>();
              // 用订单列表替换结算页，列表页面打开时自动拉取最新订单
              Get.offNamed(AppRoutes.orders);
            },
            child: const Text('查看订单'),
          ),
        ],
      ),
      barrierDismissible: false,
    );
  }
}
