import CoreKit
import Testing
@testable import IPCBridge

@Test
func wireCoderRoundTripsConfig() throws {
    let encoded = try WireCoder.encode(AppConfig.default)
    let decoded = try WireCoder.decode(AppConfig.self, from: encoded)

    #expect(decoded.preferredMode == .smartAuto)
    #expect(decoded.preferredLanguage == .system)
    #expect(decoded.preferredThemeMode == .system)
    #expect(decoded.preferredThemeVariant == .default)
    #expect(decoded.preferredMenuBarDisplay == .iconAndHighestTemperature)
    #expect(decoded.preferredMenuBarIconStyle == .fan)
}
