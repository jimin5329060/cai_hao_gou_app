import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/customer_service_socket.dart';
import '../../data/models/customer_service.dart';
import '../../data/models/order.dart';
import '../../data/services/customer_service_service.dart';
import '../../data/services/order_service.dart';

/// 在线客服页面控制器（全局常驻，供底部 Tab 与未读角标共享）
///
/// 职责：
/// 1. 加载当前用户长期会话与最新历史消息，进入客服 Tab 时标记已读；
/// 2. 发送文本、图片（选择 + 上传 + 发送）、语音（长按录音 + 上传 + 发送）、订单卡片消息；
/// 3. 上拉加载更早历史消息；
/// 4. 维护客服 WebSocket 长连接，接收客服回复 / 会话变更并实时刷新未读数；
/// 5. 断线重连成功后通过 REST 补拉遗漏消息，避免消息丢失；
/// 6. 提供最近订单列表供「发送订单卡片」选择。
class CustomerServiceController extends GetxController {
  /// 构造控制器
  ///
  /// [service] 客服接口服务；[orderService] 订单服务（选择订单卡片用），
  /// 均由路由 Binding 注入。
  CustomerServiceController(this._service, this._orderService);

  /// 客服接口服务
  final CustomerServiceService _service;

  /// 订单服务
  final OrderService _orderService;

  /// 每页历史消息条数
  static const int pageSize = 20;

  /// 单条语音最长时长（秒）：到时自动结束并发送，与后端 voice_duration 上限一致
  static const int maxVoiceDurationSeconds = 60;

  /// 麦克风权限检查超时时间
  ///
  /// 鸿蒙 record_ohos 在 module.json5 未声明 MICROPHONE 权限时，
  /// requestPermissionsFromUser 走 catch 分支且不回调 MethodResult，
  /// Dart 侧 hasPermission 会永久挂起；加超时兜底保证界面至少能给出提示。
  static const Duration voicePermissionTimeout = Duration(seconds: 5);

  /// 当前用户长期会话（尚未发起会话时为 null）
  final Rxn<ChatConversation> conversation = Rxn<ChatConversation>();

  /// 当前会话消息列表（按消息 id 正序）
  final RxList<ChatMessage> messages = <ChatMessage>[].obs;

  /// 是否正在首次加载会话与历史消息
  final RxBool isLoading = false.obs;

  /// 是否正在加载更早历史消息
  final RxBool isLoadingMore = false.obs;

  /// 是否还有更早历史消息
  final RxBool hasMore = false.obs;

  /// 是否正在发送消息（防重复提交）
  final RxBool isSending = false.obs;

  /// 是否正在上传图片或语音
  final RxBool isUploading = false.obs;

  /// 是否正在录音（驱动页面录音浮层显隐）
  final RxBool isRecording = false.obs;

  /// 当前录音已持续秒数（0~60，驱动浮层计时文案）
  final RxInt recordingSeconds = 0.obs;

  /// 首次加载失败提示（空串表示无错误）
  final RxString errorMessage = ''.obs;

  /// WebSocket 连接状态（用于页面顶部连接提示条）
  final Rx<CsSocketState> socketState = CsSocketState.disconnected.obs;

  /// 滚动到底部信号：新消息到达或首次加载完成时自增，页面监听后滚到底部
  final RxInt scrollSignal = 0.obs;

  /// 客服 WebSocket 封装
  CustomerServiceSocket? _socket;

  /// 录音器实例（仅在录音期间存在，结束或取消后立即释放）
  AudioRecorder? _voiceRecorder;

  /// 录音计时器：每秒刷新录音秒数，到 60 秒自动结束
  Timer? _voiceTimer;

  /// 本次录音的临时文件路径
  String? _voiceFilePath;

  /// 录音启动在途时用户是否已提前松手放弃
  ///
  /// 鸿蒙/iOS 首次授权弹窗或插件启动较慢时，startVoiceRecording 可能还没把
  /// isRecording 置为 true 用户就已松手；此标记让在途启动拿到录音器后立即取消，
  /// 避免录音浮层在松手后突然出现、又因为收不到 up 事件而一直卡住。
  bool _voiceStartAbandoned = false;

  /// 录音启动流程（权限检查 + 插件启动）是否仍在进行
  bool _voiceStarting = false;

  /// 供页面判断松手时录音是否还处于启动在途阶段，避免把真正的启动失败
  /// 误判成"授权弹窗"，从而覆盖掉错误信息或给出不准确的引导。
  bool get isVoiceStarting => _voiceStarting;

  /// 当前是否停留在「在线客服」底部 Tab（仅此时收到客服消息自动标记已读）
  bool _isTabActive = false;

  /// 会话代次：登录/退出时自增，用于丢弃旧账号仍在途的异步结果，避免串号
  int _sessionToken = 0;

  /// 底部 Tab 未读角标数量
  ///
  /// 停留在客服 Tab 时页面已展示消息并标记已读，角标恒为 0；
  /// 其他 Tab 下取会话的 user_unread，管理端 Web 回复广播事件后会实时更新。
  int get unreadCount {
    final int unread = conversation.value?.userUnread ?? 0;
    return _isTabActive ? 0 : unread;
  }

  /// 登录态变化回调
  ///
  /// 由 InitialBinding 用 ever 监听 AuthController.currentUser 后调用：
  /// - 用户为 null（退出登录）：释放 WebSocket 并清空当前账号会话、消息与未读状态；
  /// - 用户非 null（登录/注册/冷启动恢复）：重置状态并加载会话、建立实时连接。
  void onUserChanged(dynamic user) {
    _sessionToken++;
    if (user == null) {
      _discardRecording();
      _socket?.dispose();
      _socket = null;
      _isTabActive = false;
      conversation.value = null;
      messages.clear();
      isLoading.value = false;
      isLoadingMore.value = false;
      hasMore.value = false;
      isSending.value = false;
      isUploading.value = false;
      errorMessage.value = '';
      socketState.value = CsSocketState.disconnected;
      return;
    }
    // 新登录用户默认位于首页 Tab，客服未读从服务端会话数据恢复
    _isTabActive = false;
    loadInitial();
  }

  /// 切换底部 Tab 时同步客服 Tab 激活状态
  ///
  /// 进入客服 Tab 时立即将当前会话标记已读，清空未读角标；
  /// 离开客服 Tab 后保持 WebSocket 常驻，后续客服回复只累计未读数。
  void setTabActive(bool active) {
    if (_isTabActive == active) {
      return;
    }
    _isTabActive = active;
    if (active && conversation.value != null) {
      _markReadSilent();
    }
  }

  /// 页面销毁时释放 WebSocket 长连接与重连定时器
  @override
  void onClose() {
    _discardRecording();
    _socket?.dispose();
    _socket = null;
    super.onClose();
  }

  /// 放弃尚未完成的录音启动流程
  ///
  /// 页面松手时若录音还没真正开始（权限检查或插件启动仍在途），调用本方法做标记；
  /// 在途的 [startVoiceRecording] 会在拿到录音器后自行取消并释放，不留下悬挂录音。
  void abandonPendingVoiceStart() {
    _voiceStartAbandoned = true;
  }

  /// 丢弃当前录音（退出登录 / 控制器销毁时调用）
  ///
  /// 只做本地清理：取消计时器、取消录音并释放录音器、清空临时路径与界面状态，
  /// 不上传、不发送任何消息。
  void _discardRecording() {
    _voiceTimer?.cancel();
    _voiceTimer = null;
    final AudioRecorder? recorder = _voiceRecorder;
    _voiceRecorder = null;
    _voiceFilePath = null;
    isRecording.value = false;
    recordingSeconds.value = 0;
    if (recorder != null) {
      // 先取消再释放，避免两个平台调用并发竞争同一个录音器
      unawaited(recorder.cancel().whenComplete(recorder.dispose));
    }
  }

  /// 生成客户端消息唯一 id（用于后端幂等去重）
  String _createClientMsgId() {
    final int timestamp = DateTime.now().millisecondsSinceEpoch;
    final int random = Random().nextInt(100000);
    return 'app-$timestamp-$random';
  }

  /// 首次加载当前账号会话：拉取会话、最新历史消息，按需标记已读并建立实时连接
  ///
  /// 仅当用户当前停留在「在线客服」Tab 时才标记已读；在其它 Tab 收到恢复的会话时
  /// 保留 user_unread，用于底部 Tab 未读角标展示。
  Future<void> loadInitial() async {
    if (isLoading.value) {
      return;
    }
    final int token = _sessionToken;
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final ChatConversation? loadedConversation = await _service
          .fetchConversation();
      // 请求返回前账号已切换/退出：丢弃旧账号结果
      if (token != _sessionToken) {
        return;
      }
      conversation.value = loadedConversation;
      if (conversation.value != null) {
        // 进入页面直接展示最新消息（列表为倒序布局），无需触发滚动动画
        await _refreshLatest(replace: true);
        if (token != _sessionToken) {
          return;
        }
        if (_isTabActive) {
          await _markReadSilent();
        }
      }
      if (token == _sessionToken) {
        _connectSocket();
      }
    } on ApiException catch (error) {
      if (token == _sessionToken) {
        errorMessage.value = error.message;
      }
    } catch (_) {
      if (token == _sessionToken) {
        errorMessage.value = '加载客服消息失败，请稍后重试';
      }
    } finally {
      if (token == _sessionToken) {
        isLoading.value = false;
      }
    }
  }

  /// 拉取最新一页历史消息
  ///
  /// [replace] 为 true 时整体替换当前列表（首次加载）；为 false 时与现有列表
  /// 按消息 id 去重合并（断线重连补拉，保留已加载的更早历史消息）。
  Future<void> _refreshLatest({required bool replace}) async {
    final int token = _sessionToken;
    final ChatMessagePage page = await _service.fetchMessages(
      limit: replace ? pageSize : 50,
    );
    // 请求返回前账号已切换/退出：丢弃结果，避免把旧账号消息写入当前列表
    if (token != _sessionToken) {
      return;
    }
    if (replace) {
      messages.assignAll(page.items);
      hasMore.value = page.hasMore;
      return;
    }
    final Map<int, ChatMessage> merged = <int, ChatMessage>{
      for (final ChatMessage msg in messages) msg.id: msg,
    };
    for (final ChatMessage msg in page.items) {
      merged[msg.id] = msg;
    }
    final List<ChatMessage> sorted = merged.values.toList()
      ..sort((ChatMessage a, ChatMessage b) => a.id.compareTo(b.id));
    messages.assignAll(sorted);
    if (messages.length <= page.items.length) {
      hasMore.value = page.hasMore;
    }
  }

  /// 静默标记当前会话已读（失败不打断聊天界面）
  Future<void> _markReadSilent() async {
    if (conversation.value == null) {
      return;
    }
    final int token = _sessionToken;
    try {
      final ChatConversation updated = await _service.markRead();
      // 请求返回前账号已切换/退出：不写入旧账号状态
      if (token != _sessionToken) {
        return;
      }
      conversation.value = updated;
    } on ApiException catch (_) {
      // 标记已读失败不影响消息收发
    } catch (_) {
      // 忽略解析等异常
    }
  }

  /// 建立客服 WebSocket 连接（先关闭旧连接，避免重复连接）
  void _connectSocket() {
    _socket?.dispose();
    final CustomerServiceSocket socket = CustomerServiceSocket(
      ticketProvider: _service.fetchWsTicket,
      onEvent: _handleSocketEvent,
      onStateChanged: (CsSocketState state) {
        socketState.value = state;
      },
      onReconnected: _resyncAfterReconnect,
    );
    _socket = socket;
    socket.connect();
  }

  /// 处理服务端推送事件（消息 / 会话变更）
  void _handleSocketEvent(Map<String, dynamic> event) {
    final String type = event['type'] as String? ?? '';
    if (type != 'message' && type != 'conversation') {
      return;
    }
    final Object? rawConversation = event['conversation'];
    if (rawConversation is Map) {
      conversation.value = ChatConversation.fromJson(
        Map<String, dynamic>.from(rawConversation),
      );
    }
    if (type == 'message' && event['message'] is Map) {
      final ChatMessage msg = ChatMessage.fromJson(
        Map<String, dynamic>.from(event['message'] as Map),
      );
      final bool appended = _upsertMessage(msg);
      if (appended) {
        scrollSignal.value++;
      }
      // 仅当停留在客服 Tab 时立即标记已读；在其它 Tab 保留未读数供底部角标展示
      if (!msg.isUser && _isTabActive) {
        _markReadSilent();
      }
    }
  }

  /// 断线重连成功后补拉会话与遗漏消息（按 id 合并去重）
  Future<void> _resyncAfterReconnect() async {
    try {
      final ChatConversation? latestConversation = await _service
          .fetchConversation();
      if (latestConversation != null) {
        conversation.value = latestConversation;
        await _refreshLatest(replace: false);
        scrollSignal.value++;
        // 重连补拉后仅在客服 Tab 激活时清未读，其它 Tab 保留角标计数
        if (latestConversation.userUnread > 0 && _isTabActive) {
          await _markReadSilent();
        }
      }
    } catch (_) {
      // 补拉失败时保留本地已加载消息，等待下次重连
    }
  }

  /// 按消息 id 去重写入本地列表
  ///
  /// 返回 true 表示新增了一条消息（需要触发滚动到底部）。
  bool _upsertMessage(ChatMessage msg) {
    final int index = messages.indexWhere(
      (ChatMessage item) => item.id == msg.id,
    );
    if (index >= 0) {
      messages[index] = msg;
      return false;
    }
    messages.add(msg);
    messages.sort((ChatMessage a, ChatMessage b) => a.id.compareTo(b.id));
    return true;
  }

  /// 发送文本消息
  ///
  /// 返回 null 表示成功；返回字符串表示失败原因（可直接提示用户）。
  Future<String?> sendText(String rawText) async {
    final String text = rawText.trim();
    if (text.isEmpty) {
      return '请输入消息内容';
    }
    if (text.length > 2000) {
      return '单条消息最多 2000 个字';
    }
    if (isSending.value) {
      return null;
    }
    isSending.value = true;
    final bool wasNewConversation = conversation.value == null;
    try {
      final ChatMessage msg = await _service.sendMessage(
        msgType: 'text',
        content: text,
        clientMsgId: _createClientMsgId(),
      );
      _upsertMessage(msg);
      scrollSignal.value++;
      if (wasNewConversation) {
        await _afterFirstMessage();
      }
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '消息发送失败，请稍后重试';
    } finally {
      isSending.value = false;
    }
  }

  /// 发送图片消息（相册支持多选并统一上传）
  ///
  /// 拍照仍为单张；从相册进入时用 pickMultiImage 一次选多张。
  /// 全流程：选择（压缩到最长边 1600、质量 80）→ 统一逐张上传到对象存储并逐张发送
  /// 图片消息 → 全部结束后只触发一次滚动与首次建会话刷新，底部只显示一个上传中转圈。
  /// 多张图片会在聊天页按「同分钟连续图片」自动合并为一个气泡展示。
  /// 返回 null 表示成功或用户取消；返回字符串表示失败原因（部分失败会说明成功/失败张数）。
  Future<String?> pickAndSendImage({required ImageSource source}) async {
    if (isUploading.value || isSending.value) {
      return null;
    }
    List<XFile> files = <XFile>[];
    try {
      if (source == ImageSource.gallery) {
        // 相册：一次选择多张，压缩参数与单张保持一致，避免多选原图占用过多内存
        files = await ImagePicker().pickMultiImage(
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 80,
        );
      } else {
        // 拍照：仍只拍一张
        final XFile? file = await ImagePicker().pickImage(
          source: source,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 80,
        );
        if (file != null) {
          files = <XFile>[file];
        }
      }
    } catch (_) {
      return source == ImageSource.camera ? '无法打开相机，请检查相机权限' : '无法打开相册，请检查相册权限';
    }
    if (files.isEmpty) {
      return null;
    }

    isUploading.value = true;
    final bool wasNewConversation = conversation.value == null;
    int successCount = 0;
    String? firstError;
    try {
      for (final XFile file in files) {
        try {
          final List<int> bytes = await file.readAsBytes();
          // 文件名缺少扩展名时补 .jpg，确保 Dio 推断为 image/jpeg
          String filename = file.name;
          if (!filename.contains('.')) {
            filename = '$filename.jpg';
          }
          final String url = await _service.uploadImage(
            bytes: bytes,
            filename: filename,
          );
          final ChatMessage msg = await _service.sendMessage(
            msgType: 'image',
            imageUrl: url,
            clientMsgId: _createClientMsgId(),
          );
          _upsertMessage(msg);
          successCount++;
        } on ApiException catch (error) {
          // 单张失败不中断其余图片，记录首个错误用于最后提示
          firstError ??= error.message;
        } catch (_) {
          firstError ??= '图片发送失败，请稍后重试';
        }
      }

      // 统一在全部上传/发送结束后滚动一次；首条消息触发的建会话刷新也只做一次
      if (successCount > 0) {
        scrollSignal.value++;
        if (wasNewConversation) {
          await _afterFirstMessage();
        }
      }
      if (successCount == 0) {
        return firstError ?? '图片发送失败，请稍后重试';
      }
      final int failedCount = files.length - successCount;
      if (failedCount > 0) {
        return '已发送 $successCount 张，$failedCount 张失败'
            '${firstError == null ? '' : '：$firstError'}';
      }
      return null;
    } finally {
      isUploading.value = false;
    }
  }

  /// 开始录音（页面长按「语音」按钮时调用）
  ///
  /// 流程：检查麦克风权限 → 以 AAC/M4A 格式录到系统临时目录 → 启动每秒计时。
  /// 录音文件后缀 .m4a 与 aacLc 编码器的 MPEG-4 容器一致，后端按该后缀放行。
  /// 使用系统临时目录可避免额外引入 path_provider 依赖，三端均可写。
  /// 返回 null 表示成功；返回字符串表示失败原因（可直接提示用户）。
  Future<String?> startVoiceRecording() async {
    if (isRecording.value || isUploading.value || isSending.value) {
      return null;
    }
    final int token = _sessionToken;
    final AudioRecorder recorder = AudioRecorder();
    _voiceStartAbandoned = false;
    _voiceStarting = true;
    try {
      // 超时兜底：鸿蒙端权限未声明时插件不回调 result，避免长按后无任何反馈
      bool granted;
      try {
        granted = await recorder.hasPermission().timeout(
          voicePermissionTimeout,
        );
      } on TimeoutException {
        await recorder.dispose();
        return '麦克风权限检查超时，请确认已授权麦克风';
      }
      if (!granted) {
        await recorder.dispose();
        return '没有麦克风权限，请在系统设置中开启';
      }
      // 权限请求返回前账号已切换/退出：释放录音器，不启动录音
      if (token != _sessionToken) {
        await recorder.dispose();
        return null;
      }
      final String path =
          '${Directory.systemTemp.path}/cs_voice_'
          '${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(10000)}.m4a';
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: path,
      );
      // 启动在途期间用户已松手：立刻取消，不要让浮层在无人按压时弹出
      if (_voiceStartAbandoned) {
        _voiceStartAbandoned = false;
        await recorder.cancel().whenComplete(recorder.dispose);
        return null;
      }
      if (token != _sessionToken) {
        await recorder.cancel().whenComplete(recorder.dispose);
        return null;
      }
      _voiceRecorder = recorder;
      _voiceFilePath = path;
      recordingSeconds.value = 0;
      isRecording.value = true;
      _voiceTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        final int next = recordingSeconds.value + 1;
        if (next >= maxVoiceDurationSeconds) {
          recordingSeconds.value = maxVoiceDurationSeconds;
          // 到 60 秒自动结束并发送；此处不等待结果，状态由 stopVoiceRecording 收尾
          unawaited(stopVoiceRecording(cancel: false));
          return;
        }
        recordingSeconds.value = next;
      });
      return null;
    } catch (_) {
      // 启动失败时确保录音器资源释放，避免一直占用麦克风
      unawaited(recorder.cancel().whenComplete(recorder.dispose));
      return '无法开始录音，请检查麦克风权限';
    } finally {
      // 无论启动成功、失败还是被放弃，都结束在途标记
      _voiceStarting = false;
    }
  }

  /// 结束录音（页面松开「语音」按钮 / 上滑取消 / 计时到上限时调用）
  ///
  /// [cancel] 为 true 时直接丢弃录音，不上传不发送；为 false 时上传音频文件，
  /// 再以 msg_type=voice 发送（附 voice_url 与 voice_duration）。
  /// 返回 null 表示成功或用户取消；返回字符串表示失败原因（可直接提示用户）。
  Future<String?> stopVoiceRecording({required bool cancel}) async {
    if (!isRecording.value || _voiceRecorder == null) {
      return null;
    }
    final int token = _sessionToken;
    final AudioRecorder recorder = _voiceRecorder!;
    final String? path = _voiceFilePath;
    final int duration = recordingSeconds.value;
    _voiceTimer?.cancel();
    _voiceTimer = null;
    _voiceRecorder = null;
    _voiceFilePath = null;
    isRecording.value = false;

    if (cancel) {
      await recorder.cancel().whenComplete(recorder.dispose);
      recordingSeconds.value = 0;
      return null;
    }

    try {
      final String? savedPath = await recorder.stop();
      await recorder.dispose();
      final String filePath = savedPath ?? path ?? '';
      if (filePath.isEmpty) {
        return '录音失败，请重试';
      }
      final File file = File(filePath);
      if (!await file.exists()) {
        return '录音失败，请重试';
      }
      // 不足 1 秒按太短处理，与后端 voice_duration >= 1 的校验保持一致
      if (duration < 1) {
        return '录音时间太短，请重新录制';
      }
      final List<int> bytes = await file.readAsBytes();
      // 读完立即删除临时文件，避免长期占用设备存储
      try {
        await file.delete();
      } catch (_) {
        // 删除失败不影响发送
      }
      if (token != _sessionToken) {
        return null;
      }

      isUploading.value = true;
      final bool wasNewConversation = conversation.value == null;
      try {
        final String url = await _service.uploadVoice(
          bytes: bytes,
          filename: 'voice.m4a',
        );
        if (url.isEmpty) {
          return '语音上传失败，请稍后重试';
        }
        final ChatMessage msg = await _service.sendMessage(
          msgType: 'voice',
          voiceUrl: url,
          voiceDuration: duration,
          clientMsgId: _createClientMsgId(),
        );
        if (token != _sessionToken) {
          return null;
        }
        _upsertMessage(msg);
        scrollSignal.value++;
        if (wasNewConversation) {
          await _afterFirstMessage();
        }
        return null;
      } on ApiException catch (error) {
        return error.message;
      } catch (_) {
        return '语音发送失败，请稍后重试';
      } finally {
        isUploading.value = false;
      }
    } catch (_) {
      unawaited(recorder.cancel().whenComplete(recorder.dispose));
      return '录音结束失败，请重试';
    } finally {
      recordingSeconds.value = 0;
    }
  }

  /// 发送订单卡片消息
  ///
  /// 返回 null 表示成功；返回字符串表示失败原因。
  Future<String?> sendOrderCard(Order order) async {
    if (isSending.value) {
      return null;
    }
    isSending.value = true;
    final bool wasNewConversation = conversation.value == null;
    try {
      final ChatMessage msg = await _service.sendMessage(
        msgType: 'order',
        orderId: order.id,
        clientMsgId: _createClientMsgId(),
      );
      _upsertMessage(msg);
      scrollSignal.value++;
      if (wasNewConversation) {
        await _afterFirstMessage();
      }
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '订单卡片发送失败，请稍后重试';
    } finally {
      isSending.value = false;
    }
  }

  /// 用户首次发送消息后：后端会创建会话并写入系统欢迎语，
  /// 这里刷新会话与消息列表，并建立实时连接。
  Future<void> _afterFirstMessage() async {
    try {
      conversation.value = await _service.fetchConversation();
      await _refreshLatest(replace: true);
    } catch (_) {
      // 刷新失败时仍保留已发送消息，后续重连或重进页面会补齐
    } finally {
      // 无论刷新是否成功都重新建立实时连接，避免停留在旧连接上
      _connectSocket();
    }
  }

  /// 加载更早的历史消息（向前分页，按 id 去重后插入列表头部）
  Future<void> loadOlderMessages() async {
    if (isLoadingMore.value || !hasMore.value || messages.isEmpty) {
      return;
    }
    isLoadingMore.value = true;
    try {
      final int oldestId = messages.first.id;
      final ChatMessagePage page = await _service.fetchMessages(
        beforeId: oldestId,
        limit: pageSize,
      );
      final Set<int> existingIds = messages
          .map((ChatMessage m) => m.id)
          .toSet();
      final List<ChatMessage> older = page.items
          .where((ChatMessage m) => existingIds.add(m.id))
          .toList();
      messages.insertAll(0, older);
      hasMore.value = page.hasMore;
    } on ApiException catch (_) {
      // 加载失败保持 hasMore，用户可再次触发加载
    } catch (_) {
      // 忽略其它异常
    } finally {
      isLoadingMore.value = false;
    }
  }

  /// 查询当前用户最近订单（用于「发送订单卡片」底部选择面板）
  Future<List<Order>> fetchRecentOrders() {
    return _orderService.fetchMyOrders(limit: 10, offset: 0);
  }
}
