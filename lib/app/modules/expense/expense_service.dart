import '../../core/network/api_client.dart';
import 'expense_model.dart';

/// 买菜支出记录接口服务（独立记账模块）
///
/// 封装后端 `/api/v1/expenses` 的 4 个接口：列表、记一笔、编辑、删除。
/// 只负责「发请求 + 解析返回」，不持有状态（由 ExpenseController 负责）。
/// 所有接口都需要登录，token 由 ApiClient 拦截器统一附加；
/// 用户身份从后端 JWT 解析，App 不传也不用关心 user_id。
class ExpenseService {
  /// 构造支出记录服务
  ///
  /// [apiClient] 由 InitialBinding 注入，全局复用同一个 Dio 实例。
  ExpenseService(this._apiClient);

  /// 网络客户端
  final ApiClient _apiClient;

  /// 查询我的支出列表（含累计/本月合计）
  Future<ExpenseSummary> fetchRecords() async {
    final Map<String, dynamic> data = await _apiClient
        .get<Map<String, dynamic>>('/expenses');
    return ExpenseSummary.fromJson(data);
  }

  /// 记一笔支出
  ///
  /// [title] 名称；[amount] 金额（元）；[category] 分类；
  /// [spentAt] 日期 YYYY-MM-DD；[note] 备注，可为空。
  Future<void> createRecord({
    required String title,
    required double amount,
    required String category,
    required String spentAt,
    String? note,
  }) async {
    await _apiClient.post<Map<String, dynamic>>(
      '/expenses',
      data: <String, dynamic>{
        'title': title,
        'amount': amount,
        'category': category,
        'spent_at': spentAt,
        if (note != null && note.isNotEmpty) 'note': note,
      },
    );
  }

  /// 编辑一条支出记录（只提交需要修改的字段）
  Future<void> updateRecord({
    required int id,
    required String title,
    required double amount,
    required String category,
    required String spentAt,
    String? note,
  }) async {
    await _apiClient.patch<Map<String, dynamic>>(
      '/expenses/$id',
      data: <String, dynamic>{
        'title': title,
        'amount': amount,
        'category': category,
        'spent_at': spentAt,
        // 备注清空时也要显式提交空串，后端会归一化为 null
        'note': note ?? '',
      },
    );
  }

  /// 删除一条支出记录
  Future<void> deleteRecord(int id) async {
    await _apiClient.delete<dynamic>('/expenses/$id');
  }
}
