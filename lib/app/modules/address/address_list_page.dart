import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/address.dart';
import '../../routes/app_routes.dart';
import 'address_controller.dart';

/// 收货地址列表页
///
/// 两种使用模式：
/// - 管理模式（默认，从「我的」进入）：展示设默认/编辑/删除操作与底部「新增地址」按钮；
/// - 选择模式（从结算页进入，arguments 传 `{'selectMode': true, 'selectedId': 当前选中地址id}`）：
///   隐藏管理操作，卡片按 [_selectedId] 加绿色边框表示选中；点击卡片选中（框住）该条，
///   点底部「确认选择」把选中的地址返回给结算页。进入时用结算页当前选中的地址 id
///   初始化 [_selectedId]，因此退出再进来仍会框住上次选中的那条。
///   列表为空时不显示「确认选择」，改为在空态给「新增收货地址」入口直接去新增。
///
/// 进入页面时主动拉取一次地址列表，保证数据最新。
class AddressListPage extends StatefulWidget {
  /// 构造地址列表页
  const AddressListPage({super.key});

  /// 创建状态
  @override
  State<AddressListPage> createState() => _AddressListPageState();
}

/// 地址列表页状态
class _AddressListPageState extends State<AddressListPage> {
  /// 是否为选择模式（结算页选地址）
  late bool _selectMode;

  /// 选择模式下当前选中的地址 id（用于卡片边框高亮与确认返回）
  int? _selectedId;

  /// 初始化：读取路由参数并拉取地址列表
  @override
  void initState() {
    super.initState();
    final Object? args = Get.arguments;
    _selectMode = args is Map && args['selectMode'] == true;
    // 选择模式下用结算页当前选中的地址 id 初始化选中态，实现「退出再进来仍框住」
    if (_selectMode && args is Map) {
      final Object? selectedId = args['selectedId'];
      if (selectedId is int) {
        _selectedId = selectedId;
      }
    }
    Get.find<AddressController>().loadAddresses();
  }

  /// 构建页面
  @override
  Widget build(BuildContext context) {
    final AddressController controller = Get.find<AddressController>();

    return PopScope<Object?>(
      // 选择模式下拦截系统返回（手势/物理返回键），由下方回调把当前选中的地址回传，
      // 保证用户选中后直接返回、退出再进来仍能框住上次选中的那条。
      canPop: !_selectMode,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          return;
        }
        _finishSelection(controller, showHintWhenEmpty: false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_selectMode ? '选择收货地址' : '收货地址'),
          // 选择模式下自定义返回键：把当前选中的地址回传给结算页
          leading: _selectMode
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () =>
                      _finishSelection(controller, showHintWhenEmpty: false),
                )
              : null,
        ),
        body: Obx(() {
          if (controller.isLoading.value && controller.addresses.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (controller.addresses.isEmpty) {
            return _buildEmpty();
          }
          return ListView.separated(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
            itemCount: controller.addresses.length,
            separatorBuilder: (_, __) => SizedBox(height: 12.h),
            itemBuilder: (BuildContext context, int index) =>
                _buildAddressCard(controller.addresses[index], controller),
          );
        }),
        bottomNavigationBar: Obx(() {
          // 必须在 Obx 内先读取可观察对象：GetX 要求 builder 至少订阅一个 Rx，
          // 否则会直接抛异常。管理模式虽然只用静态按钮，也要靠这个读取完成订阅。
          final bool hasAddresses = controller.addresses.isNotEmpty;
          if (_selectMode) {
            // 选择模式：列表为空时隐藏「确认选择」按钮，此时用空态里的「新增收货地址」入口引导；
            // 有地址时才展示确认按钮。
            return hasAddresses
                ? _buildConfirmButton(controller)
                : const SizedBox.shrink();
          }
          return _buildAddButton();
        }),
      ),
    );
  }

  /// 选择模式：把当前选中的地址返回给结算页
  ///
  /// [showHintWhenEmpty] 为 true 时（点「确认选择」按钮）若尚未选中会给出提示并留在本页；
  /// 为 false 时（点返回键/系统返回）未选中则直接返回 null，视为取消选择。
  void _finishSelection(
    AddressController controller, {
    required bool showHintWhenEmpty,
  }) {
    final int? id = _selectedId;
    if (id == null) {
      if (showHintWhenEmpty) {
        Get.snackbar('请选择收货地址', '请先点击选择一条收货地址');
        return;
      }
      Get.back<void>();
      return;
    }
    final Address? selected = controller.findById(id);
    if (selected == null) {
      if (showHintWhenEmpty) {
        Get.snackbar('地址已失效', '请重新选择一条收货地址');
        return;
      }
      Get.back<void>();
      return;
    }
    Get.back(result: selected);
  }

  /// 底部「确认选择」按钮（选择模式）
  Widget _buildConfirmButton(AddressController controller) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
        child: FilledButton(
          onPressed: () => _finishSelection(controller, showHintWhenEmpty: true),
          style: FilledButton.styleFrom(
            minimumSize: Size(double.infinity, 48.h),
          ),
          child: const Text('确认选择'),
        ),
      ),
    );
  }

  /// 空列表占位
  ///
  /// 选择模式下额外提供「新增收货地址」入口：用户还没有地址时可直接去新增，
  /// 新增成功后 AddressController 会自动刷新列表，再点选即可确认返回。
  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.location_off_outlined,
            size: 56.r,
            color: AppTheme.textSecondary,
          ),
          SizedBox(height: 12.h),
          Text(
            '还没有收货地址',
            style: TextStyle(fontSize: 15.sp, color: AppTheme.textSecondary),
          ),
          if (_selectMode) ...<Widget>[
            SizedBox(height: 20.h),
            FilledButton.icon(
              onPressed: _goAddAddress,
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('新增收货地址'),
            ),
          ],
        ],
      ),
    );
  }

  /// 跳转到新增收货地址页
  ///
  /// arguments 传 `{'address': null}` 表示新增模式（见 AddressEditPage.initState）。
  void _goAddAddress() {
    Get.toNamed(
      AppRoutes.addressEdit,
      arguments: <String, dynamic>{'address': null},
    );
  }

  /// 底部「新增地址」按钮（管理模式）
  Widget _buildAddButton() {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
        child: FilledButton.icon(
          onPressed: _goAddAddress,
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('新增收货地址'),
          style: FilledButton.styleFrom(
            minimumSize: Size(double.infinity, 48.h),
          ),
        ),
      ),
    );
  }

  /// 单个地址卡片
  ///
  /// - 选择模式：整卡可点，点击只更新 [_selectedId] 把该卡片框住（不立即返回），
  ///   点底部「确认选择」或返回键时才把选中的地址回传；边框按是否选中高亮。
  /// - 管理模式：整卡不响应点击，仅卡片内操作按钮有效；边框按默认地址高亮。
  Widget _buildAddressCard(Address address, AddressController controller) {
    // 选择模式看「是否被选中」，管理模式看「是否默认」决定绿色边框
    final bool highlighted =
        _selectMode ? address.id == _selectedId : address.isDefault;

    return GestureDetector(
      onTap: _selectMode
          ? () {
              setState(() {
                _selectedId = address.id;
              });
            }
          : null,
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12.r),
          border: highlighted
              ? Border.all(color: AppTheme.brandGreen, width: 1.5)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  address.receiver,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Text(
                    address.phone,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                if (address.isDefault) _buildDefaultBadge(),
              ],
            ),
            SizedBox(height: 8.h),
            Text(
              address.fullAddress,
              style: TextStyle(
                fontSize: 13.sp,
                color: AppTheme.textSecondary,
                height: 1.4,
              ),
            ),
            SizedBox(height: 12.h),
            _buildActionRow(address, controller),
          ],
        ),
      ),
    );
  }

  /// 操作行：标签 + （管理模式下）设默认/编辑/删除
  Widget _buildActionRow(Address address, AddressController controller) {
    return Row(
      children: <Widget>[
        if (address.tag != null && address.tag!.isNotEmpty)
          _buildTagChip(address.tag!),
        const Spacer(),
        if (!_selectMode) ...<Widget>[
          if (!address.isDefault)
            _buildTextAction(
              label: '设为默认',
              onTap: () => _confirmMakeDefault(address, controller),
            ),
          SizedBox(width: 12.w),
          _buildTextAction(
            label: '编辑',
            onTap: () => Get.toNamed(
              AppRoutes.addressEdit,
              arguments: <String, dynamic>{'address': address},
            ),
          ),
          SizedBox(width: 12.w),
          _buildTextAction(
            label: '删除',
            color: const Color(0xFFE5484D),
            onTap: () => _confirmDelete(address, controller),
          ),
        ] else
          // 选择模式：显示选中指示（已选为绿色勾选，未选为空心圆）
          Icon(
            address.id == _selectedId
                ? Icons.check_circle
                : Icons.radio_button_unchecked,
            size: 22.r,
            color: address.id == _selectedId
                ? AppTheme.brandGreen
                : AppTheme.textSecondary,
          ),
      ],
    );
  }

  /// 默认地址标签
  Widget _buildDefaultBadge() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: AppTheme.brandGreen.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4.r),
      ),
      child: Text(
        '默认',
        style: TextStyle(
          fontSize: 11.sp,
          color: AppTheme.brandGreen,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// 地址标签（家 / 公司 / 学校 / 其他）
  Widget _buildTagChip(String tag) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F3F5),
        borderRadius: BorderRadius.circular(4.r),
      ),
      child: Text(
        tag,
        style: TextStyle(fontSize: 11.sp, color: AppTheme.textSecondary),
      ),
    );
  }

  /// 文字操作按钮
  Widget _buildTextAction({
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    return InkWell(
      onTap: onTap,
      child: Text(
        label,
        style: TextStyle(fontSize: 12.sp, color: color ?? AppTheme.brandGreen),
      ),
    );
  }

  /// 确认设为默认
  void _confirmMakeDefault(Address address, AddressController controller) {
    Get.defaultDialog<void>(
      title: '设为默认',
      middleText: '将「${address.receiver}」设为默认地址？',
      textCancel: '取消',
      textConfirm: '确定',
      confirmTextColor: Colors.white,
      buttonColor: AppTheme.brandGreen,
      onConfirm: () async {
        Get.back<void>();
        final String? error = await controller.makeDefault(address.id);
        if (error != null) {
          Get.snackbar('操作失败', error);
        }
      },
    );
  }

  /// 确认删除
  void _confirmDelete(Address address, AddressController controller) {
    Get.defaultDialog<void>(
      title: '删除地址',
      middleText: '确定删除「${address.receiver}」的地址吗？',
      textCancel: '取消',
      textConfirm: '删除',
      buttonColor: const Color(0xFFE5484D),
      confirmTextColor: Colors.white,
      onConfirm: () async {
        Get.back<void>();
        final String? error = await controller.remove(address.id);
        if (error != null) {
          Get.snackbar('删除失败', error);
        }
      },
    );
  }
}
