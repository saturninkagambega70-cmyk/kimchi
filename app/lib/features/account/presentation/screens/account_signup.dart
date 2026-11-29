import 'dart:async';

import 'package:flutter/material.dart';
import '../../../../core/theme/kimchi_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/phone.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../app/shell_cubit.dart';
import '../../../checkout/presentation/bloc/delivery_cubit.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/press_scale.dart';
import '../../../../app/navigation.dart';

/// Inscription compte inline (profil) — portage de `account-signup.tsx`.
class AccountSignup extends StatefulWidget {
  const AccountSignup({super.key});

  @override
  State<AccountSignup> createState() => _AccountSignupState();
}

enum _SignupStep { phone, otp, done }

class _AccountSignupState extends State<AccountSignup> {
  _SignupStep _step = _SignupStep.phone;
  final _phoneController = TextEditingController();
  late final List<TextEditingController> _digits;
  late final List<FocusNode> _focus;
  int _cooldown = 0;
  Timer? _cooldownTimer;
  bool _verifying = false;
  String? _phoneError;
  String? _codeError;

  @override
  void initState() {
    super.initState();
    _digits = List.generate(kOtpCodeLength, (_) => TextEditingController());
    _focus = List.generate(kOtpCodeLength, (_) => FocusNode());
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _phoneController.dispose();
    for (final c in _digits) {
      c.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  String? get _e164 => normalizePhone(_phoneController.text);

  void _sendCode() {
    final e164 = _e164;
    if (e164 == null) return;
    setState(() {
      _phoneError = null;
      _codeError = null;
      _cooldown = kOtpResendCooldownS;
      _step = _SignupStep.otp;
      for (final c in _digits) {
        c.clear();
      }
    });
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_cooldown <= 0) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown--);
    });
  }

  Future<void> _verify(String code) async {
    if (_step != _SignupStep.otp || _verifying) return;
    if (code.length < kOtpCodeLength) return;
    setState(() => _verifying = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    // OTP de prototype : aucun compte réel n'est créé ici. On retient seulement
    // le numéro comme contact de livraison (BR-09 : l'invité peut commander).
    context.read<DeliveryCubit>().setContactPhone(_e164 ?? '+22670000000');
    setState(() {
      _verifying = false;
      _step = _SignupStep.done;
    });
  }

  void _onDigit(int index, String value) {
    final clean = value.replaceAll(RegExp(r'\D'), '');
    if (clean.length > 1) {
      for (var i = 0; i < kOtpCodeLength; i++) {
        _digits[i].text = i < clean.length ? clean[i] : '';
      }
      final last = (clean.length - 1).clamp(0, kOtpCodeLength - 1);
      _focus[last].requestFocus();
      if (clean.length >= kOtpCodeLength) {
        _focus.last.unfocus();
        _verify(clean.substring(0, kOtpCodeLength));
      }
      setState(() {});
      return;
    }
    _digits[index].text = clean;
    if (clean.isNotEmpty && index < kOtpCodeLength - 1) {
      _focus[index + 1].requestFocus();
    }
    final joined = _digits.map((c) => c.text).join();
    if (joined.length == kOtpCodeLength) {
      _focus.last.unfocus();
      _verify(joined);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_step == _SignupStep.done) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: KimchiColors.success.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          border: Border.all(
            color: KimchiColors.success.withValues(alpha: 0.30),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: KimchiColors.success,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.check,
                size: 20,
                color: KimchiColors.ivory,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                t('client.checkout.accountCreated'),
                style: KimchiTheme.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x3l),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: KimchiColors.sand,
                  borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                ),
                child: const Icon(
                  LucideIcons.user,
                  size: 24,
                  color: KimchiColors.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('account.guest'),
                      style: KimchiTheme.h2.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t('client.onboarding.phone.body'),
                      style: const TextStyle(
                        fontSize: 14,
                        height: 20 / 14,
                        color: KimchiColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_step == _SignupStep.phone) _phoneForm() else _otpForm(),
        ],
      ),
    );
  }

  Widget _phoneForm() {
    final e164 = _e164;
    final liveError = _phoneController.text.isNotEmpty && e164 == null
        ? t('client.onboarding.phone.invalid')
        : _phoneError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t('client.checkout.phoneLabel'),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: KimchiColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: KimchiColors.sand,
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
                border: Border.all(color: KimchiColors.sandStrong),
              ),
              child: const Text(
                '+226',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: KimchiColors.ink,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                onChanged: (_) => setState(() => _phoneError = null),
                style: const TextStyle(fontSize: 16, color: KimchiColors.ink),
                decoration: InputDecoration(
                  hintText: t('client.checkout.phonePlaceholder'),
                  hintStyle: TextStyle(
                    fontSize: 16,
                    color: KimchiColors.inkSoft.withValues(alpha: 0.60),
                  ),
                  filled: true,
                  fillColor: KimchiColors.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(KimchiRadius.lg),
                    borderSide: const BorderSide(
                      color: KimchiColors.sandStrong,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(KimchiRadius.lg),
                    borderSide: const BorderSide(color: KimchiColors.primary),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (liveError != null) ...[
          const SizedBox(height: 8),
          Text(
            liveError,
            style: const TextStyle(fontSize: 12, color: KimchiColors.primary),
          ),
        ],
        const SizedBox(height: 12),
        PressScale(
          onTap: e164 == null ? () {} : _sendCode,
          child: Opacity(
            opacity: e164 == null ? 0.4 : 1,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: KimchiColors.primary,
                borderRadius: BorderRadius.circular(999),
                boxShadow: KimchiShadows.card,
              ),
              child: Text(
                t('client.onboarding.phone.cta'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: KimchiColors.ivory,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        PressScale(
          onTap: () => openTab(context, ShellCubit.tabHome),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              t('client.onboarding.skip'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: KimchiColors.inkSoft,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _otpForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t('client.onboarding.otp.title'),
          style: KimchiTheme.body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          t('client.onboarding.otp.body', {
            'phone': _e164 ?? _phoneController.text,
          }),
          style: const TextStyle(fontSize: 14, color: KimchiColors.inkSoft),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            for (var i = 0; i < kOtpCodeLength; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
                  child: TextField(
                    controller: _digits[i],
                    focusNode: _focus[i],
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: KimchiColors.ink,
                    ),
                    onChanged: (v) => _onDigit(i, v),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: KimchiColors.surface,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                        borderSide: BorderSide(
                          color: _digits[i].text.isEmpty
                              ? KimchiColors.sandStrong
                              : KimchiColors.primary,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                        borderSide: const BorderSide(
                          color: KimchiColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (_codeError != null) ...[
          const SizedBox(height: 8),
          Text(
            _codeError!,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: KimchiColors.primary,
            ),
          ),
        ],
        if (_verifying) ...[
          const SizedBox(height: 8),
          Text(
            '${t('client.checkout.payVerifying')}…',
            style: const TextStyle(fontSize: 14, color: KimchiColors.inkSoft),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            PressScale(
              onTap: () => setState(() {
                _step = _SignupStep.phone;
                _codeError = null;
                for (final c in _digits) {
                  c.clear();
                }
              }),
              child: Text(
                t('client.onboarding.otp.editPhone'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: KimchiColors.ink,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            PressScale(
              onTap: _cooldown > 0 ? () {} : _sendCode,
              child: Text(
                _cooldown > 0
                    ? t('client.onboarding.otp.resendCooldown', {
                        's': _cooldown,
                      })
                    : t('client.onboarding.otp.resend'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: _cooldown > 0
                      ? KimchiColors.inkSoft
                      : KimchiColors.primary,
                  decoration: _cooldown > 0
                      ? TextDecoration.none
                      : TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
