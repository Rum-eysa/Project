import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '_auth_shared_widgets.dart';

/// US-001: Kayıt başarı ekranı — doğrulama maili gönderildi.
class RegisterSuccessView extends StatelessWidget {
  const RegisterSuccessView({super.key});

  @override
  Widget build(BuildContext context) {
    final authCtrl = Get.find<AuthController>();

    return AuthPageScaffold(
      title: 'Hesabın oluşturuldu!',
      subtitle: 'Platforma hoş geldin.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Başarı ikonu
          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: const Color(0xFF6C63FF).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.mark_email_read_outlined,
                size: 40,
                color: Color(0xFF6C63FF),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // US-001: Doğrulama maili mesajı
          const Text(
            'Doğrulama bağlantısı gönderildi',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFFF0EFF8),
            ),
          ),
          const SizedBox(height: 12),
          Obx(() {
            final email =
                authCtrl.currentUser.value?.email ?? 'e-posta adresinize';
            return Text(
              '$email adresine bir doğrulama bağlantısı gönderdik. '
              'Lütfen gelen kutunuzu kontrol edin ve hesabınızı doğrulayın.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF8B8A9B),
                height: 1.6,
              ),
            );
          }),

          // Dev modu: doğrulama tokenini göster
          Obx(() {
            final devToken = authCtrl.devVerificationToken.value;
            if (devToken == null) return const SizedBox.shrink();
            return Container(
              margin: const EdgeInsets.only(top: 20),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2E),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFF6C63FF).withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '🛠 DEV: Doğrulama Tokeni',
                    style: TextStyle(
                      color: Color(0xFF6C63FF),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    devToken,
                    style: const TextStyle(
                      color: Color(0xFF8B8A9B),
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 32),

          // Ana sayfaya git butonu
          PrimaryButton(
            label: 'Ana Sayfaya Git',
            onPressed: () => Get.offAllNamed('/home'),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => Get.offAllNamed('/login'),
            child: const Text(
              'Giriş Yap',
              style: TextStyle(color: Color(0xFF8B8A9B)),
            ),
          ),
        ],
      ),
    );
  }
}
