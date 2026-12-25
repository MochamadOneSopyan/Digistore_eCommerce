import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:digistore/core/constants/app_theme.dart';
import 'package:digistore/core/motion/digi_motion.dart';
import 'package:digistore/features/auth/data/auth_repository.dart';
import 'package:digistore/features/auth/data/otp_service.dart';

class OtpVerificationScreen extends ConsumerStatefulWidget {
  final String name;
  final String email;
  final String phone;
  final String password;
  final String initialOtpToken;

  const OtpVerificationScreen({
    super.key,
    required this.name,
    required this.email,
    required this.phone,
    required this.password,
    required this.initialOtpToken,
  });

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final _otpCtrl = TextEditingController();
  late String _otpToken;
  Timer? _timer;
  int _resendSeconds = 60;
  bool _isVerifying = false;
  bool _isResending = false;

  @override
  void initState() {
    super.initState();
    _otpToken = widget.initialOtpToken;
    _startCountdown();
  }

  void _startCountdown() {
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

  @override
  void dispose() {
    _timer?.cancel();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _resendOtp() async {
    if (_resendSeconds > 0 || _isResending) return;
    setState(() => _isResending = true);

    try {
      final result = await ref.read(otpServiceProvider).sendOtp(
            email: widget.email,
            name: widget.name,
          );
      if (!mounted) return;
      _otpToken = result.otpToken;
      _otpCtrl.clear();
      _startCountdown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Kode OTP baru telah dikirim ke ${widget.email}.'),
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
      if (mounted) setState(() => _isResending = false);
    }
  }

  Future<void> _verifyAndRegister() async {
    final otp = _otpCtrl.text.trim();
    if (otp.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masukkan 6 digit kode OTP dari email Anda.'),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
      return;
    }

    setState(() => _isVerifying = true);

    try {
      await ref.read(otpServiceProvider).verifyOtp(
            email: widget.email,
            otp: otp,
            otpToken: _otpToken,
          );

      await ref.read(authRepositoryProvider).register(
            name: widget.name,
            email: widget.email,
            phone: widget.phone,
            password: widget.password,
            emailOtpVerified: true,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email terverifikasi! Akun berhasil dibuat.'),
          backgroundColor: Color(0xFF067647),
        ),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: DigiTheme.discountRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verifikasi Email')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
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
                  Icons.mark_email_read_outlined,
                  size: 32,
                  color: DigiTheme.accent,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Masukkan Kode OTP',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Kami telah mengirim 6 digit kode verifikasi ke\n${widget.email}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: DigiTheme.inkSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              TextField(
                controller: _otpCtrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 12,
                ),
                decoration: const InputDecoration(
                  hintText: '000000',
                  counterText: '',
                  labelText: 'Kode OTP 6 Digit',
                ),
                onSubmitted: (_) => _verifyAndRegister(),
              ),
              const SizedBox(height: 24),
              MotionSpringTap(
                onTap: _isVerifying ? null : _verifyAndRegister,
                child: ElevatedButton(
                  onPressed: _isVerifying ? null : _verifyAndRegister,
                  child: _isVerifying
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Verifikasi & Buat Akun'),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: _resendSeconds > 0
                    ? Text(
                        'Kirim ulang kode dalam $_resendSeconds detik',
                        style: const TextStyle(
                          color: DigiTheme.inkSecondary,
                          fontSize: 13,
                        ),
                      )
                    : TextButton(
                        onPressed: _isResending ? null : _resendOtp,
                        child: _isResending
                            ? const SizedBox(
                                height: 16,
                                width: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Kirim Ulang Kode OTP'),
                      ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Periksa juga folder Spam / Promosi jika email belum terlihat.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: DigiTheme.inkSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
