import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme/app_theme.dart';

/// 协议网页页面（WebView）
///
/// 用于展示后端提供的用户协议 / 隐私政策 HTML 页面。
/// 页面顶部带标题与返回按钮，加载中显示顶部进度条，加载失败显示重试界面。
class WebViewPage extends StatefulWidget {
  /// 构造协议网页页面
  ///
  /// [title]：AppBar 标题；[url]：要加载的网页地址。
  const WebViewPage({super.key, required this.title, required this.url});

  /// 页面标题（如「用户协议」「隐私政策」）
  final String title;

  /// 要加载的网页地址
  final String url;

  /// 创建页面状态
  @override
  State<WebViewPage> createState() => _WebViewPageState();
}

/// 协议网页页面状态
class _WebViewPageState extends State<WebViewPage> {
  /// WebView 控制器，负责加载网页与监听导航事件
  late final WebViewController _controller;

  /// 主文档是否加载中（显示顶部进度条）
  bool _isLoading = true;

  /// 主文档加载失败提示，为空表示无错误
  String? _errorMessage;

  /// 初始化 WebView 控制器并加载网页
  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      // 协议页不需要 JS 交互，但开启后兼容页面后续扩展；不涉及本地敏感能力
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          // 开始加载主文档：显示进度条并清除上一次错误
          onPageStarted: (String url) {
            if (!mounted) {
              return;
            }
            setState(() {
              _isLoading = true;
              _errorMessage = null;
            });
          },
          // 主文档加载完成：隐藏进度条
          onPageFinished: (String url) {
            if (!mounted) {
              return;
            }
            setState(() {
              _isLoading = false;
            });
          },
          // 加载出错：仅主文档错误时展示重试界面，忽略图片等子资源错误
          onWebResourceError: (WebResourceError error) {
            if (!mounted || !(error.isForMainFrame ?? true)) {
              return;
            }
            setState(() {
              _isLoading = false;
              _errorMessage = error.description.isNotEmpty
                  ? error.description
                  : '页面加载失败，请检查网络后重试';
            });
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  /// 重新加载当前网页（清除错误提示并显示进度条）
  void _retry() {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    _controller.reload();
  }

  /// 构建页面
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: <Widget>[
          // WebView 本体
          WebViewWidget(controller: _controller),
          // 顶部细进度条
          if (_isLoading)
            const Align(
              alignment: Alignment.topCenter,
              child: LinearProgressIndicator(
                minHeight: 2,
                color: AppTheme.brandGreen,
              ),
            ),
          // 加载失败遮罩（覆盖 WebView，提供重试按钮）
          if (_errorMessage != null)
            Container(
              color: Colors.white,
              alignment: Alignment.center,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 32.w),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.wifi_off_rounded,
                      size: 48.r,
                      color: AppTheme.textSecondary,
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    SizedBox(
                      width: 140.w,
                      child: FilledButton(
                        onPressed: _retry,
                        child: const Text('重新加载'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
