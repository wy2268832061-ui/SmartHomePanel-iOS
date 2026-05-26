import Foundation

struct HAEntity: Codable {
    let entity_id: String; let state: String
    let attributes: Attributes?; let last_changed: String?; let last_updated: String?
    struct Attributes: Codable {
        let friendly_name: String?; let icon: String?; let unit_of_measurement: String?
        let device_class: String?; let supported_features: Int?; let brightness: Int?
        let rgb_color: [Int]?; let color_temp: Int?; let assumed_state: Bool?
    }
    var friendlyName: String { attributes?.friendly_name ?? entity_id.components(separatedBy:".").last ?? entity_id }
}

struct HAConfig: Codable {
    var baseURL=""; var token=""
    var isConfigured: Bool { !baseURL.isEmpty && !token.isEmpty }
    func save() { if let d=try? JSONEncoder().encode(self) { UserDefaults.standard.set(d,forKey:"HAConfig"); UserDefaults.standard.synchronize() } }
    static func load() -> HAConfig { guard let d=UserDefaults.standard.data(forKey:"HAConfig"),let c=try? JSONDecoder().decode(HAConfig.self,from:d) else { return HAConfig() }; return c }
}

struct AppConfig: Codable {
    static var shared=AppConfig.load()
    var hasCalibrated=false; var audioBaseline: Float = -50
    func save() { if let d=try? JSONEncoder().encode(self) { UserDefaults.standard.set(d,forKey:"AppConfig") } }
    static func load() -> AppConfig { guard let d=UserDefaults.standard.data(forKey:"AppConfig"),let c=try? JSONDecoder().decode(AppConfig.self,from:d) else { return AppConfig() }; return c }
}
