import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../routes/app_routes.dart';
import 'auth_controller.dart';

/// 注册页
///
/// 手机号 + 密码 + 昵称（选填）注册，后端注册成功会直接返回 token，
/// 因此注册完成后即为登录态，直接进入首页。
class RegisterPage extends StatefulWidget {
  /// 构造注册页
  const RegisterPage({super.key});

  /// 创建表单状态
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

/// 注册页状态：持有输入控制器与表单 key
class _RegisterPageState extends State<RegisterPage> {
  /// 表单 key，用于触发 validate
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  /// 手机号输入框
  final TextEditingController _phoneController = TextEditingController();

  /// 昵称输入框
  final TextEditingController _nicknameController = TextEditingController();

  /// 密码输入框
  final TextEditingController _passwordController = TextEditingController();

  /// 确认密码输入框
  final TextEditingController _confirmController = TextEditingController();

  /// 密码是否隐藏
  bool _obscurePassword = true;

  /// 全局登录态控制器
  AuthController get _auth => Get.find<AuthController>();

  /// 释放输入框资源
  @override
  void dispose() {
    _phoneController.dispose();
    _nicknameController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  /// 提交注册
  ///
  /// 校验通过后调用注册接口，失败时展示后端返回的中文提示。
  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();

    final String? error = await _auth.register(
      phone: _phoneController.text.trim(),
      password: _passwordController.text,
      nickname: _nicknameController.text.trim(),
    );
    if (!mounted) {
      return;
    }
    if (error != null) {
      Get.snackbar(
        '注册失败',
        error,
        snackPosition: SnackPosition.BOTTOM,
        margin: EdgeInsets.all(16.w),
      );
      return;
    }
    // 注册即登录，直接清空路由栈进入首页
    Get.offAllNamed(AppRoutes.home);
  }

  /// 构建注册界面
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('注册'),
        backgroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 16.h),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '创建账号',
                  style: TextStyle(
                    fontSize: 24.sp,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  '注册成功后会自动登录',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppTheme.textSecondary,
                  ),
                ),
                SizedBox(height: 28.h),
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
                _buildLabel('昵称（选填）'),
                TextFormField(
                  controller: _nicknameController,
                  textInputAction: TextInputAction.next,
                  maxLength: 20,
                  decoration: const InputDecoration(
                    hintText: '怎么称呼你',
                    counterText: '',
                  ),
                ),
                SizedBox(height: 18.h),
                _buildLabel('密码'),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    hintText: '至少 6 位',
                    suffixIcon: IconButton(
                      // 切换密码明文/密文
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
                SizedBox(height: 18.h),
                _buildLabel('确认密码'),
                TextFormField(
                  controller: _confirmController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(hintText: '请再次输入密码'),
                  validator: _validateConfirm,
                ),
                SizedBox(height: 32.h),
                // 注册页主按钮需要通栏展示，外层用无限宽 SizedBox 明确指定，
                // 不再依赖主题里的无穷大最小宽度
                SizedBox(
                  width: double.infinity,
                  child: Obx(
                    () => FilledButton(
                      // 提交中禁用按钮，避免重复注册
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
                          : const Text('注册并登录'),
                    ),
                  ),
                ),
                SizedBox(height: 8.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      '已有账号？',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    TextButton(
                      // 返回上一页（登录页）
                      onPressed: () => Get.back<void>(),
                      child: const Text('去登录'),
                    ),
                  ],
                ),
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

  /// 校验密码：至少 6 位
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

  /// 校验确认密码：必须与密码一致
  String? _validateConfirm(String? value) {
    if ((value ?? '').isEmpty) {
      return '请再次输入密码';
    }
    if (value != _passwordController.text) {
      return '两次输入的密码不一致';
    }
    return null;
  }
}
