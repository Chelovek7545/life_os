import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

const _releases = 'https://github.com/Chelovek7545/life_os/releases';
final latestPulseRelease = Uri.parse('$_releases/latest');
const _sparkle = 'http://www.andymatuschak.org/xml-namespaces/sparkle';

enum UpdateStatus {
  current,
  available,
  manual,
  noApk,
  offline,
  unavailable,
  invalid,
}

typedef UpdateResult = ({UpdateStatus status, String? version});

/// Only inspects release metadata. Sparkle or WinSparkle checks the feed
/// and verifies the installer against the public key embedded in Pulse.
class PulseReleaseCheck {
  PulseReleaseCheck({
    http.Client Function()? client,
    this.macOS = false,
    this.android = false,
  }) : assert(!macOS || !android),
       _client = client ?? http.Client.new;
  final http.Client Function() _client;
  final bool macOS;
  final bool android;

  Future<UpdateResult> call(String installed) async {
    final client = _client();
    try {
      return await _check(
        client,
        installed,
      ).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      return (status: UpdateStatus.offline, version: null);
    } on http.ClientException {
      return (status: UpdateStatus.offline, version: null);
    } on FormatException {
      return (status: UpdateStatus.invalid, version: null);
    } on XmlException {
      return (status: UpdateStatus.invalid, version: null);
    } finally {
      client.close();
    }
  }

  Future<UpdateResult> _stableTag(http.Client client, String installed) async {
    // GitHub redirects /latest to a stable tag without using the REST API.
    final request = http.Request('GET', latestPulseRelease)
      ..followRedirects = false;
    final redirect = await client.send(request);
    await redirect.stream.drain<void>();
    final location = redirect.headers['location'];
    if (![301, 302, 303, 307, 308].contains(redirect.statusCode) ||
        location == null) {
      return (status: UpdateStatus.unavailable, version: null);
    }
    final tag = latestPulseRelease.resolve(location);
    final version = tag.pathSegments.lastOrNull?.replaceFirst(RegExp('^v'), '');
    if (version == null || tag.toString() != '$_releases/tag/v$version') {
      return (status: UpdateStatus.unavailable, version: null);
    }
    final result = _compare(installed, version);
    if (!android || result.status != UpdateStatus.manual) return result;

    // Test APKs use a different key. Check only for the permanent release
    // asset, without downloading it or following a redirect to the binary.
    final apk = Uri.parse(
      '$_releases/download/v$version/Pulse-$version-android.apk',
    );
    final asset = await client.send(
      http.Request('HEAD', apk)..followRedirects = false,
    );
    await asset.stream.drain<void>();
    if (asset.statusCode == 404) {
      return (status: UpdateStatus.noApk, version: version);
    }
    if (asset.statusCode == 200 ||
        ([301, 302, 303, 307, 308].contains(asset.statusCode) &&
            asset.headers['location'] != null)) {
      return result;
    }
    return (status: UpdateStatus.unavailable, version: null);
  }

  Future<UpdateResult> _check(http.Client client, String installed) async {
    if (android) return _stableTag(client, installed);
    final response = await client.get(
      Uri.parse(
        '$latestPulseRelease/download/${macOS ? 'macos' : 'windows'}-appcast.xml',
      ),
    );
    if (response.statusCode == 404) {
      return _stableTag(client, installed);
    }
    if (response.statusCode != 200) {
      return (status: UpdateStatus.unavailable, version: null);
    }
    final item = XmlDocument.parse(
      utf8.decode(response.bodyBytes),
    ).rootElement.getElement('channel')?.getElement('item');
    final version = item
        ?.getElement('version', namespaceUri: _sparkle)
        ?.innerText
        .trim();
    final file = item?.getElement('enclosure');
    final signature = file?.getAttribute('edSignature', namespaceUri: _sparkle);
    if (version == null ||
        file == null ||
        signature == null ||
        base64Decode(signature).length != 64 ||
        file.getAttribute('os', namespaceUri: _sparkle) !=
            (macOS ? 'macos' : 'windows-x64')) {
      throw const FormatException('Invalid appcast');
    }
    if (macOS) {
      final name = item
          ?.getElement('shortVersionString', namespaceUri: _sparkle)
          ?.innerText
          .trim();
      if (name == null ||
          !RegExp(r'^\d+\.\d+\.\d+$').hasMatch(name) ||
          !RegExp(r'^\d+$').hasMatch(version) ||
          file.getAttribute('url') !=
              '$_releases/download/v$name/Pulse-$name-macos-adhoc.zip') {
        throw const FormatException('Unexpected macOS update');
      }
      // Sparkle compares CFBundleVersion (the monotonic build number).
      final build = int.parse(installed.split('+').last);
      if (int.parse(version) <= build) {
        return (status: UpdateStatus.current, version: null);
      }
      return (status: UpdateStatus.available, version: '$name+$version');
    }
    final release = version.split('.').take(3).join('.');
    if (file.getAttribute('url') !=
        '$_releases/download/v$release/Pulse-$release-windows-x64-Setup.exe') {
      throw const FormatException('Unexpected Windows installer URL');
    }
    return _compare(installed, version, hasInstaller: true);
  }

  UpdateResult _compare(
    String installed,
    String remote, {
    bool hasInstaller = false,
  }) {
    final local = installed.replaceFirst('+', '.');
    final three = RegExp(r'^\d+\.\d+\.\d+$');
    final four = RegExp(r'^\d+\.\d+\.\d+\.\d+$');
    if (!four.hasMatch(local) ||
        !(hasInstaller ? four : three).hasMatch(remote)) {
      throw const FormatException('Invalid release version');
    }
    final parts = remote.split('.').map(int.parse).toList();
    final current = local.split('.').map(int.parse).toList();
    for (var i = 0; i < parts.length; i++) {
      if (parts[i] < current[i]) break;
      if (parts[i] > current[i]) {
        return (
          status: hasInstaller ? UpdateStatus.available : UpdateStatus.manual,
          version: hasInstaller
              ? '${parts.take(3).join('.')}+${parts.last}'
              : remote,
        );
      }
    }
    return (status: UpdateStatus.current, version: null);
  }
}
