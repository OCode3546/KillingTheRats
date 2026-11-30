import 'dart:io';

import 'package:flutter/services.dart';

/// Starts `hs-agent` at login so real-time protection runs before (and
/// without) the UI. macOS: SMAppService LaunchAgent bundled in the app;
/// Windows: the `Run` registry key.
abstract class AgentLoginService {
  bool get isSupported;

  /// "enabled", "notRegistered", "requiresApproval" (macOS: the user must
  /// allow it in System Settings → Login Items), "notFound" or "unsupported".
  Future<String> status();
  Future<void> setEnabled(bool enabled);
}

class NoopAgentLoginService implements AgentLoginService {
  bool? enabled;

  @override
  bool get isSupported => false;

  @override
  Future<String> status() async => enabled == true ? 'enabled' : 'notRegistered';

  @override
  Future<void> setEnabled(bool value) async => enabled = value;
}

/// macOS: method channel to `AgentLoginChannel` in MainFlutterWindow.swift.
class MacAgentLoginService implements AgentLoginService {
  static const _channel = MethodChannel('ktr/agent_login');

  @override
  bool get isSupported => true;

  @override
  Future<String> status() async {
    try {
      return await _channel.invokeMethod<String>('status') ?? 'unknown';
    } on Object {
      return 'unsupported';
    }
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod<String>(enabled ? 'register' : 'unregister');
    } on Object {
      // Shown through status(); never fatal.
    }
  }

  Future<void> openSettings() async {
    try {
      await _channel.invokeMethod<void>('openSettings');
    } on Object {
      // Older macOS.
    }
  }
}

/// Windows: `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` value.
class WindowsAgentLoginService implements AgentLoginService {
  WindowsAgentLoginService(this.agentPath, {this.run = Process.run});

  final String agentPath;
  final Future<ProcessResult> Function(String, List<String>) run;

  static const _key = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
  static const valueName = 'KillingTheRatsAgent';

  @override
  bool get isSupported => true;

  @override
  Future<String> status() async {
    final r = await run('reg', ['query', _key, '/v', valueName]);
    return r.exitCode == 0 ? 'enabled' : 'notRegistered';
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    if (enabled) {
      await run('reg', ['add', _key, '/v', valueName, '/t', 'REG_SZ', '/d', '"$agentPath"', '/f']);
    } else {
      await run('reg', ['delete', _key, '/v', valueName, '/f']);
    }
  }
}
