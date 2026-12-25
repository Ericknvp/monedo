import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MotionPreferences extends StatelessWidget {
  const MotionPreferences({super.key, required this.child});
  final Widget child;
  static const _key = 'reduce_motion';
  static final reduced = ValueNotifier(false);
  static Future<void> init() async {
    reduced.value =
        (await SharedPreferences.getInstance()).getBool(_key) ?? false;
  }

  static Future<void> setReduced(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(_key, value))
      throw StateError('No se pudo guardar la preferencia');
    reduced.value = value;
  }

  @override
  Widget build(BuildContext context) {
    final system = MediaQuery.of(context);
    return ValueListenableBuilder<bool>(
        valueListenable: reduced,
        child: child,
        builder: (_, local, content) => MediaQuery(
            data: system.copyWith(
                disableAnimations: local || system.disableAnimations),
            child: content!));
  }
}
