import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'windows_release.dart';

/// Flutter presents the manual check. WinSparkle owns downloads and verification.
class WindowsUpdateService extends ChangeNotifier {
  WindowsUpdateService({MethodChannel? channel, WindowsReleaseCheck? releases})
    : _channel = channel ?? const MethodChannel('pulse/windows_updates'),
      _releases = releases ?? WindowsReleaseCheck();

  final WindowsReleaseCheck _releases;
  Future<UpdateResult>? _checking;

  final MethodChannel _channel;
  final guards = <bool Function()>{};
  Future<bool> Function()? prepareForUpdate;
  Future<void> Function()? shutdownForUpdate;
  bool automatic = true;
  bool ready = false;
  bool busy = false;
  bool locked = false;
  bool _shuttingDown = false;
  bool _disposed = false;
  String? version;
  Object? error;
  SharedPreferences? _preferences;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  bool get canInstall => guards.toList().every((guard) => guard());

  Future<void> initialize(String? language) async {
    if (!supported) return;
    _channel.setMethodCallHandler(_handleCall);
    try {
      _preferences = await SharedPreferences.getInstance();
      automatic = _preferences!.getBool('windows_updates_automatic') ?? true;
      version = await _channel.invokeMethod<String>('initialize', {
        'automatic': automatic,
        'language': ?language,
      });
      if (version == null) {
        throw StateError('Missing Windows application version');
      }
      ready = true;
    } catch (failure) {
      error = failure;
    }
    _notify();
  }

  Future<Object?> _handleCall(MethodCall call) async {
    switch (call.method) {
      case 'prepareForUpdate':
        if (busy) return false;
        busy = true;
        _notify();
        var accepted = false;
        try {
          accepted = await prepareForUpdate?.call() ?? false;
          return accepted;
        } finally {
          if (!accepted) {
            busy = false;
            locked = false;
            _notify();
          }
        }
      case 'shutdownForUpdate':
        _shuttingDown = true;
        try {
          await shutdownForUpdate?.call();
          return null;
        } catch (_) {
          _shuttingDown = false;
          busy = false;
          locked = false;
          _notify();
          rethrow;
        }
      case 'updateError':
        if (!_shuttingDown) {
          busy = false;
          locked = false;
          _notify();
        }
        return null;
      default:
        throw MissingPluginException('Unknown Windows update callback');
    }
  }

  Future<UpdateResult> check() =>
      _checking ??= _releases(version!).whenComplete(() => _checking = null);

  Future<void> download() => _channel.invokeMethod<void>('download');

  void lockInteraction() {
    locked = true;
    _notify();
  }

  void unlockInteraction() {
    locked = false;
    _notify();
  }

  Future<void> setAutomatic(bool value) async {
    await _channel.invokeMethod<void>('setAutomatic', value);
    await _preferences!.setBool('windows_updates_automatic', value);
    automatic = value;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _channel.setMethodCallHandler(null);
    super.dispose();
  }
}
