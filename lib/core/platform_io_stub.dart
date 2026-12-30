import 'dart:typed_data';

/// Web/non-`dart:io` stub implementation for [platform_io.dart].
bool get platformIsAndroid => false;
bool get platformIsIOS => false;
bool get platformIsWindows => false;
bool get platformIsMacOS => false;
bool get platformIsLinux => false;

String get platformPathSeparator => '/';
Map<String, String> get platformEnvironment => const {};
String get currentDirectoryPath => '';
String get systemTempPath => '';

bool fileExistsSync(String path) => false;
String? readFileStringSync(String path) => null;
Uint8List? readFileBytesSync(String path) => null;
Future<Uint8List?> readFileBytesAsync(String path) async => null;
int fileLengthSync(String path) => -1;

bool writeFileStringSync(String path, String content, {bool createParent = false}) => false;
bool writeFileBytesSync(String path, Uint8List bytes, {bool createParent = false}) => false;
bool deleteFileSync(String path) => false;

bool directoryExistsSync(String path) => false;
bool createDirectorySync(String path) => false;
List<String> listDirectoryFilesSync(String path, {String? suffix}) => const [];

bool isSocketException(Object error) => false;

Future<({int exitCode, String stdout, String stderr})> runExternalProcess(
  String executable,
  List<String> arguments,
) async =>
    (exitCode: -1, stdout: '', stderr: 'Processes are unavailable on web.');

/// No-op loopback auth server stub on web (web uses direct Firebase popup/redirect auth).
class LoopbackAuthServer {
  int get port => 0;

  static Future<LoopbackAuthServer?> start({
    required String Function() buildLoginHtml,
    required Future<bool> Function(String bodyJson) onCompletePost,
  }) async =>
      null;

  Future<void> close() async {}
}
