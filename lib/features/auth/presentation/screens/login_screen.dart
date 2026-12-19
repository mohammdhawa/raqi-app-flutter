import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../core/providers/app_info_provider.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/sunaa_building_art.dart';
import '../providers/auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  /// Seconds left on a `too_many_attempts` lockout. Null when not locked out.
  int? _lockoutSeconds;
  Timer? _lockoutTimer;

  bool get _isLockedOut => (_lockoutSeconds ?? 0) > 0;

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Runs the lockout down to zero, re-enabling the button when it lifts.
  ///
  /// The backend reports time REMAINING, not the full lockout, so a user who
  /// comes back part-way through a lockout is told what is actually left.
  void _startLockout(int seconds) {
    _lockoutTimer?.cancel();
    setState(() => _lockoutSeconds = seconds);
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final left = (_lockoutSeconds ?? 0) - 1;
      setState(() => _lockoutSeconds = left > 0 ? left : null);
      if (left <= 0) timer.cancel();
    });
  }

  /// `2:05` above a minute, plain seconds below it.
  static String _formatCountdown(int seconds) {
    if (seconds < 60) return '$seconds ثانية';
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return '$minutes:${rest.toString().padLeft(2, '0')}';
  }

  Future<void> _submit() async {
    if (_isLockedOut) return;
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .login(_emailController.text.trim(), _passwordController.text);
      // Router redirect handles navigation.
    } on ApiFailure catch (failure) {
      // Throttled (backend v10). The message is a complete Arabic sentence
      // naming the wait, so it is shown as-is; `retry_after` additionally
      // drives a live countdown and keeps the button disabled meanwhile, so
      // hammering the button cannot spend more of the budget.
      //
      // Deliberately NOT branched on separately: an unknown email and a wrong
      // password. The backend answers those identically — same status, same
      // body, same headers — precisely so the screen cannot tell them apart,
      // and neither should this code.
      if (failure.code == ApiErrorCode.tooManyAttempts) {
        final retryAfter = failure.retryAfter;
        setState(() {
          _errorMessage =
              arabicMessageFor(failure.code, fallback: failure.message);
        });
        if (retryAfter != null && retryAfter > 0) _startLockout(retryAfter);
        return;
      }
      final emailFieldError = failure.firstErrorFor('email');
      setState(() {
        _errorMessage = emailFieldError ?? failure.message;
      });
    } on TokenStorageException {
      // Credentials were fine; the device could not store the session. Say so,
      // because retrying the same password will not help.
      setState(() {
        _errorMessage =
            'تعذر حفظ الجلسة على هذا الجهاز. الرجاء إعادة تشغيل التطبيق '
            'والمحاولة مرة أخرى.';
      });
    } catch (_) {
      setState(() {
        _errorMessage = arabicMessageFor(ApiErrorCode.unknown);
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasError = _errorMessage != null;
    final version = ref.watch(appVersionProvider);

    final topInset = MediaQuery.paddingOf(context).top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.isDark ? AppColors.bg : AppColors.surface,
        body: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: Column(
                  children: [
                    _LoginHeader(topInset: topInset),
                    // The white sheet rides up over the forest header.
                    Transform.translate(
                      offset: const Offset(0, -24),
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.isDark
                              ? AppColors.bg
                              : AppColors.surface,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(26),
                          ),
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('تسجيل الدخول', style: AppTheme.heading2()),
                            const SizedBox(height: 2),
                            Text(
                              'استخدم بريدك الإلكتروني وكلمة المرور الخاصة بالعمل.',
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.text2),
                            ),
                            const SizedBox(height: 20),
                            // ── Form ─────────────────────────────────────
                            Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // ── 9. Email field ─────────────────────
                                  const _FieldLabel(text: 'البريد الإلكتروني'),
                                  const SizedBox(height: 6),
                                  _AlraqiTextField(
                                    controller: _emailController,
                                    hint: 'name@al-raqi.sa',
                                    prefixIcon: Icons.mail_outline,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [AutofillHints.email],
                                    enabled: !_isSubmitting,
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'الرجاء إدخال البريد الإلكتروني';
                                      }
                                      if (!value.contains('@')) {
                                        return 'بريد إلكتروني غير صحيح';
                                      }
                                      return null;
                                    },
                                  ),

                                  // ── 10. 14dp gap ───────────────────────
                                  const SizedBox(height: 14),

                                  // ── 11. Password field ─────────────────
                                  const _FieldLabel(text: 'كلمة المرور'),
                                  const SizedBox(height: 6),
                                  _AlraqiTextField(
                                    controller: _passwordController,
                                    hint: '••••••••',
                                    prefixIcon: Icons.lock_outline,
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    autofillHints: const [
                                      AutofillHints.password
                                    ],
                                    enabled: !_isSubmitting,
                                    hasError: hasError,
                                    onFieldSubmitted: (_) => _submit(),
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        size: 18,
                                        color: AppColors.pick(const Color(0xFF4A5551), const Color(0xFFD5DED7)),
                                      ),
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'الرجاء إدخال كلمة المرور';
                                      }
                                      return null;
                                    },
                                  ),

                                  // ── 12. Error banner ───────────────────
                                  if (hasError) ...[
                                    const SizedBox(height: 10),
                                    _AlraqiErrorBanner(message: _errorMessage!),
                                  ],

                                  // ── 13. 8dp gap ────────────────────────
                                  const SizedBox(height: 8),

                                  // ── 14. Forgot password ────────────────
                                  Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: TextButton(
                                      onPressed: () {
                                        _showForgotPasswordDialog(context);
                                      },
                                      style: TextButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: Text(
                                        'نسيت كلمة المرور؟',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.pick(const Color(0xFF1D5446), const Color(0xFFAFD6B4)),
                                        ),
                                      ),
                                    ),
                                  ),

                                  // ── 15. 22dp gap ───────────────────────
                                  const SizedBox(height: 22),

                                  // ── 16. Primary button ─────────────────
                                  SizedBox(
                                    height: 52,
                                    child: ElevatedButton(
                                      onPressed: (_isSubmitting || _isLockedOut)
                                          ? null
                                          : _submit,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            AppColors.pick(const Color(0xFF1D5446), const Color(0xFFAFD6B4)),
                                        disabledBackgroundColor:
                                            AppColors.pick(const Color(0xFF1D5446), const Color(0xFFAFD6B4)),
                                        foregroundColor: AppColors.pick(Colors.white, const Color(0xFF17372A)),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        elevation: 0,
                                      ),
                                      child: _isSubmitting
                                          ? SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.4,
                                                color: AppColors.pick(Colors.white, const Color(0xFF17372A)),
                                              ),
                                            )
                                          : _isLockedOut
                                              // Live countdown, so the wait is
                                              // visible rather than a dead button.
                                              ? Text(
                                                  'إعادة المحاولة بعد '
                                                  '${_formatCountdown(_lockoutSeconds!)}',
                                                  key: const Key(
                                                      'login-lockout-countdown'),
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors.pick(Colors.white, const Color(0xFF17372A)),
                                                  ),
                                                )
                                              : Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Text(
                                                      'دخول',
                                                      style: TextStyle(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AppColors.pick(Colors.white, const Color(0xFF17372A)),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Icon(
                                                      Icons.arrow_forward,
                                                      size: 18,
                                                      color: AppColors.pick(Colors.white, const Color(0xFF17372A)),
                                                    ),
                                                  ],
                                                ),
                                    ),
                                  ),

                                  // ── 17. 18dp gap ───────────────────────
                                  const SizedBox(height: 18),

                                  // ── 18. Terms text ─────────────────────
                                  Text(
                                    'بدخولك توافق على سياسة الاستخدام الداخلية لشركة صنع للإنشاءات',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w400,
                                      color: AppColors.pick(const Color(0xFF6F7873), const Color(0xFF9FAEA4)),
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 32),

                            // ── Footer ─────────────────────────────────────
                            Text(
                              'إحدى شركات صرح القابضة',
                              style: TextStyle(
                                  fontSize: 11, color: AppColors.text3),
                              textAlign: TextAlign.center,
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: 2, bottom: 24),
                              child: Text(
                                'SUNAA · v $version',
                                style: AppTheme.latin(
                                  size: 11,
                                  color: AppColors.text3,
                                  letterSpacing: 1.5,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _showForgotPasswordDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
            title: Text(
              'نسيت كلمة المرور؟',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.pick(const Color(0xFF1D5446), const Color(0xFFAFD6B4)),
              ),
            ),
            content: Text(
              'يرجى التواصل مع مدير القسم التقني محمد هوى على الرقم:\n'
              '+963958244652',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.6,
                color: AppColors.pick(const Color(0xFF1D5446), const Color(0xFFAFD6B4)),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'حسناً',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.pick(const Color(0xFF1D5446), const Color(0xFFAFD6B4)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Private widgets
// ─────────────────────────────────────────────────────────────────────────────

/// The forest header: the SUNAA mark, «مساحة الموظفين» and the welcome.
class _LoginHeader extends StatelessWidget {
  const _LoginHeader({required this.topInset});

  final double topInset;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.hero),
      child: Stack(
        children: [
          // The towers and crane on the trailing side, under the text.
          PositionedDirectional(
            end: -30,
            top: topInset,
            bottom: 18,
            width: 300,
            child: const SunaaBuildingArt(opacity: 0.9),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(22, topInset + 22, 22, 56),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Image.asset(
                      'assets/sunaa-mark-on-dark.png',
                      width: 30,
                      height: 30,
                      errorBuilder: (_, __, ___) => const SizedBox(
                        width: 30,
                        height: 30,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Text(
                      'SUNAA',
                      textDirection: TextDirection.ltr,
                      style: AppTheme.latin(
                        size: 13,
                        weight: FontWeight.w700,
                        letterSpacing: 2,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 34),
                Row(
                  children: [
                    Container(
                      width: 17,
                      height: 2,
                      color: AppColors.accentOnDark,
                    ),
                    const SizedBox(width: 7),
                    const Text(
                      'مساحة الموظفين',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFD2E2CD),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'أهلاً بعودتك',
                  style: TextStyle(
                    fontSize: 30,
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'المستندات والحضور والإجازات في مكان واحد.',
                  style: TextStyle(fontSize: 13, color: AppColors.heroText2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.pick(const Color(0xFF4A5551), const Color(0xFFD5DED7)),
      ),
    );
  }
}

class _AlraqiTextField extends StatefulWidget {
  const _AlraqiTextField({
    required this.controller,
    required this.hint,
    required this.prefixIcon,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.suffixIcon,
    this.enabled = true,
    this.hasError = false,
    this.onFieldSubmitted,
    this.validator,
  });

  final TextEditingController controller;
  final String hint;
  final IconData prefixIcon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final Widget? suffixIcon;
  final bool enabled;
  final bool hasError;
  final ValueChanged<String>? onFieldSubmitted;
  final FormFieldValidator<String>? validator;

  @override
  State<_AlraqiTextField> createState() => _AlraqiTextFieldState();
}

class _AlraqiTextFieldState extends State<_AlraqiTextField> {
  final _focusNode = FocusNode();

  bool get _isEmail => widget.keyboardType == TextInputType.emailAddress;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (mounted) setState(() => _focused = _focusNode.hasFocus);
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color borderColor = widget.hasError
        ? AppColors.pick(const Color(0xFFB3261E), const Color(0xFFF2A28F))
        : _focused
            ? AppColors.pick(const Color(0xFF1D5446), const Color(0xFFAFD6B4))
            : AppColors.pick(const Color(0xFFD6D1C6), const Color(0xFF35423C));

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        boxShadow: _focused && !widget.hasError
            ? [
                BoxShadow(
                  color: AppColors.pick(const Color(0x141D5446), const Color(0x29AFD6B4)), // rgba(34,65,103,0.08)
                  blurRadius: 0,
                  spreadRadius: 4,
                ),
              ]
            : null,
      ),
      child: TextFormField(
        controller: widget.controller,
        focusNode: _focusNode,
        obscureText: widget.obscureText,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        autofillHints: widget.autofillHints,
        enabled: widget.enabled,
        onFieldSubmitted: widget.onFieldSubmitted,
        validator: widget.validator,
        // An email address is English text, so it's set in Inter (the brand's
        // Latin face); everything else keeps the Arabic face.
        style: _isEmail
            ? AppTheme.latin(size: 14, color: AppColors.pick(const Color(0xFF0E1613), const Color(0xFFEEF3EE)))
            : TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: AppColors.pick(const Color(0xFF0E1613), const Color(0xFFEEF3EE)),
              ),
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: _isEmail
              ? AppTheme.latin(size: 14, color: AppColors.pick(const Color(0xFF6F7873), const Color(0xFF9FAEA4)))
              : TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: AppColors.pick(const Color(0xFF6F7873), const Color(0xFF9FAEA4)),
                ),
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(start: 14, end: 10),
            child: Icon(
              widget.prefixIcon,
              size: 18,
              color: AppColors.pick(const Color(0xFF4A5551), const Color(0xFFD5DED7)),
            ),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 0,
            minHeight: 0,
          ),
          suffixIcon: widget.suffixIcon,
          filled: AppColors.isDark,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(
              color: borderColor,
              width: 1.5,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(
              color: borderColor,
              width: 1.5,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(
              color: borderColor,
              width: 1.5,
            ),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(
              color: AppColors.pick(const Color(0xFFB3261E), const Color(0xFFF2A28F)),
              width: 1.5,
            ),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(
              color: AppColors.pick(const Color(0xFFB3261E), const Color(0xFFF2A28F)),
              width: 1.5,
            ),
          ),
          errorStyle: const TextStyle(fontSize: 0, height: 0),
        ),
      ),
    );
  }
}

class _AlraqiErrorBanner extends StatelessWidget {
  const _AlraqiErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.pick(const Color(0xFFFBE7E5), const Color(0xFF312522)),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: AppColors.pick(const Color(0xFFF4C2BF), const Color(0xFF6A4840)),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8, top: 2),
            child: Icon(
              Icons.error_outline,
              size: 18,
              color: AppColors.pick(const Color(0xFFB3261E), const Color(0xFFF2A28F)),
            ),
          ),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.pick(const Color(0xFF6E1410), const Color(0xFFF2B2A5)),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
