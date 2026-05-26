import UIKit

// MARK: - Color palette
let bgCream = UIColor(red: 0.96, green: 0.95, blue: 0.94, alpha: 1.0)       // #F5F3EF
let accentOrange = UIColor(red: 1.0, green: 0.74, blue: 0.50, alpha: 1.0)    // #ffbd7f
let darkSurface = UIColor(red: 0.05, green: 0.055, blue: 0.07, alpha: 1.0)    // #0d0e12
let darkGlass = UIColor(red: 0.07, green: 0.08, blue: 0.10, alpha: 0.85)     // dark glass
let textPrimary = UIColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1.0)       // #1A1A1A
let textSecondary = UIColor(red: 0.4, green: 0.4, blue: 0.4, alpha: 1.0)
let whiteGlass = UIColor(white: 1, alpha: 0.08)
let borderSubtle = UIColor(white: 1, alpha: 0.08)

// MARK: - Helpers
func domainOf(_ eid: String) -> String { String(eid.split(separator: ".").first ?? "") }

func iconFor(_ d: String) -> String {
    switch d {
    case "light": return "💡"; case "switch": return "⚡"; case "fan": return "🌀"
    case "cover": return "🪟"; case "lock": return "🔒"; case "media_player": return "📺"
    case "sensor": return "📊"; case "binary_sensor": return "🔔"; case "climate": return "🌡"
    case "vacuum": return "🦾"; case "humidifier": return "💧"; case "person","device_tracker": return "👤"
    default: return "⚙"
    }
}

func fName(_ e: HAEntityModel) -> String { (e.attributes?["friendly_name"]?.value as? String) ?? e.entityId }
func isOn(_ e: HAEntityModel) -> Bool { ["on","open","unlocked","playing","home"].contains(e.state) }

// MARK: - Glass Card (dark glass)
class DarkGlassView: UIView {
    init() {
        super.init(frame: .zero)
        backgroundColor = UIColor(red: 0.08, green: 0.082, blue: 0.10, alpha: 0.85)
        layer.borderColor = UIColor(white: 1, alpha: 0.08).cgColor
        layer.borderWidth = 1
        layer.cornerRadius = 16
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.3
        layer.shadowOffset = CGSize(width: 0, height: 8)
        layer.shadowRadius = 24
    }
    required init?(coder: NSCoder) { fatalError() }
}

// MARK: - Gold Accent Card
class GoldActiveCard: UIView {
    private let gradientLayer = CAGradientLayer()
    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 16; clipsToBounds = true
        gradientLayer.startPoint = CGPoint(x: 0, y: 0)
        gradientLayer.endPoint = CGPoint(x: 1, y: 1)
        gradientLayer.cornerRadius = 16
        layer.addSublayer(gradientLayer)
    }
    required init?(coder: NSCoder) { fatalError() }
    func setActive() {
        gradientLayer.colors = [
            UIColor(red: 1, green: 0.74, blue: 0.5, alpha: 0.12).cgColor,
            UIColor(red: 1, green: 0.74, blue: 0.5, alpha: 0.03).cgColor,
        ]
        gradientLayer.frame = bounds
        layer.borderColor = accentOrange.withAlphaComponent(0.35).cgColor
        layer.borderWidth = 1
        layer.shadowColor = accentOrange.cgColor
        layer.shadowOpacity = 0.12
        layer.shadowRadius = 16
        layer.shadowOffset = .zero
    }
    func setInactive() {
        gradientLayer.colors = [UIColor.clear.cgColor, UIColor.clear.cgColor]
        layer.borderColor = UIColor(white: 1, alpha: 0.06).cgColor
        layer.borderWidth = 1
        layer.shadowOpacity = 0
    }
    override func layoutSubviews() { super.layoutSubviews(); gradientLayer.frame = bounds }
}

// MARK: - HA Device Card (dark glass, gold accent when on)
class AnthologyCard: UIView {
    let iconL = UILabel()
    let nameL = UILabel()
    let statusL = UILabel()
    var entityId: String = ""
    private let bg = DarkGlassView()
    private let goldBg = GoldActiveCard()

    override init(frame: CGRect) {
        super.init(frame: frame)
        bg.isUserInteractionEnabled = false
        goldBg.isUserInteractionEnabled = false
        addSubview(bg); addSubview(goldBg)
        bg.translatesAutoresizingMaskIntoConstraints = false
        goldBg.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            bg.topAnchor.constraint(equalTo: topAnchor),
            bg.bottomAnchor.constraint(equalTo: bottomAnchor),
            bg.leadingAnchor.constraint(equalTo: leadingAnchor),
            bg.trailingAnchor.constraint(equalTo: trailingAnchor),
            goldBg.topAnchor.constraint(equalTo: topAnchor),
            goldBg.bottomAnchor.constraint(equalTo: bottomAnchor),
            goldBg.leadingAnchor.constraint(equalTo: leadingAnchor),
            goldBg.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])

        iconL.font = .systemFont(ofSize: 26)
        iconL.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconL)

        nameL.font = .systemFont(ofSize: 13, weight: .bold)
        nameL.textColor = UIColor(white: 0.9, alpha: 1)
        nameL.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nameL)

        statusL.font = .systemFont(ofSize: 11)
        statusL.translatesAutoresizingMaskIntoConstraints = false
        addSubview(statusL)

        NSLayoutConstraint.activate([
            iconL.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            iconL.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            iconL.widthAnchor.constraint(equalToConstant: 32),
            iconL.heightAnchor.constraint(equalToConstant: 32),

            nameL.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -28),
            nameL.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            nameL.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),

            statusL.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            statusL.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            statusL.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }

    func set(entity: HAEntityModel) {
        entityId = entity.entityId
        let on = isOn(entity)
        iconL.text = iconFor(domainOf(entity.entityId))
        nameL.text = fName(entity)
        if on {
            goldBg.setActive()
            statusL.textColor = accentOrange
            statusL.text = "运行中 • Active"
        } else {
            goldBg.setInactive()
            statusL.textColor = UIColor(white: 0.4, alpha: 1)
            statusL.text = "已断电 • Standby"
        }
    }
}

// MARK: - Scene Card
class AnthologySceneCard: UIView {
    init(name: String, icon: String, subtitle: String) {
        super.init(frame: .zero)
        let bg = DarkGlassView()
        bg.layer.cornerRadius = 12
        addSubview(bg)
        bg.translatesAutoresizingMaskIntoConstraints = false

        let iconC = UIView()
        iconC.backgroundColor = whiteGlass
        iconC.layer.cornerRadius = 20
        iconC.layer.borderWidth = 0.5
        iconC.layer.borderColor = UIColor(white: 1, alpha: 0.1).cgColor
        iconC.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconC)

        let iconL = UILabel()
        iconL.text = icon
        iconL.font = .systemFont(ofSize: 20)
        iconL.translatesAutoresizingMaskIntoConstraints = false
        iconC.addSubview(iconL)

        let nameL = UILabel()
        nameL.text = name
        nameL.font = .systemFont(ofSize: 12, weight: .bold)
        nameL.textColor = UIColor(white: 0.9, alpha: 1)
        nameL.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nameL)

        let subL = UILabel()
        subL.text = subtitle
        subL.font = .systemFont(ofSize: 10)
        subL.textColor = UIColor(white: 0.5, alpha: 1)
        subL.numberOfLines = 2
        subL.translatesAutoresizingMaskIntoConstraints = false
        addSubview(subL)

        NSLayoutConstraint.activate([
            bg.topAnchor.constraint(equalTo: topAnchor),
            bg.bottomAnchor.constraint(equalTo: bottomAnchor),
            bg.leadingAnchor.constraint(equalTo: leadingAnchor),
            bg.trailingAnchor.constraint(equalTo: trailingAnchor),

            iconC.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            iconC.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            iconC.widthAnchor.constraint(equalToConstant: 40),
            iconC.heightAnchor.constraint(equalToConstant: 40),

            iconL.centerXAnchor.constraint(equalTo: iconC.centerXAnchor),
            iconL.centerYAnchor.constraint(equalTo: iconC.centerYAnchor),

            nameL.bottomAnchor.constraint(equalTo: subL.topAnchor, constant: -2),
            nameL.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            nameL.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),

            subL.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            subL.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            subL.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
}

// MARK: - Light Popup (亮度 + 色温)

class AnthologyLightPopup: UIViewController {
    private let entity: HAEntityModel
    private let config: HAConfig
    private let onDismiss: () -> Void
    private let slider = UISlider()
    private let ctSlider = UISlider()
    private let pctL = UILabel()
    private let ctLabel = UILabel()
    private let nameL = UILabel()
    private var pending = false

    // 色温条目
    private let ctTrack = UIView()
    private let ctThumb = UIView()

    init(entity: HAEntityModel, config: HAConfig, onDismiss: @escaping () -> Void) {
        self.entity = entity; self.config = config; self.onDismiss = onDismiss
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.5)

        let sheet = DarkGlassView()
        sheet.layer.cornerRadius = 24
        sheet.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sheet)

        let titleL = UILabel()
        titleL.text = "🔆 灯光精细调节"
        titleL.font = .systemFont(ofSize: 11, weight: .bold)
        titleL.textColor = accentOrange
        titleL.textAlignment = .center
        titleL.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(titleL)

        nameL.text = fName(entity)
        nameL.font = .systemFont(ofSize: 18, weight: .bold)
        nameL.textColor = UIColor(white: 0.9, alpha: 1)
        nameL.textAlignment = .center
        nameL.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(nameL)

        let bri = entity.attributes?["brightness"]?.value as? Double ?? 255
        let pct = Int(bri * 100 / 255)
        pctL.text = "\(pct)%"
        pctL.font = .systemFont(ofSize: 48, weight: .bold)
        pctL.textColor = accentOrange
        pctL.textAlignment = .center
        pctL.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(pctL)

        // 亮度标签
        let briLabel = UILabel()
        briLabel.text = "亮度"
        briLabel.font = .systemFont(ofSize: 10, weight: .bold)
        briLabel.textColor = UIColor(white: 0.4, alpha: 1)
        briLabel.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(briLabel)

        slider.minimumValue = 1
        slider.maximumValue = 100
        slider.value = Float(pct)
        slider.tintColor = accentOrange
        slider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)
        slider.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(slider)

        // 色温区域
        let ctHeader = UILabel()
        ctHeader.text = "照明色度 (K)"
        ctHeader.font = .systemFont(ofSize: 10, weight: .bold)
        ctHeader.textColor = UIColor(white: 0.4, alpha: 1)
        ctHeader.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(ctHeader)

        // 色温渐变条
        ctTrack.layer.cornerRadius = 12
        ctTrack.clipsToBounds = true
        ctTrack.backgroundColor = UIColor(white: 0.15, alpha: 1)
        ctTrack.layer.borderWidth = 0.5
        ctTrack.layer.borderColor = UIColor(white: 1, alpha: 0.08).cgColor
        ctTrack.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(ctTrack)

        // 色温渐变层
        let grad = CAGradientLayer()
        grad.colors = [
            UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1).cgColor,   // 暖光
            UIColor(red: 1, green: 0.9, blue: 0.7, alpha: 1).cgColor,   // 暖白
            UIColor(red: 0.85, green: 0.85, blue: 0.95, alpha: 1).cgColor, // 冷白
            UIColor(red: 0.6, green: 0.7, blue: 1, alpha: 1).cgColor,   // 冷蓝
        ]
        grad.startPoint = CGPoint(x: 0, y: 0.5)
        grad.endPoint = CGPoint(x: 1, y: 0.5)
        ctTrack.layer.addSublayer(grad)

        // 色温滑块
        ctSlider.minimumValue = 153  // ~6500K (cold)
        ctSlider.maximumValue = 500  // ~2000K (warm)
        let currentCT = entity.attributes?["color_temp"]?.value as? Double ?? 370
        ctSlider.value = Float(currentCT)
        ctSlider.tintColor = .clear
        ctSlider.maximumTrackTintColor = .clear
        ctSlider.minimumTrackTintColor = .clear
        ctSlider.addTarget(self, action: #selector(ctChanged), for: .valueChanged)
        ctSlider.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(ctSlider)

        ctLabel.text = "\(Int(currentCT)) K"
        ctLabel.font = .systemFont(ofSize: 11, weight: .bold)
        ctLabel.textColor = UIColor(white: 0.5, alpha: 1)
        ctLabel.textAlignment = .center
        ctLabel.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(ctLabel)

        // 色温标签
        let wLabel = UILabel()
        wLabel.text = "暖光"
        wLabel.font = .systemFont(ofSize: 8)
        wLabel.textColor = UIColor(white: 0.3, alpha: 1)
        wLabel.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(wLabel)
        let cLabel = UILabel()
        cLabel.text = "冷蓝"
        cLabel.font = .systemFont(ofSize: 8)
        cLabel.textColor = UIColor(white: 0.3, alpha: 1)
        cLabel.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(cLabel)

        let doneBtn = UIButton(type: .system)
        doneBtn.setTitle("✓ 完成调节", for: .normal)
        doneBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        doneBtn.setTitleColor(.black, for: .normal)
        doneBtn.backgroundColor = accentOrange
        doneBtn.layer.cornerRadius = 12
        doneBtn.addTarget(self, action: #selector(closeTap), for: .touchUpInside)
        doneBtn.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(doneBtn)

        let offBtn = UIButton(type: .system)
        offBtn.setTitle("关闭灯光", for: .normal)
        offBtn.titleLabel?.font = .systemFont(ofSize: 12)
        offBtn.setTitleColor(UIColor(white: 0.5, alpha: 1), for: .normal)
        offBtn.addTarget(self, action: #selector(turnOffTap), for: .touchUpInside)
        offBtn.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(offBtn)

        NSLayoutConstraint.activate([
            sheet.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            sheet.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            sheet.widthAnchor.constraint(equalToConstant: 300),

            titleL.topAnchor.constraint(equalTo: sheet.topAnchor, constant: 20),
            titleL.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),

            nameL.topAnchor.constraint(equalTo: titleL.bottomAnchor, constant: 8),
            nameL.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),

            pctL.topAnchor.constraint(equalTo: nameL.bottomAnchor, constant: 16),
            pctL.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),

            briLabel.topAnchor.constraint(equalTo: pctL.bottomAnchor, constant: 12),
            briLabel.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 24),

            slider.topAnchor.constraint(equalTo: briLabel.bottomAnchor, constant: 4),
            slider.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 24),
            slider.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -24),

            ctHeader.topAnchor.constraint(equalTo: slider.bottomAnchor, constant: 16),
            ctHeader.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 24),

            ctTrack.topAnchor.constraint(equalTo: ctHeader.bottomAnchor, constant: 6),
            ctTrack.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 24),
            ctTrack.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -24),
            ctTrack.heightAnchor.constraint(equalToConstant: 28),

            ctSlider.topAnchor.constraint(equalTo: ctTrack.topAnchor, constant: -4),
            ctSlider.leadingAnchor.constraint(equalTo: ctTrack.leadingAnchor),
            ctSlider.trailingAnchor.constraint(equalTo: ctTrack.trailingAnchor),
            ctSlider.heightAnchor.constraint(equalToConstant: 36),

            ctLabel.topAnchor.constraint(equalTo: ctTrack.bottomAnchor, constant: 4),
            ctLabel.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),

            wLabel.topAnchor.constraint(equalTo: ctLabel.bottomAnchor),
            wLabel.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 26),
            cLabel.topAnchor.constraint(equalTo: ctLabel.bottomAnchor),
            cLabel.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -26),

            offBtn.topAnchor.constraint(equalTo: wLabel.bottomAnchor, constant: 16),
            offBtn.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),

            doneBtn.topAnchor.constraint(equalTo: offBtn.bottomAnchor, constant: 6),
            doneBtn.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),
            doneBtn.widthAnchor.constraint(equalToConstant: 200),
            doneBtn.heightAnchor.constraint(equalToConstant: 44),
            doneBtn.bottomAnchor.constraint(equalTo: sheet.bottomAnchor, constant: -20),
        ])

        // 色温渐变层 frame
        DispatchQueue.main.async {
            grad.frame = self.ctTrack.bounds
        }

        let tap = UITapGestureRecognizer(target: self, action: #selector(closeTap))
        view.addGestureRecognizer(tap)
    }

    @objc private func sliderChanged() {
        pctL.text = "\(Int(slider.value))%"
        sendUpdate()
    }

    @objc private func ctChanged() {
        ctLabel.text = "\(Int(ctSlider.value)) K"
        sendUpdate()
    }

    private func sendUpdate() {
        guard !pending else { return }
        pending = true
        let bri = Int(slider.value * 255 / 100)
        let ct = Int(ctSlider.value)
        let eid = entity.entityId
        let d = domainOf(eid)
        let u = URL(string: "\(cleanedBase(config.baseURL))/api/services/\(d)/turn_on")!
        var r = URLRequest(url: u); r.httpMethod = "POST"
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["entity_id": eid, "brightness": bri, "color_temp": ct])
        r.timeoutInterval = 5
        URLSession(configuration: .default, delegate: SelfCertDelegate(), delegateQueue: nil)
            .dataTask(with: r) { [weak self] _, _, _ in
                DispatchQueue.main.async { self?.pending = false }
            }.resume()
    }

    @objc private func turnOffTap() {
        let eid = entity.entityId
        let d = domainOf(eid)
        let u = URL(string: "\(cleanedBase(config.baseURL))/api/services/\(d)/turn_off")!
        var r = URLRequest(url: u); r.httpMethod = "POST"
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["entity_id": eid])
        r.timeoutInterval = 5
        URLSession(configuration: .default, delegate: SelfCertDelegate(), delegateQueue: nil)
            .dataTask(with: r) { [weak self] _, _, _ in
                DispatchQueue.main.async {
                    self?.dismiss(animated: true) { [weak self] in self?.onDismiss() }
                }
            }.resume()
    }

    @objc private func closeTap() {
        dismiss(animated: true) { [onDismiss] in onDismiss() }
    }
}

// MARK: - Dash Device Picker

class DashDevicePickerVC: UIViewController, UITableViewDataSource, UITableViewDelegate {

    private let entities: [HAEntityModel]
    private let selected: Set<String>
    private let onToggle: (String) -> Void
    private var currentSelected: Set<String>

    init(entities: [HAEntityModel], selected: Set<String>, onToggle: @escaping (String) -> Void) {
        self.entities = entities
        self.selected = selected
        self.currentSelected = selected
        self.onToggle = onToggle
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .formSheet
        preferredContentSize = CGSize(width: 400, height: 500)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.08, alpha: 1)

        let titleL = UILabel()
        titleL.text = "选择仪表盘设备"
        titleL.font = .systemFont(ofSize: 18, weight: .bold)
        titleL.textColor = UIColor(white: 0.9, alpha: 1)
        titleL.textAlignment = .center
        titleL.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleL)

        let table = UITableView(frame: .zero, style: .plain)
        table.backgroundColor = .clear
        table.separatorColor = UIColor(white: 0.2, alpha: 1)
        table.dataSource = self
        table.delegate = self
        table.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        table.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(table)

        let doneBtn = UIButton(type: .system)
        doneBtn.setTitle("完成", for: .normal)
        doneBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        doneBtn.setTitleColor(accentOrange, for: .normal)
        doneBtn.addTarget(self, action: #selector(dismissPicker), for: .touchUpInside)
        doneBtn.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(doneBtn)

        NSLayoutConstraint.activate([
            titleL.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            titleL.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            titleL.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            table.topAnchor.constraint(equalTo: titleL.bottomAnchor, constant: 12),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: doneBtn.topAnchor, constant: -12),

            doneBtn.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            doneBtn.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        ])
    }

    @objc private func dismissPicker() { dismiss(animated: true) }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { entities.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let e = entities[indexPath.row]
        let isSel = currentSelected.contains(e.entityId)
        cell.backgroundColor = UIColor(white: 0.1, alpha: 1)
        cell.textLabel?.textColor = isSel ? accentOrange : UIColor(white: 0.7, alpha: 1)
        cell.textLabel?.font = .systemFont(ofSize: 14)
        cell.textLabel?.text = "\(fName(e))  [\(domainOf(e.entityId))]"
        cell.accessoryType = isSel ? .checkmark : .none
        cell.tintColor = accentOrange
        cell.selectionStyle = .none
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let eid = entities[indexPath.row].entityId
        if currentSelected.contains(eid) { currentSelected.remove(eid) }
        else { currentSelected.insert(eid) }
        onToggle(eid)
        tableView.reloadRows(at: [indexPath], with: .none)
    }
}

// MARK: - URL helper
func cleanedBase(_ url: String) -> String {
    var u = url.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    if !u.hasPrefix("http") { u = "http://" + u }
    return u
}
