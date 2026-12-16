import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../models/customer_service.dart';

/// 客服接口服务
///
/// 封装后端 `/api/v1/customer-service/*` 用户端接口：
/// 会话查询、历史消息分页、发送文本/图片/订单卡片、已读、图片上传与 WS 票据。
/// 只负责「发请求 + 解析返回」，不持有页面状态；token 由 ApiClient 拦截器统一附加。
class CustomerServiceService {
  /// 构造客服接口服务
  ///
  /// [apiClient] 由 GetX 注入，全局复用同一个 Dio 实例。
  CustomerServiceService(this._apiClient);

  /// 网络客户端
  final ApiClient _apiClient;

  /// 查询当前用户长期会话（尚未创建时返回 null）
  Future<ChatConversation?> fetchConversation() async {
    final Map<String, dynamic> data = await _apiClient
        .get<Map<String, dynamic>>('/customer-service/conversation');
    final Object? raw = data['conversation'];
    if (raw is Map) {
      return ChatConversation.fromJson(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  /// 分页查询历史消息
  ///
  /// [beforeId] 为空取最新一页，传入最早一条消息 id 可取更早消息；
  /// [limit] 每页条数（后端限制 1~50）。
  Future<ChatMessagePage> fetchMessages({int? beforeId, int limit = 20}) async {
    final Map<String, dynamic> query = <String, dynamic>{'limit': limit};
    if (beforeId != null) {
      query['before_id'] = beforeId;
    }
    final Map<String, dynamic> data = await _apiClient
        .get<Map<String, dynamic>>(
          '/customer-service/messages',
          queryParameters: query,
        );
    final List<ChatMessage> items = <ChatMessage>[];
    final Object? rawItems = data['items'];
    if (rawItems is List) {
      for (final Object? element in rawItems) {
        if (element is Map) {
          items.add(ChatMessage.fromJson(Map<String, dynamic>.from(element)));
        }
      }
    }
    return ChatMessagePage(items: items, hasMore: data['has_more'] == true);
  }

  /// 发送消息（文本 / 图片 / 订单卡片）
  ///
  /// 只传当前类型需要的字段，其余保持为空，避免后端校验误会。
  Future<ChatMessage> sendMessage({
    required String msgType,
    String? content,
    String? imageUrl,
    int? orderId,
    String? clientMsgId,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{'msg_type': msgType};
    if (content != null) {
      body['content'] = content;
    }
    if (imageUrl != null) {
      body['image_url'] = imageUrl;
    }
    if (orderId != null) {
      body['order_id'] = orderId;
    }
    if (clientMsgId != null) {
      body['client_msg_id'] = clientMsgId;
    }
    final Map<String, dynamic> data = await _apiClient
        .post<Map<String, dynamic>>('/customer-service/messages', data: body);
    return ChatMessage.fromJson(data);
  }

  /// 标记当前会话已读
  Future<ChatConversation> markRead() async {
    final Map<String, dynamic> data = await _apiClient
        .post<Map<String, dynamic>>('/customer-service/read');
    return ChatConversation.fromJson(data);
  }

  /// 领取客服 WebSocket 短时连接票据
  Future<String> fetchWsTicket() async {
    final Map<String, dynamic> data = await _apiClient
        .post<Map<String, dynamic>>('/customer-service/ws-ticket');
    return data['ticket'] as String? ?? '';
  }

  /// 上传聊天图片到对象存储，返回可访问 URL
  ///
  /// [bytes] 图片二进制；[filename] 需带扩展名，Dio 据此推断 Content-Type。
  Future<String> uploadImage({
    required List<int> bytes,
    required String filename,
  }) async {
    final FormData formData = FormData.fromMap(<String, dynamic>{
      'file': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final Map<String, dynamic> data = await _apiClient
        .postForm<Map<String, dynamic>>(
          '/customer-service/upload',
          formData: formData,
        );
    return data['url'] as String? ?? '';
  }
}
