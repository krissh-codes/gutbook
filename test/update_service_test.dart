import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/data/services/update_service.dart';
import 'package:gutbook/main.dart';
import 'package:gutbook/ui/core/theme/app_theme.dart';
import 'package:gutbook/ui/features/settings/views/app_update_section.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  group('AppVersion', () {
    test('parses semver tags and strips v prefix and build suffix', () {
      expect(AppVersion.tryParse('v1.2.3'), const AppVersion(1, 2, 3));
      expect(AppVersion.tryParse('1.0.0+42'), const AppVersion(1, 0, 0));
      expect(AppVersion.tryParse('V2.5-beta'), const AppVersion(2, 5, 0));
      expect(AppVersion.tryParse('invalid'), isNull);
    });

    test('compares versions numerically', () {
      expect(const AppVersion(1, 10, 0) > const AppVersion(1, 2, 0), isTrue);
      expect(const AppVersion(1, 0, 1) > const AppVersion(1, 0, 0), isTrue);
      expect(const AppVersion(2, 0, 0) > const AppVersion(1, 9, 9), isTrue);
      expect(const AppVersion(1, 0, 0) > const AppVersion(1, 0, 0), isFalse);
    });
  });

  group('UpdateService', () {
    final sampleReleaseJson = jsonEncode({
      'tag_name': 'v1.0.2',
      'name': 'GutBook v1.0.2',
      'body': 'Bug fixes and smoother meal logging.',
      'html_url': 'https://github.com/krissh-codes/gutbook/releases/tag/v1.0.2',
      'assets': [
        {
          'name': 'gutbook-v1.0.2.apk',
          'size': 22020096,
          'browser_download_url':
              'https://github.com/krissh-codes/gutbook/releases/download/v1.0.2/gutbook-v1.0.2.apk',
        },
      ],
    });

    test('detects when an update is available', () async {
      final service = UpdateService(
        currentVersionLoader: () async => const AppVersion(1, 0, 0),
        jsonFetcher: (_) async => sampleReleaseJson,
      );

      final result = await service.checkForUpdate();
      expect(result.status, UpdateStatus.updateAvailable);
      expect(result.currentVersion, const AppVersion(1, 0, 0));
      expect(result.release?.version, const AppVersion(1, 0, 2));
      expect(result.release?.apkFileName, 'gutbook-v1.0.2.apk');
    });

    test('detects when app is up to date', () async {
      final service = UpdateService(
        currentVersionLoader: () async => const AppVersion(1, 0, 2),
        jsonFetcher: (_) async => sampleReleaseJson,
      );

      final result = await service.checkForUpdate();
      expect(result.status, UpdateStatus.upToDate);
      expect(result.release, isNull);
    });

    test('returns error when GitHub check fails', () async {
      final service = UpdateService(
        currentVersionLoader: () async => const AppVersion(1, 0, 0),
        jsonFetcher: (_) async => throw Exception('No network'),
      );

      final result = await service.checkForUpdate();
      expect(result.status, UpdateStatus.error);
      expect(result.errorMessage, contains('No network'));
    });

    test('downloads APK and invokes installer', () async {
      Uri? downloadedUri;
      String? installedPath;

      final service = UpdateService(
        currentVersionLoader: () async => const AppVersion(1, 0, 0),
        jsonFetcher: (_) async => sampleReleaseJson,
        apkDownloader: (uri, fileName, onProgress) async {
          downloadedUri = uri;
          onProgress?.call(0.5);
          onProgress?.call(1.0);
          return '/tmp/updates/$fileName';
        },
        apkInstaller: (path) async {
          installedPath = path;
          return InstallStatus.started;
        },
      );

      final check = await service.checkForUpdate();
      final status = await service.downloadAndInstall(check.release!);

      expect(status, InstallStatus.started);
      expect(
        downloadedUri.toString(),
        'https://github.com/krissh-codes/gutbook/releases/download/v1.0.2/gutbook-v1.0.2.apk',
      );
      expect(installedPath, '/tmp/updates/gutbook-v1.0.2.apk');
    });

    test('parses SHA-256 checksum and rejects non-HTTPS download URLs', () async {
      final hash = 'a' * 64;
      final release = ReleaseInfo.fromGitHubJson({
        'tag_name': 'v1.0.4',
        'name': 'GutBook v1.0.4',
        'body': '**Android Universal APK**\n- SHA-256: `$hash`',
        'html_url': 'https://github.com/krissh-codes/gutbook/releases/tag/v1.0.4',
        'assets': [
          {
            'name': 'gutbook-v1.0.4.apk',
            'size': 1234,
            'browser_download_url': 'http://example.com/gutbook-v1.0.4.apk',
          },
        ],
      });

      expect(release?.expectedSha256, hash);

      final service = UpdateService();
      await expectLater(
        () => service.downloadAndInstall(release!),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        () => service.openReleasePage('http://example.com'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('AppUpdateSection & Startup Dialog', () {
    testWidgets('shows up-to-date message after manual check', (tester) async {
      final service = UpdateService(
        currentVersionLoader: () async => const AppVersion(1, 0, 2),
        jsonFetcher: (_) async => jsonEncode({
          'tag_name': 'v1.0.2',
          'name': 'GutBook v1.0.2',
          'body': 'Latest',
          'html_url': 'https://github.com/krissh-codes/gutbook/releases/tag/v1.0.2',
          'assets': const <Map<String, dynamic>>[],
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AppUpdateSection(updateService: service),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Installed: v1.0.2'), findsOneWidget);

      await tester.tap(find.byKey(const Key('check_updates_button')));
      await tester.pumpAndSettle();

      expect(
        find.text("You're on the latest version (v1.0.2)."),
        findsOneWidget,
      );
    });

    testWidgets('shows update card and downloads & installs', (tester) async {
      final service = UpdateService(
        currentVersionLoader: () async => const AppVersion(1, 0, 0),
        jsonFetcher: (_) async => jsonEncode({
          'tag_name': 'v1.0.3',
          'name': 'GutBook v1.0.3',
          'body': 'Added update handler',
          'html_url': 'https://github.com/krissh-codes/gutbook/releases/tag/v1.0.3',
          'assets': [
            {
              'name': 'gutbook-v1.0.3.apk',
              'size': 10485760,
              'browser_download_url':
                  'https://github.com/krissh-codes/gutbook/releases/download/v1.0.3/gutbook-v1.0.3.apk',
            },
          ],
        }),
        apkDownloader: (uri, fileName, onProgress) async {
          onProgress?.call(1.0);
          return '/tmp/updates/$fileName';
        },
        apkInstaller: (_) async => InstallStatus.permissionRequired,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AppUpdateSection(updateService: service),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('check_updates_button')));
      await tester.pumpAndSettle();

      expect(find.text('GutBook v1.0.3'), findsOneWidget);
      expect(find.text('Added update handler'), findsOneWidget);

      await tester.tap(find.byKey(const Key('download_install_button')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Install unknown apps'),
        findsOneWidget,
      );
    });

    testWidgets('shows startup update dialog when newer release exists',
        (tester) async {
      late GutBookDatabase db;
      addTearDown(() async => db.close());

      db = GutBookDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      await tester.runAsync(() => db.database);
      final repo = DiaryRepository(database: db);

      final service = UpdateService(
        currentVersionLoader: () async => const AppVersion(1, 0, 0),
        jsonFetcher: (_) async => jsonEncode({
          'tag_name': 'v1.1.0',
          'name': 'GutBook v1.1.0',
          'body': 'New startup check',
          'html_url': 'https://github.com/krissh-codes/gutbook/releases/tag/v1.1.0',
          'assets': [
            {
              'name': 'gutbook-v1.1.0.apk',
              'size': 15728640,
              'browser_download_url':
                  'https://github.com/krissh-codes/gutbook/releases/download/v1.1.0/gutbook-v1.1.0.apk',
            },
          ],
        }),
      );

      await tester.pumpWidget(
        GutBookApp(
          repository: repo,
          nowProvider: () => DateTime(2026, 12, 17, 12, 0),
          updateService: service,
          checkUpdatesOnStart: true,
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 25));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
      }
      await tester.pumpAndSettle();

      expect(find.text('Update available (v1.1.0)'), findsOneWidget);
      expect(find.text('New startup check'), findsOneWidget);

      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.text('Update available (v1.1.0)'), findsNothing);
    });
  });
}
