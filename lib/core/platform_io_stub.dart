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
Future<bool> fileExistsAsync(String path) async => false;
String? readFileStringSync(String path) => null;
Uint8List? readFileBytesSync(String path) => null;
Future<Uint8List?> readFileBytesAsync(String path) async => null;
int fileLengthSync(String path) => -1;
Future<int> fileLengthAsync(String path) async => -1;

bool writeFileStringSync(String path, String content, {bool createParent = false}) => false;
bool writeFileBytesSync(String path, Uint8List bytes, {bool createParent = false}) => false;
Future<bool> writeFileBytesAsync(String path, Uint8List bytes, {bool createParent = false}) async => false;
bool deleteFileSync(String path) => false;
Future<bool> deleteFileAsync(String path) async => false;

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

/// Top-level or static worker function signature shared with native isolates.
typedef ProgressIsolateWorker<M, R> = R? Function(
  M message,
  void Function(double progress, String stage) onProgress,
);

/// Web stub (web uses chunked async mixing on the event loop instead of isolates).
Future<R?> runProgressIsolate<M, R>({
  required M message,
  required ProgressIsolateWorker<M, R> worker,
  void Function(double progress, String stage)? onProgress,
  bool Function()? isCancelled,
  String debugName = 'MulingoAudioWorker',
}) async =>
    null;
