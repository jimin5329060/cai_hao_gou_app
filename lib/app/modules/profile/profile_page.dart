import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/user_avatar.dart';
import '../../data/models/user.dart';
import '../../routes/app_routes.dart';
import '../auth/auth_controller.dart';
import 'profile_controller.dart';

/// 「我的」页面
///
/// 展示当前登录用户信息，并提供市面上常见的个人中心功能：
/// - 我的订单：查看自己提交的订单列表与最新处理状态
/// - 头像上传（拍照 / 从相册选择，上传后实时更新首页与我的页）
/// - 昵称修改（底部弹窗编辑，保存后同步后端与本地缓存）
/// - 用户协议、隐私政策（打开内置 WebView 展示后端 HTML 页面）
/// - 版本号展示（规则：环境-项目版本号，如 dev-1.0.0）
/// - 退出登录（二次确认后清空登录态回登录页）
class ProfilePage extends StatelessWidget {
  /// 构造「我的」页面
  const ProfilePage({super.key});

  /// 构建页面
  ///
  /// 用 Obx 监听全局登录用户、头像上传状态与版本号，任一变化自动刷新界面。
  @override
  Widget build(BuildContext context) {
    final AuthController auth = Get.find<AuthController>();
    final ProfileController profile = Get.find<ProfileController>();

    return Scaffold(
      appBar: AppBar(title: const Text('我的')),
      body: Obx(() {
        final User? user = auth.currentUser.value;
        final bool uploading = profile.isUploadingAvatar.value;
        return ListView(
          padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 32.h),
          children: <Widget>[
            // 顶部个人资料卡（点击头像可更换）
            _buildProfileCard(user, uploading),
            SizedBox(height: 16.h),
            // 账号资料相关功能
            _buildGroup(<Widget>[
              // 联调版不呈现订单/地址等交易链路入口；原有页面代码保留，uat/prod 正常展示
              if (!AppConfig.isIntegrationBuild) ...<Widget>[
                _buildMenuItem(
                  icon: Icons.receipt_long_outlined,
                  title: '我的订单',
                  onTap: () => Get.toNamed(AppRoutes.orders),
                ),
                _buildMenuItem(
                  icon: Icons.location_on_outlined,
                  title: '收货地址',
                  onTap: () => Get.toNamed(AppRoutes.address),
                ),
              ],
              _buildMenuItem(
                icon: Icons.badge_outlined,
                title: '修改昵称',
                trailing: user?.nickname ?? user?.phone,
                onTap: () => _showNicknameSheet(context),
              ),
              _buildMenuItem(
                icon: Icons.photo_camera_outlined,
                title: '更换头像',
                trailing: uploading ? '上传中...' : null,
                onTap: uploading ? null : _showAvatarSheet,
              ),
            ]),
            SizedBox(height: 16.h),
            // 关于与协议相关功能
            _buildGroup(<Widget>[
              _buildMenuItem(
                icon: Icons.description_outlined,
                title: '用户协议',
                onTap: () => _openAgreement('用户协议', AppConfig.userAgreementUrl),
              ),
              _buildMenuItem(
                icon: Icons.privacy_tip_outlined,
                title: '隐私政策',
                onTap: () => _openAgreement('隐私政策', AppConfig.privacyPolicyUrl),
              ),
              _buildMenuItem(
                icon: Icons.info_outline_rounded,
                title: '版本号',
                trailing: profile.versionLabel.value,
              ),
              // 联调版明示用途，保证「我的」页与备案申报内容一致
              if (AppConfig.isIntegrationBuild)
                _buildMenuItem(
                  icon: Icons.build_circle_outlined,
                  title: '版本说明',
                  trailing: '内部接口联调版',
                ),
              // ICP 备案号在 App 显著位置展示，点击跳转工信部备案管理系统供查询核对
              _buildMenuItem(
                icon: Icons.gpp_good_outlined,
                title: AppConfig.icpNumber,
                onTap: () => _openAgreement('ICP备案信息', AppConfig.icpQueryUrl),
              ),
            ]),
            SizedBox(height: 28.h),
            // 退出登录按钮
            _buildLogoutButton(auth),
          ],
        );
      }),
    );
  }

  /// 构建顶部个人资料卡
  ///
  /// 展示头像（可点击更换，上传中显示进度遮罩）、昵称与手机号。
  Widget _buildProfileCard(User? user, bool uploading) {
    final String name = user?.displayName ?? '未登录';
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        children: <Widget>[
          GestureDetector(
            onTap: uploading ? null : _showAvatarSheet,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                UserAvatar(name: name, avatarUrl: user?.avatar, size: 76),
                // 上传中：头像上覆盖半透明遮罩与转圈
                if (uploading)
                  Positioned.fill(
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.black26,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: 22.r,
                        height: 22.r,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                // 右下角相机小角标，提示头像可点击更换
                Positioned(
                  right: -2.r,
                  bottom: -2.r,
                  child: Container(
                    width: 26.r,
                    height: 26.r,
                    decoration: BoxDecoration(
                      color: AppTheme.brandGreen,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.camera_alt_rounded,
                      size: 13.r,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            user?.phone ?? '',
            style: TextStyle(fontSize: 13.sp, color: AppTheme.textSecondary),
          ),
          SizedBox(height: 8.h),
          Text(
            uploading ? '头像上传中...' : '点击头像更换',
            style: TextStyle(fontSize: 12.sp, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }

  /// 构建菜单分组容器
  ///
  /// 白底圆角卡片，内部菜单项之间用浅灰细分割线隔开。
  Widget _buildGroup(List<Widget> children) {
    final List<Widget> items = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(
          Divider(
            height: 1,
            thickness: 1,
            indent: 60.w,
            color: const Color(0xFFF2F3F5),
          ),
        );
      }
      items.add(children[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: items),
    );
  }

  /// 构建单个菜单项
  ///
  /// [icon]：左侧图标；[title]：标题；[trailing]：右侧灰色说明文字（可空）；
  /// [onTap]：点击回调，为空表示只读项且不显示右侧箭头。
  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    String? trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 15.h),
        child: Row(
          children: <Widget>[
            Container(
              width: 32.r,
              height: 32.r,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.brandGreen.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Icon(icon, size: 18.r, color: AppTheme.brandGreen),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Text(
                title,
                style: TextStyle(fontSize: 15.sp, color: AppTheme.textPrimary),
              ),
            ),
            if (trailing != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 130.w),
                child: Text(
                  trailing,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            if (onTap != null) ...<Widget>[
              SizedBox(width: 4.w),
              Icon(
                Icons.chevron_right_rounded,
                size: 20.r,
                color: AppTheme.textSecondary,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 构建退出登录按钮
  ///
  /// 白底红字按钮，点击后弹出二次确认，避免误触退出。
  Widget _buildLogoutButton(AuthController auth) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _confirmLogout(auth),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 15.h),
          child: Center(
            child: Text(
              '退出登录',
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFE5484D),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 弹出更换头像来源选择面板
  ///
  /// 提供「拍照」「从相册选择」两种方式，选择后收起面板并发起上传。
  /// 外层背景设为透明，由内部白色圆角容器负责铺底，避免 Material 3
  /// 默认的底部弹窗表面着色透出；SafeArea 放在容器内部，保证底部手势条
  /// 区域也是纯白色。
  void _showAvatarSheet() {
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
                  '更换头像',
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
                  _changeAvatar(ImageSource.camera);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.photo_library_outlined,
                  size: 24.r,
                  color: AppTheme.brandGreen,
                ),
                title: const Text('从相册选择'),
                onTap: () {
                  Get.back<void>();
                  _changeAvatar(ImageSource.gallery);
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

  /// 执行头像选择与上传
  ///
  /// 通过控制器选择图片并上传；失败时提示原因，成功后对比头像地址是否变化，
  /// 变化则提示「头像已更新」（用户取消选择时地址不变，不提示）。
  Future<void> _changeAvatar(ImageSource source) async {
    final ProfileController controller = Get.find<ProfileController>();
    final AuthController auth = Get.find<AuthController>();
    final String? before = auth.currentUser.value?.avatar;

    final String? error = await controller.pickAndUploadAvatar(source: source);
    if (error != null) {
      Get.snackbar(
        '头像上传失败',
        error,
        snackPosition: SnackPosition.BOTTOM,
        margin: EdgeInsets.all(16.w),
      );
      return;
    }

    final String? after = auth.currentUser.value?.avatar;
    if (after != null && after != before) {
      Get.snackbar(
        '上传成功',
        '头像已更新',
        snackPosition: SnackPosition.BOTTOM,
        margin: EdgeInsets.all(16.w),
      );
    }
  }

  /// 弹出修改昵称底部弹窗
  ///
  /// 传入构建上下文供 showModalBottomSheet 挂载；弹窗内容见 [_NicknameEditorSheet]。
  void _showNicknameSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) => Padding(
        // 键盘弹出时把弹窗顶起，避免输入框被遮挡
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: const _NicknameEditorSheet(),
      ),
    );
  }

  /// 打开协议网页（WebView）
  ///
  /// 通过命名路由跳转到 [AppRoutes.agreement]，arguments 传标题与网页地址。
  void _openAgreement(String title, String url) {
    Get.toNamed(
      AppRoutes.agreement,
      arguments: <String, String>{'title': title, 'url': url},
    );
  }

  /// 弹出退出登录确认框
  ///
  /// 确认后调用 [AuthController.logout]，清空本地登录态并回到登录页。
  void _confirmLogout(AuthController auth) {
    Get.defaultDialog<void>(
      title: '退出登录',
      middleText: '确定要退出当前账号吗？',
      textCancel: '取消',
      textConfirm: '退出',
      confirmTextColor: Colors.white,
      buttonColor: AppTheme.brandGreen,
      onConfirm: () {
        // 先关闭对话框，再执行退出，避免路由切换时弹窗残留
        Get.back<void>();
        auth.logout();
      },
    );
  }
}

/// 修改昵称底部弹窗内容
///
/// 独立成有状态组件，便于管理输入框控制器、表单校验与提交 loading 状态。
class _NicknameEditorSheet extends StatefulWidget {
  /// 构造修改昵称弹窗
  const _NicknameEditorSheet();

  /// 创建弹窗状态
  @override
  State<_NicknameEditorSheet> createState() => _NicknameEditorSheetState();
}

/// 修改昵称弹窗状态
class _NicknameEditorSheetState extends State<_NicknameEditorSheet> {
  /// 表单 key，用于触发 validate
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 昵称输入框控制器，初始化时填入当前昵称
  late final TextEditingController _nicknameController;

  /// 是否正在提交保存（禁用按钮防重复点击）
  bool _isSubmitting = false;

  /// 初始化：把当前昵称回填到输入框
  @override
  void initState() {
    super.initState();
    final User? user = Get.find<AuthController>().currentUser.value;
    _nicknameController = TextEditingController(text: user?.nickname ?? '');
  }

  /// 释放输入框控制器，避免内存泄漏
  @override
  void dispose() {
    _nicknameController.dispose();
    super.dispose();
  }

  /// 校验昵称：去首尾空白后不能为空，且不超过 50 个字符
  String? _validateNickname(String? value) {
    final String nickname = value?.trim() ?? '';
    if (nickname.isEmpty) {
      return '请输入昵称';
    }
    if (nickname.length > 50) {
      return '昵称最多 50 个字';
    }
    return null;
  }

  /// 提交修改昵称
  ///
  /// 先做表单校验，再调用 [ProfileController.updateNickname]；
  /// 成功后关闭弹窗并提示，失败时保留弹窗并展示错误原因。
  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    // 收起键盘，避免加载时遮挡提示
    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
    });

    final String? error = await Get.find<ProfileController>().updateNickname(
      _nicknameController.text,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _isSubmitting = false;
    });
    if (error != null) {
      Get.snackbar(
        '修改失败',
        error,
        snackPosition: SnackPosition.BOTTOM,
        margin: EdgeInsets.all(16.w),
      );
      return;
    }
    // 修改成功：关闭弹窗并提示
    Navigator.of(context).pop();
    Get.snackbar(
      '修改成功',
      '昵称已更新',
      snackPosition: SnackPosition.BOTTOM,
      margin: EdgeInsets.all(16.w),
    );
  }

  /// 构建弹窗界面
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 24.h),
      child: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '修改昵称',
                style: TextStyle(
                  fontSize: 17.sp,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              SizedBox(height: 16.h),
              TextFormField(
                controller: _nicknameController,
                autofocus: true,
                maxLength: 50,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  hintText: '请输入昵称',
                  counterText: '',
                ),
                validator: _validateNickname,
              ),
              SizedBox(height: 20.h),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? SizedBox(
                          width: 20.r,
                          height: 20.r,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('保存'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
