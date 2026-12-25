import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/motion/digi_motion.dart';
import 'package:digistore/features/auth/data/otp_service.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _otpSent = false;
  String? _otpToken;
  bool _isLoading = false;
  bool _isResending = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  Timer? _timer;
  int _resendSeconds = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _resendSeconds = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _sendOtp({bool isResend = false}) async {
    if (!isResend && !_emailFormKey.currentState!.validate()) return;
    if (isResend && (_resendSeconds > 0 || _isResending)) return;

    setState(() {
      if (isResend) {
        _isResending = true;
      } else {
        _isLoading = true;
      }
    });

    try {
      final result = await ref
          .read(otpServiceProvider)
          .sendResetOtp(email: _emailCtrl.text);

      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _otpToken = result.otpToken;
        if (isResend) _otpCtrl.clear();
      });
      _startCooldown();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Jika email terdaftar, kode OTP 6 digit telah dikirim ke ${_emailCtrl.text.trim()}.',
          ),
          backgroundColor: const Color(0xFF067647),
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
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isResending = false;
        });
      }
    }
  }

  Future<void> _resetPassword() async {
    if (!_resetFormKey.currentState!.validate()) return;
    if (_otpToken == null || _otpToken!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Token OTP tidak tersedia. Silakan kirim ulang kode.'),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await ref.read(otpServiceProvider).resetPasswordWithOtp(
            email: _emailCtrl.text,
            otp: _otpCtrl.text,
            otpToken: _otpToken!,
            newPassword: _passwordCtrl.text,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kata sandi berhasil diperbarui. Silakan masuk dengan kata sandi baru.',
          ),
          backgroundColor: Color(0xFF067647),
        ),
      );
      Navigator.pop(context);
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
    return Scaffold(
      appBar: AppBar(title: const Text('Lupa Password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _otpSent ? _buildOtpAndPasswordStep() : _buildEmailStep(),
        ),
      ),
    );
  }

  Widget _buildEmailStep() {
    return Form(
      key: _emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Atur Ulang Kata Sandi',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Masukkan alamat email yang terdaftar. Kami akan mengirimkan 6 digit kode OTP untuk memverifikasi dan membuat kata sandi baru.',
            style: TextStyle(
              color: DigiTheme.inkSecondary,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email Terdaftar',
              hintText: 'nama@email.com',
            ),
            validator: (val) {
              if (val == null || !val.contains('@')) {
                return 'Masukkan alamat email yang valid';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),
          MotionSpringTap(
            onTap: _isLoading ? null : () => _sendOtp(),
            child: ElevatedButton(
              onPressed: _isLoading ? null : () => _sendOtp(),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Kirim Kode OTP'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpAndPasswordStep() {
    return Form(
      key: _resetFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: DigiTheme.accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.lock_reset_rounded,
              size: 32,
              color: DigiTheme.accent,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Verifikasi OTP & Password Baru',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Jika email terdaftar, kode OTP 6 digit telah dikirim ke\n${_emailCtrl.text.trim()} (berlaku 10 menit).',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: DigiTheme.inkSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: 10,
            ),
            decoration: const InputDecoration(
              labelText: 'Kode OTP 6 Digit',
              hintText: '000000',
              counterText: '',
            ),
            validator: (val) {
              if (val == null || val.trim().length != 6) {
                return 'Masukkan 6 digit kode OTP';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Kata Sandi Baru',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            validator: (val) {
              if (val == null || val.length < 6) {
                return 'Kata sandi minimal 6 karakter';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _confirmPasswordCtrl,
            obscureText: _obscureConfirm,
            decoration: InputDecoration(
              labelText: 'Konfirmasi Kata Sandi Baru',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
              ),
            ),
            validator: (val) {
              if (val != _passwordCtrl.text) {
                return 'Konfirmasi kata sandi tidak cocok';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),
          MotionSpringTap(
            onTap: _isLoading ? null : _resetPassword,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _resetPassword,
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Reset Kata Sandi'),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _resendSeconds > 0
                  ? Text(
                      'Kirim ulang dalam $_resendSeconds detik',
                      style: const TextStyle(
                        color: DigiTheme.inkSecondary,
                        fontSize: 13,
                      ),
                    )
                  : TextButton(
                      onPressed:
                          _isResending ? null : () => _sendOtp(isResend: true),
                      child: const Text('Kirim Ulang OTP'),
                    ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () {
                  _timer?.cancel();
                  setState(() {
                    _otpSent = false;
                    _otpToken = null;
                    _otpCtrl.clear();
                    _passwordCtrl.clear();
                    _confirmPasswordCtrl.clear();
                  });
                },
                child: const Text('Ubah Email'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
