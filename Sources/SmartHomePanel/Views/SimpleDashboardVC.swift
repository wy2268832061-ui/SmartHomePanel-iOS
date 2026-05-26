import UIKit

// MARK: - 最简设备列表（回归基础）

class SimpleDashboardVC: UIViewController, UICollectionViewDelegate, UICollectionViewDataSource {

    private let config: HAConfig
    private var cleanedURL: String
    private var entities: [HAEntityModel] = []
    private var pending = Set<String>()

    private let collectionView: UICollectionView
    private let refreshControl = UIRefreshControl()
    private let statusLabel = UILabel()

    init(config: HAConfig) {
        self.config = config
        var url = config.baseURL.trimmingCharacters(in: .whitespaces)
        url = url.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !url.hasPrefix("http") { url = "http://" + url }
        self.cleanedURL = url

        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 8
        layout.minimumLineSpacing = 10
        layout.sectionInset = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)

        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 1)

        collectionView.backgroundColor = .clear
        collectionView.delegate = self
        collectionView.dataSource = self
        collectionView.register(DeviceCell.self, forCellWithReuseIdentifier: "c")
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.alwaysBounceVertical = true
        view.addSubview(collectionView)

        refreshControl.tintColor = UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.6)
        refreshControl.addTarget(self, action: #selector(refresh), for: .valueChanged)
        collectionView.refreshControl = refreshControl

        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textColor = UIColor(white: 0.3, alpha: 1)
        statusLabel.textAlignment = .center
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.text = "正在连接..."
        view.addSubview(statusLabel)

        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: statusLabel.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            statusLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -4),
            statusLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        ])

        load()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate { _ in
            self.collectionView.collectionViewLayout.invalidateLayout()
        }
    }

    // MARK: 数据

    @objc private func refresh() {
        load()
    }

    private func load() {
        guard let u = URL(string: "\(cleanedURL)/api/states") else { return }
        var r = URLRequest(url: u)
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.timeoutInterval = 10

        let dlg = SelfCertDelegate()
        let session = URLSession(configuration: .default, delegate: dlg, delegateQueue: nil)
        session.dataTask(with: r) { [weak self] data, resp, error in
            DispatchQueue.main.async {
                self?.refreshControl.endRefreshing()
                guard let self = self else { return }
                if let e = error {
                    self.statusLabel.text = "连接失败 (\((e as NSError).code))"
                    self.statusLabel.textColor = UIColor(red: 1, green: 0.3, blue: 0.3, alpha: 0.6)
                    return
                }
                guard let d = data, let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
                    self.statusLabel.textColor = UIColor(red: 1, green: 0.3, blue: 0.3, alpha: 0.6)
                    self.statusLabel.text = "请求失败"
                    return
                }
                do {
                    let ms = try JSONDecoder().decode([HAEntityModel].self, from: d)
                    let keep: Set<String> = ["light","switch","fan","cover","lock","sensor",
                                             "binary_sensor","climate","media_player","person",
                                             "device_tracker","vacuum","humidifier"]
                    self.entities = ms.filter {
                        let d = $0.entityId.split(separator: ".").first.map(String.init) ?? ""
                        return keep.contains(d)
                    }
                    self.collectionView.reloadData()
                    self.statusLabel.textColor = UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.4)
                    self.statusLabel.text = "\(self.entities.count) 个设备"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        UIView.animate(withDuration: 0.3) { self.statusLabel.alpha = 0 }
                    }
                } catch {
                    self.statusLabel.text = "数据解析错误"
                    self.statusLabel.textColor = .orange
                }
            }
        }.resume()
    }

    private func toggle(_ entityId: String) {
        guard !pending.contains(entityId) else { return }
        pending.insert(entityId)
        let domain = entityId.split(separator: ".").first.map(String.init) ?? ""
        let isOn = entities.first(where: { $0.entityId == entityId })?.state == "on"
        let svc = isOn ? "turn_off" : "turn_on"
        guard let u = URL(string: "\(cleanedURL)/api/services/\(domain)/\(svc)") else { return }
        var r = URLRequest(url: u); r.httpMethod = "POST"
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["entity_id": entityId])
        r.timeoutInterval = 8
        let dlg = SelfCertDelegate()
        URLSession(configuration: .default, delegate: dlg, delegateQueue: nil)
            .dataTask(with: r) { [weak self] _, _, _ in
                DispatchQueue.main.async { self?.pending.remove(entityId); self?.load() }
            }.resume()
    }

    // MARK: 集合

    func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        entities.count
    }

    func collectionView(_ cv: UICollectionView, cellForItemAt ip: IndexPath) -> UICollectionViewCell {
        let cell = cv.dequeueReusableCell(withReuseIdentifier: "c", for: ip) as! DeviceCell
        let e = entities[ip.row]
        let d = e.entityId.split(separator: ".").first.map(String.init) ?? ""
        let n = e.attributes?["friendly_name"]?.value as? String ?? e.entityId
        let on = e.state == "on" || e.state == "open" || e.state == "unlocked" || e.state == "playing"

        var detail = ""
        if let t = e.attributes?["current_temperature"]?.value as? Double { detail = "\(Int(t))°C" }
        else if let t = e.attributes?["temperature"]?.value as? Double { detail = "\(Int(t))°" }
        else if let h = e.attributes?["humidity"]?.value as? Double { detail = "\(Int(h))%" }
        else if let b = e.attributes?["brightness"]?.value as? Double, d == "light" { detail = "\(Int(b * 100 / 255))%" }

        cell.set(name: n, icon: iconFor(d), state: on, detail: detail)
        cell.backgroundColor = on
            ? UIColor(red: 0, green: 0.3, blue: 0.35, alpha: 0.5)
            : UIColor(white: 0.1, alpha: 0.8)
        return cell
    }

    func collectionView(_ cv: UICollectionView, didSelectItemAt ip: IndexPath) {
        let e = entities[ip.row]
        let d = e.entityId.split(separator: ".").first.map(String.init) ?? ""
        let n = e.attributes?["friendly_name"]?.value as? String ?? e.entityId

        if d == "light" {
            // 调光面板
            let vc = LightControlVC(card: CardModel.build(from: e), config: config) { [weak self] in
                self?.load()
            }
            present(vc, animated: true)
        } else {
            toggle(e.entityId)
        }
    }

    private func iconFor(_ domain: String) -> String {
        switch domain {
        case "light": return "💡"; case "switch": return "⚡"
        case "fan": return "🌀"; case "cover": return "🪟"
        case "lock": return "🔒"; case "media_player": return "📺"
        case "sensor": return "📊"; case "binary_sensor": return "🔔"
        case "climate": return "🌡"; case "vacuum": return "🦾"
        case "humidifier": return "💧"; case "person","device_tracker": return "👤"
        default: return "⚙"
        }
    }
}

// MARK: - 设备卡片

class DeviceCell: UICollectionViewCell {
    private let iconL = UILabel()
    private let nameL = UILabel()
    private let stateL = UILabel()
    private let detailL = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 14
        clipsToBounds = true

        let vib = UIView()
        vib.backgroundColor = UIColor(white: 0.12, alpha: 0.85)
        vib.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(vib)

        iconL.font = .systemFont(ofSize: 26)
        iconL.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(iconL)

        nameL.font = .systemFont(ofSize: 14, weight: .semibold)
        nameL.textColor = .white
        nameL.numberOfLines = 2
        nameL.lineBreakMode = .byTruncatingTail
        nameL.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(nameL)

        stateL.font = .systemFont(ofSize: 10)
        stateL.textColor = UIColor(white: 0.5, alpha: 1)
        stateL.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stateL)

        detailL.font = .systemFont(ofSize: 11)
        detailL.textColor = UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.6)
        detailL.textAlignment = .right
        detailL.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(detailL)

        NSLayoutConstraint.activate([
            vib.topAnchor.constraint(equalTo: contentView.topAnchor),
            vib.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            vib.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            vib.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),

            iconL.centerYAnchor.constraint(equalTo: contentView.centerYAnchor, constant: -8),
            iconL.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),

            nameL.topAnchor.constraint(equalTo: iconL.bottomAnchor, constant: 4),
            nameL.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 6),
            nameL.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -6),

            stateL.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),
            stateL.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 8),

            detailL.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),
            detailL.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -8),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }

    func set(name: String, icon: String, state: Bool, detail: String) {
        iconL.text = icon
        nameL.text = name
        stateL.text = state ? "● 在线" : "○ 离线"
        stateL.textColor = state
            ? UIColor(red: 0, green: 0.78, blue: 0.4, alpha: 0.7)
            : UIColor(white: 0.35, alpha: 1)
        detailL.text = detail
    }
}

// MARK: - CollectionView flow layout

extension SimpleDashboardVC: UICollectionViewDelegateFlowLayout {
    func collectionView(_ cv: UICollectionView, layout: UICollectionViewLayout, sizeForItemAt ip: IndexPath) -> CGSize {
        let w = (cv.bounds.width - 14*2 - 8) / 2
        return CGSize(width: w, height: w * 0.85)
    }
}
