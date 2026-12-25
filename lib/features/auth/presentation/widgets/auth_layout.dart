import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/motion/digi_motion.dart';

/// Kerangka halaman masuk dan daftar: logo dan judul, form, lalu tautan di dasar.
///
/// Isi dibuat muat satu layar. Scroll hanya aktif bila ruang memang kurang,
/// misalnya saat keyboard terbuka atau ukuran teks sistem diperbesar.
class AuthLayout extends StatelessWidget {
  final String title;
  final bool showLogo;
  final bool showBack;
  final Widget child;
  final String footerText;
  final String footerAction;
  final VoidCallback? onFooterTap;

  const AuthLayout({
    super.key,
    required this.title,
    this.showLogo = false,
    this.showBack = false,
    required this.child,
    required this.footerText,
    required this.footerAction,
    required this.onFooterTap,
  });

  static const double _maxFormWidth = 440;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: DigiTheme.canvas,
        body: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(context),
                    _centered(
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                        child: child,
                      ),
                    ),
                    const Spacer(),
                    SafeArea(top: false, child: _buildFooter()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _centered(Widget child) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxFormWidth),
          child: child,
        ),
      );

  Widget _buildHeader(BuildContext context) {
    // Logo mengecil di layar pendek supaya form tetap muat tanpa scroll.
    final logoSize = (MediaQuery.sizeOf(context).height * 0.2).clamp(
      110.0,
      190.0,
    );

    return SafeArea(
      bottom: false,
      child: _centered(
        Padding(
          padding: EdgeInsets.fromLTRB(24, showBack ? 4 : 12, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showBack)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Transform.translate(
                    offset: const Offset(-12, 0),
                    child: IconButton(
                      tooltip: 'Kembali',
                      color: DigiTheme.inkPrimary,
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.maybePop(context),
                    ),
                  ),
                ),
              if (showLogo) ...[
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      'assets/images/Digistore_bg2.png',
                      width: logoSize,
                      height: logoSize,
                      fit: BoxFit.cover,
                      semanticLabel: 'Logo Digistore',
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 28,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: DigiTheme.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            footerText,
            style: const TextStyle(
              fontSize: 14,
              color: DigiTheme.inkSecondary,
            ),
          ),
          AuthTextLink(label: footerAction, onPressed: onFooterTap),
        ],
      ),
    );
  }
}

/// Input dengan label tetap di atasnya, supaya label tidak hilang saat diisi.
class AuthField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool enabled;
  final String? hintText;
  final bool obscureText;
  final VoidCallback? onToggleObscure;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction textInputAction;
  final Iterable<String>? autofillHints;
  final VoidCallback? onSubmitted;
  final FormFieldValidator<String> validator;

  const AuthField({
    super.key,
    required this.label,
    required this.controller,
    required this.validator,
    this.enabled = true,
    this.hintText,
    this.obscureText = false,
    this.onToggleObscure,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction = TextInputAction.next,
    this.autofillHints,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              height: 1.3,
              fontWeight: FontWeight.w600,
              color: DigiTheme.inkPrimary,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Semantics(
          label: label,
          child: TextFormField(
            controller: controller,
            enabled: enabled,
            obscureText: obscureText,
            keyboardType: keyboardType,
            textCapitalization: textCapitalization,
            textInputAction: textInputAction,
            autofillHints: autofillHints,
            onFieldSubmitted:
                onSubmitted == null ? null : (_) => onSubmitted!(),
            validator: validator,
            style: const TextStyle(fontSize: 15, color: DigiTheme.inkPrimary),
            decoration: InputDecoration(
              isDense: true,
              hintText: hintText,
              hintStyle: const TextStyle(color: DigiTheme.inkSecondary),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              suffixIcon: onToggleObscure == null
                  ? null
                  : IconButton(
                      tooltip: obscureText
                          ? 'Tampilkan kata sandi'
                          : 'Sembunyikan kata sandi',
                      icon: Icon(
                        obscureText
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                        color: DigiTheme.inkSecondary,
                      ),
                      onPressed: onToggleObscure,
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class AuthSubmitButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return MotionSpringTap(
      onTap: onPressed,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: DigiTheme.inkPrimary,
          disabledBackgroundColor: DigiTheme.inkPrimary.withValues(alpha: 0.6),
          disabledForegroundColor: Colors.white,
          minimumSize: const Size.fromHeight(50),
          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
              ),
        ),
        child: loading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(label),
      ),
    );
  }
}

class AuthTextLink extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const AuthTextLink({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: DigiTheme.accent,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        minimumSize: const Size(48, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
            ),
      ),
      child: Text(label),
    );
  }
}
