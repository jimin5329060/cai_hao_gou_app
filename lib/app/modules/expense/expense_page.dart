import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../routes/app_routes.dart';
import 'expense_controller.dart';
import 'expense_model.dart';

/// 买菜支出记录页（独立记账模块）
///
/// 登录后展示：联调版说明与备案号、本月/累计支出汇总、分类统计、支出流水。
/// 「记一笔」用底部表单录入名称/金额/分类/日期/备注，点击条目可编辑，右侧可删除。
/// 数据来自服务端 `/api/v1/expenses`，本页不持有业务状态（由 ExpenseController 管理）。
class ExpensePage extends StatefulWidget {
  /// 构造支出记录页
  const ExpensePage({super.key});

  /// 创建页面状态
  @override
  State<ExpensePage> createState() => _ExpensePageState();
}

/// 支出记录页状态
class _ExpensePageState extends State<ExpensePage> {
  /// 支出分类可选项
  static const List<String> _categories = <String>[
    '蔬菜',
    '肉类',
    '水果',
    '粮油',
    '其他',
  ];

  /// 全局常驻的支出控制器
  final ExpenseController _controller = Get.find<ExpenseController>();

  /// 页面首次构建后拉取列表（启动时登录态可能尚未恢复，故不在控制器 onInit 请求）
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  /// 构建页面
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppConfig.pageTitle),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: '刷新',
            onPressed: _controller.load,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showEditor(),
        backgroundColor: AppTheme.brandGreen,
        child: const Icon(Icons.add_rounded),
      ),
      body: Obx(() {
        return RefreshIndicator(
          onRefresh: _controller.load,
          color: AppTheme.brandGreen,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 90.h),
            children: <Widget>[
              // 联调版说明与备案号：保证展示内容与备案材料一致
              _buildNoticeCard(),
              SizedBox(height: 12.h),
              // 汇总卡：本月、累计、笔数
              _buildSummaryCard(),
              SizedBox(height: 12.h),
              // 分类统计
              if (_controller.records.isNotEmpty) _buildCategoryCard(),
              if (_controller.records.isNotEmpty) SizedBox(height: 12.h),
              // 加载中 / 失败 / 空态 / 列表
              if (_controller.isLoading.value && _controller.records.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 40.h),
                  child: const Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.brandGreen,
                    ),
                  ),
                )
              else if (_controller.errorMessage.value.isNotEmpty &&
                  _controller.records.isEmpty)
                _buildErrorState()
              else if (_controller.records.isEmpty)
                _buildEmptyState()
              else
                ..._controller.records.map(_buildRecordTile),
            ],
          ),
        );
      }),
    );
  }

  /// 构建联调版说明条
  ///
  /// 展示用途说明与 ICP 备案号，备案号点击后跳转工信部备案管理系统。
  Widget _buildNoticeCard() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: AppTheme.brandGreen.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            AppConfig.integrationNotice,
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
              color: AppTheme.brandGreen,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            '当前环境：${AppConfig.env.label}　用途：买菜支出记录与统计',
            style: TextStyle(fontSize: 11.sp, color: AppTheme.textSecondary),
          ),
          SizedBox(height: 6.h),
          GestureDetector(
            onTap: () => Get.toNamed(
              AppRoutes.agreement,
              arguments: <String, String>{
                'title': 'ICP备案信息',
                'url': AppConfig.icpQueryUrl,
              },
            ),
            child: Text(
              AppConfig.icpNumber,
              style: TextStyle(
                fontSize: 12.sp,
                color: AppTheme.brandGreen,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建汇总卡：本月支出、累计支出、记录笔数
  Widget _buildSummaryCard() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 20.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _buildSummaryItem(
              '本月支出',
              '¥${_controller.monthTotal.value.toStringAsFixed(2)}',
              isPrimary: true,
            ),
          ),
          Expanded(
            child: _buildSummaryItem(
              '累计支出',
              '¥${_controller.total.value.toStringAsFixed(2)}',
            ),
          ),
          Expanded(
            child: _buildSummaryItem('记录笔数', '${_controller.records.length}'),
          ),
        ],
      ),
    );
  }

  /// 构建汇总卡里的单个指标
  Widget _buildSummaryItem(
    String label,
    String value, {
    bool isPrimary = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(fontSize: 12.sp, color: AppTheme.textSecondary),
        ),
        SizedBox(height: 6.h),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: isPrimary ? 20.sp : 16.sp,
              fontWeight: FontWeight.w700,
              color: isPrimary ? AppTheme.brandGreen : AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  /// 构建分类统计卡
  Widget _buildCategoryCard() {
    final Map<String, double> totals = _controller.categoryTotals();
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '分类支出',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          SizedBox(height: 10.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: totals.entries
                .map(
                  (MapEntry<String, double> entry) => Chip(
                    label: Text(
                      '${entry.key} ¥${entry.value.toStringAsFixed(2)}',
                      style: TextStyle(fontSize: 12.sp),
                    ),
                    backgroundColor: AppTheme.brandGreen.withValues(
                      alpha: 0.08,
                    ),
                    side: BorderSide.none,
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  /// 构建加载失败占位
  Widget _buildErrorState() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 40.h),
      child: Column(
        children: <Widget>[
          Text(
            _controller.errorMessage.value,
            style: TextStyle(fontSize: 13.sp, color: AppTheme.textSecondary),
          ),
          SizedBox(height: 12.h),
          FilledButton.tonal(
            onPressed: _controller.load,
            child: const Text('重新加载'),
          ),
        ],
      ),
    );
  }

  /// 构建空列表占位
  Widget _buildEmptyState() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 40.h),
      child: Center(
        child: Text(
          '还没有支出记录，点右下角「+」记一笔',
          style: TextStyle(fontSize: 13.sp, color: AppTheme.textSecondary),
        ),
      ),
    );
  }

  /// 构建单条支出记录
  ///
  /// 点击整行进入编辑表单，右侧删除按钮直接删除（都走服务端接口）。
  Widget _buildRecordTile(ExpenseRecord record) {
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: ListTile(
        onTap: () => _showEditor(record: record),
        leading: CircleAvatar(
          backgroundColor: AppTheme.brandGreen.withValues(alpha: 0.1),
          child: Icon(
            Icons.receipt_long_outlined,
            size: 20.r,
            color: AppTheme.brandGreen,
          ),
        ),
        title: Text(
          record.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 15.sp, color: AppTheme.textPrimary),
        ),
        subtitle: Text(
          '${record.category} · ${record.spentAt}'
          '${record.note == null || record.note!.isEmpty ? '' : ' · ${record.note}'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.sp, color: AppTheme.textSecondary),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              '¥${record.amount.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 20.r,
                color: AppTheme.textSecondary,
              ),
              tooltip: '删除',
              onPressed: () async {
                final String? error = await _controller.remove(record.id);
                if (error != null) {
                  Get.snackbar('删除失败', error);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 弹出「记一笔 / 编辑」表单
  ///
  /// [record] 为空表示新增，非空时回填原值并调用编辑接口。
  /// 表单里的分类与日期用 StatefulBuilder 局部刷新，不影响外层页面。
  void _showEditor({ExpenseRecord? record}) {
    final TextEditingController titleCtl = TextEditingController(
      text: record?.title ?? '',
    );
    final TextEditingController amountCtl = TextEditingController(
      text: record == null ? '' : record.amount.toStringAsFixed(2),
    );
    final TextEditingController noteCtl = TextEditingController(
      text: record?.note ?? '',
    );
    String category = record?.category ?? _categories.first;
    String spentAt =
        record?.spentAt ?? DateTime.now().toIso8601String().substring(0, 10);

    Get.bottomSheet<void>(
      backgroundColor: Colors.transparent,
      Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 20.h),
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      record == null ? '记一笔支出' : '编辑支出',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    TextField(
                      controller: titleCtl,
                      decoration: const InputDecoration(
                        labelText: '买了什么',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    SizedBox(height: 12.h),
                    TextField(
                      controller: amountCtl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: '花了多少（元）',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    SizedBox(height: 12.h),
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      decoration: const InputDecoration(
                        labelText: '分类',
                        border: OutlineInputBorder(),
                      ),
                      items: _categories
                          .map(
                            (String value) => DropdownMenuItem<String>(
                              value: value,
                              child: Text(value),
                            ),
                          )
                          .toList(),
                      onChanged: (String? value) {
                        if (value != null) {
                          setState(() => category = value);
                        }
                      },
                    ),
                    SizedBox(height: 12.h),
                    InkWell(
                      onTap: () async {
                        final DateTime? picked = await showDatePicker(
                          context: context,
                          initialDate:
                              DateTime.tryParse(spentAt) ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setState(
                            () => spentAt = picked.toIso8601String().substring(
                              0,
                              10,
                            ),
                          );
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: '支出日期',
                          border: OutlineInputBorder(),
                        ),
                        child: Text(spentAt, style: TextStyle(fontSize: 15.sp)),
                      ),
                    ),
                    SizedBox(height: 12.h),
                    TextField(
                      controller: noteCtl,
                      decoration: const InputDecoration(
                        labelText: '备注（可选）',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    SizedBox(height: 20.h),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.brandGreen,
                      ),
                      onPressed: () async {
                        final String title = titleCtl.text.trim();
                        final double? amount = double.tryParse(
                          amountCtl.text.trim(),
                        );
                        // 本地先做基本校验，避免明显非法输入打到服务端
                        if (title.isEmpty || amount == null || amount <= 0) {
                          Get.snackbar('填写不完整', '请填写名称与大于 0 的金额');
                          return;
                        }
                        final String? note = noteCtl.text.trim().isEmpty
                            ? null
                            : noteCtl.text.trim();
                        final String? error = record == null
                            ? await _controller.add(
                                title: title,
                                amount: amount,
                                category: category,
                                spentAt: spentAt,
                                note: note,
                              )
                            : await _controller.edit(
                                id: record.id,
                                title: title,
                                amount: amount,
                                category: category,
                                spentAt: spentAt,
                                note: note,
                              );
                        if (error != null) {
                          Get.snackbar('保存失败', error);
                          return;
                        }
                        Get.back<void>();
                      },
                      child: Text(record == null ? '保存记录' : '保存修改'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
