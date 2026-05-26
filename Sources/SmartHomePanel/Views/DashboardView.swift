import UIKit

struct HAEntityModel: Codable {
    let entityId: String; let state: String; let attributes: [String: AnyCodable]?
    enum CodingKeys: String, CodingKey {
        case entityId = "entity_id"; case state; case attributes
    }
}
struct AnyCodable: Codable {
    let value: Any
    init(_ v: Any) { self.value = v }
    init(from d: Decoder) throws {
        let c = try d.singleValueContainer()
        if let v = try? c.decode(Int.self) { value = v }
        else if let v = try? c.decode(Double.self) { value = v }
        else if let v = try? c.decode(Bool.self) { value = v }
        else if let v = try? c.decode(String.self) { value = v }
        else if let v = try? c.decode([AnyCodable].self) { value = v.map { $0.value } }
        else if let v = try? c.decode([String: AnyCodable].self) { value = v.mapValues { $0.value } }
        else { value = "" }
    }
    func encode(to e: Encoder) throws {
        var c = e.singleValueContainer()
        if let v = value as? Int { try c.encode(v) }
        else if let v = value as? Double { try c.encode(v) }
        else if let v = value as? Bool { try c.encode(v) }
        else if let v = value as? String { try c.encode(v) }
        else { try c.encode("") }
    }
}

struct CardModel {
    let id: String; let name: String; let domain: String; let state: String
    let isOn: Bool; let detail: String; let icon: String; let accent: UIColor
    let isTogglable: Bool
    let brightness: Int?

    static func build(from e: HAEntityModel) -> CardModel {
        let d = e.entityId.split(separator: ".").first.map(String.init) ?? ""
        let n = e.attributes?["friendly_name"]?.value as? String ?? e.entityId
        let on = e.state == "on" || e.state == "open" || e.state == "unlocked"
        var detail = ""
        if let t = e.attributes?["current_temperature"]?.value as? Double { detail = "\(Int(t))°C" }
        else if let t = e.attributes?["temperature"]?.value as? Double { detail = "\(Int(t))°" }
        else if let h = e.attributes?["humidity"]?.value as? Double { detail = "\(Int(h))%" }
        else if let lx = e.attributes?["illuminance"]?.value as? Double { detail = "\(Int(lx)) lx" }
        else if let b = e.attributes?["brightness"]?.value as? Double, d == "light" { detail = "\(Int(b * 100 / 255))%" }
        else if let w = e.attributes?["power"]?.value as? Double, w > 0 { detail = "\(Int(w))W" }
        else if d == "binary_sensor" { detail = e.state == "on" ? "检测到" : "正常" }
        else if e.state == "home" { detail = "在家" } else if e.state == "not_home" { detail = "外出" }
        else if e.state == "unlocked" { detail = "已开" } else if e.state == "locked" { detail = "已锁" }
        else if d == "vacuum" { detail = e.state == "docked" ? "充电" : e.state }
        else if !on && ["light","switch","fan","cover"].contains(d) { detail = "关闭" }
                let bri = e.attributes?["brightness"]?.value as? Int
        return CardModel(id: e.entityId, name: n, domain: d, state: e.state, isOn: on,
                         detail: detail, icon: Self.icon(d, on), accent: Self.accent(d, on),
                         isTogglable: ["light","switch","fan","cover","lock","media_player","vacuum"].contains(d), brightness: bri)
    }
    static func icon(_ d: String, _ on: Bool) -> String {
        switch d {
        case "light": return "\u{1F4A1}"; case "switch": return "\u{26A1}"
        case "fan": return "\u{1F4A8}"; case "cover": return "\u{1F3E0}"
        case "lock": return on ? "\u{1F513}" : "\u{1F512}"
        case "climate": return "\u{1F321}"; case "media_player": return "\u{1F4FA}"
        case "sensor": return "\u{1F4CA}"; case "binary_sensor": return "\u{1F514}"
        case "vacuum": return "\u{1F9F9}"; case "humidifier": return "\u{1F4A7}"
        case "person","device_tracker": return "\u{1F464}"
        case "alarm_control_panel": return "\u{1F6E1}"
        default: return "\u{2699}"
        }
    }
    static func accent(_ d: String, _ on: Bool) -> UIColor {
        if !on { return UIColor(white: 0.35, alpha: 1) }
        switch d {
        case "light": return UIColor(red: 1, green: 0.84, blue: 0.2, alpha: 1)
        case "fan": return UIColor(red: 0, green: 0.68, blue: 1, alpha: 1)
        case "cover": return UIColor(red: 0.3, green: 0.8, blue: 0.35, alpha: 1)
        case "lock": return UIColor(red: 0.2, green: 0.85, blue: 0.2, alpha: 1)
        case "media_player": return UIColor(red: 1, green: 0.3, blue: 0.6, alpha: 1)
        case "switch": return UIColor(red: 0.4, green: 0.7, blue: 1, alpha: 1)
        default: return UIColor(red: 0, green: 0.78, blue: 0.78, alpha: 1)
        }
    }
}

struct CustomGroup: Codable {
    var name: String; var deviceIds: [String]
    static func load() -> [CustomGroup] {
        guard let d = UserDefaults.standard.data(forKey: "haGroups"),
              let g = try? JSONDecoder().decode([CustomGroup].self, from: d) else { return [] }
        return g
    }
    static func save(_ g: [CustomGroup]) {
        if let d = try? JSONEncoder().encode(g) { UserDefaults.standard.set(d, forKey: "haGroups") }
    }
}

// MARK: - HAViewController

class HAViewController: UIViewController {
    private let config: HAConfig
    private var allCards: [String: CardModel] = [:]
    private var groups: [CustomGroup] = []
    private var selectedTab = 0
    private var currentCards: [CardModel] = []
    private var pending = Set<String>()
    private let cv: UICollectionView
    private let topBar = UIView()
    private let tabBar = UIScrollView()
    private let tabStack = UIStackView()
    private let spinner = UIActivityIndicatorView(style: .white)
    private let statusBtn = UIButton(type: .system)

    init(config: HAConfig) {
        self.config = config
        let l = UICollectionViewFlowLayout()
        l.minimumInteritemSpacing = 12; l.minimumLineSpacing = 12
        cv = UICollectionView(frame: .zero, collectionViewLayout: l)
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.04, green: 0.04, blue: 0.06, alpha: 1)
        groups = CustomGroup.load()
        setupTopBar(); setupCV(); loadEntities()
        Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.loadEntities()
        }
    }

    private func setupTopBar() {
        topBar.backgroundColor = UIColor(red: 0.06, green: 0.06, blue: 0.1, alpha: 1)
        topBar.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(topBar)

        let title = UILabel(); title.text = "\u{1F3E0} 智能家居"
        title.font = .systemFont(ofSize: 17, weight: .semibold)
        title.textColor = .white; title.translatesAutoresizingMaskIntoConstraints = false
        topBar.addSubview(title)

        spinner.hidesWhenStopped = true; spinner.translatesAutoresizingMaskIntoConstraints = false
        topBar.addSubview(spinner)

        statusBtn.titleLabel?.font = .systemFont(ofSize: 11, weight: .medium)
        statusBtn.translatesAutoresizingMaskIntoConstraints = false
        statusBtn.isUserInteractionEnabled = false; topBar.addSubview(statusBtn)

        let webBtn = UIButton(type: .system)
        webBtn.setTitle("前端", for: .normal)
        webBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        webBtn.setTitleColor(UIColor(red: 0.3, green: 0.7, blue: 1, alpha: 1), for: .normal)
        webBtn.translatesAutoresizingMaskIntoConstraints = false
        webBtn.addTarget(self, action: #selector(openWebUI), for: .touchUpInside)
        topBar.addSubview(webBtn)

        let editBtn = UIButton(type: .system)
        editBtn.setTitle("房间", for: .normal)
        editBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        editBtn.setTitleColor(UIColor(red: 0, green: 0.78, blue: 0.78, alpha: 1), for: .normal)
        editBtn.translatesAutoresizingMaskIntoConstraints = false
        editBtn.addTarget(self, action: #selector(showEditor), for: .touchUpInside)
        topBar.addSubview(editBtn)

        let quitBtn = UIButton(type: .system)
        quitBtn.setTitle("\u{23FB}", for: .normal)
        quitBtn.setTitleColor(UIColor(white: 0.35, alpha: 1), for: .normal)
        quitBtn.titleLabel?.font = .systemFont(ofSize: 22)
        quitBtn.translatesAutoresizingMaskIntoConstraints = false
        quitBtn.addTarget(self, action: #selector(quit), for: .touchUpInside)
        topBar.addSubview(quitBtn)

        tabBar.showsHorizontalScrollIndicator = false; tabBar.translatesAutoresizingMaskIntoConstraints = false
        tabBar.backgroundColor = UIColor(red: 0.06, green: 0.06, blue: 0.1, alpha: 1)
        topBar.addSubview(tabBar)

        tabStack.axis = .horizontal; tabStack.spacing = 4; tabStack.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(tabStack)

        let sep = UIView(); sep.backgroundColor = UIColor(white: 0.12, alpha: 1)
        sep.translatesAutoresizingMaskIntoConstraints = false; topBar.addSubview(sep)

        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            title.topAnchor.constraint(equalTo: topBar.topAnchor, constant: 10),
            title.leadingAnchor.constraint(equalTo: topBar.leadingAnchor, constant: 16),
            spinner.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            spinner.leadingAnchor.constraint(equalTo: title.trailingAnchor, constant: 8),
            spinner.widthAnchor.constraint(equalToConstant: 14), spinner.heightAnchor.constraint(equalToConstant: 14),
            statusBtn.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            statusBtn.leadingAnchor.constraint(equalTo: spinner.trailingAnchor, constant: 4),
            webBtn.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            webBtn.trailingAnchor.constraint(equalTo: editBtn.leadingAnchor, constant: -8),
            editBtn.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            editBtn.trailingAnchor.constraint(equalTo: quitBtn.leadingAnchor, constant: -10),
            quitBtn.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            quitBtn.trailingAnchor.constraint(equalTo: topBar.trailingAnchor, constant: -16),

            tabBar.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 8),
            tabBar.leadingAnchor.constraint(equalTo: topBar.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: topBar.trailingAnchor),
            tabBar.heightAnchor.constraint(equalToConstant: 40),

            tabStack.topAnchor.constraint(equalTo: tabBar.topAnchor),
            tabStack.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),
            tabStack.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor, constant: 12),
            tabStack.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor, constant: -12),
            tabStack.heightAnchor.constraint(equalToConstant: 40),

            sep.topAnchor.constraint(equalTo: tabBar.bottomAnchor),
            sep.leadingAnchor.constraint(equalTo: topBar.leadingAnchor),
            sep.trailingAnchor.constraint(equalTo: topBar.trailingAnchor),
            sep.heightAnchor.constraint(equalToConstant: 0.5),
            topBar.bottomAnchor.constraint(equalTo: sep.bottomAnchor)
        ])
    }

    private func buildTabs() {
        tabStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        var tabLabels = ["全部"]
        for g in groups { if !g.deviceIds.isEmpty { tabLabels.append(g.name) } }
        for (i, label) in tabLabels.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(label, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 14, weight: i == selectedTab ? .semibold : .regular)
            btn.setTitleColor(i == selectedTab ? .white : UIColor(white: 0.5, alpha: 1), for: .normal)
            btn.backgroundColor = i == selectedTab ? UIColor(white: 0.18, alpha: 1) : .clear
            btn.layer.cornerRadius = 16; btn.contentEdgeInsets = UIEdgeInsets(top: 6, left: 16, bottom: 6, right: 16)
            btn.tag = i; btn.addTarget(self, action: #selector(selectTab(_:)), for: .touchUpInside)
            tabStack.addArrangedSubview(btn)
        }
        selectTabInner(selectedTab)
    }

    @objc private func selectTab(_ sender: UIButton) {
        selectedTab = sender.tag
        for v in tabStack.arrangedSubviews {
            guard let b = v as? UIButton else { continue }
            let active = b.tag == selectedTab
            b.titleLabel?.font = .systemFont(ofSize: 14, weight: active ? .semibold : .regular)
            b.setTitleColor(active ? .white : UIColor(white: 0.5, alpha: 1), for: .normal)
            b.backgroundColor = active ? UIColor(white: 0.18, alpha: 1) : .clear
        }
        selectTabInner(selectedTab)
    }

    private func selectTabInner(_ idx: Int) {
        if idx == 0 { currentCards = allCards.values.sorted { $0.name < $1.name } }
        else {
            let gi = idx - 1
            guard gi < groups.count else { return }
            currentCards = groups[gi].deviceIds.compactMap { allCards[$0] }
        }
        UIView.performWithoutAnimation { cv.reloadData() }
    }

    private func setupCV() {
        cv.backgroundColor = .clear; cv.translatesAutoresizingMaskIntoConstraints = false
        cv.delegate = self; cv.dataSource = self
        cv.register(CardCell.self, forCellWithReuseIdentifier: "c")
        cv.contentInset = UIEdgeInsets(top: 8, left: 16, bottom: 40, right: 16)
        view.addSubview(cv)
        NSLayoutConstraint.activate([
            cv.topAnchor.constraint(equalTo: topBar.bottomAnchor),
            cv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cv.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cv.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func loadEntities() {
        guard let u = URL(string: "\(config.baseURL)/api/states") else { return }
        var r = URLRequest(url: u)
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.timeoutInterval = 15
        spinner.startAnimating()
        statusBtn.setTitle("加载中...", for: .normal); statusBtn.setTitleColor(.gray, for: .normal)

        let dlg = SelfCertDelegate()
        let session = URLSession(configuration: .default, delegate: dlg, delegateQueue: nil)
        session.dataTask(with: r) { [weak self] data, _, error in
            DispatchQueue.main.async { self?.spinner.stopAnimating() }
            guard let d = data, error == nil else {
                DispatchQueue.main.async { self?.statusBtn.setTitle("离线", for: .normal); self?.statusBtn.setTitleColor(.orange, for: .normal) }
                return
            }
            do {
                let ms = try JSONDecoder().decode([HAEntityModel].self, from: d)
                var dict: [String: CardModel] = [:]
                let keep = Set(["light","switch","fan","cover","lock","sensor","binary_sensor","climate","media_player","person","device_tracker","vacuum","humidifier"])
                for m in ms {
                    let d = m.entityId.split(separator: ".").first.map(String.init) ?? ""
                    if keep.contains(d) { dict[m.entityId] = CardModel.build(from: m) }
                }
                DispatchQueue.main.async {
                    self?.allCards = dict; self?.groups = CustomGroup.load()
                    self?.buildTabs(); self?.selectTabInner(self?.selectedTab ?? 0)
                    self?.statusBtn.setTitle("共 \(dict.count) 台", for: .normal)
                    self?.statusBtn.setTitleColor(UIColor(red: 0, green: 0.78, blue: 0.78, alpha: 1), for: .normal)
                }
            } catch {
                DispatchQueue.main.async { self?.statusBtn.setTitle("解析失败", for: .normal); self?.statusBtn.setTitleColor(.orange, for: .normal) }
            }
        }.resume()
    }

    private func toggle(_ c: CardModel) {
        guard !pending.contains(c.id), c.isTogglable else { return }
        pending.insert(c.id)
        let svc = c.isOn ? "turn_off" : "turn_on"
        guard let u = URL(string: "\(config.baseURL)/api/services/\(c.domain)/\(svc)") else { return }
        var r = URLRequest(url: u); r.httpMethod = "POST"
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["entity_id": c.id])
        r.timeoutInterval = 10
        let dlg = SelfCertDelegate()
        URLSession(configuration: .default, delegate: dlg, delegateQueue: nil)
            .dataTask(with: r) { [weak self] _, _, _ in
                DispatchQueue.main.async { self?.pending.remove(c.id); self?.loadEntities() }
            }.resume()
    }

    @objc private func openWebUI() {
        let vc = WebViewController(config: config)
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    @objc private func showEditor() {
        let e = GroupEditorVC(groups: groups, allCards: allCards) { [weak self] ng in
            CustomGroup.save(ng); self?.groups = ng; self?.buildTabs()
        }
        let nav = UINavigationController(rootViewController: e)
        nav.modalPresentationStyle = .formSheet; present(nav, animated: true)
    }

    @objc private func quit() { dismiss(animated: true) }
}

// MARK: - Collection Delegate

extension HAViewController: UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    func collectionView(_ cv: UICollectionView, numberOfItemsInSection s: Int) -> Int { currentCards.count }
    func collectionView(_ cv: UICollectionView, cellForItemAt ip: IndexPath) -> UICollectionViewCell {
        let c = cv.dequeueReusableCell(withReuseIdentifier: "c", for: ip) as! CardCell
        c.configure(with: currentCards[ip.row]); return c
    }
    func collectionView(_ cv: UICollectionView, didSelectItemAt ip: IndexPath) {
        let c = currentCards[ip.row]
        if c.domain == "light" && c.isOn {
            let vc = LightControlVC(card: c, config: config) { [weak self] in
                self?.loadEntities()
            }
            present(vc, animated: true)
        } else if c.isTogglable {
            toggle(c)
        }
    }
    func collectionView(_ cv: UICollectionView, layout cvl: UICollectionViewLayout, sizeForItemAt ip: IndexPath) -> CGSize {
        let w = cv.bounds.width - 32
        let cols: CGFloat = w > 700 ? 3 : (w > 500 ? 2 : 1)
        return CGSize(width: floor((w - (cols - 1) * 12) / cols), height: 128)
    }
}

// MARK: - Card Cell

class CardCell: UICollectionViewCell {
    private let bg = UIView(); private let iconLbl = UILabel()
    private let iconWrap = UIView(); private let nameLbl = UILabel()
    private let detailLbl = UILabel(); private let dot = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.shadowColor = UIColor.black.cgColor
        contentView.layer.shadowOffset = CGSize(width: 0, height: 2)
        contentView.layer.shadowRadius = 8; contentView.layer.shadowOpacity = 0.3

        bg.layer.cornerRadius = 16; bg.clipsToBounds = true
        bg.translatesAutoresizingMaskIntoConstraints = false; contentView.addSubview(bg)

        iconWrap.layer.cornerRadius = 22; iconWrap.translatesAutoresizingMaskIntoConstraints = false; bg.addSubview(iconWrap)
        iconLbl.font = .systemFont(ofSize: 24); iconLbl.textAlignment = .center
        iconLbl.translatesAutoresizingMaskIntoConstraints = false; iconWrap.addSubview(iconLbl)

        nameLbl.font = .systemFont(ofSize: 14, weight: .semibold)
        nameLbl.textColor = .white; nameLbl.numberOfLines = 2
        nameLbl.translatesAutoresizingMaskIntoConstraints = false; bg.addSubview(nameLbl)

        detailLbl.font = .systemFont(ofSize: 12, weight: .medium)
        detailLbl.translatesAutoresizingMaskIntoConstraints = false; bg.addSubview(detailLbl)

        dot.layer.cornerRadius = 4; dot.translatesAutoresizingMaskIntoConstraints = false; bg.addSubview(dot)

        NSLayoutConstraint.activate([
            bg.topAnchor.constraint(equalTo: contentView.topAnchor),
            bg.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            bg.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            bg.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            iconWrap.topAnchor.constraint(equalTo: bg.topAnchor, constant: 14),
            iconWrap.leadingAnchor.constraint(equalTo: bg.leadingAnchor, constant: 14),
            iconWrap.widthAnchor.constraint(equalToConstant: 44), iconWrap.heightAnchor.constraint(equalToConstant: 44),
            iconLbl.centerXAnchor.constraint(equalTo: iconWrap.centerXAnchor),
            iconLbl.centerYAnchor.constraint(equalTo: iconWrap.centerYAnchor),
            nameLbl.topAnchor.constraint(equalTo: iconWrap.bottomAnchor, constant: 8),
            nameLbl.leadingAnchor.constraint(equalTo: bg.leadingAnchor, constant: 14),
            nameLbl.trailingAnchor.constraint(equalTo: bg.trailingAnchor, constant: -14),
            detailLbl.topAnchor.constraint(equalTo: nameLbl.bottomAnchor, constant: 2),
            detailLbl.leadingAnchor.constraint(equalTo: bg.leadingAnchor, constant: 14),
            detailLbl.trailingAnchor.constraint(equalTo: bg.trailingAnchor, constant: -14),
            dot.bottomAnchor.constraint(equalTo: bg.bottomAnchor, constant: -14),
            dot.trailingAnchor.constraint(equalTo: bg.trailingAnchor, constant: -14),
            dot.widthAnchor.constraint(equalToConstant: 8), dot.heightAnchor.constraint(equalToConstant: 8)
        ])
    }
    required init?(coder: NSCoder) { fatalError() }

    func configure(with c: CardModel) {
        iconLbl.text = c.icon; nameLbl.text = c.name; detailLbl.text = c.detail
        if c.isOn {
            bg.backgroundColor = UIColor(red: 0.1, green: 0.1, blue: 0.14, alpha: 1)
            iconWrap.backgroundColor = c.accent.withAlphaComponent(0.2)
            dot.backgroundColor = c.accent; dot.isHidden = false; detailLbl.textColor = c.accent
            iconLbl.alpha = 1; nameLbl.alpha = 1
        } else if c.isTogglable {
            bg.backgroundColor = UIColor(red: 0.06, green: 0.06, blue: 0.09, alpha: 1)
            iconWrap.backgroundColor = UIColor(white: 0.1, alpha: 1)
            dot.isHidden = true; detailLbl.textColor = UIColor(white: 0.4, alpha: 1)
            iconLbl.alpha = 0.35; nameLbl.alpha = 0.5
        } else {
            bg.backgroundColor = UIColor(red: 0.06, green: 0.06, blue: 0.09, alpha: 1)
            iconWrap.backgroundColor = UIColor(white: 0.08, alpha: 1)
            dot.isHidden = true; detailLbl.textColor = UIColor(white: 0.55, alpha: 1)
            iconLbl.alpha = 0.6; nameLbl.alpha = 0.7
        }
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        UIView.animate(withDuration: 0.12) { self.transform = CGAffineTransform(scaleX: 0.95, y: 0.95) }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        UIView.animate(withDuration: 0.25, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.8) {
            self.transform = .identity
        }
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        UIView.animate(withDuration: 0.2) { self.transform = .identity }
    }
}

// MARK: - Group Editor

class GroupEditorVC: UITableViewController {
    private var groups: [CustomGroup]; private let allCards: [String: CardModel]; private let onSave: ([CustomGroup]) -> Void
    private var allIds: [String] { allCards.keys.sorted() }
    init(groups: [CustomGroup], allCards: [String: CardModel], onSave: @escaping ([CustomGroup]) -> Void) {
        self.groups = groups; self.allCards = allCards; self.onSave = onSave
        super.init(style: .grouped)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "房间管理"
        view.backgroundColor = UIColor(red: 0.04, green: 0.04, blue: 0.06, alpha: 1)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "c")
        tableView.separatorColor = UIColor(white: 0.15, alpha: 1)
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "关闭", style: .done, target: self, action: #selector(done))
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(newGroup))
        navigationItem.rightBarButtonItem?.tintColor = UIColor(red: 0, green: 0.78, blue: 0.78, alpha: 1)
    }

    @objc private func done() { onSave(groups); dismiss(animated: true) }

    @objc private func newGroup() {
        let a = UIAlertController(title: "新建房间", message: nil, preferredStyle: .alert)
        a.addTextField { $0.placeholder = "例如：客厅" }
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        a.addAction(UIAlertAction(title: "创建", style: .default) { [weak self] _ in
            guard let n = a.textFields?.first?.text?.trimmingCharacters(in: .whitespaces), !n.isEmpty else { return }
            self?.groups.append(CustomGroup(name: n, deviceIds: [])); self?.tableView.reloadData()
        })
        present(a, animated: true)
    }

    override func numberOfSections(in tv: UITableView) -> Int { groups.count + 1 }
    override func tableView(_ tv: UITableView, numberOfRowsInSection s: Int) -> Int {
        s < groups.count ? groups[s].deviceIds.count + 1 : 1
    }
    override func tableView(_ tv: UITableView, titleForHeaderInSection s: Int) -> String? {
        s < groups.count ? groups[s].name : "未分组"
    }
    override func tableView(_ tv: UITableView, willDisplayHeaderView view: UIView, forSection s: Int) {
        (view as? UITableViewHeaderFooterView)?.textLabel?.textColor = UIColor(red: 0, green: 0.78, blue: 0.78, alpha: 1)
    }
    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let cell = tv.dequeueReusableCell(withIdentifier: "c", for: ip)
        cell.textLabel?.font = .systemFont(ofSize: 13); cell.backgroundColor = UIColor(white: 0.08, alpha: 1)
        if ip.section < groups.count {
            if ip.row < groups[ip.section].deviceIds.count {
                let did = groups[ip.section].deviceIds[ip.row]
                cell.textLabel?.text = allCards[did]?.name ?? did
                cell.textLabel?.textColor = .white; cell.accessoryType = .disclosureIndicator
            } else {
                cell.textLabel?.text = "+ 添加设备"
                cell.textLabel?.textColor = UIColor(red: 0, green: 0.78, blue: 0.78, alpha: 1)
                cell.accessoryType = .none
            }
        } else {
            let used = Set(groups.flatMap { $0.deviceIds })
            cell.textLabel?.text = "\(allIds.filter { !used.contains($0) }.count) 个未分组"
            cell.textLabel?.textColor = .gray; cell.accessoryType = .none
        }
        return cell
    }
    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        tv.deselectRow(at: ip, animated: true)
        guard ip.section < groups.count, ip.row == groups[ip.section].deviceIds.count else { return }
        let used = Set(groups.flatMap { $0.deviceIds })
        let avail = allIds.filter { !used.contains($0) || groups[ip.section].deviceIds.contains($0) }
        let p = DevicePickerVC(cards: allCards, selected: groups[ip.section].deviceIds) { [weak self] ids in
            self?.groups[ip.section].deviceIds = ids; self?.tableView.reloadData()
        }
        navigationController?.pushViewController(p, animated: true)
    }
    override func tableView(_ tv: UITableView, canEditRowAt ip: IndexPath) -> Bool {
        ip.section < groups.count && ip.row < groups[ip.section].deviceIds.count
    }
    override func tableView(_ tv: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt ip: IndexPath) {
        if editingStyle == .delete { groups[ip.section].deviceIds.remove(at: ip.row); tv.deleteRows(at: [ip], with: .fade) }
    }
}

// MARK: - Device Picker

class DevicePickerVC: UITableViewController {
    private let ids: [String]; private var names: [String: String]; private var selected: [String]; private let onDone: ([String]) -> Void
    init(cards: [String: CardModel], selected: [String], onDone: @escaping ([String]) -> Void) {
        self.ids = cards.keys.sorted(); self.names = cards.mapValues { v in v.name }; self.selected = selected; self.onDone = onDone
        super.init(style: .plain)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad(); title = "选择设备"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "c")
        view.backgroundColor = UIColor(red: 0.04, green: 0.04, blue: 0.06, alpha: 1)
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(done))
        navigationItem.rightBarButtonItem?.tintColor = UIColor(red: 0, green: 0.78, blue: 0.78, alpha: 1)
    }
    @objc private func done() { onDone(selected); navigationController?.popViewController(animated: true) }
    override func tableView(_ tv: UITableView, numberOfRowsInSection s: Int) -> Int { ids.count }
    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = tv.dequeueReusableCell(withIdentifier: "c", for: ip)
        let id = ids[ip.row]; c.textLabel?.text = names[id] ?? id; c.textLabel?.font = .systemFont(ofSize: 13)
        c.textLabel?.textColor = .white; c.backgroundColor = UIColor(white: 0.08, alpha: 1)
        c.accessoryType = selected.contains(ids[ip.row]) ? .checkmark : .none; return c
    }
    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        let id = ids[ip.row]
        if let i = selected.firstIndex(of: id) { selected.remove(at: i) } else { selected.append(id) }
        tv.reloadRows(at: [ip], with: .automatic)
    }
}

// MARK: - Self-Signed Cert
class SelfCertDelegate: NSObject, URLSessionDelegate {
    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

// MARK: - Light Control Popup

class LightControlVC: UIViewController {
    private let card: CardModel
    private let config: HAConfig
    private let onDone: () -> Void

    private var baseURL: String {
        var url = config.baseURL.trimmingCharacters(in: .whitespaces)
        url = url.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !url.hasPrefix("http") { url = "http://" + url }
        return url
    }

    init(card: CardModel, config: HAConfig, onDone: @escaping () -> Void) {
        self.card = card; self.config = config; self.onDone = onDone
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overCurrentContext
        modalTransitionStyle = .crossDissolve
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.6)

        let panel = UIView()
        panel.backgroundColor = UIColor(red: 0.08, green: 0.08, blue: 0.12, alpha: 1)
        panel.layer.cornerRadius = 20
        panel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(panel)

        let closeBtn = UIButton(type: .system)
        closeBtn.setTitle("关闭", for: .normal)
        closeBtn.setTitleColor(UIColor(red: 0, green: 0.78, blue: 0.78, alpha: 1), for: .normal)
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addTarget(self, action: #selector(dismissSelf), for: .touchUpInside)
        panel.addSubview(closeBtn)

        let iconLbl = UILabel(); iconLbl.text = "\u{1F4A1}"; iconLbl.font = .systemFont(ofSize: 48)
        iconLbl.textAlignment = .center; iconLbl.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(iconLbl)

        let nameLbl = UILabel(); nameLbl.text = card.name
        nameLbl.font = .systemFont(ofSize: 20, weight: .semibold)
        nameLbl.textColor = .white; nameLbl.textAlignment = .center
        nameLbl.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(nameLbl)

        let briLbl = UILabel(); briLbl.text = "亮度"; briLbl.font = .systemFont(ofSize: 13)
        briLbl.textColor = .gray; briLbl.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(briLbl)

        let slider = UISlider()
        slider.minimumValue = 1; slider.maximumValue = 255
        slider.value = Float(card.brightness ?? 255)
        slider.minimumTrackTintColor = UIColor(red: 1, green: 0.84, blue: 0.2, alpha: 1)
        slider.maximumTrackTintColor = UIColor(white: 0.2, alpha: 1)
        slider.thumbTintColor = UIColor(red: 1, green: 0.84, blue: 0.2, alpha: 1)
        slider.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(slider)

        let valLbl = UILabel()
        valLbl.text = "\(Int(slider.value * 100 / 255))%"
        valLbl.font = .systemFont(ofSize: 14, weight: .bold)
        valLbl.textColor = UIColor(red: 1, green: 0.84, blue: 0.2, alpha: 1)
        valLbl.textAlignment = .right
        valLbl.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(valLbl)

        let offBtn = UIButton(type: .system)
        offBtn.setTitle("关闭灯光", for: .normal)
        offBtn.setTitleColor(.white, for: .normal)
        offBtn.backgroundColor = UIColor(white: 0.15, alpha: 1)
        offBtn.layer.cornerRadius = 12
        offBtn.titleLabel?.font = .systemFont(ofSize: 16)
        offBtn.translatesAutoresizingMaskIntoConstraints = false
        offBtn.addTarget(self, action: #selector(turnOff), for: .touchUpInside)
        panel.addSubview(offBtn)

        NSLayoutConstraint.activate([
            panel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            panel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            panel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),

            closeBtn.topAnchor.constraint(equalTo: panel.topAnchor, constant: 16),
            closeBtn.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -16),

            iconLbl.topAnchor.constraint(equalTo: panel.topAnchor, constant: 30),
            iconLbl.centerXAnchor.constraint(equalTo: panel.centerXAnchor),

            nameLbl.topAnchor.constraint(equalTo: iconLbl.bottomAnchor, constant: 12),
            nameLbl.centerXAnchor.constraint(equalTo: panel.centerXAnchor),

            briLbl.topAnchor.constraint(equalTo: nameLbl.bottomAnchor, constant: 24),
            briLbl.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 24),

            slider.topAnchor.constraint(equalTo: briLbl.bottomAnchor, constant: 8),
            slider.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 24),
            slider.trailingAnchor.constraint(equalTo: valLbl.leadingAnchor, constant: -8),
            slider.heightAnchor.constraint(equalToConstant: 36),

            valLbl.centerYAnchor.constraint(equalTo: slider.centerYAnchor),
            valLbl.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -24),
            valLbl.widthAnchor.constraint(equalToConstant: 48),

            offBtn.topAnchor.constraint(equalTo: slider.bottomAnchor, constant: 20),
            offBtn.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 24),
            offBtn.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -24),
            offBtn.heightAnchor.constraint(equalToConstant: 44),
            offBtn.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -20)
        ])

        slider.addTarget(self, action: #selector(sliderChanged(_:)), for: .valueChanged)
    }

    @objc private func dismissSelf() { dismiss(animated: true) { self.onDone() } }

    @objc private func sliderChanged(_ s: UISlider) {
        let bri = Int(s.value)
        guard let u = URL(string: "\(baseURL)/api/services/light/turn_on") else { return }
        var r = URLRequest(url: u); r.httpMethod = "POST"
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["entity_id": card.id, "brightness": bri])
        r.timeoutInterval = 5
        let dlg = SelfCertDelegate()
        URLSession(configuration: .default, delegate: dlg, delegateQueue: nil).dataTask(with: r).resume()
    }

    @objc private func turnOff() {
        guard let u = URL(string: "\(baseURL)/api/services/light/turn_off") else { return }
        var r = URLRequest(url: u); r.httpMethod = "POST"
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["entity_id": card.id])
        r.timeoutInterval = 5
        let dlg = SelfCertDelegate()
        URLSession(configuration: .default, delegate: dlg, delegateQueue: nil).dataTask(with: r) { [weak self] _, _, _ in
            DispatchQueue.main.async { self?.dismiss(animated: true) { self?.onDone() } }
        }.resume()
    }
}
import WebKit

/// WKWebView 包装，通过 HA Proxy 加载 HA 前端并注入 Auth Token
class WebViewController: UIViewController, WKScriptMessageHandler {
    private let config: HAConfig
    private let baseURL: String
    private let token: String
    private let webView: WKWebView
    private let progressBar = UIProgressView(progressViewStyle: .default)
    private let debugLabel = UILabel()
    private let retryBtn = UIButton(type: .system)
    private var observation: NSKeyValueObservation?
    private var loadTimer: Timer?
    private var didLoad = false

    init(config: HAConfig) {
        self.config = config
        let base = config.baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        self.baseURL = base
        let token = WebViewController.parseToken(config.token)
        self.token = token

        // WKWebView 配置
        let wc = WKWebViewConfiguration()
        let pref = WKPreferences()
        pref.javaScriptEnabled = true
        wc.preferences = pref

        // 消息处理器（接收 JS console 日志）
        let tok = token // local copy for use before super.init
        let pf = WebViewController.polyfillSource
        let isrc = WebViewController.injectTokenSource(token: tok)
        wc.userContentController.addUserScript(WKUserScript(source: pf, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        wc.userContentController.addUserScript(WKUserScript(source: isrc, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        webView = WKWebView(frame: .zero, configuration: wc)
        super.init(nibName: nil, bundle: nil)

        // 必须在 super.init 后添加 message handler
        wc.userContentController.add(self, name: "hAError")
    }

    required init?(coder: NSCoder) { fatalError() }
    deinit { observation?.invalidate(); loadTimer?.invalidate() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.08, alpha: 1)
        setupUI()
        loadHA()
    }

    // MARK: - Token 解析

    static func parseToken(_ raw: String) -> String {
        var t = raw
        if t.hasPrefix("?") || t.hasPrefix("&") {
            let parts = t.dropFirst().split(separator: "&")
            for part in parts {
                let kv = part.split(separator: "=", maxSplits: 1)
                if kv.count == 2, kv[0] == "token" || kv[0] == "access_token" { t = String(kv[1]) }
            }
        }
        return t
    }

    // MARK: - 注入脚本

    static var polyfillSource: String {
        """
(function(){
  // ---- Polyfills for iOS 12 Safari ----
  if(!Object.fromEntries) Object.fromEntries=function(a){var o={};for(var i=0;i<a.length;i++)o[a[i][0]]=a[i][1];return o};
  if(!Array.prototype.flat) Array.prototype.flat=function(d){d=d===undefined?1:d;return d>0?this.reduce(function(a,v){return Array.isArray(v)?a.concat(v.flat(d-1)):(a.push(v),a)},[]):this.slice()};
  if(!Array.prototype.flatMap) Array.prototype.flatMap=function(fn){return this.reduce(function(a,v,i){return a.concat(fn(v,i,this))},[])||[]};
  if(!String.prototype.replaceAll) String.prototype.replaceAll=function(s,r){return typeof s==='string'?this.split(s).join(r):this.replace(RegExp(s.source,'g'),r)};
  if(!Promise.allSettled) Promise.allSettled=function(ps){return Promise.all(ps.map(function(p){return p.then(function(v){return{status:'fulfilled',value:v}},function(r){return{status:'rejected',reason:r}})}))};
  if(typeof globalThis==='undefined'){globalThis=Function('return this')();}
  if(!window.ResizeObserver){var RO=function(cb){this.cb=cb};RO.prototype.observe=function(){};RO.prototype.unobserve=function(){};RO.prototype.disconnect=function(){};window.ResizeObserver=RO;}
  if(!window.IntersectionObserver){
    var IO=function(cb){this.cb=cb;this.els=[]};
    IO.prototype.observe=function(el){var self=this;self.els.push(el);setTimeout(function(){self.cb([{target:el,isIntersecting:true,intersectionRatio:1}])},100)};
    IO.prototype.unobserve=function(el){};IO.prototype.disconnect=function(){this.els=[]};IO.prototype.takeRecords=function(){return[]};
    window.IntersectionObserver=IO;
  }
  if(!window.CSS) window.CSS={};
  if(!CSS.supports) CSS.supports=function(){return true};
  if(!navigator.credentials) navigator.credentials={};
  if(!window.visualViewport) window.visualViewport={width:window.innerWidth,height:window.innerHeight,offsetTop:0,offsetLeft:0,addEventListener:function(){},removeEventListener:function(){}};
  // Map.groupBy polyfill (HA 2024 uses this!)
  if(!Map.groupBy) Map.groupBy=function(items,fn){var m=new Map();for(var i=0;i<items.length;i++){var k=fn(items[i],i);if(!m.has(k))m.set(k,[]);m.get(k).push(items[i])}return m};

  // ---- Fix HA ES5: 1.1.toString → (1.1).toString (7 occurrences) ----
  function fixJS(code){return code.split('1.1.toString').join('(1.1).toString');}
  function log(n){try{webkit.messageHandlers.hAError.postMessage({type:'log',msg:n})}catch(e){}}

  function loadAndFix(url,cred){
    log('FIX:'+url.split('/').pop());
    var x=new XMLHttpRequest();
    x.open('GET',url,true);
    if(cred)x.withCredentials=true;
    x.onload=function(){
      var c=fixJS(x.responseText);
      // escape </script> to avoid HTML parser truncation
      c=c.replace(/<\\/script>/gi,'<\\\\/script>');
      var s=document.createElement('script');
      s.textContent=c;
      (document.head||document.documentElement).appendChild(s);
      log('OK:'+url.split('/').pop());
    };
    x.onerror=function(){log('XHR_FAIL:'+url.split('/').pop())};
    x.send();
  }

  // Fix 1: override _ls (HA uses this to load core.js + app.js)
  window._ls=loadAndFix;
  try{Object.defineProperty(window,'_ls',{configurable:false,writable:false})}catch(e){}

  // Fix 2: override appendChild to catch Webpack chunk loading (custom-panel.js etc.)
  var _append=Node.prototype.appendChild;
  Node.prototype.appendChild=function(child){
    if(child.tagName==='SCRIPT'&&child.src&&child.src.indexOf('/frontend_es5/')>=0){
      loadAndFix(child.src,true);
      return child;
    }
    return _append.call(this,child);
  };

  // ---- Error capture ----
  window.addEventListener('unhandledrejection',function(e){
    var r=e.reason||{};
    if(r.name==='ChunkLoadError'||(r.message&&r.message.indexOf('Loading chunk')>=0)){
      e.preventDefault();return;
    }
    try{webkit.messageHandlers.hAError.postMessage({type:'rejection',msg:String(e.reason),stack:(r.stack||'')})}catch(er){}
  });
  window.onerror=function(msg,url,line,col,err){try{webkit.messageHandlers.hAError.postMessage({type:'error',msg:msg,url:url,line:line,col:col,stack:(err||{}).stack||''})}catch(e){}return false};
  var _log=console.log;console.log=function(){try{webkit.messageHandlers.hAError.postMessage({type:'log',msg:Array.prototype.slice.call(arguments).join(' ')});}catch(e){}return _log.apply(console,arguments)};
  var _err=console.error;console.error=function(){try{webkit.messageHandlers.hAError.postMessage({type:'error',msg:Array.prototype.slice.call(arguments).join(' ')});}catch(e){}return _err.apply(console,arguments)};
})();
"""
    }

    static func injectTokenSource(token: String) -> String {
        guard !token.isEmpty, token.count > 10 else { return "" }
        let safeTok = token.replacingOccurrences(of: "'", with: "\\\\'")
            .replacingOccurrences(of: "\\", with: "\\\\")
        return """
(function(){
  var tok = '\(safeTok)';
  if(!tok || tok.length<10) return;
  // HA 2023+ auth-token
  try { localStorage.setItem('auth-token', tok); } catch(e){}
  // HA 2024+ hassTokens
  try {
    var p = JSON.stringify({access_token:tok, token_type:'Bearer', expires_in:Date.now()+86400000});
    localStorage.setItem('hassTokens', p);
  } catch(e){}
  // 拦截 fetch
  var _fetch=window.fetch.bind(window);
  window.fetch=function(u,o){o=o||{};o.credentials='include';var h=o.headers||{};h['Authorization']='Bearer '+tok;o.headers=h;return _fetch(u,o)};
  // 拦截 XHR
  var _open=XMLHttpRequest.prototype.open;
  XMLHttpRequest.prototype.open=function(m,u){this._url=u;return _open.apply(this,arguments)};
  var _send=XMLHttpRequest.prototype.send;
  XMLHttpRequest.prototype.send=function(b){this.setRequestHeader('Authorization','Bearer '+tok);return _send.apply(this,arguments)};
  // 设置 Auth URL callback 参数
  if(window.location.search.indexOf('auth_callback')<0){
    // 尝试在 URL 中附加 token（部分 HA 版本支持）
  }
})();
"""
    }

    // 注意: 错误捕获合并到 injectTokenSource 中（在 atDocumentStart 执行），
    // 确保在 HA 任何 JS 运行之前就拦截错误
    static var errorCaptureSource: String { return "" } // 已废弃，合并到 injectTokenSource

    // MARK: - UI

    private func setupUI() {
        let closeBtn = UIButton(type: .system)
        closeBtn.setTitle("✕ 返回", for: .normal)
        closeBtn.titleLabel?.font = .systemFont(ofSize: 17, weight: .medium)
        closeBtn.addTarget(self, action: #selector(dismissSelf), for: .touchUpInside)
        closeBtn.translatesAutoresizingMaskIntoConstraints = false

        progressBar.translatesAutoresizingMaskIntoConstraints = false
        progressBar.trackTintColor = .darkGray
        progressBar.progressTintColor = .systemBlue

        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.backgroundColor = UIColor(white: 0.08, alpha: 1)
        webView.navigationDelegate = self

        debugLabel.translatesAutoresizingMaskIntoConstraints = false
        debugLabel.textColor = UIColor(red: 0.8, green: 0.3, blue: 0.3, alpha: 1)
        debugLabel.font = .systemFont(ofSize: 11)
        debugLabel.numberOfLines = 0
        debugLabel.textAlignment = .left
        debugLabel.text = "正在加载 HA 前端..."
        debugLabel.alpha = 0

        retryBtn.setTitle("重试", for: .normal)
        retryBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        retryBtn.addTarget(self, action: #selector(retry), for: .touchUpInside)
        retryBtn.translatesAutoresizingMaskIntoConstraints = false
        retryBtn.alpha = 0

        view.addSubview(closeBtn)
        view.addSubview(progressBar)
        view.addSubview(webView)
        view.addSubview(debugLabel)
        view.addSubview(retryBtn)

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            closeBtn.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),
            closeBtn.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),

            progressBar.topAnchor.constraint(equalTo: closeBtn.bottomAnchor, constant: 4),
            progressBar.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            progressBar.trailingAnchor.constraint(equalTo: safe.trailingAnchor),

            webView.topAnchor.constraint(equalTo: progressBar.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            debugLabel.topAnchor.constraint(equalTo: progressBar.bottomAnchor, constant: 20),
            debugLabel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
            debugLabel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -20),

            retryBtn.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            retryBtn.topAnchor.constraint(equalTo: debugLabel.bottomAnchor, constant: 16),
        ])

        observation = webView.observe(\.estimatedProgress) { [weak self] wv, _ in
            DispatchQueue.main.async {
                self?.progressBar.setProgress(Float(wv.estimatedProgress), animated: true)
                if wv.estimatedProgress >= 1.0 {
                    UIView.animate(withDuration: 0.3) { self?.progressBar.alpha = 0 }
                } else if wv.estimatedProgress > 0 {
                    self?.progressBar.alpha = 1
                }
            }
        }
    }

    // MARK: - 加载

    private func loadHA() {
        let urlStr = baseURL + "/lovelace/home"
        guard let url = URL(string: urlStr) else {
            showDebug("URL 无效: " + urlStr)
            return
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.setValue("", forHTTPHeaderField: "Authorization") // 让 JS 层处理 auth

        didLoad = false
        debugLabel.alpha = 0
        retryBtn.alpha = 0
        progressBar.progress = 0
        progressBar.alpha = 1

        webView.load(request)

        // 30 秒超时检测
        loadTimer?.invalidate()
        loadTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: false) { [weak self] _ in
            guard let self = self, !self.didLoad else { return }
            self.showDebug("⚠ 30 秒超时 - HA 前端可能不兼容此浏览器")
            self.webView.evaluateJavaScript("document.body.innerHTML.substring(0,500)") { r, _ in
                self.debugLabel.text = (self.debugLabel.text ?? "") + "\n\n页面内容:\n" + ((r as? String) ?? "无内容")
            }
        }
    }

    private func showDebug(_ msg: String) {
        DispatchQueue.main.async {
            self.debugLabel.text = msg
            UIView.animate(withDuration: 0.3) {
                self.debugLabel.alpha = 1
                self.retryBtn.alpha = 1
            }
        }
    }

    @objc private func retry() {
        loadHA()
    }

    @objc private func dismissSelf() {
        observation?.invalidate()
        loadTimer?.invalidate()
        if isViewLoaded {
            webView.configuration.userContentController.removeScriptMessageHandler(forName: "hAError")
        }
        dismiss(animated: true)
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(_ ucc: WKUserContentController, didReceive msg: WKScriptMessage) {
        guard msg.name == "hAError", let dict = msg.body as? [String: Any] else { return }
        let type = dict["type"] as? String ?? "?"
        let text = dict["msg"] as? String ?? ""
        print("[HA Web] \(type): \(text)")
        if !didLoad {
            // 显示所有消息（包括 log）帮助调试
            showDebug("[\(type)] \(text)")
        }
        // HA shadowRoot 加载完成
        if type == "status" {
            didLoad = true
        }
    }
}

extension WebViewController: WKNavigationDelegate {
    func webView(_ wv: WKWebView, didFailProvisionalNavigation nav: WKNavigation!, withError err: Error) {
        let nsErr = err as NSError
        if nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorServerCertificateUntrusted {
            showDebug("证书错误：HA 使用了自签名证书，WKWebView 不接受")
            return
        }
        showDebug("加载失败: " + err.localizedDescription)
    }

    func webView(_ wv: WKWebView, decidePolicyFor navAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(.allow)
    }

    func webView(_ wv: WKWebView, didFinish nav: WKNavigation!) {
        print("[WebView] loaded: \(wv.url?.absoluteString ?? "?")")
    }
}
