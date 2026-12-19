import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gutbook/data/services/update_transport.dart';

class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.major, this.minor, this.patch);

  final int major;
  final int minor;
  final int patch;

  static AppVersion? tryParse(String raw) {
    var cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    final plusIndex = cleaned.indexOf('+');
    if (plusIndex != -1) {
      cleaned = cleaned.substring(0, plusIndex);
    }
    final dashIndex = cleaned.indexOf('-');
    if (dashIndex != -1) {
      cleaned = cleaned.substring(0, dashIndex);
    }
    final parts = cleaned.split('.');
    if (parts.length < 2 || parts.length > 3) return null;

    final major = int.tryParse(parts[0]);
    final minor = int.tryParse(parts[1]);
    final patch = parts.length == 3 ? int.tryParse(parts[2]) : 0;
    if (major == null || minor == null || patch == null) return null;
    if (major < 0 || minor < 0 || patch < 0) return null;
    return AppVersion(major, minor, patch);
  }

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  bool operator >(AppVersion other) => compareTo(other) > 0;
  bool operator >=(AppVersion other) => compareTo(other) >= 0;
  bool operator <(AppVersion other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppVersion &&
          major == other.major &&
          minor == other.minor &&
          patch == other.patch;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

class ReleaseInfo {
  const ReleaseInfo({
    required this.tagName,
    required this.version,
    required this.title,
    required this.releaseNotes,
    required this.htmlUrl,
    this.apkDownloadUrl,
    this.apkFileName,
    this.apkSizeBytes,
    this.expectedSha256,
  });

  final String tagName;
  final AppVersion version;
  final String title;
  final String releaseNotes;
  final String htmlUrl;
  final String? apkDownloadUrl;
  final String? apkFileName;
  final int? apkSizeBytes;
  final String? expectedSha256;

  static final RegExp _sha256Pattern = RegExp(
    r'SHA-256:\s*`?([0-9a-fA-F]{64})`?',
  );

  static ReleaseInfo? fromGitHubJson(Map<String, dynamic> json) {
    final tagName = (json['tag_name'] as String?)?.trim() ?? '';
    final version = AppVersion.tryParse(tagName);
    if (version == null) return null;

    final htmlUrl = (json['html_url'] as String?)?.trim() ?? '';
    final title = ((json['name'] as String?)?.trim().isNotEmpty ?? false)
        ? (json['name'] as String).trim()
        : tagName;
    final body = (json['body'] as String?)?.trim() ?? '';

    String? apkUrl;
    String? apkName;
    int? apkSize;
    final rawAssets = json['assets'];
    if (rawAssets is List) {
      for (final item in rawAssets) {
        if (item is! Map) continue;
        final name = (item['name'] as String?)?.trim() ?? '';
        final url = (item['browser_download_url'] as String?)?.trim() ?? '';
        if (name.toLowerCase().endsWith('.apk') && url.isNotEmpty) {
          apkUrl = url;
          apkName = name;
          final rawSize = item['size'];
          if (rawSize is int) apkSize = rawSize;
          if (name.toLowerCase().startsWith('gutbook-')) {
            break;
          }
        }
      }
    }

    final shaMatch = _sha256Pattern.firstMatch(body);
    final expectedSha256 = shaMatch?.group(1)?.toLowerCase();

    return ReleaseInfo(
      tagName: tagName,
      version: version,
      title: title,
      releaseNotes: body,
      htmlUrl: htmlUrl,
      apkDownloadUrl: apkUrl,
      apkFileName: apkName,
      apkSizeBytes: apkSize,
      expectedSha256: expectedSha256,
    );
  }
}

enum UpdateStatus { upToDate, updateAvailable, error }

class UpdateCheckResult {
  const UpdateCheckResult._({
    required this.status,
    required this.currentVersion,
    this.release,
    this.errorMessage,
  });

  const UpdateCheckResult.upToDate(AppVersion currentVersion)
      : this._(status: UpdateStatus.upToDate, currentVersion: currentVersion);

  const UpdateCheckResult.updateAvailable({
    required AppVersion currentVersion,
    required ReleaseInfo release,
  }) : this._(
          status: UpdateStatus.updateAvailable,
          currentVersion: currentVersion,
          release: release,
        );

  const UpdateCheckResult.error({
    required AppVersion currentVersion,
    required String errorMessage,
  }) : this._(
          status: UpdateStatus.error,
          currentVersion: currentVersion,
          errorMessage: errorMessage,
        );

  final UpdateStatus status;
  final AppVersion currentVersion;
  final ReleaseInfo? release;
  final String? errorMessage;
}

enum InstallStatus { started, permissionRequired, unsupported }

class UpdateService {
  UpdateService({
    this.repoOwner = 'krissh-codes',
    this.repoName = 'gutbook',
    this.currentVersionLoader,
    this.jsonFetcher,
    this.apkDownloader,
    this.apkInstaller,
    this.urlOpener,
  });

  static const MethodChannel _channel = MethodChannel('dev.krissh.gutbook/updates');
  static const AppVersion fallbackVersion = AppVersion(1, 0, 0);

  final String repoOwner;
  final String repoName;
  final Future<AppVersion> Function()? currentVersionLoader;
  final Future<String> Function(Uri uri)? jsonFetcher;
  final Future<String> Function(
    Uri uri,
    String fileName,
    void Function(double progress)? onProgress,
  )? apkDownloader;
  final Future<InstallStatus> Function(String apkPath)? apkInstaller;
  final Future<void> Function(String url)? urlOpener;

  Uri get latestReleaseApiUri =>
      Uri.https('api.github.com', '/repos/$repoOwner/$repoName/releases/latest');

  Future<AppVersion> getCurrentVersion() async {
    if (currentVersionLoader != null) {
      return currentVersionLoader!();
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return fallbackVersion;
    }
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getAppVersion');
      final rawName = result?['versionName'] as String?;
      if (rawName != null) {
        return AppVersion.tryParse(rawName) ?? fallbackVersion;
      }
    } on MissingPluginException {
      return fallbackVersion;
    } catch (_) {
      return fallbackVersion;
    }
    return fallbackVersion;
  }

  Future<UpdateCheckResult> checkForUpdate() async {
    final currentVersion = await getCurrentVersion();
    if (kIsWeb) {
      return UpdateCheckResult.error(
        currentVersion: currentVersion,
        errorMessage: 'In-app updates are only available on Android.',
      );
    }

    try {
      final rawJson = jsonFetcher != null
          ? await jsonFetcher!(latestReleaseApiUri)
          : await fetchLatestReleaseJson(latestReleaseApiUri);
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return UpdateCheckResult.error(
          currentVersion: currentVersion,
          errorMessage: 'Unexpected response from GitHub Releases.',
        );
      }

      final release = ReleaseInfo.fromGitHubJson(decoded);
      if (release == null) {
        return UpdateCheckResult.error(
          currentVersion: currentVersion,
          errorMessage: 'No valid release version found on GitHub.',
        );
      }

      if (release.version > currentVersion) {
        return UpdateCheckResult.updateAvailable(
          currentVersion: currentVersion,
          release: release,
        );
      }
      return UpdateCheckResult.upToDate(currentVersion);
    } catch (e) {
      return UpdateCheckResult.error(
        currentVersion: currentVersion,
        errorMessage: 'Could not check for updates: $e',
      );
    }
  }

  Future<InstallStatus> downloadAndInstall(
    ReleaseInfo release, {
    void Function(double progress)? onProgress,
  }) async {
    final downloadUrl = release.apkDownloadUrl;
    if (downloadUrl == null || downloadUrl.isEmpty) {
      throw StateError('This release does not include an Android APK asset.');
    }
    final uri = Uri.tryParse(downloadUrl);
    if (uri == null || uri.scheme != 'https') {
      throw StateError('Release APK URL must use HTTPS.');
    }
    final fileName = release.apkFileName ?? 'gutbook-${release.tagName}.apk';

    final apkPath = apkDownloader != null
        ? await apkDownloader!(uri, fileName, onProgress)
        : await downloadApkFile(uri, fileName, onProgress: onProgress);

    if (apkInstaller != null) {
      return apkInstaller!(apkPath);
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return InstallStatus.unsupported;
    }

    final status = await _channel.invokeMethod<String>(
      'installApk',
      {
        'path': apkPath,
        if (release.expectedSha256 != null)
          'expectedSha256': release.expectedSha256,
      },
    );
    switch (status) {
      case 'started':
        return InstallStatus.started;
      case 'permission_required':
        return InstallStatus.permissionRequired;
      default:
        return InstallStatus.unsupported;
    }
  }

  Future<void> openReleasePage(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme != 'https') {
      throw ArgumentError.value(url, 'url', 'Only HTTPS URLs are allowed.');
    }
    if (urlOpener != null) {
      await urlOpener!(trimmed);
      return;
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await _channel.invokeMethod<bool>('openUrl', {'url': trimmed});
  }
}
