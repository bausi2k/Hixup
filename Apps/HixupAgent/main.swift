import AppKit
import HixupCore

let application = NSApplication.shared
let delegate = AgentAppDelegate()
application.delegate = delegate
application.setActivationPolicy(.accessory)
AutomaticTerminationGuard.keepAlive()
application.run()
