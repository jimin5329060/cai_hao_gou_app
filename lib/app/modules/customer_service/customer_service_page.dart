import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/customer_service_socket.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_loading_indicator.dart';
import '../../data/models/customer_service.dart';
import '../../data/models/order.dart';
import 'customer_service_controller.dart';

/// 消息列表的展示单元
///
/// [messages] 为合并后的一组消息：普通消息只有 1 条，
/// 同一分钟内连续图片会有多条；[key] 用组内首条消息 id 生成，
/// 保证图片合并/拆分时列表项仍有稳定标识供Flutter复用 Element。
class _ChatDisplayItem {
  const _ChatDisplayItem({required this.key, required this.messages});

  /// 列表项稳定 key 字符串（取组内首条消息 id）
  final String key;

  /// 该展示单元包含的消息（时间正序）
  final List<ChatMessage> messages;

  /// 是否为「同分钟连续图片」合并组
  bool get isImageGroup => messages.length > 1;
}

/// 「在线客服」页面
///
/// 聊天交互：
/// - 顶部细条展示 WebSocket 实时连接状态；
/// - 中间倒序展示文本 / 图片 / 语音 / 订单卡片 / 系统消息气泡，进入时直接停在最新消息，
///   顶部支持加载更早历史，拖动列表自动收起键盘；
/// - 点击聊天区域空白处收起软键盘；
/// - 底部输入框发送文本，快捷按钮发送图片（拍照 / 相册）与订单卡片，
///  「语音」按钮长按录音、松开发送、上滑取消；点击语音气泡播放；
/// - 进入页面自动加载长期会话与最新消息并标记已读，收到新消息自动滚动到底部。
class CustomerServicePage extends StatefulWidget {
  /// 构造在线客服页面
  const CustomerServicePage({super.key});

  /// 创建页面状态
  @override
  State<CustomerServicePage> createState() => _CustomerServicePageState();
}

/// 在线客服页面状态
///
/// 负责输入框、滚动控制器、滚动到底部信号监听与图片预览等 UI 生命周期；
/// 业务状态统一由 [CustomerServiceController] 管理。
class _CustomerServicePageState extends State<CustomerServicePage> {
  /// 客服页面控制器（由路由 Binding 延迟注入）
  late final CustomerServiceController _controller =
      Get.find<CustomerServiceController>();

  /// 消息列表滚动控制器
  final ScrollController _scrollController = ScrollController();

  /// 文本输入控制器
  final TextEditingController _textController = TextEditingController();

  /// 文本输入框焦点控制
  final FocusNode _focusNode = FocusNode();

  /// 语音播放器：整页共用一个，播放新语音前先停止上一条
  final AudioPlayer _voicePlayer = AudioPlayer();

  /// 语音播放结束监听句柄（播放完成自动恢复为未播放图标）
  late final StreamSubscription<void> _voiceCompleteSubscription;

  /// 当前正在播放的语音 URL（null 表示未在播放）
  String? _playingVoiceUrl;

  /// 长按语音按钮的识别定时器（长按 350ms 后开始录音）
  Timer? _voicePressTimer;

  /// 本次长按是否已触发录音（避免重复触发与误判松手）
  bool _voicePressTriggered = false;

  /// 「语音」按钮当前是否被按住（用于按下态高亮，确认手指确实命中了按钮）
  bool _voicePressing = false;

  /// 录音期间手指相对按下点的垂直位移（负数表示上滑）
  double _recordDragDy = 0;

  /// 是否已进入「上滑取消」区域
  bool _recordCancelZone = false;

  /// 底部滚动信号监听句柄
  late final Worker _scrollWorker;

  /// 顶部「加载更早消息」列表项的稳定 key
  static const Key _historyHeaderKey = ValueKey<String>(
    'customer-service-history-header',
  );

  /// 展示单元 key 前缀：完整 key 为前缀 + 展示单元内首条消息 id。
  /// 与单条消息 key 分开，避免「图片合并成组」时新旧 key 混淆导致元素无法复用。
  static const String _displayItemKeyPrefix = 'customer-service-display-';

  /// 列表是否使用倒序布局
  ///
  /// 当所有消息单元总高度超过消息窗口时才为 true；否则顶部对齐。
  /// 初始按已有消息数量做一次猜测，拿到真实布局尺寸后由 maxScrollExtent 校正。
  bool _shouldReverseList = false;

  /// 是否已经拿到过列表的真实布局尺寸（拿到后完全以实际高度为准）
  bool _hasMeasuredListHeight = false;

  /// 初始化：监听滚动到底部信号
  @override
  void initState() {
    super.initState();
    // 页面创建时若数据已加载完成，先用消息数量做初始布局猜测，避免大量消息先显示顶部再切换
    _shouldReverseList =
        _controller.hasMore.value || _controller.messages.length > 3;
    _scrollWorker = ever<int>(
      _controller.scrollSignal,
      (_) => _scrollToBottom(),
    );
    _voiceCompleteSubscription = _voicePlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() => _playingVoiceUrl = null);
      }
    });
  }

  /// 释放监听、输入控制器与滚动控制器
  @override
  void dispose() {
    _scrollWorker.dispose();
    _voicePressTimer?.cancel();
    _voiceCompleteSubscription.cancel();
    unawaited(_voicePlayer.dispose());
    _textController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 收起软键盘
  ///
  /// 仅在输入框当前持有焦点时取消焦点，避免影响其它可能存在的焦点状态。
  void _dismissKeyboard() {
    if (_focusNode.hasFocus) {
      _focusNode.unfocus();
    }
  }

  /// 是否使用顶部对齐的消息列表
  ///
  /// 由 [_shouldReverseList] 取反：列表内容能放进消息窗口时顶部对齐，
  /// 内容超出窗口时才倒序并默认停在最新消息底部。
  bool get _topAlignList => !_shouldReverseList;

  /// 根据列表真实滚动尺寸校正倒序/顶部对齐布局
  ///
  /// ScrollMetrics.maxScrollExtent 大于 0 表示所有消息单元总高度已经超过消息窗口，
  /// 需要倒序并初始停在最新消息；等于 0 表示能完整放下，使用顶部对齐。
  /// 首次拿到真实尺寸后就不再依赖消息条数猜测，完全按高度判断。
  void _refreshListLayoutFromMetrics(ScrollMetrics metrics) {
    _hasMeasuredListHeight = true;
    final bool overflow = metrics.maxScrollExtent > 0.5;
    if (_shouldReverseList == overflow) {
      return;
    }
    // 在布局回调中只标记，下一帧再 setState，避免在 build/layout 期间改动组件树
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _shouldReverseList == overflow) {
        return;
      }
      setState(() {
        _shouldReverseList = overflow;
      });
    });
  }

  /// 新消息到达后滚动回最新消息
  ///
  /// 倒序列表最新消息位于最小滚动偏移处；顶部对齐列表最新消息位于最大滚动偏移处。
  /// 当前已经位于最新消息时不执行任何动画，避免新消息插入或首次加载时列表抖动；
  /// 只有用户正在查看更早历史消息时才平滑滚回底部。
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      final ScrollPosition position = _scrollController.position;
      final bool topAligned = _topAlignList;
      final double target = topAligned
          ? position.maxScrollExtent
          : position.minScrollExtent;
      final bool alreadyAtLatest = topAligned
          ? position.pixels >= target - 1
          : position.pixels <= target + 1;
      if (alreadyAtLatest) {
        return;
      }
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  /// 构建页面骨架
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('在线客服')),
      // 录音浮层盖在聊天页之上：点击聊天区域任意非输入控件位置时收起软键盘；
      // 子级按钮/输入框手势优先响应
      body: Stack(
        children: <Widget>[
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _dismissKeyboard,
            child: Column(
              children: <Widget>[
                _buildConnectionBar(),
                _buildClosedBanner(),
                Expanded(child: _buildMessages()),
                _buildComposer(),
              ],
            ),
          ),
          // 录音期间显示居中浮层，秒数与取消态由内部 Obx 局部刷新
          Obx(
            () => _controller.isRecording.value
                ? _buildRecordingOverlay()
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  /// 构建 WebSocket 连接状态细条
  ///
  /// 已连接显示绿色「消息实时同步」；连接中 / 断线重连显示对应提示，
  /// 让用户知道当前消息是否为实时刷新状态。
  Widget _buildConnectionBar() {
    return Obx(() {
      final CsSocketState state = _controller.socketState.value;
      final Color background;
      final Color foreground;
      final String label;
      final Widget leading;
      switch (state) {
        case CsSocketState.connected:
          background = const Color(0xFFE8F8F1);
          foreground = const Color(0xFF008F5F);
          label = '客服在线，消息实时同步';
          leading = Container(
            width: 6.r,
            height: 6.r,
            decoration: BoxDecoration(
              color: foreground,
              shape: BoxShape.circle,
            ),
          );
        case CsSocketState.connecting:
          background = const Color(0xFFFFF7E8);
          foreground = const Color(0xFFD48806);
          label = '正在连接客服…';
          leading = SizedBox(
            width: 10.r,
            height: 10.r,
            child: CircularProgressIndicator(
              strokeWidth: 1.5,
              color: foreground,
            ),
          );
        case CsSocketState.disconnected:
          background = const Color(0xFFF2F3F5);
          foreground = AppTheme.textSecondary;
          label = '连接已断开，正在自动重连…';
          leading = Icon(
            Icons.cloud_off_outlined,
            size: 12.r,
            color: foreground,
          );
      }
      return Container(
        width: double.infinity,
        color: background,
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            leading,
            SizedBox(width: 6.w),
            Text(
              label,
              style: TextStyle(fontSize: 11.sp, color: foreground),
            ),
          ],
        ),
      );
    });
  }

  /// 构建会话已关闭提示条
  ///
  /// 会话被管理端关闭后用户仍可继续发消息，发送或客服回复会自动重新打开；
  /// 这里给出说明，避免用户误以为无法继续咨询。
  Widget _buildClosedBanner() {
    return Obx(() {
      if (_controller.conversation.value?.isClosed != true) {
        return const SizedBox.shrink();
      }
      return Container(
        width: double.infinity,
        color: const Color(0xFFFFF7E8),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
        child: Text(
          '会话已关闭，发送新消息会自动重新开启',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.sp, color: const Color(0xFFD48806)),
        ),
      );
    });
  }

  /// 构建消息区域（首次加载 / 加载失败 / 空会话 / 消息列表）
  Widget _buildMessages() {
    return Obx(() {
      // 首次加载且暂无消息：展示品牌动效加载态
      if (_controller.isLoading.value && _controller.messages.isEmpty) {
        return const Center(
          child: BrandLoadingIndicator(text: '正在加载客服消息…', logoSize: 42),
        );
      }
      // 首次加载失败且无消息：展示错误与重试按钮
      if (_controller.errorMessage.value.isNotEmpty &&
          _controller.messages.isEmpty) {
        return _buildErrorState();
      }
      // 尚未发起过会话或暂无消息：展示引导文案
      if (_controller.messages.isEmpty) {
        return _buildEmptyState();
      }
      return _buildMessageList();
    });
  }

  /// 构建首次加载失败占位
  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.cloud_off_outlined,
              size: 48.r,
              color: AppTheme.textSecondary,
            ),
            SizedBox(height: 12.h),
            Text(
              _controller.errorMessage.value,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.sp, color: AppTheme.textSecondary),
            ),
            SizedBox(height: 16.h),
            FilledButton(
              onPressed: _controller.loadInitial,
              child: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建空会话占位
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64.r,
              height: 64.r,
              decoration: BoxDecoration(
                color: AppTheme.brandGreen.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.support_agent_rounded,
                size: 34.r,
                color: AppTheme.brandGreen,
              ),
            ),
            SizedBox(height: 14.h),
            Text(
              '您好，这里是菜好购在线客服',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              '发送消息即可开始咨询，客服会尽快回复',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.sp, color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  /// 列表布局按实际内容高度决定：
  /// - 所有消息单元总高度能放进消息窗口：正序顶部对齐，空白留在下方；
  /// - 总高度超过消息窗口：reverse + 倒序索引，进入页面直接停在最新消息底部，
  ///   不会出现先顶部再动画弹到底部的过程。
  /// 首次拿到列表真实尺寸前用消息数量做初始猜测，避免大量消息先显示顶部再切换；
  /// 之后完全以 ScrollMetrics.maxScrollExtent 判断（大于 0 即内容超出窗口）。
  /// 拖动列表时通过 keyboardDismissBehavior 自动收起软键盘。
  ///
  /// 每个列表项使用稳定的消息 id 作为 key，并通过 findChildIndexCallback
  /// 在消息插入 / 删除导致索引变化时把旧 Element 迁移到新索引，
  /// 避免原图片消息被错配到新 URL 后重新加载而再次转圈。
  Widget _buildMessageList() {
    final List<ChatMessage> messages = _controller.messages;
    // 把「同一分钟内连续图片」合并成展示单元；列表只按展示单元排布，
    // 原始数据（分页、未读、滚动信号）仍以单条消息为准，不受展示合并影响。
    final List<_ChatDisplayItem> items = _buildDisplayItems(messages);
    final bool hasMore = _controller.hasMore.value;
    // 尚未拿到真实高度时，消息较多或存在历史入口先按倒序渲染，避免首屏从顶部跳到底部
    if (!_hasMeasuredListHeight && (items.length > 3 || hasMore)) {
      _shouldReverseList = true;
    }
    final bool topAligned = _topAlignList;
    return NotificationListener<ScrollMetricsNotification>(
      // 列表布局完成后用真实滚动尺寸校正布局模式
      onNotification: (ScrollMetricsNotification notification) {
        _refreshListLayoutFromMetrics(notification.metrics);
        return false;
      },
      child: ListView.builder(
        // 顶部对齐与倒序布局切换时强制重建列表，避免沿用旧滚动方向
        key: ValueKey<bool>(topAligned),
        controller: _scrollController,
        reverse: !topAligned,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 12.h),
        itemCount: items.length + (hasMore ? 1 : 0),
        // 根据稳定 key 反查该展示单元在当前列表中的最新 builder 索引；
        // 返回 null 表示该 key 对应项已不存在，Flutter 会回收旧 Element
        findChildIndexCallback: (Key key) {
          if (key == _historyHeaderKey) {
            if (!hasMore) {
              return null;
            }
            // 顶部对齐时历史入口在最前；倒序时最后一项显示在最上方
            return topAligned ? 0 : items.length;
          }
          if (key is ValueKey<String> &&
              key.value.startsWith(_displayItemKeyPrefix)) {
            final int firstMessageId =
                int.tryParse(
                  key.value.substring(_displayItemKeyPrefix.length),
                ) ??
                -1;
            final int position = items.indexWhere(
              (_ChatDisplayItem item) =>
                  item.messages.first.id == firstMessageId,
            );
            if (position < 0) {
              return null;
            }
            // 顶部对齐时第 0 项可能是历史入口；倒序时越靠后的项索引越小
            return topAligned
                ? position + (hasMore ? 1 : 0)
                : items.length - 1 - position;
          }
          return null;
        },
        itemBuilder: (BuildContext context, int index) {
          // 历史消息加载入口：顶部对齐时排在最前，倒序时排在最后（显示在最上方）
          if (hasMore && index == (topAligned ? 0 : items.length)) {
            return KeyedSubtree(
              key: _historyHeaderKey,
              child: _buildHistoryHeader(),
            );
          }
          // 顶部对齐按数据正序（需跳过可能存在的历史入口）；倒序 index=0 为最新消息
          final _ChatDisplayItem item =
              items[topAligned
                  ? index - (hasMore ? 1 : 0)
                  : items.length - 1 - index];
          // 以展示单元首条消息 id 作为稳定 key，保证新增图片时已有气泡元素被复用
          return KeyedSubtree(
            key: ValueKey<String>('$_displayItemKeyPrefix${item.key}'),
            child: item.isImageGroup
                ? _buildImageGroupItem(item.messages)
                : _buildMessageItem(item.messages.first),
          );
        },
      ),
    );
  }

  /// 把原始消息列表转换为页面展示单元列表
  ///
  /// 分组规则见 [groupChatMessagesForDisplay]；key 取组内首条消息 id，
  /// 这样同一分钟内又有新图片进来时，已存在的分组 key 不变，气泡可平滑复用。
  List<_ChatDisplayItem> _buildDisplayItems(List<ChatMessage> messages) {
    return groupChatMessagesForDisplay(messages)
        .map(
          (List<ChatMessage> group) =>
              _ChatDisplayItem(key: '${group.first.id}', messages: group),
        )
        .toList();
  }

  /// 构建列表顶部的历史消息加载入口
  Widget _buildHistoryHeader() {
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Center(
        child: _controller.isLoadingMore.value
            ? SizedBox(
                width: 18.r,
                height: 18.r,
                child: const CircularProgressIndicator(strokeWidth: 2),
              )
            : TextButton(
                onPressed: _loadOlderMessages,
                child: const Text('加载更早消息'),
              ),
      ),
    );
  }

  /// 加载更早历史消息并收起软键盘
  ///
  /// 列表为倒序布局，旧消息插入数据头部后会追加显示在当前内容上方，
  /// 原有消息相对底部的位置不变，因此无需手动修改滚动偏移即可保持阅读位置。
  Future<void> _loadOlderMessages() async {
    _dismissKeyboard();
    if (_controller.isLoadingMore.value || !_controller.hasMore.value) {
      return;
    }
    await _controller.loadOlderMessages();
  }

  /// 构建单条消息（系统消息居中，用户消息在右，客服消息在左）
  Widget _buildMessageItem(ChatMessage message) {
    if (message.isSystem) {
      return _buildSystemMessage(message);
    }
    final bool isUser = message.isUser;
    final BorderRadius bubbleRadius = BorderRadius.only(
      topLeft: Radius.circular(12.r),
      topRight: Radius.circular(12.r),
      bottomLeft: Radius.circular(isUser ? 12.r : 4.r),
      bottomRight: Radius.circular(isUser ? 4.r : 12.r),
    );
    // 语音气泡：宽度随秒数变化，点击播放/暂停
    if (message.msgType == 'voice') {
      return _buildVoiceMessageItem(message, isUser: isUser);
    }
    // 图片气泡用紧贴图片的裁剪圆角，其它气泡用普通圆角容器
    if (message.msgType == 'image') {
      final String url = message.imageUrl ?? '';
      return Padding(
        padding: EdgeInsets.only(bottom: 12.h),
        child: Row(
          mainAxisAlignment: isUser
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (!isUser) ...<Widget>[_buildAgentAvatar(), SizedBox(width: 8.w)],
            Flexible(
              child: Column(
                crossAxisAlignment: isUser
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: <Widget>[
                  _buildImageBubble(url),
                  SizedBox(height: 4.h),
                  _buildTimeText(message),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (!isUser) ...<Widget>[_buildAgentAvatar(), SizedBox(width: 8.w)],
          Flexible(
            child: Column(
              crossAxisAlignment: isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: <Widget>[
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.72,
                  ),
                  child: Container(
                    padding: message.msgType == 'order'
                        ? EdgeInsets.all(5.w)
                        : EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
                    decoration: BoxDecoration(
                      color: isUser ? AppTheme.brandGreen : Colors.white,
                      borderRadius: bubbleRadius,
                    ),
                    child: message.msgType == 'order'
                        ? _buildOrderMessage(message)
                        : Text(
                            message.content ?? '',
                            style: TextStyle(
                              fontSize: 14.5.sp,
                              height: 1.45,
                              color: isUser
                                  ? Colors.white
                                  : AppTheme.textPrimary,
                            ),
                          ),
                  ),
                ),
                SizedBox(height: 4.h),
                _buildTimeText(message),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建系统消息（居中灰色小胶囊）
  Widget _buildSystemMessage(ChatMessage message) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Center(
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.82,
          ),
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: const Color(0xFFECEEF2),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Text(
            message.content ?? '',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.sp,
              height: 1.4,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  /// 构建客服头像
  Widget _buildAgentAvatar() {
    return Container(
      width: 34.r,
      height: 34.r,
      decoration: BoxDecoration(
        color: AppTheme.brandGreen.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.support_agent_rounded,
        size: 20.r,
        color: AppTheme.brandGreen,
      ),
    );
  }

  /// 构建消息时间文案
  Widget _buildTimeText(ChatMessage message) {
    return Text(
      message.timeText,
      style: TextStyle(fontSize: 10.5.sp, color: AppTheme.textSecondary),
    );
  }

  /// 构建语音消息行：头像、气泡与时间标签，布局规则与文本气泡一致
  Widget _buildVoiceMessageItem(ChatMessage message, {required bool isUser}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (!isUser) ...<Widget>[_buildAgentAvatar(), SizedBox(width: 8.w)],
          Flexible(
            child: Column(
              crossAxisAlignment: isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: <Widget>[
                _buildVoiceBubble(message, isUser: isUser),
                SizedBox(height: 4.h),
                _buildTimeText(message),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建语音气泡
  ///
  /// 宽度随秒数线性增长（最短 90.w、最长 220.w），内部为播放/暂停图标、
  /// 简化声波条与时长文案；点击整条气泡即可播放或暂停。
  Widget _buildVoiceBubble(ChatMessage message, {required bool isUser}) {
    final int duration = (message.voiceDuration ?? 0).clamp(1, 60);
    final double width = (72.w + duration * 2.6.w).clamp(90.w, 220.w);
    final String? url = message.voiceUrl;
    final bool playing =
        url != null && url.isNotEmpty && _playingVoiceUrl == url;
    final Color foreground = isUser ? Colors.white : AppTheme.textPrimary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggleVoicePlayback(message),
      child: Container(
        width: width,
        height: 42.h,
        padding: EdgeInsets.symmetric(horizontal: 10.w),
        decoration: BoxDecoration(
          color: isUser ? AppTheme.brandGreen : Colors.white,
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              playing ? Icons.pause_circle_filled : Icons.play_circle_outline,
              size: 21.r,
              color: isUser ? Colors.white : AppTheme.brandGreen,
            ),
            SizedBox(width: 7.w),
            Expanded(
              child: _buildVoiceWaveform(
                active: playing,
                color: foreground.withValues(alpha: playing ? 0.95 : 0.55),
              ),
            ),
            SizedBox(width: 6.w),
            Text(
              message.voiceDurationText,
              style: TextStyle(
                fontSize: 11.5.sp,
                color: foreground.withValues(alpha: 0.75),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建语音气泡内的简化声波条
  ///
  /// 播放中提高不透明度，仅作视觉反馈，不表示真实音频振幅。
  Widget _buildVoiceWaveform({required bool active, required Color color}) {
    const List<double> heights = <double>[
      0.35,
      0.65,
      1.0,
      0.55,
      0.8,
      0.45,
      0.9,
      0.5,
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        for (final double ratio in heights)
          Container(
            width: 2.5.w,
            height: 16.h * ratio,
            decoration: BoxDecoration(
              color: color.withValues(alpha: active ? 1.0 : 0.75),
              borderRadius: BorderRadius.circular(2.r),
            ),
          ),
      ],
    );
  }

  /// 点击语音气泡：播放 / 暂停 / 停止当前语音
  ///
  /// 整页共用一个播放器，切换语音前先 stop，保证同时只有一条在播放；
  /// 播放完成由 initState 注册的监听恢复图标。
  Future<void> _toggleVoicePlayback(ChatMessage message) async {
    final String? url = message.voiceUrl;
    if (url == null || url.isEmpty) {
      _showTip('语音不可用');
      return;
    }
    try {
      if (_playingVoiceUrl == url) {
        await _voicePlayer.stop();
        if (mounted) {
          setState(() => _playingVoiceUrl = null);
        }
        return;
      }
      await _voicePlayer.stop();
      await _voicePlayer.play(UrlSource(url));
      if (mounted) {
        setState(() => _playingVoiceUrl = url);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _playingVoiceUrl = null);
      }
      _showTip('语音播放失败');
    }
  }

  /// 构建图片消息气泡，点击可全屏预览并缩放
  ///
  /// 图片气泡宽度缩小到 150.w、最大高度 200.h；
  /// 使用带 KeepAlive 的独立图片组件，避免列表滚动时销毁重载。
  Widget _buildImageBubble(String url) {
    return _ChatImageBubble(url: url, onTap: () => _previewImage(url));
  }

  /// 构建「同一分钟内连续图片」合并后的气泡
  ///
  /// 微信式九宫格：最多平铺 9 张方形缩略图，超过 9 张时最后一张叠加「+N」蒙层；
  /// 点击任意缩略图进入可左右滑动的全屏画廊，并定位到对应下标。
  /// 发送方、头像与时间标签沿用普通气泡规则，整组只显示一次时间。
  Widget _buildImageGroupItem(List<ChatMessage> group) {
    final bool isUser = group.first.isUser;
    // 缩略图地址按组内顺序收集，空地址保留占位，保证下标与图片一一对应
    final List<String> urls = group
        .map((ChatMessage message) => (message.imageUrl ?? '').trim())
        .toList(growable: false);
    const int maxVisible = 9;
    final int visibleCount = urls.length > maxVisible
        ? maxVisible
        : urls.length;
    final int hiddenCount = urls.length - visibleCount;

    // 三列等宽：取气泡可用宽度（屏幕 72%）扣掉两道间距后三等分
    final double bubbleWidth = MediaQuery.sizeOf(context).width * 0.72;
    final double gap = 3.w;
    final double thumbSize = (bubbleWidth - gap * 2) / 3;
    final double pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final int cacheWidth = (thumbSize * pixelRatio).round();

    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (!isUser) ...<Widget>[_buildAgentAvatar(), SizedBox(width: 8.w)],
          Flexible(
            child: Column(
              crossAxisAlignment: isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.r),
                  child: Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: <Widget>[
                      for (int i = 0; i < visibleCount; i++)
                        _buildGroupThumb(
                          url: urls[i],
                          size: thumbSize,
                          cacheWidth: cacheWidth,
                          // 最后一张且仍有隐藏图片时叠加「+N」提示
                          hiddenCount: i == visibleCount - 1 ? hiddenCount : 0,
                          onTap: () => _previewImageGallery(urls, i),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: 4.h),
                // 整组共用一个时间标签，取最后一张的时间代表整组
                _buildTimeText(group.last),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建合并图片组里的一张缩略图
  ///
  /// [hiddenCount] 大于 0 时在该缩略图上叠加半透明蒙层与「+N」，
  /// 表示同组内还有未直接展示的图片；点击由 [onTap] 统一进入画廊。
  Widget _buildGroupThumb({
    required String url,
    required double size,
    required int cacheWidth,
    required int hiddenCount,
    required VoidCallback onTap,
  }) {
    final Widget image = url.isEmpty
        ? _buildGroupThumbPlaceholder(size)
        : Image.network(
            url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: cacheWidth < 1 ? 1 : cacheWidth,
            gaplessPlayback: true,
            loadingBuilder:
                (
                  BuildContext context,
                  Widget child,
                  ImageChunkEvent? loadingProgress,
                ) {
                  if (loadingProgress == null) {
                    return child;
                  }
                  return SizedBox(
                    width: size,
                    height: size,
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                },
            errorBuilder:
                (BuildContext context, Object error, StackTrace? stackTrace) =>
                    _buildGroupThumbPlaceholder(size),
          );
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        color: const Color(0xFFE5E6EB),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            image,
            if (hiddenCount > 0)
              Container(
                color: const Color(0x99000000),
                alignment: Alignment.center,
                child: Text(
                  '+$hiddenCount',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 合并图片组里的单张占位（空地址或加载失败）
  Widget _buildGroupThumbPlaceholder(double size) {
    return SizedBox(
      width: size,
      height: size,
      child: Icon(
        Icons.broken_image_outlined,
        size: 24.r,
        color: AppTheme.textSecondary,
      ),
    );
  }

  /// 可左右滑动的全屏画廊
  ///
  /// 用于预览合并图片组：从 [initialIndex] 开始展示，支持双指缩放、拖拽，
  /// 顶部显示「第几张/共几张」；点击图片或背景、右上角关闭按钮均可退出。
  void _previewImageGallery(List<String> urls, int initialIndex) {
    // 点击图片属于聊天区域内的非输入操作，预览前先收起软键盘
    _dismissKeyboard();
    final List<String> validUrls = urls
        .where((String url) => url.isNotEmpty)
        .toList(growable: false);
    if (validUrls.isEmpty) {
      return;
    }
    final int start = initialIndex < 0
        ? 0
        : (initialIndex >= validUrls.length
              ? validUrls.length - 1
              : initialIndex);
    final PageController pageController = PageController(initialPage: start);
    final RxInt currentIndex = start.obs;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (BuildContext dialogContext) {
        return Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: SafeArea(
            child: Stack(
              children: <Widget>[
                // PageView 负责左右切换；每张图各自用 InteractiveViewer 缩放
                Positioned.fill(
                  child: PageView.builder(
                    controller: pageController,
                    itemCount: validUrls.length,
                    onPageChanged: (int index) => currentIndex.value = index,
                    itemBuilder: (BuildContext context, int index) {
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.of(dialogContext).pop(),
                        child: Center(
                          child: InteractiveViewer(
                            minScale: 0.8,
                            maxScale: 4,
                            child: Image.network(
                              validUrls[index],
                              fit: BoxFit.contain,
                              errorBuilder:
                                  (
                                    BuildContext context,
                                    Object error,
                                    StackTrace? stackTrace,
                                  ) {
                                    return const Icon(
                                      Icons.broken_image_outlined,
                                      color: Colors.white70,
                                      size: 48,
                                    );
                                  },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (validUrls.length > 1)
                  Positioned(
                    top: 10.h,
                    left: 0,
                    right: 0,
                    child: Obx(
                      () => Center(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10.w,
                            vertical: 3.h,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x99000000),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${currentIndex.value + 1}/${validUrls.length}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.sp,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 4.h,
                  right: 8.w,
                  child: IconButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 全屏预览图片（支持双指缩放与拖拽，点击图片或背景直接关闭，也可点右上角关闭按钮）
  void _previewImage(String url) {
    // 点击图片属于聊天区域内的非输入操作，预览前先收起软键盘
    _dismissKeyboard();
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (BuildContext dialogContext) {
        return Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: SafeArea(
            child: Stack(
              children: <Widget>[
                // 全屏点击层：单击图片或空白处关闭；拖动/缩放时缩放手势优先，不影响预览操作
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(dialogContext).pop(),
                    child: Center(
                      child: InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 4,
                        child: Image.network(
                          url,
                          fit: BoxFit.contain,
                          errorBuilder:
                              (
                                BuildContext context,
                                Object error,
                                StackTrace? stackTrace,
                              ) {
                                return const Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white70,
                                  size: 48,
                                );
                              },
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 4.h,
                  right: 8.w,
                  child: IconButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 构建订单卡片消息内容（消息里已附带订单详情时展示卡片，否则降级为文字）
  Widget _buildOrderMessage(ChatMessage message) {
    final Order? order = message.order;
    if (order == null) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 4.h),
        child: Text(
          '订单卡片 #${message.orderId ?? ''}（订单详情暂不可用）',
          style: TextStyle(
            fontSize: 13.5.sp,
            height: 1.4,
            color: message.isUser ? Colors.white : AppTheme.textPrimary,
          ),
        ),
      );
    }
    return Container(
      width: 228.w,
      padding: EdgeInsets.all(10.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: const Color(0xFFE5E6EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // 订单号单独占满第一行展示，不再让右侧状态标签挤压其宽度：
          // 订单号形如 YYYYMMDDNNNN，流水号超过 9999 后还会进位成 5 位，
          // 必须完整可见，因此这里不设置 maxLines / overflow，
          // 让订单号按卡片可用宽度完整展示（必要时换行），避免被省略号截断。
          Row(
            children: <Widget>[
              Icon(
                Icons.receipt_long_outlined,
                size: 16.r,
                color: AppTheme.brandGreen,
              ),
              SizedBox(width: 4.w),
              Expanded(
                child: Text(
                  '订单 #${order.displayNo}',
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 5.h),
          // 状态标签移到独立一行，既保留状态信息，又完全不占用订单号的横向空间
          _buildOrderStatusTag(order),
          if (order.hasCancelReason) ...<Widget>[
            SizedBox(height: 6.h),
            Text(
              '拒单原因：${order.cancelReasonText}',
              style: TextStyle(
                fontSize: 11.5.sp,
                height: 1.4,
                color: const Color(0xFFF53F3F),
              ),
            ),
          ],
          SizedBox(height: 8.h),
          if (order.items.isEmpty)
            Text(
              '暂无菜品明细',
              style: TextStyle(fontSize: 12.sp, color: AppTheme.textSecondary),
            )
          else
            for (final OrderLine line in order.items.take(3))
              Padding(
                padding: EdgeInsets.only(bottom: 3.h),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${line.dishName} ×${line.quantity}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Text(
                      line.lineTotalText,
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
          if (order.items.length > 3)
            Text(
              '等共 ${order.items.length} 种商品',
              style: TextStyle(fontSize: 11.sp, color: AppTheme.textSecondary),
            ),
          SizedBox(height: 6.h),
          Divider(height: 1, thickness: 1, color: const Color(0xFFF2F3F5)),
          SizedBox(height: 7.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Text(
                  order.deliveryTime.isEmpty
                      ? order.createdAtText
                      : order.deliveryTime,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              SizedBox(width: 6.w),
              Text(
                order.totalAmountText,
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.brandGreen,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建订单状态小标签
  Widget _buildOrderStatusTag(Order order) {
    final Color color = _orderStatusColor(order.status);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        order.statusLabel,
        style: TextStyle(
          fontSize: 10.5.sp,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  /// 构建底部输入区（快捷操作 + 输入框 + 发送按钮）
  Widget _buildComposer() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFF2F3F5))),
      ),
      child: SafeArea(
        top: false,
        child: Obx(() {
          final bool isSending = _controller.isSending.value;
          final bool isUploading = _controller.isUploading.value;
          final bool busy = isSending || isUploading;
          return Padding(
            padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 8.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    _buildComposerAction(
                      icon: Icons.image_outlined,
                      label: '图片',
                      onTap: busy ? null : _showImageSourceSheet,
                    ),
                    SizedBox(width: 8.w),
                    _buildComposerAction(
                      icon: Icons.receipt_long_outlined,
                      label: '订单卡片',
                      onTap: busy ? null : _showOrderPicker,
                    ),
                    SizedBox(width: 8.w),
                    _buildVoiceRecordButton(busy: busy),
                    if (isUploading) ...<Widget>[
                      SizedBox(width: 10.w),
                      SizedBox(
                        width: 12.r,
                        height: 12.r,
                        child: const CircularProgressIndicator(
                          strokeWidth: 1.8,
                        ),
                      ),
                      SizedBox(width: 5.w),
                      Text(
                        '上传中…',
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: 8.h),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        focusNode: _focusNode,
                        enabled: !busy,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: 2000,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        style: TextStyle(
                          fontSize: 14.5.sp,
                          height: 1.4,
                          color: AppTheme.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: '请输入您想咨询的问题…',
                          counterText: '',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 11.h,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22.r),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22.r),
                            borderSide: const BorderSide(
                              color: AppTheme.brandGreen,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    FilledButton(
                      onPressed: busy ? null : _handleSend,
                      style: FilledButton.styleFrom(
                        minimumSize: Size(48.w, 44.h),
                        padding: EdgeInsets.zero,
                        backgroundColor: AppTheme.brandGreen,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: AppTheme.brandGreen.withValues(
                          alpha: 0.4,
                        ),
                        disabledForegroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22.r),
                        ),
                      ),
                      child: isSending
                          ? SizedBox(
                              width: 18.r,
                              height: 18.r,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(Icons.send_rounded, size: 20.r),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  /// 构建快捷操作胶囊的统一外观（图标 + 文案 + 触摸目标）
  ///
  /// 「图片」「订单卡片」「语音」共用此组件，保证高度、内边距、圆角、
  /// 图标尺寸、字号与颜色完全一致；差异只在外层手势（普通点击 / 长按录音）
  /// 与按下态底色，避免各按钮样式各自漂移。
  Widget _buildComposerChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return ConstrainedBox(
      // 三个胶囊统一的最小触摸目标，避免语音按钮比其它两个更高更宽
      constraints: BoxConstraints(minHeight: 44.h, minWidth: 64.w),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 18.r, color: color),
            SizedBox(width: 4.w),
            Text(
              label,
              style: TextStyle(fontSize: 12.sp, color: color),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建底部快捷操作胶囊按钮
  Widget _buildComposerAction({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
  }) {
    final bool enabled = onTap != null;
    final Color color = enabled
        ? AppTheme.textPrimary
        : AppTheme.textSecondary.withValues(alpha: 0.6);
    return Material(
      color: const Color(0xFFF2F3F5),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: _buildComposerChip(icon: icon, label: label, color: color),
      ),
    );
  }

  /// 构建「语音」快捷按钮
  ///
  /// 使用 [Listener] 直接监听指针事件而非 GestureDetector：
  /// 长按识别与随后上滑属于同一手势，GestureDetector 的长按胜出后会把拖拽判定让出，
  /// 导致无法在同一按压过程里检测「上滑取消」；Listener 可稳定收到全部 move/up 事件。
  Widget _buildVoiceRecordButton({required bool busy}) {
    final bool pressed = _voicePressing && !busy;
    final Color color = busy
        ? AppTheme.textSecondary.withValues(alpha: 0.6)
        : AppTheme.textPrimary;
    return Material(
      // 按住时变浅绿，让用户明确知道手指已经命中按钮
      color: pressed ? const Color(0xFFD9EFE6) : const Color(0xFFF2F3F5),
      borderRadius: BorderRadius.circular(999),
      child: Listener(
        // opaque：整个胶囊区域（含内边距空白）都参与命中测试，
        // 默认 deferToChild 时只有图标/文字绘制区能收到 PointerDownEvent
        behavior: HitTestBehavior.opaque,
        onPointerDown: busy ? null : _onVoicePointerDown,
        onPointerMove: busy ? null : _onVoicePointerMove,
        onPointerUp: busy ? null : _onVoicePointerUp,
        onPointerCancel: busy ? null : _onVoicePointerCancel,
        child: _buildComposerChip(
          icon: Icons.mic_none,
          label: '语音',
          color: color,
        ),
      ),
    );
  }

  /// 手指按下「语音」按钮：立即给出按下态并启动 350ms 长按识别定时器
  void _onVoicePointerDown(PointerDownEvent _) {
    _voicePressTimer?.cancel();
    _voicePressTriggered = false;
    _recordDragDy = 0;
    _recordCancelZone = false;
    if (mounted) {
      setState(() => _voicePressing = true);
    }
    _voicePressTimer = Timer(const Duration(milliseconds: 350), () async {
      _voicePressTriggered = true;
      _recordDragDy = 0;
      _recordCancelZone = false;
      final String? error = await _controller.startVoiceRecording();
      if (!mounted || error == null) {
        return;
      }
      _showTip(error);
    });
  }

  /// 手指移动：累计垂直位移，超过 80 逻辑像素的上滑进入「取消」区域
  void _onVoicePointerMove(PointerMoveEvent event) {
    if (!_voicePressTriggered || !_controller.isRecording.value) {
      return;
    }
    _recordDragDy += event.delta.dy;
    final bool nowCancel = _recordDragDy < -80;
    if (nowCancel != _recordCancelZone) {
      setState(() => _recordCancelZone = nowCancel);
    }
  }

  /// 手指抬起：按当前是否处于取消区决定丢弃还是发送录音
  ///
  /// 短按（未达 350ms）不会开始录音，明确提示需要长按；
  /// 长按已触发但录音启动仍在途时，通知控制器放弃在途启动，避免浮层卡住。
  void _onVoicePointerUp(PointerUpEvent _) {
    _voicePressTimer?.cancel();
    _voicePressTimer = null;
    if (mounted) {
      setState(() => _voicePressing = false);
    }
    if (!_voicePressTriggered) {
      _showTip('请长按「语音」按钮开始录音');
      return;
    }
    _voicePressTriggered = false;
    final bool cancel = _recordCancelZone;
    final bool started = _controller.isRecording.value;
    _recordDragDy = 0;
    _recordCancelZone = false;
    if (!started) {
      // iOS/鸿蒙首次长按会弹系统授权框，用户抬手去点「允许」时录音尚未启动；
      // 此时放弃在途启动并给出引导，避免表现为「按了没反应」或覆盖真正的错误提示
      if (_controller.isVoiceStarting) {
        _controller.abandonPendingVoiceStart();
        _showTip('正在获取麦克风权限，授权后请再长按一次录音');
      }
      return;
    }
    unawaited(_finishVoiceRecording(cancel: cancel));
  }

  /// 指针被系统取消（来电、手势冲突等）：一律丢弃录音
  void _onVoicePointerCancel(PointerCancelEvent _) {
    _voicePressTimer?.cancel();
    _voicePressTimer = null;
    if (mounted) {
      setState(() => _voicePressing = false);
    }
    if (!_voicePressTriggered) {
      return;
    }
    _voicePressTriggered = false;
    _recordDragDy = 0;
    _recordCancelZone = false;
    if (!_controller.isRecording.value) {
      // 仅在启动确实在途时才标记放弃，避免影响已经结束的启动流程
      if (_controller.isVoiceStarting) {
        _controller.abandonPendingVoiceStart();
      }
      return;
    }
    unawaited(_finishVoiceRecording(cancel: true));
  }

  /// 统一收尾录音：把控制器返回的错误提示给用户
  Future<void> _finishVoiceRecording({required bool cancel}) async {
    final String? error = await _controller.stopVoiceRecording(cancel: cancel);
    if (!mounted || error == null) {
      return;
    }
    _showTip(error);
  }

  /// 构建录音浮层
  ///
  /// 居中卡片展示已录制秒数；上滑进入取消区后变红并提示「松开取消」。
  /// 浮层不拦截手势：录音的 move/up 仍由「语音」按钮的 Listener 接收。
  Widget _buildRecordingOverlay() {
    return Obx(() {
      final int seconds = _controller.recordingSeconds.value;
      final bool cancel = _recordCancelZone;
      return Positioned.fill(
        child: Container(
          color: Colors.black54,
          alignment: Alignment.center,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 22.h),
            decoration: BoxDecoration(
              color: cancel ? const Color(0xFFFDECEC) : Colors.white,
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  cancel ? Icons.cancel : Icons.mic,
                  size: 36.r,
                  color: cancel ? Colors.red : AppTheme.brandGreen,
                ),
                SizedBox(height: 10.h),
                Text(
                  cancel ? '松开取消' : '$seconds s',
                  style: TextStyle(
                    fontSize: 19.sp,
                    fontWeight: FontWeight.w600,
                    color: cancel ? Colors.red : AppTheme.textPrimary,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  cancel ? '松手放弃这条语音' : '松开发送 · 上滑取消',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  /// 发送文本消息
  ///
  /// 发送成功后才清空输入框，发送失败保留草稿并提示原因。
  Future<void> _handleSend() async {
    if (_controller.isSending.value || _controller.isUploading.value) {
      return;
    }
    final String text = _textController.text;
    if (text.trim().isEmpty) {
      _showTip('请输入消息内容');
      return;
    }
    final String? error = await _controller.sendText(text);
    if (!mounted) {
      return;
    }
    if (error != null) {
      _showTip(error);
      return;
    }
    _textController.clear();
  }

  /// 弹出图片发送来源选择面板（拍照 / 从相册选择）
  void _showImageSourceSheet() {
    _dismissKeyboard();
    Get.bottomSheet<void>(
      backgroundColor: Colors.transparent,
      Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: EdgeInsets.symmetric(vertical: 16.h),
                child: Text(
                  '发送图片',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const Divider(height: 1, thickness: 1, color: Color(0xFFF2F3F5)),
              ListTile(
                leading: Icon(
                  Icons.photo_camera_outlined,
                  size: 24.r,
                  color: AppTheme.brandGreen,
                ),
                title: const Text('拍照'),
                onTap: () {
                  Get.back<void>();
                  _sendImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.photo_library_outlined,
                  size: 24.r,
                  color: AppTheme.brandGreen,
                ),
                title: const Text('从相册选择（可多选）'),
                onTap: () {
                  Get.back<void>();
                  _sendImage(ImageSource.gallery);
                },
              ),
              SizedBox(height: 8.h),
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
                child: SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Get.back<void>(),
                    child: const Text('取消'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 选择图片并上传发送
  Future<void> _sendImage(ImageSource source) async {
    final String? error = await _controller.pickAndSendImage(source: source);
    if (!mounted) {
      return;
    }
    if (error != null) {
      _showTip(error);
    }
  }

  /// 弹出最近订单选择面板，选中后发送订单卡片消息
  Future<void> _showOrderPicker() async {
    _dismissKeyboard();
    final Order? selected = await showModalBottomSheet<Order>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return _OrderPickerSheet(controller: _controller);
      },
    );
    if (selected == null || !mounted) {
      return;
    }
    final String? error = await _controller.sendOrderCard(selected);
    if (!mounted) {
      return;
    }
    if (error != null) {
      _showTip(error);
    }
  }

  /// 底部轻提示（自动收起上一条，避免连续提示堆叠）
  void _showTip(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }
}

/// 根据订单状态返回展示颜色（与「我的订单」保持一致的视觉语义）
Color _orderStatusColor(String status) {
  switch (status) {
    case 'PENDING':
      return const Color(0xFFFA8C16);
    case 'ACCEPTED':
      return const Color(0xFF1677FF);
    case 'PREPARING':
      return const Color(0xFF722ED1);
    case 'DELIVERING':
      return AppTheme.brandGreen;
    case 'COMPLETED':
      return const Color(0xFF52C41A);
    case 'CANCELLED':
      return AppTheme.textSecondary;
    default:
      return AppTheme.textSecondary;
  }
}

/// 客服聊天图片气泡（带 KeepAlive 保活，避免滚动时重复加载图片）
///
/// ListView 默认会销毁滚出视口的列表项；图片消息如果随之销毁，滚回来时需要
/// 重新创建 Image 组件并重新解析网络图片，缓存未命中或被淘汰时会再次转圈。
/// 本组件通过 AutomaticKeepAliveClientMixin 向列表声明保持存活，滚动离开视口时
/// 不销毁已解码的图片帧，滚回时直接复用；同时通过 cacheWidth 按气泡显示宽度
/// 解码缩略图，控制多张图片保活时的内存占用。
class _ChatImageBubble extends StatefulWidget {
  /// 构造图片气泡
  ///
  /// [url] 图片地址；[onTap] 点击查看全屏大图的回调。
  const _ChatImageBubble({required this.url, required this.onTap});

  /// 图片地址
  final String url;

  /// 点击图片回调
  final VoidCallback onTap;

  /// 创建图片气泡状态
  @override
  State<_ChatImageBubble> createState() => _ChatImageBubbleState();
}

/// 图片气泡状态：声明列表保活并构建图片加载 / 失败 / 正常展示三种状态
class _ChatImageBubbleState extends State<_ChatImageBubble>
    with AutomaticKeepAliveClientMixin<_ChatImageBubble> {
  /// 始终请求列表保留本组件状态，避免滚动出去后销毁导致图片重新加载
  @override
  bool get wantKeepAlive => true;

  /// 构建图片气泡
  @override
  Widget build(BuildContext context) {
    // AutomaticKeepAliveClientMixin 要求调用 super.build 以维持保活协议
    super.build(context);
    if (widget.url.isEmpty) {
      return _buildImagePlaceholder();
    }
    // 按气泡显示宽度 × 设备像素比解码缩略图，减少保活图片的内存占用
    final double pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final int cacheWidth = (150.w * pixelRatio).round();
    return GestureDetector(
      onTap: widget.onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12.r),
        child: Container(
          width: 150.w,
          constraints: BoxConstraints(maxHeight: 200.h),
          color: const Color(0xFFE5E6EB),
          child: Image.network(
            widget.url,
            width: 150.w,
            fit: BoxFit.cover,
            cacheWidth: cacheWidth < 1 ? 1 : cacheWidth,
            gaplessPlayback: true,
            loadingBuilder:
                (
                  BuildContext context,
                  Widget child,
                  ImageChunkEvent? loadingProgress,
                ) {
                  if (loadingProgress == null) {
                    return child;
                  }
                  return SizedBox(
                    width: 150.w,
                    height: 110.h,
                    child: const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                },
            errorBuilder:
                (BuildContext context, Object error, StackTrace? stackTrace) {
                  return _buildImagePlaceholder();
                },
          ),
        ),
      ),
    );
  }

  /// 构建图片加载失败占位（尺寸与缩小后的图片气泡保持一致）
  Widget _buildImagePlaceholder() {
    return Container(
      width: 150.w,
      height: 90.h,
      color: const Color(0xFFE5E6EB),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.broken_image_outlined,
            size: 24.r,
            color: AppTheme.textSecondary,
          ),
          SizedBox(height: 4.h),
          Text(
            '图片加载失败',
            style: TextStyle(fontSize: 11.sp, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// 「发送订单卡片」底部选择面板
///
/// 打开时拉取当前用户最近 10 条订单；加载中 / 失败重试 / 空列表 / 订单列表
/// 四种状态分别展示，点击订单后把所选订单返回给页面发送卡片消息。
class _OrderPickerSheet extends StatefulWidget {
  /// 构造订单选择面板
  const _OrderPickerSheet({required this.controller});

  /// 客服页面控制器（复用其订单查询方法）
  final CustomerServiceController controller;

  /// 创建面板状态
  @override
  State<_OrderPickerSheet> createState() => _OrderPickerSheetState();
}

/// 订单选择面板状态
class _OrderPickerSheetState extends State<_OrderPickerSheet> {
  /// 最近订单请求 Future
  late Future<List<Order>> _ordersFuture;

  /// 初始化：发起最近订单查询
  @override
  void initState() {
    super.initState();
    _ordersFuture = widget.controller.fetchRecentOrders();
  }

  /// 重新加载最近订单
  void _reload() {
    setState(() {
      _ordersFuture = widget.controller.fetchRecentOrders();
    });
  }

  /// 构建面板内容
  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.62,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: EdgeInsets.symmetric(vertical: 15.h),
              child: Text(
                '发送订单卡片',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0xFFF2F3F5)),
            Expanded(
              child: FutureBuilder<List<Order>>(
                future: _ordersFuture,
                builder:
                    (
                      BuildContext context,
                      AsyncSnapshot<List<Order>> snapshot,
                    ) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        );
                      }
                      if (snapshot.hasError) {
                        final Object? error = snapshot.error;
                        final String message = error is ApiException
                            ? error.message
                            : '加载订单失败，请稍后重试';
                        return _buildError(message);
                      }
                      final List<Order> orders = snapshot.data ?? <Order>[];
                      if (orders.isEmpty) {
                        return _buildEmpty();
                      }
                      return _buildOrderList(orders);
                    },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建加载失败占位
  Widget _buildError(String message) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.cloud_off_outlined,
              size: 42.r,
              color: AppTheme.textSecondary,
            ),
            SizedBox(height: 10.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5.sp,
                color: AppTheme.textSecondary,
              ),
            ),
            SizedBox(height: 12.h),
            OutlinedButton(onPressed: _reload, child: const Text('重试')),
          ],
        ),
      ),
    );
  }

  /// 构建暂无订单占位
  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.receipt_long_outlined,
              size: 46.r,
              color: AppTheme.textSecondary,
            ),
            SizedBox(height: 10.h),
            Text(
              '暂无可发送的订单',
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              '下单后可以在这里把订单卡片发给客服',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5.sp,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建可选择的订单列表
  Widget _buildOrderList(List<Order> orders) {
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h),
      itemCount: orders.length,
      separatorBuilder: (BuildContext context, int index) =>
          SizedBox(height: 10.h),
      itemBuilder: (BuildContext context, int index) {
        final Order order = orders[index];
        return _buildOrderTile(order);
      },
    );
  }

  /// 构建单个订单选项
  Widget _buildOrderTile(Order order) {
    final String summary = order.items.isEmpty
        ? '暂无商品明细'
        : order.items
              .map((OrderLine line) => '${line.dishName} ×${line.quantity}')
              .join('、');
    final Color statusColor = _orderStatusColor(order.status);
    return Material(
      color: AppTheme.pageBackground,
      borderRadius: BorderRadius.circular(12.r),
      child: InkWell(
        onTap: () => Navigator.of(context).pop(order),
        borderRadius: BorderRadius.circular(12.r),
        child: Padding(
          padding: EdgeInsets.all(12.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  // 订单号完整展示，不因宽度不足被省略号截断：
                  // 流水号进位后订单号会更长，去掉 maxLines / overflow 让其按可用宽度完整换行展示
                  Expanded(
                    child: Text(
                      '订单 #${order.displayNo}',
                      style: TextStyle(
                        fontSize: 14.5.sp,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 7.w,
                      vertical: 2.h,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      order.statusLabel,
                      style: TextStyle(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 6.h),
              Text(
                summary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5.sp,
                  color: AppTheme.textSecondary,
                ),
              ),
              SizedBox(height: 8.h),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      order.deliveryTime.isEmpty
                          ? order.createdAtText
                          : '送达 ${order.deliveryTime}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    '合计 ${order.totalAmountText}',
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.brandGreen,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
