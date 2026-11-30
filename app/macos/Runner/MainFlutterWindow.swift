import Cocoa
import FlutterMacOS
import ServiceManagement
import window_manager

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    // Pass command-line arguments (e.g. --hidden from start at login) to main().
    let project = FlutterDartProject()
    project.dartEntrypointArguments = Array(CommandLine.arguments.dropFirst())
    let flutterViewController = FlutterViewController(project: project)
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    AgentLoginChannel.register(with: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  // Start hidden; main() shows the window unless launched with --hidden.
  override public func order(_ place: NSWindow.OrderingMode, relativeTo otherWin: Int) {
    super.order(place, relativeTo: otherWin)
    hiddenWindowAtLaunch()
  }
}

/// Registers hs-agent (Contents/Library/LaunchAgents/nl.killingtherats.agent.plist)
/// as a login item with SMAppService, so real-time protection starts at login
/// without the UI (Phase 8). Dart side: lib/services/agent/agent_login.dart.
enum AgentLoginChannel {
  static let plistName = "nl.killingtherats.agent.plist"

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "ktr/agent_login", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard #available(macOS 13.0, *) else {
        result("unsupported")
        return
      }
      let service = SMAppService.agent(plistName: plistName)
      switch call.method {
      case "status":
        result(describe(service.status))
      case "register":
        do {
          if service.status != .enabled { try service.register() }
          result(describe(service.status))
        } catch {
          result(FlutterError(code: "register", message: error.localizedDescription, details: nil))
        }
      case "unregister":
        do {
          if service.status != .notRegistered { try service.unregister() }
          result(describe(service.status))
        } catch {
          result(FlutterError(code: "unregister", message: error.localizedDescription, details: nil))
        }
      case "openSettings":
        SMAppService.openSystemSettingsLoginItems()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  @available(macOS 13.0, *)
  static func describe(_ status: SMAppService.Status) -> String {
    switch status {
    case .enabled: return "enabled"
    case .requiresApproval: return "requiresApproval"
    case .notFound: return "notFound"
    case .notRegistered: return "notRegistered"
    @unknown default: return "unknown"
    }
  }
}
