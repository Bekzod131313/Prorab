import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:solar_icons/solar_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

import '../l10n/strings.dart';
import '../services/app_update_service.dart';
import '../theme/app_theme.dart';
import 'moliya_logo.dart';

/// Lets the soft-update banner know when the main screen (with the bottom nav)
/// is on top. Registered in MaterialApp.navigatorObservers; RootShell subscribes.
final appRouteObserver = RouteObserver<ModalRoute<void>>();

/// True while RootShell is the top route. The banner shows only then, so it
/// never covers the PIN keypad, forms or pushed screens.
final mainShellOnTop = ValueNotifier<bool>(false);

/// Wraps the whole app (MaterialApp.builder). See APP_UPDATES.md.
/// - REQUIRED: replaces the app with a full-screen "Update required" page.
/// - OPTIONAL: small dismissible banner above the bottom nav.
/// Re-checks on every resume, so coming back from the store lets the user in.
class AppUpdateGate extends StatefulWidget {
  final Widget child;

  /// Result of the check done in main() before runApp, so a forced update
  /// shows immediately instead of flashing the app first.
  final AppUpdateStatus initialStatus;

  const AppUpdateGate(
      {super.key,
      required this.child,
      this.initialStatus = AppUpdateStatus.none});

  @override
  State<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate>
    with WidgetsBindingObserver {
  late AppUpdateStatus _status = widget.initialStatus;

  /// Version whose soft-update banner was closed this session.
  String? _dismissedVersion;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppUpdateService.instance.reportUsage();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final status = await AppUpdateService.instance.check();
    AppUpdateService.instance.reportUsage();
    if (mounted) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    if (_status.type == AppUpdateType.required) {
      // The app's own screens (which normally remove the native splash) aren't built.
      FlutterNativeSplash.remove();
      return _RequiredUpdatePage(status: _status);
    }
    final showBanner = _status.type == AppUpdateType.optional &&
        _dismissedVersion != _status.latestVersion;
    return Stack(
      children: [
        widget.child,
        if (showBanner)
          ValueListenableBuilder<bool>(
            valueListenable: mainShellOnTop,
            builder: (_, onTop, __) => onTop
                ? _OptionalUpdateBanner(
                    status: _status,
                    onClose: () => setState(
                        () => _dismissedVersion = _status.latestVersion),
                  )
                : const SizedBox.shrink(),
          ),
      ],
    );
  }
}

class _RequiredUpdatePage extends StatelessWidget {
  final AppUpdateStatus status;
  const _RequiredUpdatePage({required this.status});

  @override
  Widget build(BuildContext context) {
    // Sits above the app's Navigator, so there is no route to pop back to.
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const Spacer(),
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: const MoliyaLogo(size: 96),
              ),
              const SizedBox(height: 28),
              Text(
                tr('update_required'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text),
              ),
              const SizedBox(height: 10),
              Text(
                tr('update_required_msg'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 15, height: 1.4, color: AppColors.text2),
              ),
              if (status.latestVersion.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  tr('update_version').replaceAll('{v}', status.latestVersion),
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted),
                ),
              ],
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: () =>
                      AppUpdateService.instance.openStore(status.storeUrl),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(tr('update_btn'),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionalUpdateBanner extends StatelessWidget {
  final AppUpdateStatus status;
  final VoidCallback onClose;
  const _OptionalUpdateBanner({required this.status, required this.onClose});

  /// Height of the bottom navigation bar in RootShell.
  static const _bottomNavHeight = 72.0;

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    return Positioned(
      left: 12,
      right: 12,
      bottom: bottomSafe + _bottomNavHeight + 10,
      child: Material(
        color: Colors.white,
        elevation: 8,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: const MoliyaLogo(size: 32),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${tr('update_available')} · ${status.latestVersion}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text),
                ),
              ),
              TextButton(
                onPressed: () =>
                    AppUpdateService.instance.openStore(status.storeUrl),
                child: Text(
                  tr('update_btn'),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: AppColors.accent),
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: const Icon(PhosphorIconsRegular.x,
                    size: 20, color: AppColors.muted),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
