/// 买菜支出记录模型（独立记账模块）
///
/// 与后端 `app/expense/schema.py` 的 ExpenseOut / ExpenseListOut 对应。
/// 只描述「买了什么、花了多少、哪天花的」，不涉及订单、购物车与在线支付。
class ExpenseRecord {
  /// 构造一条支出记录
  const ExpenseRecord({
    required this.id,
    required this.title,
    required this.amount,
    required this.category,
    required this.spentAt,
    this.note,
  });

  /// 记录 id
  final int id;

  /// 支出名称，如「大白菜」
  final String title;

  /// 支出金额（元）
  final double amount;

  /// 支出分类，如「蔬菜」
  final String category;

  /// 支出日期（YYYY-MM-DD）
  final String spentAt;

  /// 备注，可为空
  final String? note;

  /// 从后端 JSON 解析
  ///
  /// 金额用 num 中转，兼容后端返回 int / double 两种情况；
  /// 字段缺失时给出安全兜底，避免脏数据导致整页崩溃。
  factory ExpenseRecord.fromJson(Map<String, dynamic> json) {
    return ExpenseRecord(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      category: json['category'] as String? ?? '其他',
      spentAt: json['spent_at'] as String? ?? '',
      note: json['note'] as String?,
    );
  }
}

/// 支出列表与汇总
///
/// 后端列表接口一次性返回全部记录与累计/本月合计，App 不再本地重算总额，
/// 分类占比等展示性统计才在页面侧基于 [items] 计算。
class ExpenseSummary {
  /// 构造汇总结果
  const ExpenseSummary({
    required this.items,
    required this.total,
    required this.monthTotal,
    required this.count,
  });

  /// 按日期倒序的记录列表
  final List<ExpenseRecord> items;

  /// 累计支出
  final double total;

  /// 本月支出
  final double monthTotal;

  /// 记录笔数
  final int count;

  /// 从后端 JSON 解析
  factory ExpenseSummary.fromJson(Map<String, dynamic> json) {
    final List<dynamic> raw = json['items'] as List<dynamic>? ?? <dynamic>[];
    return ExpenseSummary(
      items: raw
          .whereType<Map<String, dynamic>>()
          .map(ExpenseRecord.fromJson)
          .toList(),
      total: (json['total'] as num?)?.toDouble() ?? 0,
      monthTotal: (json['month_total'] as num?)?.toDouble() ?? 0,
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}
