import 'dart:convert';

import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/storage/token_storage.dart';
import '../../data/models/user.dart';
import '../../data/services/auth_service.dart';
import '../../routes/app_routes.dart';

/// 登录态控制器（全局单例）
///
/// 负责三件事：
/// 1. 保存当前登录用户（[currentUser]），供各页面响应式读取
/// 2. 登录 / 注册 / 退出登录的完整流程（调接口 + 落本地 + 跳转）
/// 3. 冷启动时恢复登录态：有 token 就校验并拉取用户信息
class AuthController extends GetxController {
  /// 构造控制器
  ///
  /// [authService] 由 InitialBinding 注入。
  AuthController(this._authService);

  /// 认证接口服务
  final AuthService _authService;

  /// 当前登录用户，null 表示未登录
  final Rx<User?> currentUser = Rx<User?>(null);

  /// 是否正在提交登录/注册请求（用于按钮 loading 与防重复点击）
  final RxBool isSubmitting = false.obs;

  /// 是否已登录
  bool get isLoggedIn => currentUser.value != null;

  /// 更新当前登录用户并同步写入本地缓存
  ///
  /// 修改昵称、上传头像等接口会返回最新的用户信息，调用本方法统一更新
  /// 全局响应式状态与本地缓存，保证各页面（首页、我的）即时刷新，
  /// 且下次冷启动断网时可读到最新资料。
  Future<void> setCurrentUser(User user) async {
    currentUser.value = user;
    await TokenStorage.saveUserJson(jsonEncode(user.toJson()));
  }

  /// 恢复登录态
  ///
  /// 冷启动时调用：
  /// - 本地没有 token → 直接返回 false
  /// - 有 token → 调 `/auth/me` 校验，成功则加载用户
  /// - 401（token 过期）→ 清空本地登录信息
  /// - 网络异常 → 回退到本地缓存的用户，避免断网时被强制退出
  ///
  /// 返回 true 表示可直接进入首页。
  Future<bool> restoreSession() async {
    final String? token = await TokenStorage.readToken();
    if (token == null) {
      currentUser.value = null;
      return false;
    }

    try {
      final User user = await _authService.me();
      currentUser.value = user;
      await TokenStorage.saveUserJson(jsonEncode(user.toJson()));
      return true;
    } on ApiException catch (error) {
      // 登录凭证失效：清干净，回登录页
      if (error.isUnauthorized) {
        await TokenStorage.clearSession();
        currentUser.value = null;
        return false;
      }

      // 其他错误（多为网络问题）：有缓存就先用缓存，保证能进入 App
      final String? cached = await TokenStorage.readUserJson();
      if (cached != null) {
        try {
          currentUser.value = User.fromJson(
            jsonDecode(cached) as Map<String, dynamic>,
          );
          return true;
        } catch (_) {
          // 缓存损坏（格式错误 / 类型不符）时直接丢弃，走登录流程
          await TokenStorage.clearSession();
        }
      }
      currentUser.value = null;
      return false;
    } catch (_) {
      // 兜底：任何非接口异常（如返回体结构不符）都按未登录处理
      currentUser.value = null;
      return false;
    }
  }

  /// 登录
  ///
  /// 流程：调登录接口拿 token → 保存 token → 拉取用户信息 → 保存用户。
  /// 返回 null 表示成功；返回字符串表示失败原因（可直接弹给用户）。
  Future<String?> login({
    required String phone,
    required String password,
  }) async {
    if (isSubmitting.value) {
      return null;
    }
    isSubmitting.value = true;
    try {
      final String token = await _authService.login(
        phone: phone,
        password: password,
      );
      await TokenStorage.saveToken(token);

      final User user = await _authService.me();
      currentUser.value = user;
      await TokenStorage.saveUserJson(jsonEncode(user.toJson()));
      return null;
    } on ApiException catch (error) {
      // 只拿到 token 却没拿到用户信息时，清掉 token，避免「半登录」状态
      await TokenStorage.clearSession();
      return error.message;
    } catch (_) {
      // 兜底：非接口异常（如返回体结构异常）统一提示重试
      await TokenStorage.clearSession();
      return '登录失败，请稍后重试';
    } finally {
      isSubmitting.value = false;
    }
  }

  /// 注册
  ///
  /// 与登录一致：后端注册成功后直接返回 token，因此注册完即为登录态。
  /// 返回 null 表示成功；否则为失败原因。
  Future<String?> register({
    required String phone,
    required String password,
    String? nickname,
  }) async {
    if (isSubmitting.value) {
      return null;
    }
    isSubmitting.value = true;
    try {
      final String token = await _authService.register(
        phone: phone,
        password: password,
        nickname: nickname,
      );
      await TokenStorage.saveToken(token);

      final User user = await _authService.me();
      currentUser.value = user;
      await TokenStorage.saveUserJson(jsonEncode(user.toJson()));
      return null;
    } on ApiException catch (error) {
      await TokenStorage.clearSession();
      return error.message;
    } catch (_) {
      // 兜底：非接口异常统一提示重试
      await TokenStorage.clearSession();
      return '注册失败，请稍后重试';
    } finally {
      isSubmitting.value = false;
    }
  }

  /// 退出登录
  ///
  /// 清空本地 token 与用户缓存，回到登录页（清空整个路由栈）。
  Future<void> logout() async {
    await TokenStorage.clearSession();
    currentUser.value = null;
    Get.offAllNamed(AppRoutes.login);
  }
}
