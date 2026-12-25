import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

const _releases = 'https://github.com/Chelovek7545/life_os/releases';
final latestPulseRelease = Uri.parse('$_releases/latest');
const _sparkle = 'http://www.andymatuschak.org/xml-namespaces/sparkle';

enum UpdateStatus { current, available, manual, offline, unavailable, invalid }

typedef UpdateResult = ({UpdateStatus status, String? version});

/// Only inspects release metadata. WinSparkle independently checks the feed
/// and verifies the installer against the public key embedded in Pulse.
class WindowsReleaseCheck {
  WindowsReleaseCheck({http.Client Function()? client})
    : _client = client ?? http.Client.new;
  final http.Client Function() _client;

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

  Future<UpdateResult> _check(http.Client client, String installed) async {
    final response = await client.get(
      Uri.parse('$latestPulseRelease/download/windows-appcast.xml'),
    );
    if (response.statusCode == 404) {
      // Earlier releases contained a ZIP only. GitHub redirects /latest to
      // a stable tag even when the public REST API rate limit is exhausted.
      final request = http.Request('GET', latestPulseRelease)
        ..followRedirects = false;
      final redirect = await client.send(request);
      final location = redirect.headers['location'];
      if (![301, 302, 303, 307, 308].contains(redirect.statusCode) ||
          location == null) {
        return (status: UpdateStatus.unavailable, version: null);
      }
      final tag = latestPulseRelease.resolve(location);
      final version = tag.pathSegments.lastOrNull?.replaceFirst(
        RegExp('^v'),
        '',
      );
      if (version == null || tag.toString() != '$_releases/tag/v$version') {
        return (status: UpdateStatus.unavailable, version: null);
      }
      return _compare(installed, version);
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
        file.getAttribute('os', namespaceUri: _sparkle) != 'windows-x64') {
      throw const FormatException('Invalid Windows appcast');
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
