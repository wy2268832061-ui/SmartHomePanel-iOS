import UIKit

// MARK: - 玻璃质感卡片（替代 UIVisualEffectView，避免 iOS12 卡顿）

class GlassView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 1, alpha: 0.06)
        layer.borderColor = UIColor(white: 1, alpha: 0.12).cgColor
        layer.borderWidth = 0.5
        layer.cornerRadius = 24
    }
    required init?(coder: NSCoder) { fatalError() }

    override var backgroundColor: UIColor? {
        didSet { /* 保留自定义背景色设置 */ }
    }
}

// MARK: - 渐变活跃卡片

class ActiveCard: UIView {
    private let gradientLayer = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 24
        clipsToBounds = true
        layer.borderWidth = 0.5
        layer.borderColor = UIColor(white: 1, alpha: 0.15).cgColor
        gradientLayer.startPoint = CGPoint(x: 0, y: 0)
        gradientLayer.endPoint = CGPoint(x: 1, y: 1)
        gradientLayer.cornerRadius = 24
        layer.addSublayer(gradientLayer)
    }
    required init?(coder: NSCoder) { fatalError() }

    func setGradient(_ colors: [CGColor]) {
        gradientLayer.colors = colors
        gradientLayer.frame = bounds
        // 发光阴影
        if let c = colors.first {
            layer.shadowColor = c
            layer.shadowOpacity = 0.3
            layer.shadowOffset = .zero
            layer.shadowRadius = 20
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
    }
}

// MARK: - 图标工具

func iconForDomain(_ d: String) -> String {
    switch d {
    case "light": return "💡"
    case "switch": return "⚡"
    case "fan": return "🌀"
    case "cover": return "🪟"
    case "lock": return "🔒"
    case "media_player": return "📺"
    case "sensor": return "📊"
    case "binary_sensor": return "🔔"
    case "climate": return "🌡"
    case "vacuum": return "🦾"
    case "humidifier": return "💧"
    case "person","device_tracker": return "👤"
    default: return "⚙"
    }
}

func friendlyName(_ e: HAEntityModel) -> String {
    (e.attributes?["friendly_name"]?.value as? String) ?? e.entityId
}

// MARK: - 设备卡片 (iOS 原生玻璃质感)

class DeviceCard: UIView {
    let iconL = UILabel()
    let nameL = UILabel()
    let statusL = UILabel()
    let toggleSwitch = UISwitch()
    let container = GlassView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(container)
        container.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: topAnchor),
            container.bottomAnchor.constraint(equalTo: bottomAnchor),
            container.leadingAnchor.constraint(equalTo: leadingAnchor),
            container.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])

        iconL.font = .systemFont(ofSize: 28)
        iconL.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(iconL)

        nameL.font = .systemFont(ofSize: 15, weight: .semibold)
        nameL.textColor = UIColor(white: 0.9, alpha: 1)
        nameL.numberOfLines = 2
        nameL.lineBreakMode = .byTruncatingTail
        nameL.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(nameL)

        statusL.font = .systemFont(ofSize: 12)
        statusL.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(statusL)

        toggleSwitch.onTintColor = UIColor(red: 0, green: 0.78, blue: 0.4, alpha: 1)
        toggleSwitch.tintColor = UIColor(white: 1, alpha: 0.2)
        toggleSwitch.translatesAutoresizingMaskIntoConstraints = false
        toggleSwitch.isUserInteractionEnabled = false // 卡片点击统一处理
        container.addSubview(toggleSwitch)

        NSLayoutConstraint.activate([
            iconL.topAnchor.constraint(equalTo: container.topAnchor, constant: 16),
            iconL.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            iconL.widthAnchor.constraint(equalToConstant: 36),
            iconL.heightAnchor.constraint(equalToConstant: 36),

            toggleSwitch.topAnchor.constraint(equalTo: container.topAnchor, constant: 16),
            toggleSwitch.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),

            nameL.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -36),
            nameL.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            nameL.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),

            statusL.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -14),
            statusL.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            statusL.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }

    func set(entity: HAEntityModel) {
        let d = entity.entityId.split(separator: ".").first.map(String.init) ?? ""
        let on = isOn(entity)
        iconL.text = iconForDomain(d)
        nameL.text = friendlyName(entity)
        statusL.textColor = on ? UIColor(red: 0, green: 0.78, blue: 0.4, alpha: 0.7) : UIColor(white: 0.4, alpha: 1)
        statusL.text = on ? "On" : "Off"
        toggleSwitch.isOn = on

        if on {
            container.backgroundColor = UIColor(red: 1, green: 0.58, blue: 0, alpha: 0.15)
            container.layer.borderColor = UIColor(red: 1, green: 0.58, blue: 0, alpha: 0.3).cgColor
            statusL.textColor = UIColor(red: 1, green: 0.58, blue: 0, alpha: 1)
        } else {
            container.backgroundColor = UIColor(white: 1, alpha: 0.06)
            container.layer.borderColor = UIColor(white: 1, alpha: 0.12).cgColor
        }
    }
}

// MARK: - 场景卡片

class SceneCard: UIView {
    private let container = GlassView()
    private let iconC = UIView()
    private let iconL = UILabel()
    private let nameL = UILabel()

    init(name: String, icon: String, bgColor: UIColor) {
        super.init(frame: .zero)
        addSubview(container)
        container.translatesAutoresizingMaskIntoConstraints = false
        container.layer.cornerRadius = 20
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: topAnchor),
            container.bottomAnchor.constraint(equalTo: bottomAnchor),
            container.leadingAnchor.constraint(equalTo: leadingAnchor),
            container.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])

        iconC.backgroundColor = bgColor
        iconC.layer.cornerRadius = 24
        iconC.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(iconC)

        iconL.text = icon
        iconL.font = .systemFont(ofSize: 22)
        iconL.translatesAutoresizingMaskIntoConstraints = false
        iconC.addSubview(iconL)

        nameL.text = name
        nameL.font = .systemFont(ofSize: 13, weight: .semibold)
        nameL.textColor = UIColor(white: 0.85, alpha: 1)
        nameL.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(nameL)

        NSLayoutConstraint.activate([
            iconC.topAnchor.constraint(equalTo: container.topAnchor, constant: 16),
            iconC.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            iconC.widthAnchor.constraint(equalToConstant: 48),
            iconC.heightAnchor.constraint(equalToConstant: 48),

            iconL.centerXAnchor.constraint(equalTo: iconC.centerXAnchor),
            iconL.centerYAnchor.constraint(equalTo: iconC.centerYAnchor),

            nameL.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -16),
            nameL.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            nameL.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
}

// MARK: - 调光弹窗

class LightControlPopup: UIViewController {
    private let card: CardModel
    private let config: HAConfig
    private let onDismiss: () -> Void
    private let slider = UISlider()
    private let pctL = UILabel()

    init(card: CardModel, config: HAConfig, onDismiss: @escaping () -> Void) {
        self.card = card; self.config = config; self.onDismiss = onDismiss
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.4)

        let sheet = UIView()
        sheet.backgroundColor = UIColor(white: 0.08, alpha: 0.95)
        sheet.layer.cornerRadius = 28
        sheet.layer.borderWidth = 0.5
        sheet.layer.borderColor = UIColor(white: 1, alpha: 0.1).cgColor
        sheet.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sheet)

        let iconL = UILabel()
        iconL.text = "💡"
        iconL.font = .systemFont(ofSize: 36)
        iconL.textAlignment = .center
        iconL.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(iconL)

        let nameL = UILabel()
        nameL.text = card.name
        nameL.font = .systemFont(ofSize: 20, weight: .semibold)
        nameL.textColor = .white
        nameL.textAlignment = .center
        nameL.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(nameL)

        let val = Float(card.brightness ?? 255) / 255.0 * 100
        pctL.text = "\(Int(val))%"
        pctL.font = .systemFont(ofSize: 48, weight: .bold)
        pctL.textColor = UIColor(red: 1, green: 0.58, blue: 0, alpha: 1)
        pctL.textAlignment = .center
        pctL.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(pctL)

        slider.minimumValue = 0
        slider.maximumValue = 100
        slider.value = val
        slider.tintColor = UIColor(red: 1, green: 0.58, blue: 0, alpha: 1)
        slider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)
        slider.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(slider)

        let closeBtn = UIButton(type: .system)
        closeBtn.setTitle("关闭", for: .normal)
        closeBtn.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        closeBtn.setTitleColor(UIColor(red: 1, green: 0.58, blue: 0, alpha: 1), for: .normal)
        closeBtn.backgroundColor = UIColor(white: 1, alpha: 0.08)
        closeBtn.layer.cornerRadius = 14
        closeBtn.addTarget(self, action: #selector(closeTap), for: .touchUpInside)
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(closeBtn)

        NSLayoutConstraint.activate([
            sheet.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            sheet.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            sheet.widthAnchor.constraint(equalToConstant: 300),

            iconL.topAnchor.constraint(equalTo: sheet.topAnchor, constant: 28),
            iconL.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),

            nameL.topAnchor.constraint(equalTo: iconL.bottomAnchor, constant: 12),
            nameL.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),

            pctL.topAnchor.constraint(equalTo: nameL.bottomAnchor, constant: 24),
            pctL.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),

            slider.topAnchor.constraint(equalTo: pctL.bottomAnchor, constant: 12),
            slider.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 24),
            slider.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -24),

            closeBtn.topAnchor.constraint(equalTo: slider.bottomAnchor, constant: 24),
            closeBtn.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),
            closeBtn.widthAnchor.constraint(equalToConstant: 200),
            closeBtn.heightAnchor.constraint(equalToConstant: 44),
            closeBtn.bottomAnchor.constraint(equalTo: sheet.bottomAnchor, constant: -20),
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(closeTap))
        view.addGestureRecognizer(tap)
    }

    @objc private func sliderChanged() {
        let pct = Int(slider.value)
        pctL.text = "\(pct)%"
        sendBrightness(Int(slider.value * 255 / 100))
    }

    private var pendingBrightness = false
    private func sendBrightness(_ v: Int) {
        guard !pendingBrightness else { return }
        pendingBrightness = true
        let eid = card.id
        let d = eid.split(separator: ".").first.map(String.init) ?? "light"
        var urlStr = config.baseURL.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !urlStr.hasPrefix("http") { urlStr = "http://" + urlStr }
        guard let u = URL(string: "\(urlStr)/api/services/\(d)/turn_on") else { return }
        var r = URLRequest(url: u); r.httpMethod = "POST"
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["entity_id": eid, "brightness": v]
        r.httpBody = try? JSONSerialization.data(withJSONObject: body)
        r.timeoutInterval = 5
        let dlg = SelfCertDelegate()
        URLSession(configuration: .default, delegate: dlg, delegateQueue: nil)
            .dataTask(with: r) { [weak self] _, _, _ in
                DispatchQueue.main.async { self?.pendingBrightness = false }
            }.resume()
    }

    @objc private func closeTap() {
        dismiss(animated: true) { [onDismiss] in onDismiss() }
    }
}
