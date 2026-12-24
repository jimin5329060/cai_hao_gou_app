import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import 'expense_model.dart';
import 'expense_service.dart';

/// 买菜支出记录控制器（全局常驻单例，独立记账模块）
///
/// 职责：
/// 1. 保存当前账号的支出列表 [records]、累计 [total]、本月 [monthTotal]
/// 2. 提供 [load] 拉取列表、[add] 记一笔、[edit] 编辑、[remove] 删除
/// 3. 统一把接口异常翻译成中文提示并返回，由页面决定如何展示
///
/// 不在 onInit 自动请求：启动时登录态可能尚未恢复，
/// 改由 ExpensePage 首次构建时调用 [load]。
class ExpenseController extends GetxController {
  /// 构造控制器
  ///
  /// [service] 由 InitialBinding 注入。
  ExpenseController(this._service);

  /// 支出记录接口服务
  final ExpenseService _service;

  /// 当前账号的支出记录（后端按日期倒序返回）
  final RxList<ExpenseRecord> records = <ExpenseRecord>[].obs;

  /// 累计支出
  final RxDouble total = 0.0.obs;

  /// 本月支出
  final RxDouble monthTotal = 0.0.obs;

  /// 列表加载中
  final RxBool isLoading = false.obs;

  /// 最近一次加载失败提示（为空表示无错误）
  final RxString errorMessage = ''.obs;

  /// 拉取支出列表并刷新汇总
  Future<void> load() async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final ExpenseSummary summary = await _service.fetchRecords();
      records.assignAll(summary.items);
      total.value = summary.total;
      monthTotal.value = summary.monthTotal;
    } on ApiException catch (error) {
      errorMessage.value = error.message;
    } catch (_) {
      errorMessage.value = '加载支出记录失败，请稍后重试';
    } finally {
      isLoading.value = false;
    }
  }

  /// 记一笔支出
  ///
  /// 成功后刷新列表；失败返回中文提示，成功返回 null。
  Future<String?> add({
    required String title,
    required double amount,
    required String category,
    required String spentAt,
    String? note,
  }) async {
    try {
      await _service.createRecord(
        title: title,
        amount: amount,
        category: category,
        spentAt: spentAt,
        note: note,
      );
      await load();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '保存失败，请稍后重试';
    }
  }

  /// 编辑一条支出记录
  ///
  /// 成功后刷新列表；失败返回中文提示，成功返回 null。
  Future<String?> edit({
    required int id,
    required String title,
    required double amount,
    required String category,
    required String spentAt,
    String? note,
  }) async {
    try {
      await _service.updateRecord(
        id: id,
        title: title,
        amount: amount,
        category: category,
        spentAt: spentAt,
        note: note,
      );
      await load();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '修改失败，请稍后重试';
    }
  }

  /// 删除一条支出记录
  ///
  /// 成功后刷新列表；失败返回中文提示，成功返回 null。
  Future<String?> remove(int id) async {
    try {
      await _service.deleteRecord(id);
      await load();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '删除失败，请稍后重试';
    }
  }

  /// 按分类汇总金额，供页面展示分类占比
  ///
  /// 只做展示性统计，累计/本月合计仍以服务端返回值为准。
  Map<String, double> categoryTotals() {
    final Map<String, double> result = <String, double>{};
    for (final ExpenseRecord item in records) {
      result[item.category] = (result[item.category] ?? 0) + item.amount;
    }
    return result;
  }
}
