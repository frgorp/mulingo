import 'dart:convert';
import 'dart:io';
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

bool deleteFileSync(String path) {
  try {
    final f = File(path);
    if (f.existsSync()) f.deleteSync();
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
