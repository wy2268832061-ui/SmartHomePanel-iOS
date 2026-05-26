import UIKit

// MARK: - 画布组件数据模型

enum WidgetType: String, Codable {
    case device     // 单个设备开关
    case temperature // 温度仪表
    case group      // 设备组快捷开关
}

struct CanvasWidget: Codable {
    var id: String
    var type: WidgetType
    var entityId: String      // 设备 entity_id 或组 ID
    var displayName: String
    var x: Double
    var y: Double
    var width: Double = 160
    var height: Double = 90
    var zIndex: Int = 0

    var frame: CGRect {
        get { CGRect(x: x, y: y, width: width, height: height) }
        set { x = Double(newValue.origin.x); y = Double(newValue.origin.y)
              width = Double(newValue.width); height = Double(newValue.height) }
    }

    // 持久化
    static func loadAll() -> [CanvasWidget] {
        guard let d = UserDefaults.standard.data(forKey: "canvasWidgets"),
              let w = try? JSONDecoder().decode([CanvasWidget].self, from: d) else {
            return Self.defaults()
        }
        return w
    }

    static func saveAll(_ widgets: [CanvasWidget]) {
        if let d = try? JSONEncoder().encode(widgets) {
            UserDefaults.standard.set(d, forKey: "canvasWidgets")
        }
    }

    static func defaults() -> [CanvasWidget] {
        [] // 空画布
    }
}

// MARK: - 设备组（快捷集合）

struct DeviceGroup: Codable {
    var id: String
    var name: String
    var deviceIds: [String]
    var icon: String

    static func loadAll() -> [DeviceGroup] {
        guard let d = UserDefaults.standard.data(forKey: "deviceGroups"),
              let g = try? JSONDecoder().decode([DeviceGroup].self, from: d) else { return [] }
        return g
    }

    static func saveAll(_ groups: [DeviceGroup]) {
        if let d = try? JSONEncoder().encode(groups) {
            UserDefaults.standard.set(d, forKey: "deviceGroups")
        }
    }
}

// MARK: - 壁纸设置

struct WallpaperConfig: Codable {
    var imageName: String? // 预置壁纸名，nil=纯色
    var backgroundColor: String = "#1A1A2E" // 十六进制

    static func load() -> WallpaperConfig {
        guard let d = UserDefaults.standard.data(forKey: "wallpaperConfig"),
              let c = try? JSONDecoder().decode(WallpaperConfig.self, from: d) else {
            return WallpaperConfig()
        }
        return c
    }

    func save() {
        if let d = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(d, forKey: "wallpaperConfig")
        }
    }
}
