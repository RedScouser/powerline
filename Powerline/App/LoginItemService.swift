import Foundation
import Observation
import ServiceManagement

/// Автозапуск через `SMAppService.mainApp` (без дозволів TCC; працює з ad-hoc підписом).
@MainActor @Observable
final class LoginItemService {
    enum State: Equatable { case enabled, disabled, requiresApproval }

    private(set) var state: State = .disabled
    private(set) var lastError: String?

    init() { refresh() }

    func refresh() {
        state = switch SMAppService.mainApp.status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        default: .disabled
        }
    }

    func setEnabled(_ enabled: Bool) {
        lastError = nil
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            lastError = error.localizedDescription
        }
        refresh()
    }
}
