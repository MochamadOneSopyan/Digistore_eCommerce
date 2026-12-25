import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/features/auth/data/otp_service.dart';
import 'package:digistore/features/auth/presentation/otp_verification_screen.dart';
import 'package:digistore/features/auth/presentation/widgets/auth_layout.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final otpResult = await ref.read(otpServiceProvider).sendOtp(
            email: _emailCtrl.text,
            name: _nameCtrl.text,
          );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OtpVerificationScreen(
            name: _nameCtrl.text.trim(),
            email: _emailCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            password: _passwordCtrl.text,
            initialOtpToken: otpResult.otpToken,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Buat akun',
      showBack: true,
      footerText: 'Sudah punya akun?',
      footerAction: 'Masuk',
      onFooterTap: _isLoading ? null : () => Navigator.maybePop(context),
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthField(
                label: 'Nama lengkap',
                controller: _nameCtrl,
                hintText: 'Contoh: Budi Santoso',
                enabled: !_isLoading,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                validator: (val) => (val == null || val.trim().isEmpty)
                    ? 'Nama wajib diisi'
                    : null,
              ),
              const SizedBox(height: 10),
              AuthField(
                label: 'Email',
                controller: _emailCtrl,
                enabled: !_isLoading,
                hintText: 'nama@email.com',
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: (val) => (val == null || !val.contains('@'))
                    ? 'Masukkan email yang valid'
                    : null,
              ),
              const SizedBox(height: 10),
              AuthField(
                label: 'Nomor WhatsApp / HP',
                controller: _phoneCtrl,
                enabled: !_isLoading,
                hintText: '0812xxxxxxxx',
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                validator: (val) => (val == null || val.trim().length < 9)
                    ? 'Nomor HP minimal 9 digit'
                    : null,
              ),
              const SizedBox(height: 10),
              AuthField(
                label: 'Kata sandi',
                controller: _passwordCtrl,
                enabled: !_isLoading,
                hintText: 'Minimal 6 karakter',
                obscureText: _obscurePassword,
                onToggleObscure: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                onSubmitted: _isLoading ? null : _submit,
                validator: (val) => (val == null || val.length < 6)
                    ? 'Kata sandi minimal 6 karakter'
                    : null,
              ),
              const SizedBox(height: 16),
              AuthSubmitButton(
                label: 'Daftar',
                loading: _isLoading,
                onPressed: _isLoading ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
