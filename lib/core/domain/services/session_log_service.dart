import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Журнал текущей сессии приложения для отправки разработчикам.
class SessionLogService {
  SessionLogService._();
  static final SessionLogService instance = SessionLogService._();

  IOSink? _sink;
  File? _file;
  bool _initialized = false;
  bool _hooksInstalled = false;
  final List<String> _buffer = [];
  static const int _maxBufferedLines = 20000;
  DebugPrintCallback? _previousDebugPrint;

  File? get logFile => _file;

  Future<void> init() async {
    if (_initialized) return;
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/session_logs.txt');
    await _file!.writeAsString(
      '=== Fit Player session start ${DateTime.now().toIso8601String()} ===\n',
    );
    _sink = _file!.openWrite(mode: FileMode.append);
    _initialized = true;
    _installGlobalHooks();
    write('SessionLogService initialized', name: 'session', level: 'info');
  }

  void _installGlobalHooks() {
    if (_hooksInstalled) return;
    _hooksInstalled = true;

    _previousDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      write(
        message ?? '',
        name: 'debugPrint',
        level: 'debug',
        mirrorToDeveloper: false,
      );
      (_previousDebugPrint ?? debugPrintThrottled)(message, wrapWidth: wrapWidth);
    };

    FlutterError.onError = (details) {
      write(
        'FlutterError: ${details.exceptionAsString()}',
        name: 'flutter',
        level: 'error',
        error: details.exception,
        stackTrace: details.stack,
      );
      FlutterError.presentError(details);
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      write(
        'PlatformError: $error',
        name: 'platform',
        level: 'error',
        error: error,
        stackTrace: stack,
      );
      return false;
    };
  }

  void write(
    String message, {
    String name = 'app',
    String level = 'info',
    Object? error,
    StackTrace? stackTrace,
    bool mirrorToDeveloper = true,
  }) {
    final ts = DateTime.now().toIso8601String();
    final line = '[$ts][$level][$name] $message';
    if (mirrorToDeveloper) {
      developer.log(
        message,
        name: name,
        level: level == 'error'
            ? 1000
            : level == 'warning'
            ? 900
            : level == 'debug'
            ? 700
            : 800,
        error: error,
        stackTrace: stackTrace,
      );
    }

    final full = StringBuffer(line);
    if (error != null) full.write('\n  error: $error');
    if (stackTrace != null) full.write('\n  stack: $stackTrace');
    final text = full.toString();

    _buffer.add(text);
    if (_buffer.length > _maxBufferedLines) {
      _buffer.removeRange(0, _buffer.length - _maxBufferedLines);
    }

    try {
      _sink?.writeln(text);
    } catch (_) {
      // ignore IO issues during shutdown
    }
  }

  Future<String> readAll() async {
    await _sink?.flush();
    if (_file != null && await _file!.exists()) {
      return _file!.readAsString();
    }
    return _buffer.join('\n');
  }

  /// Снимок логов на момент вызова (байты UTF-8), без гонки с дозаписью.
  Future<List<int>> snapshotUtf8Bytes() async {
    if (!_initialized) await init();
    await _sink?.flush();
    if (_file != null && await _file!.exists()) {
      return _file!.readAsBytes();
    }
    return utf8.encode('${_buffer.join('\n')}\n');
  }

  Future<File> ensureFile() async {
    if (!_initialized) await init();
    await _sink?.flush();
    if (_file == null) {
      throw StateError('Session log file is not ready');
    }
    if (!await _file!.exists() || await _file!.length() == 0) {
      await _file!.writeAsString('${_buffer.join('\n')}\n');
    }
    return _file!;
  }

  Future<void> dispose() async {
    if (_previousDebugPrint != null) {
      debugPrint = _previousDebugPrint!;
      _previousDebugPrint = null;
    }
    await _sink?.flush();
    await _sink?.close();
    _sink = null;
    _initialized = false;
    _hooksInstalled = false;
  }
}

/// Единая точка логирования приложения + запись в session txt.
void appLog(
  String message, {
  String name = 'app',
  String level = 'info',
  Object? error,
  StackTrace? stackTrace,
}) {
  SessionLogService.instance.write(
    message,
    name: name,
    level: level,
    error: error,
    stackTrace: stackTrace,
  );
}
