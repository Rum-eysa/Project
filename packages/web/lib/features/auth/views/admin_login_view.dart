import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../views/_auth_shared_widgets.dart';

class AdminLoginView extends GetView<AuthController> {
  const AdminLoginView({super.key});

  @override
  Widget build(BuildContext context) {
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    return AuthPageScaffold(
      title: 'Admin paneli',
      subtitle:
          'Yonetim alanina yalnizca admin yetkisine sahip hesaplar girebilir.',
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthField(
              controller: emailCtrl,
              label: 'ADMIN E-POSTA',
              hint: 'admin@email.com',
              icon: Icons.admin_panel_settings_outlined,
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                if (v == null || v.isEmpty) return 'E-posta gerekli';
                if (!v.contains('@')) return 'Gecerli e-posta girin';
                return null;
              },
            ),
            const SizedBox(height: 20),
            AuthField(
              controller: passCtrl,
              label: 'SIFRE',
              hint: '********',
              icon: Icons.lock_outline_rounded,
              isPassword: true,
              textInputAction: TextInputAction.done,
              validator: (v) {
                if (v == null || v.isEmpty) return 'Sifre gerekli';
                return null;
              },
            ),
            const SizedBox(height: 24),
            Obx(
              () => PrimaryButton(
                label: 'Admin Paneline Gir',
                isLoading: controller.isLoading.value,
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    controller.login(
                      email: emailCtrl.text.trim(),
                      password: passCtrl.text,
                      requireAdmin: true,
                      successRoute: '/admin',
                    );
                  }
                },
              ),
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () => Get.offAllNamed('/home'),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Siteye don'),
            ),
          ],
        ),
      ),
    );
  }
}
