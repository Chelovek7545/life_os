import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'pulse_release.dart';

/// Flutter presents the manual check. The platform updater verifies downloads.
class AppUpdateService extends ChangeNotifier {
  AppUpdateService({MethodChannel? channel, PulseReleaseCheck? releases})
    : _channel =
          channel ??
          MethodChannel(
            'pulse/${defaultTargetPlatform.name.toLowerCase()}_updates',
          ),
      android = _android,
      _releases = releases ?? PulseReleaseCheck(macOS: _mac, android: _android);

  static bool get _android => defaultTargetPlatform == TargetPlatform.android;
  final bool android;
  bool permanentSigning = false;
  static bool get _mac => defaultTargetPlatform == TargetPlatform.macOS;
  String get _automaticKey =>
      _mac ? 'macos_updates_automatic' : 'windows_updates_automatic';

  final PulseReleaseCheck _releases;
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
      !kIsWeb &&
      (_android || _mac || defaultTargetPlatform == TargetPlatform.windows);

  bool get canInstall => guards.toList().every((guard) => guard());

  Future<void> initialize(String? language) async {
    if (!supported) return;
    try {
      if (android) {
        final info = await _channel.invokeMapMethod<String, Object?>('version');
        version = info?['version'] as String?;
        permanentSigning = info?['permanent'] == true;
      } else {
        _channel.setMethodCallHandler(_handleCall);
        _preferences = await SharedPreferences.getInstance();
        automatic = _preferences!.getBool(_automaticKey) ?? true;
        version = await _channel.invokeMethod<String>('initialize', {
          'automatic': automatic,
          'language': ?language,
        });
      }
      if (version == null) {
        throw StateError('Missing application version');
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
        throw MissingPluginException('Unknown update callback');
    }
  }

  Future<UpdateResult> check() =>
      _checking ??= _releases(version!).whenComplete(() => _checking = null);

  Future<void> download() {
    if (android) throw UnsupportedError('Android updates are manual');
    return _channel.invokeMethod<void>('download');
  }

  void lockInteraction() {
    locked = true;
    _notify();
  }

  void unlockInteraction() {
    locked = false;
    _notify();
  }

  Future<void> setAutomatic(bool value) async {
    if (android) throw UnsupportedError('Android updates are manual');
    await _channel.invokeMethod<void>('setAutomatic', value);
    await _preferences!.setBool(_automaticKey, value);
    automatic = value;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (!android) _channel.setMethodCallHandler(null);
    super.dispose();
  }
}
