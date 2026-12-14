import 'package:get/get.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';

/// 后端连接状态
enum BackendStatus {
  /// 正在检测
  checking,

  /// 连接正常
  online,

  /// 连接失败
  offline,
}

/// 启动页控制器
///
/// 职责：App 启动后立即探测后端 `/health`，把结果用响应式变量交给界面展示。
/// 这一步是「工程是否能跑通」的最直接验证：网络层、跨域、后端服务一次全部校验。
/// 后续接入登录态判断后，在线时可直接跳转首页 / 登录页。
class SplashController extends GetxController {
  /// 网络客户端（由 InitialBinding 注册的全局单例）
  final ApiClient _apiClient = Get.find<ApiClient>();

  /// 当前连接状态，界面通过 Obx 监听
  final Rx<BackendStatus> status = BackendStatus.checking.obs;

  /// 状态对应的说明文案
  final RxString message = '正在连接服务器…'.obs;

  /// 页面初始化时自动开始检测
  @override
  void onInit() {
    super.onInit();
    checkBackend();
  }

  /// 探测后端是否可用
  ///
  /// 成功时状态置为 [BackendStatus.online]；
  /// 失败时把 [ApiException] 的中文提示直接展示出来，并提供重试入口。
  Future<void> checkBackend() async {
    status.value = BackendStatus.checking;
    message.value = '正在连接服务器…';
    try {
      final bool ok = await _apiClient.ping();
      if (ok) {
        status.value = BackendStatus.online;
        message.value = '服务器连接正常';
      } else {
        status.value = BackendStatus.offline;
        message.value = '服务器返回异常，请稍后重试';
      }
    } on ApiException catch (error) {
      status.value = BackendStatus.offline;
      message.value = error.message;
    }
  }
}
