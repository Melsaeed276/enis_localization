import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Runs the generator as an app that depends on this package would.
///
/// The package bundles its own locale files for the catalog UI. These tests
/// make sure an app's Dictionary is built from the app's files alone.
void main() {
  // `flutter test` sets cwd to the package root.
  //
  // Run the script directly rather than through `dart run`: that also runs the
  // package's build hooks, which can clash with other test files doing the same.
  final generatorPath = '${Directory.current.path}/bin/generate_dictionary.dart';

  late Directory app;
  late File output;

  setUp(() {
    app = Directory.systemTemp.createTempSync('dict_gen_app_locales_');
    output = File('${app.path}/lib/generated/dictionary.dart');
    File('${app.path}/pubspec.yaml').writeAsStringSync(
      'name: dict_gen_app_locales\nversion: 0.0.1\nenvironment:\n  sdk: ">=3.3.0 <4.0.0"\n',
    );
  });

  tearDown(() {
    app.deleteSync(recursive: true);
  });

  void writeRawLocale(String locale, String content) {
    File('${app.path}/assets/lang/$locale.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  void writeLocale(String locale, Map<String, dynamic> translations) {
    writeRawLocale(locale, jsonEncode(translations));
  }

  // Starts from the real environment, minus anything that redirects codegen.
  Map<String, String> environmentWith(Map<String, String> overrides) {
    return <String, String>{...Platform.environment}
      ..remove('APP_LANG_DIR')
      ..remove('SUPPORTED_LOCALES')
      ..remove('OUTPUT_DART')
      ..addAll(overrides);
  }

  Future<Process> startWatching({Map<String, String> environment = const <String, String>{}}) {
    return Process.start(
      'dart',
      [generatorPath, '--watch'],
      workingDirectory: app.path,
      environment: environmentWith(environment),
      includeParentEnvironment: false,
    );
  }

  Future<ProcessResult> generate({Map<String, String> environment = const <String, String>{}}) {
    return Process.run(
      'dart',
      [generatorPath],
      workingDirectory: app.path,
      environment: environmentWith(environment),
      includeParentEnvironment: false,
    );
  }

  group('Dictionary generator app locales', () {
    test('generates for a language the package does not bundle', () async {
      writeLocale('en', {'welcome': 'Welcome'});
      writeLocale('fr', {'welcome': 'Bienvenue'});

      final result = await generate();

      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(output.readAsStringSync(), contains('String get welcome'));
    });

    test('keeps the catalog UI strings out of the app dictionary', () async {
      writeLocale('en', {'welcome': 'Welcome'});

      final result = await generate();

      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      final getters = RegExp(r'^  String get (\w+) =>', multiLine: true)
          .allMatches(output.readAsStringSync())
          .map((match) => match.group(1));
      expect(getters, ['welcome']);
    });

    test('reports only the app keys that are missing from a language', () async {
      writeLocale('en', {'welcome': 'Welcome', 'goodbye': 'Goodbye'});
      writeLocale('fr', {'welcome': 'Bienvenue'});

      final result = await generate();

      expect(result.exitCode, 1);
      expect(result.stdout, contains('Key mismatch for "fr"'));
      expect(result.stdout, contains('Missing: [goodbye]'));
    });

    test('fails when a requested locale has no app file', () async {
      writeLocale('en', {'welcome': 'Welcome'});

      final result = await generate(environment: {'SUPPORTED_LOCALES': 'en,tr'});

      expect(result.exitCode, 1);
      expect(result.stderr, contains('"tr.json"'));
    });

    test('fails when the app has no locale files', () async {
      final result = await generate();

      expect(result.exitCode, 1);
      expect(result.stderr, contains('No supported locales found'));
      expect(output.existsSync(), isFalse);
    });

    test('fails when an app locale file is not valid JSON', () async {
      writeRawLocale('en', '{"welcome": ');

      final result = await generate();

      expect(result.exitCode, 1);
      expect(result.stderr, contains('Failed to parse'));
      expect(output.existsSync(), isFalse);
    });

    test('watch mode refuses to start when the app has no locale directory', () async {
      final process = await startWatching();
      final stderrText = process.stderr.transform(utf8.decoder).join();
      unawaited(process.stdout.drain<void>());

      final exitCode = await process.exitCode.timeout(
        const Duration(seconds: 20),
        onTimeout: () {
          process.kill();
          return -1;
        },
      );

      expect(exitCode, 1);
      expect(await stderrText, contains('No localization directories found'));
    });

    test('watch mode treats a blank APP_LANG_DIR as unset', () async {
      writeLocale('en', {'welcome': 'Welcome'});

      final process = await startWatching(environment: {'APP_LANG_DIR': ''});
      addTearDown(() async {
        process.kill();
        await process.exitCode;
      });
      final stderrText = process.stderr.transform(utf8.decoder).join();
      unawaited(process.stdout.drain<void>());

      final deadline = DateTime.now().add(const Duration(seconds: 20));
      var exited = false;
      unawaited(process.exitCode.then((_) => exited = true));
      while (!output.existsSync() && !exited && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }

      expect(output.existsSync(), isTrue, reason: exited ? await stderrText : 'timed out');
    });
  });
}
