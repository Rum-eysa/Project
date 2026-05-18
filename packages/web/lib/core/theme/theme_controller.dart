// ============================================================================
// THEME CONTROLLER
// ============================================================================
// Dosya: core/theme/theme_controller.dart
// ============================================================================

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'app_theme.dart';

class ThemeController extends GetxController {
  static ThemeController get to => Get.find();

  final _box = GetStorage();
  static const _key = 'isDark';

  final _isDark = true.obs;

  RxBool get isDarkRx => _isDark;
  bool get isDark => _isDark.value;
  ThemeData get current => isDark ? AppTheme.dark() : AppTheme.light();
  ThemeMode get mode => isDark ? ThemeMode.dark : ThemeMode.light;

  @override
  void onInit() {
    super.onInit();
    _isDark.value = _box.read<bool>(_key) ?? true;

    // ✅ ever() eklendi — _isDark her değiştiğinde tema otomatik güncellenir.
    // Bu olmadan toggleTheme() çağrılsa bile GetMaterialApp habersiz kalıyordu.
    ever(_isDark, (_) {
      _box.write(_key, _isDark.value);
      Get.changeTheme(current);
      Get.changeThemeMode(mode);
    });

    // İlk açılışta temayı uygula
    _applyTheme();
  }

  void toggleTheme() => _isDark.value = !_isDark.value;
  // ever() zaten _applyTheme işini yapıyor, ayrıca çağırmaya gerek yok

  void setDark(bool value) => _isDark.value = value;

  void _applyTheme() {
    Get.changeTheme(current);
    Get.changeThemeMode(mode);
  }
}
