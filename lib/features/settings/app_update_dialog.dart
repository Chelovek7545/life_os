import 'package:life_os/core/theme/app_palette.dart';
import 'package:life_os/core/theme/theme_extensions.dart';
import 'package:flutter/material.dart';
import 'package:life_os/core/ui/glass_panel.dart';
import 'package:life_os/core/updates/pulse_release.dart';
import 'package:life_os/core/updates/app_update_service.dart';
import 'package:life_os/l10n/l10n.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> showAppUpdateDialog(
  BuildContext context,
  AppUpdateService service,
) async {
  final download = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black54,
    builder: (_) => _UpdateDialog(service),
  );
  if (download != true || !context.mounted) return;
  try {
    await service.download();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.updatesDownloadError)),
      );
    }
  }
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog(this.service);
  final AppUpdateService service;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  late Future<UpdateResult> _check = widget.service.check();
  bool _linkFailed = false;

  Future<void> _openRelease(Uri release) async {
    try {
      if (await launchUrl(release, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // Keep the address available to copy when there is no default browser.
    }
    if (mounted) setState(() => _linkFailed = true);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<UpdateResult>(
    future: _check,
    builder: (context, snapshot) {
      final l = context.l10n;
      final done = snapshot.connectionState == ConnectionState.done;
      final status = done
          ? snapshot.data?.status ?? UpdateStatus.unavailable
          : null;
      final release = widget.service.android && status == UpdateStatus.manual
          ? latestPulseRelease.resolve('tag/v${snapshot.data!.version}')
          : latestPulseRelease;
      final (icon, title, message) = switch (status) {
        null => (Icons.sync_rounded, l.updatesChecking, l.updatesCheckingHelp),
        UpdateStatus.current => (
          Icons.check_rounded,
          l.updatesCurrent,
          l.updatesCurrentHelp,
        ),
        UpdateStatus.available => (
          Icons.download_rounded,
          l.updatesAvailable,
          l.updatesAvailableHelp,
        ),
        UpdateStatus.manual => (
          Icons.new_releases_outlined,
          l.updatesAvailable,
          !widget.service.android
              ? l.updatesManualHelp
              : widget.service.permanentSigning
              ? l.updatesAndroidHelp
              : l.updatesAndroidTestHelp,
        ),
        UpdateStatus.noApk => (
          Icons.hourglass_empty_rounded,
          l.updatesAndroidPending,
          l.updatesAndroidPendingHelp,
        ),
        UpdateStatus.offline => (
          Icons.wifi_off_rounded,
          l.updatesConnection,
          l.updatesOfflineHelp,
        ),
        UpdateStatus.invalid => (
          Icons.shield_outlined,
          l.updatesUnavailable,
          l.updatesInvalidHelp,
        ),
        UpdateStatus.unavailable => (
          Icons.cloud_off_outlined,
          l.updatesUnavailable,
          l.updatesUnavailableHelp,
        ),
      };
      final retry =
          status == UpdateStatus.offline ||
          status == UpdateStatus.unavailable ||
          status == UpdateStatus.invalid;
      void close() => Navigator.pop(context, false);
      return Dialog(
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(24)),
        ),
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: GlassPanel(
          constraints: const BoxConstraints(maxWidth: 432),
          color: context.colors.surfaceContainer.withValues(alpha: .94),
          borderColor: context.colors.inputBorderGlass,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.updatesWindow,
                        style: context.typography.bodySm.copyWith(
                          color: context.colors.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: close,
                      tooltip: l.close,
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                _PulseIndicator(icon: icon, checking: !done, warning: retry),
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: context.typography.headlineMd.copyWith(fontSize: 22),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text(
                      'v${widget.service.version}',
                      style: context.typography.codeLabel.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    if (done && snapshot.data?.version != null) ...[
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: Colors.white54,
                      ),
                      Text(
                        'v${snapshot.data!.version}',
                        style: context.typography.codeLabel.copyWith(
                          color: context.colors.primary,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: context.typography.bodySm.copyWith(
                    color: Colors.white70,
                  ),
                ),
                if (_linkFailed) ...[
                  const SizedBox(height: 8),
                  SelectableText(
                    release.toString(),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 22),
                Divider(color: context.colors.borderGlass, height: 1),
                const SizedBox(height: 16),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  overflowAlignment: OverflowBarAlignment.end,
                  spacing: 8,
                  overflowSpacing: 8,
                  children: [
                    if (!done)
                      TextButton(onPressed: close, child: Text(l.cancel)),
                    if (status == UpdateStatus.available ||
                        status == UpdateStatus.manual)
                      TextButton(onPressed: close, child: Text(l.updatesLater)),
                    if (status == UpdateStatus.current ||
                        status == UpdateStatus.noApk)
                      FilledButton(
                        onPressed: close,
                        child: Text(l.updatesDone),
                      ),
                    if (status == UpdateStatus.available)
                      FilledButton.icon(
                        onPressed: () => Navigator.pop(context, true),
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: Text(l.updatesDownload),
                      ),
                    if (status == UpdateStatus.manual ||
                        status == UpdateStatus.invalid)
                      OutlinedButton.icon(
                        onPressed: () => _openRelease(release),
                        icon: const Icon(Icons.open_in_new, size: 16),
                        label: Text(l.updatesOpen),
                      ),
                    if (retry)
                      FilledButton.icon(
                        onPressed: () => setState(() {
                          _linkFailed = false;
                          _check = widget.service.check();
                        }),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(l.retry),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _PulseIndicator extends StatelessWidget {
  const _PulseIndicator({
    required this.icon,
    required this.checking,
    required this.warning,
  });
  final IconData icon;
  final bool checking;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final accent = warning ? context.colors.primary : context.colors.secondary;
    return SizedBox(
      height: 96,
      child: CustomPaint(
        painter: _PulseTrace(context.colors),
        child: Center(
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            child: Container(
              key: ValueKey(icon),
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    context.colors.primaryContainer.withValues(alpha: .22),
                    context.colors.secondaryContainer.withValues(alpha: .26),
                  ],
                ),
                border: Border.all(color: accent.withValues(alpha: .32)),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: .09),
                    blurRadius: 28,
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (checking)
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: context.colors.primary,
                      ),
                    ),
                  Icon(
                    icon,
                    size: 34,
                    color: warning
                        ? context.colors.primary
                        : context.colors.onSurface,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PulseTrace extends CustomPainter {
  final AppPalette colors;

  const _PulseTrace(this.colors);
  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width / 2 - 43;
    if (width < 44) return;
    final y = size.height / 2;
    final path = Path();
    for (final side in [-1, 1]) {
      double x(double t) => size.width / 2 + side * (43 + width * t);
      path.moveTo(x(0), y);
      path.lineTo(x(.17), y);
      path.lineTo(x(.23), y - 7);
      path.lineTo(x(.31), y + 15);
      path.lineTo(x(.39), y - 23);
      path.lineTo(x(.46), y + 5);
      path.lineTo(x(.53), y);
      path.lineTo(x(1), y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.6
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            colors.primaryContainer,
            colors.secondary,
            Colors.transparent,
          ],
          stops: [0, .33, .67, 1],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_PulseTrace oldDelegate) =>
      oldDelegate.colors != colors || false;
}
