import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/address.dart';
import 'address_controller.dart';
import 'region_picker.dart';

/// 新增 / 编辑收货地址页
///
/// 通过路由 arguments 区分：
/// - `{'address': null}` 或空：新增；
/// - `{'address': Address}`：编辑，进入时回填已有字段。
///
/// 表单校验规则与后端 schemas.address 对齐：
/// 收货人/省市区/详细地址非空、手机号 11 位数字；标签从常见值中选。
class AddressEditPage extends StatefulWidget {
  /// 构造地址编辑页
  const AddressEditPage({super.key});

  /// 创建状态
  @override
  State<AddressEditPage> createState() => _AddressEditPageState();
}

/// 地址编辑页状态
class _AddressEditPageState extends State<AddressEditPage> {
  /// 正在编辑的地址（null 表示新增）
  Address? _editing;

  /// 表单 key，用于统一校验
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 收货人输入框控制器
  final TextEditingController _receiverController = TextEditingController();

  /// 手机号输入框控制器
  final TextEditingController _phoneController = TextEditingController();

  /// 详细地址输入框控制器
  final TextEditingController _detailController = TextEditingController();

  /// 当前选中的省市区（null 表示未选）
  RegionSelection? _region;

  /// 当前选中的标签（null 表示无标签）
  String? _tag;

  /// 是否设为默认
  bool _isDefault = false;

  /// 是否正在提交
  bool _submitting = false;

  /// 可选标签列表（与后端 ALLOWED_TAGS 一致）
  static const List<String> _tags = <String>['家', '公司', '学校', '其他'];

  /// 初始化：读取路由参数，编辑时回填字段
  @override
  void initState() {
    super.initState();
    final Object? args = Get.arguments;
    if (args is Map && args['address'] is Address) {
      _editing = args['address'] as Address;
      final Address address = _editing!;
      _receiverController.text = address.receiver;
      _phoneController.text = address.phone;
      _detailController.text = address.detail;
      _region = RegionSelection(
        province: address.province,
        city: address.city,
        district: address.district,
      );
      if (_tags.contains(address.tag)) {
        _tag = address.tag;
      }
      _isDefault = address.isDefault;
    }
  }

  /// 释放输入框控制器
  @override
  void dispose() {
    _receiverController.dispose();
    _phoneController.dispose();
    _detailController.dispose();
    super.dispose();
  }

  /// 构建页面
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_editing == null ? '新增地址' : '编辑地址')),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildLabel('收货人'),
              _buildTextField(
                controller: _receiverController,
                hint: '请输入收货人姓名',
                validator: _validateReceiver,
              ),
              SizedBox(height: 16.h),
              _buildLabel('手机号'),
              _buildTextField(
                controller: _phoneController,
                hint: '请输入 11 位手机号',
                keyboardType: TextInputType.phone,
                maxLength: 11,
                validator: _validatePhone,
              ),
              SizedBox(height: 16.h),
              _buildLabel('所在地区'),
              _buildRegionField(),
              SizedBox(height: 16.h),
              _buildLabel('详细地址'),
              _buildTextField(
                controller: _detailController,
                hint: '街道、门牌号、楼层等',
                maxLines: 2,
                validator: _validateDetail,
              ),
              SizedBox(height: 16.h),
              _buildLabel('标签（选填）'),
              _buildTagSelector(),
              SizedBox(height: 16.h),
              _buildDefaultSwitch(),
              SizedBox(height: 28.h),
              _buildSubmitButton(),
            ],
          ),
        ),
      ),
    );
  }

  /// 字段标签
  Widget _buildLabel(String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }

  /// 通用文本输入框
  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required String? Function(String?) validator,
    TextInputType? keyboardType,
    int? maxLength,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLength: maxLength,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        hintText: hint,
        counterText: '',
        filled: true,
        fillColor: Colors.white,
      ),
      style: TextStyle(fontSize: 14.sp, color: AppTheme.textPrimary),
    );
  }

  /// 所在地区选择框（点击弹出三级联动选择器）
  Widget _buildRegionField() {
    final RegionSelection? region = _region;
    final String text = region == null
        ? '请选择省 / 市 / 区'
        : '${region.province} ${region.city} ${region.district}';
    return InkWell(
      onTap: _pickRegion,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: region == null
                      ? AppTheme.textSecondary
                      : AppTheme.textPrimary,
                ),
              ),
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20.r,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  /// 弹出省市区选择器并保存结果
  Future<void> _pickRegion() async {
    final RegionSelection? selected = await RegionPicker.show(
      context,
      initial: _region,
    );
    if (selected != null) {
      setState(() {
        _region = selected;
      });
    }
  }

  /// 标签选择器（单选芯片，再点一次可取消）
  Widget _buildTagSelector() {
    return Wrap(
      spacing: 10.w,
      children: _tags.map((String tag) {
        final bool selected = _tag == tag;
        return ChoiceChip(
          label: Text(tag),
          selected: selected,
          selectedColor: AppTheme.brandGreen.withValues(alpha: 0.15),
          onSelected: (_) {
            setState(() {
              _tag = selected ? null : tag;
            });
          },
          labelStyle: TextStyle(
            fontSize: 13.sp,
            color: selected ? AppTheme.brandGreen : AppTheme.textSecondary,
          ),
        );
      }).toList(),
    );
  }

  /// 设为默认开关
  Widget _buildDefaultSwitch() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: SwitchListTile(
        title: Text(
          '设为默认地址',
          style: TextStyle(fontSize: 14.sp, color: AppTheme.textPrimary),
        ),
        value: _isDefault,
        activeThumbColor: AppTheme.brandGreen,
        onChanged: (bool value) {
          setState(() {
            _isDefault = value;
          });
        },
      ),
    );
  }

  /// 提交按钮
  Widget _buildSubmitButton() {
    return FilledButton(
      onPressed: _submitting ? null : _submit,
      style: FilledButton.styleFrom(
        minimumSize: Size(double.infinity, 48.h),
      ),
      child: _submitting
          ? SizedBox(
              width: 20.r,
              height: 20.r,
              child: const CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Text('保存'),
    );
  }

  /// 校验收货人：去空格后非空、不超过 50 字
  String? _validateReceiver(String? value) {
    final String text = value?.trim() ?? '';
    if (text.isEmpty) {
      return '请输入收货人姓名';
    }
    if (text.length > 50) {
      return '收货人姓名最多 50 个字';
    }
    return null;
  }

  /// 校验手机号：11 位数字（与后端一致）
  String? _validatePhone(String? value) {
    final String text = value?.trim() ?? '';
    if (text.length != 11 || !RegExp(r'^\d{11}$').hasMatch(text)) {
      return '请输入 11 位手机号';
    }
    return null;
  }

  /// 校验详细地址：去空格后非空、不超过 200 字
  String? _validateDetail(String? value) {
    final String text = value?.trim() ?? '';
    if (text.isEmpty) {
      return '请输入详细地址';
    }
    if (text.length > 200) {
      return '详细地址最多 200 个字';
    }
    return null;
  }

  /// 提交表单：先校验（含省市区必选），再调用控制器新增/编辑
  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final RegionSelection? region = _region;
    if (region == null || !region.isComplete) {
      Get.snackbar('请选择所在地区', '请先选择省 / 市 / 区');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
    });

    final AddressController controller = Get.find<AddressController>();
    final String? error = _editing == null
        ? await controller.create(
            receiver: _receiverController.text.trim(),
            phone: _phoneController.text.trim(),
            province: region.province,
            city: region.city,
            district: region.district,
            detail: _detailController.text.trim(),
            tag: _tag,
            isDefault: _isDefault,
          )
        : await controller.edit(
            addressId: _editing!.id,
            receiver: _receiverController.text.trim(),
            phone: _phoneController.text.trim(),
            province: region.province,
            city: region.city,
            district: region.district,
            detail: _detailController.text.trim(),
            tag: _tag,
            isDefault: _isDefault,
          );

    if (!mounted) {
      return;
    }
    setState(() {
      _submitting = false;
    });
    if (error != null) {
      Get.snackbar('保存失败', error);
      return;
    }
    Get.back<void>();
    Get.snackbar('保存成功', '收货地址已保存');
  }
}
