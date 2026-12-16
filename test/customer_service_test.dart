import 'package:changhaogou/app/data/models/customer_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// 单元测试：客服即时通信数据模型
///
/// 覆盖：会话资料/未读数解析、文本/图片/订单卡片消息解析、订单嵌套明细解析、
/// 缺失字段容错以及当天/跨天消息时间展示格式。
void main() {
  group('客服会话模型', () {
    test('解析会话用户资料、状态与未读数', () {
      final ChatConversation conv = ChatConversation.fromJson(<String, dynamic>{
        'id': 11,
        'user_id': 7,
        'user_nickname': '小明',
        'user_avatar': 'http://example.com/avatar.png',
        'user_phone': '13800000001',
        'status': 'CLOSED',
        'last_message_at': '2026-12-16T10:30:00',
        'last_message_preview': '您好，请提供订单号',
        'user_unread': 2,
        'admin_unread': 1,
        'created_at': '2026-12-16T10:00:00',
        'updated_at': '2026-12-16T10:30:00',
      });

      expect(conv.id, 11);
      expect(conv.userId, 7);
      expect(conv.userNickname, '小明');
      expect(conv.userAvatar, 'http://example.com/avatar.png');
      expect(conv.userPhone, '13800000001');
      expect(conv.status, 'CLOSED');
      expect(conv.isClosed, isTrue);
      expect(conv.userUnread, 2);
      expect(conv.adminUnread, 1);
      expect(conv.lastMessagePreview, '您好，请提供订单号');
    });

    test('缺失字段时使用默认值且不抛异常', () {
      final ChatConversation conv = ChatConversation.fromJson(
        <String, dynamic>{},
      );

      expect(conv.id, 0);
      expect(conv.status, 'OPEN');
      expect(conv.isClosed, isFalse);
      expect(conv.userPhone, '');
      expect(conv.userUnread, 0);
      expect(conv.adminUnread, 0);
    });
  });

  group('客服消息模型', () {
    test('解析文本与图片消息的发送方和字段', () {
      final ChatMessage text = ChatMessage.fromJson(<String, dynamic>{
        'id': 1,
        'conversation_id': 11,
        'sender_type': 'system',
        'msg_type': 'text',
        'content': '您好，欢迎咨询菜好购客服',
        'created_at': '2026-12-16T10:00:00',
      });
      expect(text.isSystem, isTrue);
      expect(text.isUser, isFalse);
      expect(text.isAdmin, isFalse);
      expect(text.content, contains('欢迎咨询'));
      expect(text.clientMsgId, isNull);
      expect(text.order, isNull);

      final ChatMessage image = ChatMessage.fromJson(<String, dynamic>{
        'id': 2,
        'conversation_id': 11,
        'sender_type': 'admin',
        'sender_id': 9,
        'msg_type': 'image',
        'image_url': 'http://example.com/chat.png',
        'client_msg_id': 'a-2',
        'created_at': '2026-12-16T10:01:00',
        'read_at': '2026-12-16T10:02:00',
      });
      expect(image.isAdmin, isTrue);
      expect(image.msgType, 'image');
      expect(image.imageUrl, 'http://example.com/chat.png');
      expect(image.senderId, 9);
      expect(image.readAt, isNotNull);
    });

    test('解析订单卡片消息及嵌套订单明细', () {
      final ChatMessage msg = ChatMessage.fromJson(<String, dynamic>{
        'id': 3,
        'conversation_id': 11,
        'sender_type': 'user',
        'sender_id': 7,
        'msg_type': 'order',
        'order_id': 88,
        'client_msg_id': 'c-3',
        'created_at': '2026-12-16T10:05:00',
        'order': <String, dynamic>{
          'id': 88,
          'user_id': 7,
          'total_amount': 30.0,
          'delivery_time': '2026-12-16 18:00-19:00',
          'remark': '少放辣',
          'status': 'PREPARING',
          'pay_status': 'UNPAID',
          'created_at': '2026-12-16T09:00:00',
          'items': <dynamic>[
            <String, dynamic>{
              'id': 1,
              'dish_id': 5,
              'dish_name': '有机青菜',
              'unit_price': 10.0,
              'quantity': 3,
            },
          ],
        },
      });

      expect(msg.isUser, isTrue);
      expect(msg.msgType, 'order');
      expect(msg.orderId, 88);
      expect(msg.order, isNotNull);
      expect(msg.order!.id, 88);
      expect(msg.order!.status, 'PREPARING');
      expect(msg.order!.statusLabel, '备货中');
      expect(msg.order!.totalAmountText, '¥30.00');
      expect(msg.order!.items.length, 1);
      expect(msg.order!.items.single.dishName, '有机青菜');
      expect(msg.order!.items.single.lineTotalText, '¥30.00');
    });

    test('当天消息显示 HH:mm，跨天消息显示 MM-dd HH:mm', () {
      String two(int value) => value.toString().padLeft(2, '0');
      String iso(DateTime time) =>
          '${time.year}-${two(time.month)}-${two(time.day)} '
                  '${two(time.hour)}:${two(time.minute)}:00'
              .replaceFirst(' ', 'T');

      final DateTime now = DateTime.now();
      final ChatMessage today = ChatMessage.fromJson(<String, dynamic>{
        'id': 4,
        'conversation_id': 11,
        'sender_type': 'user',
        'msg_type': 'text',
        'content': '今天',
        'created_at': iso(DateTime(now.year, now.month, now.day, 9, 5)),
      });
      expect(today.timeText, '09:05');

      final ChatMessage past = ChatMessage.fromJson(<String, dynamic>{
        'id': 5,
        'conversation_id': 11,
        'sender_type': 'user',
        'msg_type': 'text',
        'content': '以前',
        'created_at': iso(DateTime(now.year - 1, 1, 2, 3, 4)),
      });
      expect(past.timeText, '01-02 03:04');

      final ChatMessage noTime = ChatMessage.fromJson(<String, dynamic>{
        'id': 6,
        'conversation_id': 11,
        'sender_type': 'user',
        'msg_type': 'text',
        'content': '无时间',
      });
      expect(noTime.timeText, '');
    });
  });
}
