import Foundation
import HixupCore
import Sentry

/// Startet Sentry fuer App oder Agent, aber nur mit Einwilligung in den Einstellungen und hinterlegter DSN.
/// Die Einwilligung gilt ab dem naechsten Start; gesendet werden Absturz, Haenger und Systeminfos, keine Messwerte.
enum CrashReporter {
    static func start(settings: AgentSettings = AgentSettings.load(from: HixupPaths.settingsURL)) {
        let infoValue = Bundle.main.object(forInfoDictionaryKey: CrashReportingConfiguration.infoKey) as? String
        guard let dsn = CrashReportingConfiguration.dsn(infoValue: infoValue, settings: settings) else { return }
        SentrySDK.start { options in
            options.dsn = dsn
            options.sendDefaultPii = false
            options.enableAutoBreadcrumbTracking = false
            options.enableAppHangTracking = true
            #if DEBUG
            options.environment = "development"
            #else
            options.environment = "production"
            #endif
        }
    }
}
