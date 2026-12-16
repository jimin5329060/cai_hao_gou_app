import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/regions.dart';

/// 省 / 市 / 区三级联动选择结果
///
/// [province] 省、[city] 市、[district] 区/县，三者均非空才视为有效选择。
class RegionSelection {
  /// 构造选择结果
  const RegionSelection({
    required this.province,
    required this.city,
    required this.district,
  });

  /// 省 / 直辖市
  final String province;

  /// 城市
  final String city;

  /// 区 / 县
  final String district;

  /// 是否三级都已选择
  bool get isComplete =>
      province.isNotEmpty && city.isNotEmpty && district.isNotEmpty;
}

/// 省市区三级联动选择器（底部弹窗）
///
/// 采用三列并排的滚轮列表：点选省后自动刷新市列表并把市/区重置为空；
/// 点选市后刷新区列表并把区重置为空；点选区后即可点「确定」返回。
/// 数据来自内置的 [RegionData]，不依赖任何原生插件，兼容 HarmonyOS 构建。
class RegionPicker {
  // 私有构造：本类只提供静态弹出方法，禁止实例化
  RegionPicker._();

  /// 弹出选择器，返回用户确认的 [RegionSelection]；用户取消返回 null
  ///
  /// [context] 用于挂载底部弹窗；[initial] 传入已有省市区用于编辑时回填。
  static Future<RegionSelection?> show(
    BuildContext context, {
    RegionSelection? initial,
  }) {
    return showModalBottomSheet<RegionSelection>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      builder: (BuildContext sheetContext) => _RegionPickerSheet(
        initial: initial,
      ),
    );
  }
}

/// 选择器弹窗内容（有状态组件，管理三级当前选中项）
class _RegionPickerSheet extends StatefulWidget {
  /// 构造选择器内容
  const _RegionPickerSheet({this.initial});

  /// 编辑时回填的初始选择，可空
  final RegionSelection? initial;

  /// 创建状态
  @override
  State<_RegionPickerSheet> createState() => _RegionPickerSheetState();
}

/// 选择器弹窗状态
class _RegionPickerSheetState extends State<_RegionPickerSheet> {
  /// 当前选中的省
  String _province = '';

  /// 当前选中的市
  String _city = '';

  /// 当前选中的区
  String _district = '';

  /// 初始化：若有回填值且其省市区在内置数据中有效，则原样回填；否则从空开始
  @override
  void initState() {
    super.initState();
    final RegionSelection? initial = widget.initial;
    if (initial != null &&
        RegionData.provinces.contains(initial.province) &&
        RegionData.citiesOf(initial.province).contains(initial.city)) {
      _province = initial.province;
      _city = initial.city;
      // 区若不在内置列表中则留空，避免选中一个不存在的区
      if (RegionData.districtsOf(_province, _city).contains(initial.district)) {
        _district = initial.district;
      }
    }
  }

  /// 当前省下的城市列表
  List<String> get _cities =>
      _province.isEmpty ? <String>[] : RegionData.citiesOf(_province);

  /// 当前省、市下的区县列表
  List<String> get _districts =>
      _city.isEmpty ? <String>[] : RegionData.districtsOf(_province, _city);

  /// 选择省：刷新市/区列表并清空市、区，避免上级变化后下级错位
  void _onProvinceSelected(String value) {
    setState(() {
      _province = value;
      _city = '';
      _district = '';
    });
  }

  /// 选择市：刷新区列表并清空区
  void _onCitySelected(String value) {
    setState(() {
      _city = value;
      _district = '';
    });
  }

  /// 选择区
  void _onDistrictSelected(String value) {
    setState(() {
      _district = value;
    });
  }

  /// 确认选择：仅在三级都选齐时返回结果
  void _confirm() {
    final RegionSelection selection = RegionSelection(
      province: _province,
      city: _city,
      district: _district,
    );
    if (!selection.isComplete) {
      Get.snackbar('请选择完整地区', '请依次选择省、市、区/县');
      return;
    }
    Navigator.of(context).pop<RegionSelection>(selection);
  }

  /// 构建弹窗界面：标题 + 三列滚轮 + 底部按钮
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SizedBox(
        // 约 60% 屏高的选择区域，留出系统手势区
        height: 0.6.sh,
        child: Column(
          children: <Widget>[
            _buildHeader(),
            const Divider(height: 1, thickness: 1, color: Color(0xFFF2F3F5)),
            Expanded(
              child: Row(
                children: <Widget>[
                  _buildColumn(
                    title: '省',
                    items: RegionData.provinces,
                    selected: _province,
                    onSelected: _onProvinceSelected,
                  ),
                  _buildColumn(
                    title: '市',
                    items: _cities,
                    selected: _city,
                    onSelected: _onCitySelected,
                  ),
                  _buildColumn(
                    title: '区/县',
                    items: _districts,
                    selected: _district,
                    onSelected: _onDistrictSelected,
                  ),
                ],
              ),
            ),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  /// 顶部标题栏
  Widget _buildHeader() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 14.h),
      child: Text(
        '选择所在地区',
        style: TextStyle(
          fontSize: 16.sp,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }

  /// 构建一列可滚动的选项列表
  ///
  /// [title] 列标题；[items] 该列候选项；[selected] 当前选中项；
  /// [onSelected] 点选回调。候选项为空时展示「请先选择上级」。
  Widget _buildColumn({
    required String title,
    required List<String> items,
    required String selected,
    required void Function(String) onSelected,
  }) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(vertical: 10.h),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8.w),
                      child: Text(
                        '请先选择上级',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (BuildContext context, int index) {
                      final String item = items[index];
                      final bool isSelected = item == selected;
                      return InkWell(
                        onTap: () => onSelected(item),
                        child: Container(
                          color: isSelected
                              ? AppTheme.brandGreen.withValues(alpha: 0.08)
                              : Colors.transparent,
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 12.h,
                          ),
                          child: Text(
                            item,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: isSelected
                                  ? AppTheme.brandGreen
                                  : AppTheme.textPrimary,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// 底部确定按钮
  Widget _buildFooter() {
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 12.h),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _confirm,
          child: const Text('确定'),
        ),
      ),
    );
  }
}
