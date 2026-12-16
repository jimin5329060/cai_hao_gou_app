import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/address.dart';
import '../../data/models/cart_item.dart';
import '../../modules/address/address_controller.dart';
import '../../routes/app_routes.dart';
import 'cart_controller.dart';
import 'delivery_slots.dart';

/// 确认订单 / 结算页
///
/// 从购物车进入，让用户选择收货地址（必填）、送达时段（下拉）、填写备注（最多 300 字），
/// 确认菜品清单与合计后提交。提交走 CartController.checkout，
/// 后端在同一事务里生成订单、落收货快照并清空购物车。
/// 收货地址从 AddressController 的默认地址自动带出，用户可点击更换。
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

  /// 当前选中的收货地址（进入时取默认地址；可为 null 表示未选）
  Address? _selectedAddress;

  /// 初始化：默认选中第一个可选时段，并带出默认地址
  @override
  void initState() {
    super.initState();
    _selectedSlot = _slots.first.value;
    // 进入结算页时触发一次地址拉取（controller 内有列表则不重复请求也可，
    // 这里直接读取当前缓存的默认地址；若尚未登录/未加载则为空，需用户手动选择）。
    final AddressController addressController = Get.find<AddressController>();
    if (addressController.addresses.isEmpty) {
      addressController.loadAddresses();
    }
    _selectedAddress = addressController.defaultAddress;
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
            _buildSectionTitle('收货地址（必填）'),
            _buildAddressCard(),
            SizedBox(height: 16.h),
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
          child: Obx(
            () => FilledButton(
              onPressed: cart.isMutating.value ? null : () => _submit(cart),
              style: FilledButton.styleFrom(
                minimumSize: Size(double.infinity, 48.h),
              ),
              child: const Text('提交订单'),
            ),
          ),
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

  /// 收货地址卡片
  ///
  /// 用 Obx 监听 AddressController 的地址列表：默认地址异步加载完成后会自动回填。
  /// 已选中显示收货人/电话/完整地址并可点击更换；未选中显示「请选择收货地址」。
  Widget _buildAddressCard() {
    final AddressController addressController = Get.find<AddressController>();
    return Obx(() {
      // 若当前未选，但列表已加载出默认地址，自动回填（覆盖异步加载场景）
      final Address? fallback = addressController.defaultAddress;
      if (_selectedAddress == null && fallback != null) {
        _selectedAddress = fallback;
      }
      final Address? selected = _selectedAddress;
      return InkWell(
        onTap: _pickAddress,
        child: Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: selected == null
                  ? const Color(0xFFE5484D)
                  : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.location_on_outlined,
                size: 22.r,
                color: AppTheme.brandGreen,
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: selected == null
                    ? Text(
                        '请选择收货地址（必填）',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFFE5484D),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${selected.receiver}  ${selected.phone}',
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            selected.fullAddress,
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: AppTheme.textSecondary,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20.r,
                color: AppTheme.textSecondary,
              ),
            ],
          ),
        ),
      );
    });
  }

  /// 跳转到地址列表页以选择模式，返回后更新选中地址
  ///
  /// 注意：不能给 Get.toNamed 传 Address 泛型。GetX 会据此把注册路由强转为
  /// `Route<Address?>?`，而路由表里注册的是 `GetPage<dynamic>`（产出 `GetPageRoute<dynamic>`），
  /// 强转会抛类型不匹配异常。正确做法是不带泛型、用 `Object?` 接收返回值，
  /// 再用 `is Address` 做运行时类型判断。
  Future<void> _pickAddress() async {
    final Object? result = await Get.toNamed(
      AppRoutes.address,
      arguments: <String, dynamic>{
        'selectMode': true,
        // 把当前选中的地址 id 传过去，让选择页进入时框住它；
        // 退出再进来时也能保持框住上次选中的那条。
        'selectedId': _selectedAddress?.id,
      },
    );
    if (result is Address) {
      setState(() {
        _selectedAddress = result;
      });
    }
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
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppTheme.textPrimary,
                  ),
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
      child: Obx(
        () => Row(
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
        ),
      ),
    );
  }

  /// 提交订单
  ///
  /// 成功后弹窗展示订单号与金额，用户确认后进入「我的订单」列表
  /// 查看刚提交的订单；原结算页被替换，返回键回到主框架首页。
  Future<void> _submit(CartController cart) async {
    // 收货地址必填：未选时直接提示，不发请求（后端也会二次校验防御）
    final Address? selected = _selectedAddress;
    if (selected == null) {
      Get.snackbar('请选择收货地址', '下单前必须先选择或新增收货地址');
      return;
    }
    final String remark = _remarkController.text.trim();
    final String? error = await cart.checkout(
      deliveryTime: _selectedSlot,
      addressId: selected.id,
      remark: remark.isEmpty ? null : remark,
    );
    if (error != null) {
      Get.snackbar('下单失败', error);
      return;
    }

    final String orderNo = cart.lastOrder.value?.displayNo ?? '';
    final String amount = cart.lastOrder.value?.totalAmountText ?? '';
    Get.dialog<void>(
      AlertDialog(
        title: const Text('下单成功'),
        content: Text('订单号 #$orderNo\n合计 $amount'),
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
