import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/storage/credential_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_logo.dart';
import '../../routes/app_routes.dart';
import 'auth_controller.dart';

/// 登录页
///
/// 手机号 + 密码登录，登录成功后把 token 与用户信息落到本地并跳转首页。
/// 支持「记住密码」：勾选并登录成功后保存账号密码，下次打开自动回填。
/// 表单校验在前端先挡一遍，后端仍会做最终校验（错误提示会原样展示）。
class LoginPage extends StatefulWidget {
  /// 构造登录页
  const LoginPage({super.key});

  /// 创建表单状态
  @override
  State<LoginPage> createState() => _LoginPageState();
}

/// 登录页状态：持有输入控制器与表单 key
class _LoginPageState extends State<LoginPage> {
  /// 表单 key，用于触发 validate
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 手机号输入框
  final TextEditingController _phoneController = TextEditingController();

  /// 密码输入框
  final TextEditingController _passwordController = TextEditingController();

  /// 密码是否隐藏
  bool _obscurePassword = true;

  /// 是否勾选「记住密码」
  bool _rememberPassword = false;

  /// 全局登录态控制器（InitialBinding 已注册，这里直接取）
  AuthController get _auth => Get.find<AuthController>();

  /// 页面初始化：读取本地记住的账号密码并自动回填
  @override
  void initState() {
    super.initState();
    _loadRememberedCredential();
  }

  /// 读取本地「记住密码」记录，回填手机号、密码并勾选复选框
  ///
  /// 只有在本地存在完整记录时才回填；页面刚创建时用户尚未输入，
  /// 异步读取完成后通过 setState 刷新界面。
  Future<void> _loadRememberedCredential() async {
    final RememberedCredential? credential = await CredentialStorage.read();
    if (!mounted || credential == null) {
      return;
    }
    setState(() {
      _phoneController.text = credential.phone;
      _passwordController.text = credential.password;
      _rememberPassword = true;
    });
  }

  /// 切换「记住密码」勾选状态（复选框与文字均可点击）
  void _toggleRememberPassword(bool? value) {
    setState(() {
      _rememberPassword = value ?? false;
    });
  }

  /// 释放输入框资源，避免内存泄漏
  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// 提交登录
  ///
  /// 先做本地校验，再请求后端；失败时用 Snackbar 展示后端返回的中文提示。
  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    // 收起键盘，避免加载时遮挡提示
    FocusScope.of(context).unfocus();

    final String? error = await _auth.login(
      phone: _phoneController.text.trim(),
      password: _passwordController.text,
    );
    if (!mounted) {
      return;
    }
    if (error != null) {
      Get.snackbar(
        '登录失败',
        error,
        snackPosition: SnackPosition.BOTTOM,
        margin: EdgeInsets.all(16.w),
      );
      return;
    }
    // 登录成功后处理「记住密码」：勾选则保存账号密码，未勾选则清除旧记录
    if (_rememberPassword) {
      await CredentialStorage.save(
        phone: _phoneController.text.trim(),
        password: _passwordController.text,
      );
    } else {
      await CredentialStorage.clear();
    }
    if (!mounted) {
      return;
    }
    // 登录成功：清空路由栈进入首页，防止返回键回到登录页
    Get.offAllNamed(AppRoutes.home);
  }

  /// 构建登录界面
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 24.h),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(height: 24.h),
                const BrandLogo(size: 64),
                SizedBox(height: 24.h),
                Text(
                  '欢迎回来',
                  style: TextStyle(
                    fontSize: 26.sp,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  '登录后开始挑选今天的新鲜食材',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppTheme.textSecondary,
                  ),
                ),
                SizedBox(height: 36.h),
                _buildLabel('手机号'),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  maxLength: 11,
                  decoration: const InputDecoration(
                    hintText: '请输入手机号',
                    counterText: '',
                  ),
                  validator: _validatePhone,
                ),
                SizedBox(height: 18.h),
                _buildLabel('密码'),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: '请输入密码',
                    suffixIcon: IconButton(
                      // 切换密码明文/密文，方便用户核对输入
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20.r,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  validator: _validatePassword,
                ),
                SizedBox(height: 10.h),
                Row(
                  children: <Widget>[
                    SizedBox(
                      width: 24.r,
                      height: 24.r,
                      child: Checkbox(
                        value: _rememberPassword,
                        onChanged: _toggleRememberPassword,
                        activeColor: AppTheme.brandGreen,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    SizedBox(width: 6.w),
                    GestureDetector(
                      onTap: () => _toggleRememberPassword(!_rememberPassword),
                      behavior: HitTestBehavior.opaque,
                      child: Text(
                        '记住密码',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 24.h),
                // 登录页主按钮需要通栏展示，外层用无限宽 SizedBox 明确指定，
                // 不再依赖主题里的无穷大最小宽度
                SizedBox(
                  width: double.infinity,
                  child: Obx(
                    () => FilledButton(
                      // 提交中禁用按钮，避免重复请求
                      onPressed: _auth.isSubmitting.value ? null : _submit,
                      child: _auth.isSubmitting.value
                          ? SizedBox(
                              width: 20.r,
                              height: 20.r,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('登录'),
                    ),
                  ),
                ),
                SizedBox(height: 8.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      '还没有账号？',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Get.toNamed(AppRoutes.register),
                      child: const Text('立即注册'),
                    ),
                  ],
                ),
                // 调试包提示测试账号，正式包不显示
                if (kDebugMode) ...<Widget>[
                  SizedBox(height: 24.h),
                  Center(
                    child: Text(
                      '测试账号：13800000001 / secret123',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 字段标题（输入框上方的灰色小字）
  Widget _buildLabel(String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.w500,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }

  /// 校验手机号：11 位数字且以 1 开头
  String? _validatePhone(String? value) {
    final String phone = value?.trim() ?? '';
    if (phone.isEmpty) {
      return '请输入手机号';
    }
    if (!RegExp(r'^1\d{10}$').hasMatch(phone)) {
      return '请输入正确的 11 位手机号';
    }
    return null;
  }

  /// 校验密码：至少 6 位（与后端注册规则一致）
  String? _validatePassword(String? value) {
    final String password = value ?? '';
    if (password.isEmpty) {
      return '请输入密码';
    }
    if (password.length < 6) {
      return '密码至少 6 位';
    }
    return null;
  }
}
