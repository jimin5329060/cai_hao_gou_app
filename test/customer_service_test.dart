import 'package:changhaogou/app/data/models/customer_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// 单元测试：客服即时通信数据模型
///
/// 覆盖：会话资料/未读数解析、文本/图片/语音/订单卡片消息解析、订单嵌套明细解析、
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

    test('解析语音消息的地址与时长', () {
      final ChatMessage voice = ChatMessage.fromJson(<String, dynamic>{
        'id': 7,
        'conversation_id': 11,
        'sender_type': 'user',
        'sender_id': 7,
        'msg_type': 'voice',
        'voice_url': 'http://example.com/chat.m4a',
        'voice_duration': 8,
        'created_at': '2026-12-16T10:06:00',
      });

      expect(voice.isVoice, isTrue);
      expect(voice.msgType, 'voice');
      expect(voice.voiceUrl, 'http://example.com/chat.m4a');
      expect(voice.voiceDuration, 8);
      expect(voice.voiceDurationText, '8″');
      expect(voice.imageUrl, isNull);

      // 老消息没有语音字段时保持为空，不影响解析
      final ChatMessage legacy = ChatMessage.fromJson(<String, dynamic>{
        'id': 8,
        'msg_type': 'text',
        'content': '旧消息',
      });
      expect(legacy.isVoice, isFalse);
      expect(legacy.voiceUrl, isNull);
      expect(legacy.voiceDuration, isNull);
      expect(legacy.voiceDurationText, '0″');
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

  group('同分钟连续图片合并展示', () {
    /// 构造一条消息，简化分组用例的数据准备
    ChatMessage buildMessage({
      required int id,
      required String senderType,
      required String msgType,
      required DateTime time,
      int? senderId,
      String? imageUrl,
    }) {
      return ChatMessage(
        id: id,
        conversationId: 11,
        senderType: senderType,
        senderId: senderId,
        msgType: msgType,
        imageUrl: imageUrl,
        createdAt: time,
      );
    }

    test('同一发送方同一分钟内的连续图片合并为一组', () {
      final DateTime t = DateTime(2026, 12, 16, 10, 30, 5);
      final List<ChatMessage> list = <ChatMessage>[
        buildMessage(
          id: 1,
          senderType: 'user',
          senderId: 7,
          msgType: 'image',
          time: t,
          imageUrl: 'a.jpg',
        ),
        buildMessage(
          id: 2,
          senderType: 'user',
          senderId: 7,
          msgType: 'image',
          time: t.add(const Duration(seconds: 12)),
          imageUrl: 'b.jpg',
        ),
        buildMessage(
          id: 3,
          senderType: 'user',
          senderId: 7,
          msgType: 'image',
          time: t.add(const Duration(seconds: 40)),
          imageUrl: 'c.jpg',
        ),
      ];

      final List<List<ChatMessage>> groups = groupChatMessagesForDisplay(list);
      expect(groups.length, 1);
      expect(groups.single.length, 3);
      expect(groups.single.map((ChatMessage m) => m.id).toList(), <int>[
        1,
        2,
        3,
      ]);
    });

    test('跨分钟、换发送方、夹文字消息都会拆分，其它消息保持独立', () {
      final DateTime t = DateTime(2026, 12, 16, 10, 30, 0);
      final List<ChatMessage> list = <ChatMessage>[
        buildMessage(
          id: 1,
          senderType: 'user',
          senderId: 7,
          msgType: 'image',
          time: t,
          imageUrl: 'a.jpg',
        ),
        // 同一分钟接续
        buildMessage(
          id: 2,
          senderType: 'user',
          senderId: 7,
          msgType: 'image',
          time: t.add(const Duration(seconds: 20)),
          imageUrl: 'b.jpg',
        ),
        // 跨分钟拆分
        buildMessage(
          id: 3,
          senderType: 'user',
          senderId: 7,
          msgType: 'image',
          time: t.add(const Duration(minutes: 1)),
          imageUrl: 'c.jpg',
        ),
        // 换发送方拆分
        buildMessage(
          id: 4,
          senderType: 'admin',
          senderId: 1,
          msgType: 'image',
          time: t.add(const Duration(minutes: 1, seconds: 5)),
          imageUrl: 'd.jpg',
        ),
        // 夹文字消息：文字独立，之后图片重新成组
        buildMessage(
          id: 5,
          senderType: 'user',
          senderId: 7,
          msgType: 'text',
          time: t.add(const Duration(minutes: 2)),
        ),
        buildMessage(
          id: 6,
          senderType: 'user',
          senderId: 7,
          msgType: 'image',
          time: t.add(const Duration(minutes: 2, seconds: 3)),
          imageUrl: 'e.jpg',
        ),
      ];

      final List<List<ChatMessage>> groups = groupChatMessagesForDisplay(list);
      // [1,2] / [3] / [4] / [5] / [6] 共 5 个展示单元
      expect(groups.length, 5);
      expect(groups[0].map((ChatMessage m) => m.id).toList(), <int>[1, 2]);
      expect(groups[1].single.id, 3);
      expect(groups[2].single.id, 4);
      expect(groups[3].single.id, 5);
      expect(groups[4].single.id, 6);
    });

    test('同一分钟内的连续语音消息不参与图片合并', () {
      final DateTime t = DateTime(2026, 12, 16, 10, 30, 0);
      final List<ChatMessage> list = <ChatMessage>[
        ChatMessage(
          id: 1,
          conversationId: 11,
          senderType: 'user',
          senderId: 7,
          msgType: 'voice',
          voiceUrl: 'a.m4a',
          voiceDuration: 5,
          createdAt: t,
        ),
        ChatMessage(
          id: 2,
          conversationId: 11,
          senderType: 'user',
          senderId: 7,
          msgType: 'voice',
          voiceUrl: 'b.m4a',
          voiceDuration: 6,
          createdAt: t.add(const Duration(seconds: 8)),
        ),
      ];

      final List<List<ChatMessage>> groups = groupChatMessagesForDisplay(list);
      expect(groups.length, 2);
      expect(groups[0].single.id, 1);
      expect(groups[1].single.id, 2);
    });

    test('缺少创建时间的图片不参与合并', () {
      final DateTime t = DateTime(2026, 12, 16, 10, 30, 0);
      final List<ChatMessage> list = <ChatMessage>[
        buildMessage(
          id: 1,
          senderType: 'user',
          senderId: 7,
          msgType: 'image',
          time: t,
          imageUrl: 'a.jpg',
        ),
        ChatMessage(
          id: 2,
          conversationId: 11,
          senderType: 'user',
          senderId: 7,
          msgType: 'image',
          imageUrl: 'b.jpg',
        ),
        buildMessage(
          id: 3,
          senderType: 'user',
          senderId: 7,
          msgType: 'image',
          time: t.add(const Duration(seconds: 10)),
          imageUrl: 'c.jpg',
        ),
      ];

      final List<List<ChatMessage>> groups = groupChatMessagesForDisplay(list);
      // [1] / [2 无时间] / [3]，无时间的图片打断连续性
      expect(groups.length, 3);
      expect(groups.every((List<ChatMessage> g) => g.length == 1), isTrue);
    });
  });
}
