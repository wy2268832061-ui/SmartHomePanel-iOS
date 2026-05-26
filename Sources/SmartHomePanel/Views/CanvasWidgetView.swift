import UIKit

// MARK: - 画布组件（长按拖动、可缩放、松手对齐）

protocol CanvasWidgetDelegate: AnyObject {
    func widgetDidStartDrag(_ widget: CanvasWidgetView)
    func widgetDidMove(_ widget: CanvasWidgetView, delta: CGPoint)
    func widgetDidEndDrag(_ widget: CanvasWidgetView)
    func widgetDidResize(_ widget: CanvasWidgetView, newSize: CGSize)
    func widgetDidTap(_ widget: CanvasWidgetView)
    func widgetDidLongPress(_ widget: CanvasWidgetView)
}

class CanvasWidgetView: UIView {

    weak var delegate: CanvasWidgetDelegate?
    let dataId: String
    let widgetType: WidgetType
    var entityId: String
    var displayTitle: String

    // 是否处于编辑模式（长按后激活）
    private(set) var isEditing = false

    // MARK: 子视图
    private let backgroundView = UIView()
    private let iconLabel = UILabel()
    private let nameLabel = UILabel()
    private let resizeHandle = UIView()
    private var gaugeView: CircularGaugeView?
    private var editOverlay: UIView?

    // 拖动状态
    private var dragStartCenter: CGPoint = .zero

    init(dataId: String, type: WidgetType, entityId: String, title: String, frame: CGRect) {
        self.dataId = dataId
        self.widgetType = type
        self.entityId = entityId
        self.displayTitle = title
        super.init(frame: frame)
        setup()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        backgroundView.backgroundColor = UIColor(white: 0.08, alpha: 0.92)
        backgroundView.layer.cornerRadius = 14
        backgroundView.clipsToBounds = true
        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(backgroundView)

        // 图标
        iconLabel.font = .systemFont(ofSize: 28)
        iconLabel.textAlignment = .center
        iconLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconLabel)

        // 名称
        nameLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        nameLabel.textColor = .white
        nameLabel.numberOfLines = 2
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nameLabel)

        self.backgroundColor = .clear
        iconLabel.text = iconForType()

        // 根据类型构建
        switch widgetType {
        case .temperature:
            setupGauge()
        case .group:
            setupGroupLayout()
        default:
            break
        }

        // 约束
        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: topAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: bottomAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: trailingAnchor),

            iconLabel.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            iconLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            iconLabel.widthAnchor.constraint(equalToConstant: 32),
            iconLabel.heightAnchor.constraint(equalToConstant: 32),

            nameLabel.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            nameLabel.leadingAnchor.constraint(equalTo: iconLabel.trailingAnchor, constant: 8),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
        ])

        // 点击手势（开关设备）
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        addGestureRecognizer(tap)

        // 长按手势（进入编辑/拖动模式）
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.3
        addGestureRecognizer(longPress)

        // 缩放控制柄
        resizeHandle.backgroundColor = UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.4)
        resizeHandle.layer.cornerRadius = 15
        resizeHandle.layer.borderColor = UIColor.white.withAlphaComponent(0.6).cgColor
        resizeHandle.layer.borderWidth = 2
        resizeHandle.translatesAutoresizingMaskIntoConstraints = false
        resizeHandle.isHidden = false  // 一直可见
        resizeHandle.alpha = 0.5       // 半透明不碍眼
        addSubview(resizeHandle)

        let resizePan = UIPanGestureRecognizer(target: self, action: #selector(handleResizePan(_:)))
        resizeHandle.addGestureRecognizer(resizePan)

        NSLayoutConstraint.activate([
            resizeHandle.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            resizeHandle.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            resizeHandle.widthAnchor.constraint(equalToConstant: 30),
            resizeHandle.heightAnchor.constraint(equalToConstant: 30),
        ])
    }

    // MARK: 子布局

    private func setupGauge() {
        let g = CircularGaugeView()
        g.translatesAutoresizingMaskIntoConstraints = false
        g.lineWidth = 6
        g.progressColor = UIColor(red: 1, green: 0.5, blue: 0.2, alpha: 1)
        g.trackColor = UIColor(white: 0.12, alpha: 1)
        addSubview(g)
        gaugeView = g

        NSLayoutConstraint.activate([
            g.centerXAnchor.constraint(equalTo: centerXAnchor),
            g.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 4),
            g.widthAnchor.constraint(equalToConstant: 100),
            g.heightAnchor.constraint(equalToConstant: 100),
        ])
    }

    private func setupGroupLayout() {
        iconLabel.font = .systemFont(ofSize: 24)
    }

    // MARK: 手势

    @objc private func handleTap() {
        // 编辑模式时点击无效
        guard !isEditing else { return }
        delegate?.widgetDidTap(self)
        // 触感反馈
    }

    @objc private func handleLongPress(_ g: UILongPressGestureRecognizer) {
        switch g.state {
        case .began:
            // 进入编辑模式
            isEditing = true
            layer.opacity = 0.8
            layer.borderWidth = 2
            layer.borderColor = UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.6).cgColor
            resizeHandle.alpha = 1.0  // 高亮
            delegate?.widgetDidLongPress(self)
            delegate?.widgetDidStartDrag(self)
            dragStartCenter = center

        case .changed:
            // 计算累计偏移移动
            let dx = g.location(in: superview).x - dragStartCenter.x
            let dy = g.location(in: superview).y - dragStartCenter.y
            let newCenter = CGPoint(x: dragStartCenter.x + dx, y: dragStartCenter.y + dy)
            center = newCenter

        case .ended, .cancelled:
            layer.opacity = 1
            layer.borderWidth = 0
            resizeHandle.alpha = 0.5
            isEditing = false

            // 对齐到网格 (20pt)
            let grid: CGFloat = 20
            let snappedX = round(center.x / grid) * grid
            let snappedY = round(center.y / grid) * grid
            center = CGPoint(x: snappedX, y: snappedY)

            delegate?.widgetDidEndDrag(self)

        default: break
        }
    }

    @objc private func handleResizePan(_ g: UIPanGestureRecognizer) {
        let delta = g.translation(in: superview)
        g.setTranslation(.zero, in: superview)

        let newW = max(100, frame.width + delta.x)
        let newH = max(80, frame.height + delta.y)

        // 对齐到网格
        let grid: CGFloat = 20
        let snappedW = round(newW / grid) * grid
        let snappedH = round(newH / grid) * grid

        frame.size = CGSize(width: snappedW, height: snappedH)

        switch g.state {
        case .ended, .cancelled:
            delegate?.widgetDidResize(self, newSize: frame.size)
        default: break
        }
    }

    // MARK: 图标

    private func iconForType() -> String {
        switch widgetType {
        case .device:
            let domain = entityId.split(separator: ".").first.map(String.init) ?? ""
            return iconForDomain(domain)
        case .temperature:
            return "🌡"
        case .group:
            return "📦"
        }
    }

    private func iconForDomain(_ d: String) -> String {
        switch d {
        case "light": return "💡"; case "switch": return "⚡"
        case "fan": return "🌀"; case "cover": return "🪟"
        case "lock": return "🔒"; case "media_player": return "📺"
        case "sensor": return "📊"; case "binary_sensor": return "🔔"
        case "climate": return "🌡"; case "vacuum": return "🦾"
        case "humidifier": return "💧"; case "person","device_tracker": return "👤"
        default: return "⚙"
        }
    }

    // MARK: 外部接口

    func updateWithModel(name: String, state: String = "", detail: String = "") {
        displayTitle = name
        nameLabel.text = name
        if widgetType == .temperature, let g = gaugeView {
            if let temp = Double(detail.replacingOccurrences(of: "°C", with: "")) {
                g.updateWithModel(min: 16, max: 32, value: CGFloat(temp),
                                  color: UIColor(red: 1, green: 0.5, blue: 0.2, alpha: 1),
                                  label: "\(Int(temp))°", sublabel: "")
            }
        }
    }

    func setIcon(_ icon: String) {
        iconLabel.text = icon
    }
}
