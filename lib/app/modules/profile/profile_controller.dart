import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/user.dart';
import '../../data/services/auth_service.dart';
import '../auth/auth_controller.dart';

/// 「我的」页面控制器
///
/// 负责个人资料相关的状态与操作：
/// 1. [versionLabel]：版本号展示文本，规则为「环境-项目版本号」（如 dev-1.0.0）
/// 2. [isSavingNickname]：昵称提交中状态（防重复点击）
/// 3. [isUploadingAvatar]：头像上传中状态（显示进度、禁用重复选择）
/// 4. [updateNickname]：调用接口修改昵称并同步全局登录用户
/// 5. [pickAndUploadAvatar]：选择相册/拍照图片 → 上传后端 → 同步全局头像
class ProfileController extends GetxController {
  /// 构造控制器
  ///
  /// [authService] 与 [authController] 均由 InitialBinding 注入，
  /// 其中 AuthController 负责全局登录态与本地缓存更新。
  ProfileController(this._authService, this._authController);

  /// 认证接口服务（个人资料修改、头像上传）
  final AuthService _authService;

  /// 全局登录态控制器（更新 currentUser 与本地缓存）
  final AuthController _authController;

  /// 版本号展示文本，未读取完成时为空字符串
  final RxString versionLabel = ''.obs;

  /// 是否正在保存昵称
  final RxBool isSavingNickname = false.obs;

  /// 是否正在上传头像
  final RxBool isUploadingAvatar = false.obs;

  /// 控制器初始化时读取一次项目版本号
  ///
  /// 页面通过 Obx 监听 [versionLabel]，读取完成后自动显示。
  @override
  void onInit() {
    super.onInit();
    loadVersion();
  }

  /// 读取项目版本号并拼接环境前缀
  ///
  /// 使用 package_info_plus 从安装包读取项目版本（Android/iOS 来自
  /// pubspec.yaml 的 version，鸿蒙来自 AppScope/app.json5 的 versionName），
  /// 再通过 [AppConfig.versionLabel] 拼成 `dev-1.0.0` 形式。
  /// 极端情况下插件读取失败时回退到 [AppConfig.fallbackVersion]，保证页面有值展示。
  Future<void> loadVersion() async {
    try {
      final PackageInfo info = await PackageInfo.fromPlatform();
      versionLabel.value = AppConfig.versionLabel(info.version);
    } catch (_) {
      versionLabel.value = AppConfig.versionLabel(AppConfig.fallbackVersion);
    }
  }

  /// 修改昵称
  ///
  /// 先做本地校验（去首尾空白后不能为空、不超过 50 个字符），再调用后端
  /// `PATCH /auth/me`；成功后通过 [AuthController.setCurrentUser] 同步
  /// 全局用户信息与本地缓存，首页用户卡与「我的」页会同时刷新。
  ///
  /// 返回 null 表示成功；返回字符串表示失败原因（可直接提示用户）。
  Future<String?> updateNickname(String rawNickname) async {
    // 正在提交时直接忽略，避免重复请求
    if (isSavingNickname.value) {
      return null;
    }
    final String nickname = rawNickname.trim();
    if (nickname.isEmpty) {
      return '昵称不能为空';
    }
    if (nickname.length > 50) {
      return '昵称最多 50 个字';
    }
    isSavingNickname.value = true;
    try {
      final User user = await _authService.updateNickname(nickname);
      await _authController.setCurrentUser(user);
      return null;
    } on ApiException catch (error) {
      // 后端返回的中文错误提示（如登录失效、参数错误）原样展示
      return error.message;
    } catch (_) {
      // 兜底：非接口异常（如返回结构异常）统一提示重试
      return '修改昵称失败，请稍后重试';
    } finally {
      isSavingNickname.value = false;
    }
  }

  /// 选择头像图片并上传
  ///
  /// 流程：
  /// 1. 调用 image_picker 从相册选择或拍照获取图片（限制 512x512、质量 85，
  ///    避免上传手机原图过大，三端通用）
  /// 2. 用户取消选择时直接返回 null，不发起上传
  /// 3. 读取图片字节，以 multipart/form-data 上传到 `POST /auth/me/avatar`
  /// 4. 成功后同步全局用户信息与本地缓存，页面头像立即刷新
  ///
  /// 返回 null 表示成功或用户取消；返回字符串表示失败原因。
  Future<String?> pickAndUploadAvatar({required ImageSource source}) async {
    if (isUploadingAvatar.value) {
      return null;
    }

    // 选择图片：部分平台可能抛出权限/系统异常，这里统一转为中文提示
    XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
    } catch (_) {
      return source == ImageSource.camera ? '无法打开相机，请检查相机权限' : '无法打开相册，请检查相册权限';
    }
    // 用户取消选择
    if (file == null) {
      return null;
    }

    isUploadingAvatar.value = true;
    try {
      final List<int> bytes = await file.readAsBytes();
      // 文件名缺少扩展名时补 .jpg，确保 Dio 推断为 image/jpeg、后端校验通过
      String filename = file.name;
      if (!filename.contains('.')) {
        filename = '$filename.jpg';
      }
      final User user = await _authService.uploadAvatar(
        bytes: bytes,
        filename: filename,
      );
      await _authController.setCurrentUser(user);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return '头像上传失败，请稍后重试';
    } finally {
      isUploadingAvatar.value = false;
    }
  }
}
