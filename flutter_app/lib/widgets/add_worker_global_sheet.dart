import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../theme/app_theme.dart';
import '../utils/phone_formatter.dart';

class AddWorkerGlobalSheet extends StatelessWidget {
  final TextEditingController phoneCtrl;
  final TextEditingController kasbCtrl;

  const AddWorkerGlobalSheet({
    super.key,
    required this.phoneCtrl,
    required this.kasbCtrl,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLocaleNotifier,
      builder: (context, locale, _) {
        return Padding(
          padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 24,
              bottom: 24 + MediaQuery.of(context).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Drag handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  tr('add_new_worker'),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w900, fontSize: 18),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [LocalPhoneFormatter()],
                  decoration: const InputDecoration(
                    hintText: '90 123 45 67',
                    prefixText: '+998 ',
                    prefixStyle: TextStyle(color: AppColors.text),
                    prefixIcon: Icon(SolarIconsOutline.phoneRounded, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: kasbCtrl,
                  decoration: InputDecoration(
                    hintText: tr('profession_hint'),
                    prefixIcon: const Icon(SolarIconsOutline.suitcase, size: 18),
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    if (phoneCtrl.text.trim().isEmpty) return;
                    Navigator.of(context).pop(true);
                  },
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(tr('add'), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
