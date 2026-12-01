import '../auth_localization.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../easy_auth_core.dart';
import '../easy_auth_exception.dart' as auth_exception;
import '../easy_auth_models.dart';

/// 验证码登录表单组件（支持短信和邮箱）
class VerificationLoginForm extends StatefulWidget {
  /// 登录类型
  final VerificationType type;

  /// 登录成功回调
  final Function(LoginResult)? onLoginSuccess;

  /// 登录失败回调
  final Function(dynamic error)? onLoginFailed;

  /// 登录开始回调（用于显示遮罩）
  final VoidCallback? onLoginStart;

  /// 自定义样式
  final InputDecoration? inputDecoration;
  final InputDecoration? codeDecoration;
  final ButtonStyle? sendButtonStyle;
  final ButtonStyle? loginButtonStyle;

  /// 倒计时秒数
  final int countdownSeconds;

  /// 主题色
  final Color? primaryColor;

  /// Optional account whose access code is supplied out of band for review.
  final String? reviewAccessEmail;

  const VerificationLoginForm({
    super.key,
    required this.type,
    this.onLoginSuccess,
    this.onLoginFailed,
    this.onLoginStart,
    this.inputDecoration,
    this.codeDecoration,
    this.sendButtonStyle,
    this.loginButtonStyle,
    this.countdownSeconds = 60,
    this.primaryColor,
    this.reviewAccessEmail,
  });

  @override
  State<VerificationLoginForm> createState() => _VerificationLoginFormState();
}

enum VerificationType { sms, email }

class _VerificationLoginFormState extends State<VerificationLoginForm> {
  final _inputController = TextEditingController();
  final _codeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _loading = false;
  int _countdown = 0;
  Timer? _timer;

  bool get _isReviewAccount {
    final email = widget.reviewAccessEmail ?? EasyAuth().reviewAccessEmail;
    return widget.type == VerificationType.email &&
        email != null &&
        _inputController.text.trim().toLowerCase() ==
            email.trim().toLowerCase();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _inputController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  /// 发送验证码
  Future<void> _sendCode() async {
    if (_countdown > 0 || _isReviewAccount) return;

    final input = _inputController.text.trim();
    if (input.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AuthLocalizedText(
            widget.type == VerificationType.sms ? '请输入手机号' : '请输入邮箱地址',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // 验证格式
    if (widget.type == VerificationType.sms) {
      if (!RegExp(r'^1[3-9]\d{9}$').hasMatch(input)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AuthLocalizedText("请输入有效的手机号"),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    } else {
      if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(input)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AuthLocalizedText("请输入有效的邮箱地址"),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

    setState(() => _loading = true);

    try {
      if (widget.type == VerificationType.sms) {
        print('📱 发送短信验证码: $input');
        await EasyAuth().sendSMSCode(input);
      } else {
        print('📧 发送邮箱验证码: $input');
        await EasyAuth().sendEmailCode(input);
      }

      // 开始倒计时
      setState(() => _countdown = widget.countdownSeconds);
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() {
          if (_countdown > 0) {
            _countdown--;
          } else {
            _timer?.cancel();
          }
        });
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AuthLocalizedText(
              widget.type == VerificationType.sms ? '验证码已发送' : '验证码已发送到邮箱',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } on auth_exception.VerificationCodeException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
      widget.onLoginFailed?.call(e);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AuthLocalizedText("发送失败: {p0}", args: {"p0": (e)}),
            backgroundColor: Colors.red,
          ),
        );
      }
      widget.onLoginFailed?.call(e);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  /// 登录
  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    widget.onLoginStart?.call(); // 通知外部显示遮罩

    try {
      final result = widget.type == VerificationType.sms
          ? await EasyAuth().loginWithSms(
              phoneNumber: _inputController.text,
              verificationCode: _codeController.text,
            )
          : await EasyAuth().loginWithEmail(
              email: _inputController.text,
              verificationCode: _codeController.text,
            );

      if (result.isSuccess) {
        widget.onLoginSuccess?.call(result);
      } else {
        widget.onLoginFailed?.call(result.message);
      }
    } on auth_exception.VerificationCodeException catch (e) {
      widget.onLoginFailed?.call(e);
    } catch (e) {
      widget.onLoginFailed?.call(e);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = widget.primaryColor ?? theme.primaryColor;
    final isSms = widget.type == VerificationType.sms;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 输入框（手机号或邮箱）
          TextFormField(
            controller: _inputController,
            onChanged: (_) {
              if ((widget.reviewAccessEmail ?? EasyAuth().reviewAccessEmail) !=
                  null)
                setState(() {});
            },
            decoration:
                widget.inputDecoration ??
                InputDecoration(
                  label: AuthLocalizedText(isSms ? '手机号' : '邮箱'),
                  hint: AuthLocalizedText(isSms ? '请输入手机号' : '请输入邮箱地址'),
                  prefixIcon: Icon(
                    isSms ? Icons.phone : Icons.email_outlined,
                    color: primaryColor,
                  ),
                  filled: true,
                  fillColor: theme.brightness == Brightness.dark
                      ? Colors.grey[850]
                      : Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: primaryColor, width: 2),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.red, width: 1),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
            keyboardType: isSms
                ? TextInputType.phone
                : TextInputType.emailAddress,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return resolveAuthText(context, isSms ? '请输入手机号' : '请输入邮箱地址');
              }
              if (isSms) {
                if (!RegExp(r'^1[3-9]\d{9}$').hasMatch(value)) {
                  return resolveAuthText(context, '请输入有效的手机号');
                }
              } else {
                if (!RegExp(
                  r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                ).hasMatch(value)) {
                  return resolveAuthText(context, '请输入有效的邮箱地址');
                }
              }
              return null;
            },
          ),

          const SizedBox(height: 12),

          // 验证码输入
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _codeController,
                  decoration:
                      widget.codeDecoration ??
                      InputDecoration(
                        label: AuthLocalizedText('验证码'),
                        hint: AuthLocalizedText('请输入验证码'),
                        prefixIcon: Icon(
                          Icons.lock_outline,
                          color: primaryColor,
                        ),
                        filled: true,
                        fillColor: theme.brightness == Brightness.dark
                            ? Colors.grey[850]
                            : Colors.grey[100],
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: primaryColor, width: 2),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Colors.red,
                            width: 1,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        counterText: '',
                      ),
                  keyboardType:
                      _isReviewAccount || EasyAuth().supportsAppTestAccounts
                      ? TextInputType.visiblePassword
                      : TextInputType.number,
                  obscureText: _isReviewAccount,
                  autocorrect: false,
                  enableSuggestions: false,
                  maxLength:
                      _isReviewAccount || EasyAuth().supportsAppTestAccounts
                      ? 64
                      : 4,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return resolveAuthText(context, '请输入验证码');
                    }
                    if (EasyAuth().supportsAppTestAccounts &&
                        value.startsWith('test-')) {
                      return RegExp(r'^test-[A-Za-z0-9_-]{32}$').hasMatch(value)
                          ? null
                          : resolveAuthText(context, '请输入完整测试验证码');
                    }
                    if (_isReviewAccount) {
                      if (!RegExp(r'^[A-Za-z0-9_-]{32,64}$').hasMatch(value)) {
                        return resolveAuthText(context, '请输入完整审核访问码');
                      }
                    } else if (!RegExp(r'^\d{4}$').hasMatch(value)) {
                      return resolveAuthText(context, '验证码为4位数字');
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              if (!_isReviewAccount)
                SizedBox(
                  width: 110,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _countdown > 0 || _loading ? null : _sendCode,
                    style:
                        widget.sendButtonStyle ??
                        ElevatedButton.styleFrom(
                          backgroundColor: primaryColor.withValues(alpha: 0.1),
                          foregroundColor: primaryColor,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                    child: _countdown > 0
                        ? AuthLocalizedText(
                            '{seconds}秒',
                            args: {'seconds': _countdown},
                            style: const TextStyle(fontSize: 13),
                          )
                        : const AuthLocalizedText(
                            "发送验证码",
                            style: TextStyle(fontSize: 13),
                          ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 16),

          // 登录按钮
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _loading ? null : _login,
              style:
                  widget.loginButtonStyle ??
                  ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                    shadowColor: primaryColor.withValues(alpha: 0.3),
                  ),
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const AuthLocalizedText(
                      "登录",
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
