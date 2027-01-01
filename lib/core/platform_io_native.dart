import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

/// Native `dart:io` implementation for [platform_io.dart].
bool get platformIsAndroid {
  try {
    return Platform.isAndroid;
  } catch (_) {
    return false;
  }
}

bool get platformIsIOS {
  try {
    return Platform.isIOS;
  } catch (_) {
    return false;
  }
}

bool get platformIsWindows {
  try {
    return Platform.isWindows;
  } catch (_) {
    return false;
  }
}

bool get platformIsMacOS {
  try {
    return Platform.isMacOS;
  } catch (_) {
    return false;
  }
}

bool get platformIsLinux {
  try {
    return Platform.isLinux;
  } catch (_) {
    return false;
  }
}

String get platformPathSeparator {
  try {
    return Platform.pathSeparator;
  } catch (_) {
    return '/';
  }
}

Map<String, String> get platformEnvironment {
  try {
    return Platform.environment;
  } catch (_) {
    return const {};
  }
}

String get currentDirectoryPath {
  try {
    return Directory.current.path;
  } catch (_) {
    return '';
  }
}

String get systemTempPath {
  try {
    return Directory.systemTemp.path;
  } catch (_) {
    return '';
  }
}

bool fileExistsSync(String path) {
  try {
    return File(path).existsSync();
  } catch (_) {
    return false;
  }
}

Future<bool> fileExistsAsync(String path) async {
  try {
    return await File(path).exists();
  } catch (_) {
    return false;
  }
}

String? readFileStringSync(String path) {
  try {
    final f = File(path);
    if (!f.existsSync()) return null;
    return f.readAsStringSync();
  } catch (_) {
    return null;
  }
}

Uint8List? readFileBytesSync(String path) {
  try {
    final f = File(path);
    if (!f.existsSync()) return null;
    return f.readAsBytesSync();
  } catch (_) {
    return null;
  }
}

Future<Uint8List?> readFileBytesAsync(String path) async {
  try {
    final f = File(path);
    if (!await f.exists()) return null;
    return await f.readAsBytes();
  } catch (_) {
    return null;
  }
}

int fileLengthSync(String path) {
  try {
    final f = File(path);
    if (!f.existsSync()) return -1;
    return f.lengthSync();
  } catch (_) {
    return -1;
  }
}

Future<int> fileLengthAsync(String path) async {
  try {
    final f = File(path);
    if (!await f.exists()) return -1;
    return await f.length();
  } catch (_) {
    return -1;
  }
}

bool writeFileStringSync(String path, String content, {bool createParent = false}) {
  try {
    final f = File(path);
    if (createParent) {
      f.parent.createSync(recursive: true);
    }
    f.writeAsStringSync(content);
    return true;
  } catch (_) {
    return false;
  }
}

bool writeFileBytesSync(String path, Uint8List bytes, {bool createParent = false}) {
  try {
    final f = File(path);
    if (createParent) {
      f.parent.createSync(recursive: true);
    }
    f.writeAsBytesSync(bytes, flush: true);
    return true;
  } catch (_) {
    return false;
  }
}

/// Non-blocking async binary file write without synchronous `fsync` stalls.
Future<bool> writeFileBytesAsync(
  String path,
  Uint8List bytes, {
  bool createParent = false,
}) async {
  try {
    final f = File(path);
    if (createParent) {
      await f.parent.create(recursive: true);
    }
    await f.writeAsBytes(bytes, flush: false);
    return true;
  } catch (_) {
    return false;
  }
}

bool deleteFileSync(String path) {
  try {
    final f = File(path);
    if (f.existsSync()) f.deleteSync();
    return true;
  } catch (_) {
    return false;
  }
}

Future<bool> deleteFileAsync(String path) async {
  try {
    final f = File(path);
    if (await f.exists()) await f.delete();
    return true;
  } catch (_) {
    return false;
  }
}

bool directoryExistsSync(String path) {
  try {
    return Directory(path).existsSync();
  } catch (_) {
    return false;
  }
}

bool createDirectorySync(String path) {
  try {
    Directory(path).createSync(recursive: true);
    return true;
  } catch (_) {
    return false;
  }
}

List<String> listDirectoryFilesSync(String path, {String? suffix}) {
  try {
    final d = Directory(path);
    if (!d.existsSync()) return const [];
    final out = <String>[];
    for (final ent in d.listSync()) {
      if (ent is! File) continue;
      if (suffix != null && !ent.path.endsWith(suffix)) continue;
      out.add(ent.path);
    }
    out.sort();
    return out;
  } catch (_) {
    return const [];
  }
}

bool isSocketException(Object error) => error is SocketException;

Future<({int exitCode, String stdout, String stderr})> runExternalProcess(
  String executable,
  List<String> arguments,
) async {
  try {
    final res = await Process.run(executable, arguments);
    return (
      exitCode: res.exitCode,
      stdout: '${res.stdout}',
      stderr: '${res.stderr}',
    );
  } catch (e) {
    return (exitCode: -1, stdout: '', stderr: '$e');
  }
}

/// Localhost loopback HTTP server used on desktop platforms for Firebase Google Sign-In.
class LoopbackAuthServer {
  LoopbackAuthServer._(this._server);

  final HttpServer _server;

  int get port => _server.port;

  static Future<LoopbackAuthServer?> start({
    required String Function() buildLoginHtml,
    required Future<bool> Function(String bodyJson) onCompletePost,
  }) async {
    try {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final wrapper = LoopbackAuthServer._(server);
      server.listen((HttpRequest req) async {
        final path = req.uri.path;
        if (req.method == 'GET' && (path == '/' || path == '/login')) {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.html
            ..write(buildLoginHtml());
          await req.response.close();
          return;
        }
        if (req.method == 'POST' && path == '/complete') {
          final bodyStr = await utf8.decoder.bind(req).join();
          var accepted = false;
          try {
            accepted = await onCompletePost(bodyStr);
          } catch (_) {
            accepted = false;
          }
          if (accepted) {
            req.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.json
              ..write('{"ok":true}');
            await req.response.close();
            await wrapper.close();
            return;
          }
          req.response.statusCode = HttpStatus.badRequest;
          await req.response.close();
          return;
        }
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      });
      return wrapper;
    } catch (_) {
      return null;
    }
  }

  Future<void> close() async {
    try {
      await _server.close(force: true);
    } catch (_) {}
  }
}

/// Top-level or static worker function executed inside [runProgressIsolate].
typedef ProgressIsolateWorker<M, R> = R? Function(
  M message,
  void Function(double progress, String stage) onProgress,
);

void _progressIsolateEntry(List<dynamic> args) {
  final reply = args[0] as SendPort;
  final worker = args[1] as Function;
  final message = args[2];
  try {
    final result = worker(
      message,
      (double progress, String stage) {
        reply.send(<dynamic>['p', progress, stage]);
      },
    );
    Isolate.exit(reply, <dynamic>['r', result]);
  } catch (e) {
    Isolate.exit(reply, <dynamic>['e', '$e']);
  }
}

/// Runs [worker] in a background [Isolate], forwarding `(progress, stage)` updates
/// and terminating the isolate immediately if [isCancelled] returns true.
Future<R?> runProgressIsolate<M, R>({
  required M message,
  required ProgressIsolateWorker<M, R> worker,
  void Function(double progress, String stage)? onProgress,
  bool Function()? isCancelled,
  String debugName = 'MulingoAudioWorker',
}) async {
  if (isCancelled?.call() == true) return null;
  final inbox = ReceivePort();
  final completer = Completer<R?>();
  Isolate? isolate;
  Timer? cancelPoller;

  void finish(R? value) {
    cancelPoller?.cancel();
    cancelPoller = null;
    inbox.close();
    if (!completer.isCompleted) completer.complete(value);
  }

  if (isCancelled != null) {
    cancelPoller = Timer.periodic(const Duration(milliseconds: 25), (_) {
      if (isCancelled()) {
        isolate?.kill(priority: Isolate.immediate);
        finish(null);
      }
    });
  }

  inbox.listen((dynamic msg) {
    if (isCancelled?.call() == true) {
      isolate?.kill(priority: Isolate.immediate);
      finish(null);
      return;
    }
    if (msg is! List || msg.isEmpty) return;
    final tag = msg[0];
    if (tag == 'p' && msg.length >= 3) {
      onProgress?.call((msg[1] as num).toDouble(), msg[2] as String);
    } else if (tag == 'r' && msg.length >= 2) {
      finish(msg[1] as R?);
    } else if (tag == 'e') {
      finish(null);
    }
  });

  try {
    isolate = await Isolate.spawn<List<dynamic>>(
      _progressIsolateEntry,
      <dynamic>[inbox.sendPort, worker, message],
      debugName: debugName,
    );
    if (isCancelled?.call() == true) {
      isolate.kill(priority: Isolate.immediate);
      finish(null);
    }
  } catch (_) {
    finish(null);
  }
  return completer.future;
}
