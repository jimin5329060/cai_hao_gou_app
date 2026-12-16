// 客服即时通信数据模型
//
// 对应后端 `backend/app/schemas/customer_service.py` 的
// `ConversationOut`、`MessageOut`、`MessagePage`。
// 时间字段由后端已换算为北京时间（无时区 ISO 字符串），这里直接按本地时间解析。
import 'order.dart';

class ChatConversation {
  /// 构造客服会话
  const ChatConversation({
    required this.id,
    required this.userId,
    this.userNickname,
    this.userAvatar,
    this.userPhone = '',
    required this.status,
    required this.lastMessageAt,
    this.lastMessagePreview = '',
    this.userUnread = 0,
    this.adminUnread = 0,
    this.createdAt,
    this.updatedAt,
  });

  /// 会话 id
  final int id;

  /// 会话所属用户 id
  final int userId;

  /// 用户昵称
  final String? userNickname;

  /// 用户头像地址
  final String? userAvatar;

  /// 用户手机号
  final String userPhone;

  /// 会话状态：OPEN 进行中 / CLOSED 已关闭
  final String status;

  /// 最近一条消息时间（展示字符串）
  final String lastMessageAt;

  /// 最近一条消息预览
  final String lastMessagePreview;

  /// 用户未读消息数
  final int userUnread;

  /// 管理端未读消息数
  final int adminUnread;

  /// 创建时间（展示字符串）
  final String? createdAt;

  /// 更新时间（展示字符串）
  final String? updatedAt;

  /// 会话是否已关闭
  bool get isClosed => status == 'CLOSED';

  /// 从后端 JSON 构造会话（容错处理缺失字段）
  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    return ChatConversation(
      id: (json['id'] as num?)?.toInt() ?? 0,
      userId: (json['user_id'] as num?)?.toInt() ?? 0,
      userNickname: json['user_nickname'] as String?,
      userAvatar: json['user_avatar'] as String?,
      userPhone: json['user_phone'] as String? ?? '',
      status: json['status'] as String? ?? 'OPEN',
      lastMessageAt: json['last_message_at'] as String? ?? '',
      lastMessagePreview: json['last_message_preview'] as String? ?? '',
      userUnread: (json['user_unread'] as num?)?.toInt() ?? 0,
      adminUnread: (json['admin_unread'] as num?)?.toInt() ?? 0,
      createdAt: json['created_at'] as String?,
      updatedAt: json['updated_at'] as String?,
    );
  }
}

/// 客服消息模型
class ChatMessage {
  /// 构造客服消息
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderType,
    this.senderId,
    required this.msgType,
    this.content,
    this.imageUrl,
    this.orderId,
    this.clientMsgId,
    this.createdAt,
    this.readAt,
    this.order,
  });

  /// 消息 id（自增，作为分页游标）
  final int id;

  /// 所属会话 id
  final int conversationId;

  /// 发送方类型：user 用户 / admin 客服 / system 系统
  final String senderType;

  /// 发送方 id
  final int? senderId;

  /// 消息类型：text 文本 / image 图片 / order 订单卡片
  final String msgType;

  /// 文本内容
  final String? content;

  /// 图片地址
  final String? imageUrl;

  /// 订单 id
  final int? orderId;

  /// 客户端消息唯一标识
  final String? clientMsgId;

  /// 创建时间（北京时间）
  final DateTime? createdAt;

  /// 已读时间（北京时间，未读为空）
  final DateTime? readAt;

  /// 订单卡片消息附带的订单详情
  final Order? order;

  /// 是否用户发送
  bool get isUser => senderType == 'user';

  /// 是否客服（管理员）发送
  bool get isAdmin => senderType == 'admin';

  /// 是否系统消息
  bool get isSystem => senderType == 'system';

  /// 消息时间展示文本：当天显示 HH:mm，否则 MM-dd HH:mm
  String get timeText {
    final DateTime? time = createdAt;
    if (time == null) {
      return '';
    }
    String two(int value) => value.toString().padLeft(2, '0');
    final DateTime now = DateTime.now();
    final bool isToday =
        now.year == time.year && now.month == time.month && now.day == time.day;
    if (isToday) {
      return '${two(time.hour)}:${two(time.minute)}';
    }
    return '${two(time.month)}-${two(time.day)} ${two(time.hour)}:${two(time.minute)}';
  }

  /// 从后端 JSON 构造消息
  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    Order? parsedOrder;
    final Object? rawOrder = json['order'];
    if (rawOrder is Map) {
      parsedOrder = Order.fromJson(Map<String, dynamic>.from(rawOrder));
    }
    return ChatMessage(
      id: (json['id'] as num?)?.toInt() ?? 0,
      conversationId: (json['conversation_id'] as num?)?.toInt() ?? 0,
      senderType: json['sender_type'] as String? ?? 'system',
      senderId: (json['sender_id'] as num?)?.toInt(),
      msgType: json['msg_type'] as String? ?? 'text',
      content: json['content'] as String?,
      imageUrl: json['image_url'] as String?,
      orderId: (json['order_id'] as num?)?.toInt(),
      clientMsgId: json['client_msg_id'] as String?,
      createdAt: _parseDateTime(json['created_at']),
      readAt: _parseDateTime(json['read_at']),
      order: parsedOrder,
    );
  }

  /// 容错解析后端 ISO 时间字符串
  static DateTime? _parseDateTime(Object? value) {
    if (value is! String || value.isEmpty) {
      return null;
    }
    return DateTime.tryParse(value);
  }
}

/// 消息分页结果
class ChatMessagePage {
  /// 构造消息分页结果
  const ChatMessagePage({required this.items, required this.hasMore});

  /// 时间正序的消息列表
  final List<ChatMessage> items;

  /// 是否还有更早的历史消息
  final bool hasMore;
}
