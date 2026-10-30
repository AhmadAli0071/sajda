import 'package:flutter/material.dart';

import '../services/version_check_service.dart';
import '../theme/app_theme.dart';

/// Full-screen, non-dismissible update gate.
///
/// This screen is returned by `_Root` instead of the main shell whenever
/// [VersionCheckService.canEnterApp] is false, so ordinary navigation cannot
/// bypass it.
class UpdateGateScreen extends StatefulWidget {
  const UpdateGateScreen({super.key, required this.service});

  final VersionCheckService service;

  @override
  State<UpdateGateScreen> createState() => _UpdateGateScreenState();
}

class _UpdateGateScreenState extends State<UpdateGateScreen> {
  bool _busy = false;
  String? _storeError;

  Future<void> _openStore() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _storeError = null;
    });
    final opened = await widget.service.openStore();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!opened) {
        _storeError =
            'Could not open Google Play. Please open the Play Store and update Sajda.';
      }
    });
  }

  Future<void> _retry() async {
    if (_busy) return;
    setState(() => _busy = true);
    await widget.service.retry();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.lightBackground,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF4FFF9), AppColors.lightBackground],
            ),
          ),
          child: SafeArea(
            child: AnimatedBuilder(
              animation: widget.service,
              builder: (context, _) {
                final service = widget.service;
                final required = service.isGateRequired;
                final retry = service.needsRetry;
                final busy = _busy || service.isChecking;
                return LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight - 44,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440),
                            child: _GateCard(
                              required: required,
                              retry: retry,
                              busy: busy,
                              service: service,
                              storeError: _storeError,
                              onUpdate: _openStore,
                              onRetry: _retry,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _GateCard extends StatelessWidget {
  const _GateCard({
    required this.required,
    required this.retry,
    required this.busy,
    required this.service,
    required this.storeError,
    required this.onUpdate,
    required this.onRetry,
  });

  final bool required;
  final bool retry;
  final bool busy;
  final VersionCheckService service;
  final String? storeError;
  final Future<void> Function() onUpdate;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUrdu = Localizations.maybeLocaleOf(context)?.languageCode == 'ur';
    final title = required
        ? (isUrdu ? 'ایپ ڈیٹ کریں' : 'Update Required')
        : retry
        ? (isUrdu
              ? 'ایپ ورژن کی تصدیق نہیں ہو سکی'
              : "Can't verify app version")
        : (isUrdu ? 'اپ ڈیٹ چیک ہو رہا ہے' : 'Checking for updates');
    final body = required
        ? (isUrdu
              ? 'ایپ کا یہ ورژن اب سپورٹ نہیں کیا جاتا۔ جاری رکھنے کے لیے Google Play سے اپ ڈیٹ کریں۔'
              : 'This version of Sajda is no longer supported. Update from Google Play to continue.')
        : retry
        ? (isUrdu
              ? 'ہم تازہ ترین ورژن کی تصدیق نہیں کر سکے۔ اپنا انٹرنیٹ کنیکشن چیک کریں اور دوبارہ کوشش کریں۔'
              : "We couldn't verify the latest app version. Check your connection and try again.")
        : (isUrdu
              ? 'براہ کرم انتظار کریں، ہم آپ کے ورژن کی جانچ کر رہے ہیں۔'
              : 'Please wait while we check your app version.');
    final icon = required
        ? Icons.system_update_rounded
        : retry
        ? Icons.cloud_off_rounded
        : Icons.shield_outlined;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.lightBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x160D5C46),
            blurRadius: 32,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: AppColors.gradientTeal,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Icon(icon, color: Colors.white, size: 36),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.5,
              color: theme.textTheme.bodySmall?.color,
            ),
          ),
          if (required && service.currentVersion != null) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                isUrdu
                    ? 'آپ کا ورژن: ${service.currentVersion}\nضروری ورژن: ${service.requiredVersion}'
                    : 'Your version: ${service.currentVersion}\nRequired: ${service.requiredVersion}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
          if (required && service.updateMessage.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              service.updateMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: theme.textTheme.bodySmall?.color,
              ),
            ),
          ],
          if (required && service.storeReturnUnresolved) ...[
            const SizedBox(height: 12),
            Text(
              isUrdu
                  ? 'آپ ابھی بھی پرانے ورژن پر ہیں۔ Google Play میں اپ ڈیٹ مکمل کریں۔'
                  : 'You are still on the old version. Complete the update in Google Play.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
          ],
          if (storeError != null) ...[
            const SizedBox(height: 12),
            Text(
              storeError!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
          ],
          const SizedBox(height: 22),
          if (required) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: busy ? null : onUpdate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppColors.primary.withValues(
                    alpha: 0.55,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        isUrdu ? 'ابھی اپ ڈیٹ کریں' : 'Update Now',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ] else if (retry) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: busy ? null : onRetry,
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded),
                label: Text(
                  isUrdu ? 'دوبارہ کوشش کریں' : 'Retry',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppColors.primary.withValues(
                    alpha: 0.55,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
              ),
            ),
          ] else
            const SizedBox(
              width: 34,
              height: 34,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          if (required) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: busy ? null : onRetry,
              child: Text(
                isUrdu ? 'دوبارہ چیک کریں' : 'Check again',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
