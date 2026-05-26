import UIKit

// MARK: - 画布主控制器

class CanvasViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    // MARK: 数据
    private let config: HAConfig
    private var cleanedBaseURL: String
    private var allEntities: [HAEntityModel] = []
    private var allGroups: [DeviceGroup] = []
    private var widgets: [CanvasWidget] = [] { didSet { CanvasWidget.saveAll(widgets) } }
    private var pending = Set<String>()
    private var isFirstLoad = true
    private var isRefreshing = false

    // MARK: 子视图
    private let sidebar = CanvasSidebarView()
    private let canvasArea = UIView()
    private let wallpaperView = UIImageView()
    private var hamburgerBtn: UIButton!
    private var widgetViews: [String: CanvasWidgetView] = [:]
    private let loadingSpinner = UIActivityIndicatorView(style: .whiteLarge)
    private let statusLabel = UILabel()
    private let emptyHint = UILabel()

    private lazy var urlSession: URLSession = {
        let dlg = SelfCertDelegate()
        return URLSession(configuration: .default, delegate: dlg, delegateQueue: nil)
    }()

    init(config: HAConfig) {
        self.config = config
        // 清理 URL：去尾斜杠、补协议前缀
        var url = config.baseURL.trimmingCharacters(in: .whitespaces)
        url = url.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !url.hasPrefix("http") { url = "http://" + url }
        self.cleanedBaseURL = url
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 1)
        setupCanvas()
        setupSidebar()
        setupHamburger()
        setupStatusUI()
        sidebar.delegate = self
        loadWallpaper()
        loadEntities()
        loadWidgets()
        // 静默刷新（每60秒，不卡滚动）
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            guard let self = self, !self.isRefreshing else { return }
            self.loadEntities(showLoading: false)
        }
        let tapCanvas = UITapGestureRecognizer(target: self, action: #selector(didTapCanvas))
        canvasArea.addGestureRecognizer(tapCanvas)
    }

    // MARK: - 布局

    private func setupCanvas() {
        wallpaperView.contentMode = .scaleAspectFill
        wallpaperView.clipsToBounds = true
        wallpaperView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(wallpaperView)

        canvasArea.translatesAutoresizingMaskIntoConstraints = false
        canvasArea.clipsToBounds = true
        view.addSubview(canvasArea)

        loadingSpinner.translatesAutoresizingMaskIntoConstraints = false
        loadingSpinner.hidesWhenStopped = true
        view.addSubview(loadingSpinner)

        NSLayoutConstraint.activate([
            wallpaperView.topAnchor.constraint(equalTo: view.topAnchor),
            wallpaperView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            wallpaperView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            wallpaperView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            canvasArea.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            canvasArea.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            canvasArea.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            canvasArea.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            loadingSpinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loadingSpinner.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40),
        ])
    }

    private func setupSidebar() {
        sidebar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sidebar)
        NSLayoutConstraint.activate([
            sidebar.topAnchor.constraint(equalTo: view.topAnchor),
            sidebar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            sidebar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: 280),
        ])
        sidebar.frame = CGRect(x: -280, y: 0, width: 280, height: view.bounds.height)
    }

    private func setupHamburger() {
        hamburgerBtn = UIButton(type: .system)
        hamburgerBtn.setTitle("☰", for: .normal)
        hamburgerBtn.titleLabel?.font = .systemFont(ofSize: 24)
        hamburgerBtn.setTitleColor(UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.8), for: .normal)
        hamburgerBtn.backgroundColor = UIColor(white: 0.1, alpha: 0.6)
        hamburgerBtn.layer.cornerRadius = 20
        hamburgerBtn.translatesAutoresizingMaskIntoConstraints = false
        hamburgerBtn.addTarget(self, action: #selector(toggleSidebar), for: .touchUpInside)
        view.addSubview(hamburgerBtn)

        NSLayoutConstraint.activate([
            hamburgerBtn.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            hamburgerBtn.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            hamburgerBtn.widthAnchor.constraint(equalToConstant: 40),
            hamburgerBtn.heightAnchor.constraint(equalToConstant: 40),
        ])
    }

    private func setupStatusUI() {
        statusLabel.font = .systemFont(ofSize: 13)
        statusLabel.textColor = UIColor(white: 0.35, alpha: 1)
        statusLabel.numberOfLines = 0
        statusLabel.textAlignment = .center
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)

        emptyHint.font = .systemFont(ofSize: 16, weight: .medium)
        emptyHint.textColor = UIColor(white: 0.2, alpha: 1)
        emptyHint.textAlignment = .center
        emptyHint.numberOfLines = 0
        emptyHint.text = "☰ 打开侧栏 → 点设备添加到画布"
        emptyHint.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyHint)

        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: loadingSpinner.bottomAnchor, constant: 8),
            statusLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 40),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -40),

            emptyHint.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyHint.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
    }

    // MARK: - 壁纸

    private func loadWallpaper() {
        let cfg = WallpaperConfig.load()
        if let path = cfg.imageName {
            // 先从 bundle 中找预设
            if let img = UIImage(named: path) {
                wallpaperView.image = img
                return
            }
            // 再尝试作为文件路径加载（从相册保存的）
            let documentsDir = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true).first ?? ""
            let filePath = (documentsDir as NSString).appendingPathComponent(path)
            if let img = UIImage(contentsOfFile: filePath) {
                wallpaperView.image = img
                return
            }
        }
        // 纯色背景
        let hex = cfg.backgroundColor.hasPrefix("#") ? String(cfg.backgroundColor.dropFirst()) : cfg.backgroundColor
        let color = UIColor(hex: hex) ?? UIColor(red: 0.1, green: 0.1, blue: 0.18, alpha: 1)
        wallpaperView.backgroundColor = color
        wallpaperView.image = nil
    }

    // MARK: - 相册壁纸

    private func showPhotoPicker() {
        if !UIImagePickerController.isSourceTypeAvailable(.photoLibrary) {
            let alert = UIAlertController(title: "无法访问相册", message: nil, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "好", style: .default))
            present(alert, animated: true)
            return
        }
        let picker = UIImagePickerController()
        picker.delegate = self
        picker.sourceType = .photoLibrary
        picker.allowsEditing = false
        // iPad 需要 popover
        if let popover = picker.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        present(picker, animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)

        guard let img = info[.originalImage] as? UIImage else { return }

        // 保存到应用的 Documents 目录
        let filename = "wallpaper_\(Date().timeIntervalSince1970).png"
        let documentsDir = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true).first ?? ""
        let filePath = (documentsDir as NSString).appendingPathComponent(filename)

        if let data = img.pngData() {
            try? data.write(to: URL(fileURLWithPath: filePath))
        }

        // 保存配置
        var cfg = WallpaperConfig.load()
        cfg.imageName = filename
        cfg.backgroundColor = "#1A1A2E"
        cfg.save()

        // 立即显示
        wallpaperView.image = img
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }

    // MARK: - 组件持久化

    private func loadWidgets() {
        widgets = CanvasWidget.loadAll()
        rebuildWidgetViews()
        updateEmptyHint()
    }

    private func rebuildWidgetViews() {
        for (_, v) in widgetViews { v.removeFromSuperview() }
        widgetViews.removeAll()

        for w in widgets {
            addWidgetView(w)
        }
    }

    private func addWidgetView(_ w: CanvasWidget) {
        let view = CanvasWidgetView(
            dataId: w.id, type: w.type, entityId: w.entityId,
            title: w.displayName, frame: w.frame
        )
        view.delegate = self
        view.frame = w.frame
        canvasArea.addSubview(view)
        widgetViews[w.id] = view
        updateWidgetData(view, widget: w)
    }

    private func updateWidgetData(_ view: CanvasWidgetView, widget: CanvasWidget) {
        if let entity = allEntities.first(where: { $0.entityId == widget.entityId }) {
            let name = entity.attributes?["friendly_name"]?.value as? String ?? widget.entityId
            view.updateWithModel(name: name, state: entity.state, detail: entityDetail(entity))
        } else if widget.type == .group {
            if let g = allGroups.first(where: { $0.id == widget.entityId }) {
                view.updateWithModel(name: g.name)
            }
        } else {
            view.updateWithModel(name: widget.displayName)
        }
    }

    private func entityDetail(_ e: HAEntityModel) -> String {
        if let t = e.attributes?["current_temperature"]?.value as? Double { return "\(Int(t))°C" }
        if let t = e.attributes?["temperature"]?.value as? Double { return "\(Int(t))°" }
        if let h = e.attributes?["humidity"]?.value as? Double { return "\(Int(h))%" }
        if let b = e.attributes?["brightness"]?.value as? Double { return "\(Int(b * 100 / 255))%" }
        if let w = e.attributes?["power"]?.value as? Double { return "\(Int(w))W" }
        return ""
    }

    private func updateEmptyHint() {
        emptyHint.isHidden = !widgets.isEmpty
    }

    // MARK: - 数据加载

    private func loadEntities(showLoading: Bool = true) {
        guard let u = URL(string: "\(cleanedBaseURL)/api/states") else { isRefreshing = false; return }
        guard !isRefreshing else { return }
        isRefreshing = true
        var r = URLRequest(url: u)
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.timeoutInterval = 15
        if showLoading {
            loadingSpinner.startAnimating()
            statusLabel.text = "连接 \(cleanedBaseURL)..."
            statusLabel.textColor = UIColor(white: 0.35, alpha: 1)
        }

        urlSession.dataTask(with: r) { [weak self] data, resp, error in
            guard let self = self else { return }
            DispatchQueue.main.async {
                self.isRefreshing = false
                if showLoading {
                    self.loadingSpinner.stopAnimating()
                    self.isFirstLoad = false
                }
                if let e = error {
                    let ns = e as NSError
                    self.statusLabel.textColor = UIColor(red: 1, green: 0.3, blue: 0.3, alpha: 0.6)
                    self.statusLabel.text = "连接失败: \(ns.localizedDescription) (\(ns.code))\n请检查地址和令牌"
                    return
                }
                guard let d = data, let httpResp = resp as? HTTPURLResponse else {
                    self.statusLabel.textColor = UIColor(red: 1, green: 0.3, blue: 0.3, alpha: 0.6)
                    self.statusLabel.text = "服务器无响应"
                    return
                }
                if httpResp.statusCode == 401 {
                    self.statusLabel.textColor = UIColor(red: 1, green: 0.3, blue: 0.3, alpha: 0.6)
                    self.statusLabel.text = "令牌无效 (401)"
                    return
                }
                guard httpResp.statusCode == 200 else {
                    self.statusLabel.textColor = UIColor(red: 1, green: 0.3, blue: 0.3, alpha: 0.6)
                    self.statusLabel.text = "HTTP \(httpResp.statusCode)"
                    return
                }
                do {
                    let ms = try JSONDecoder().decode([HAEntityModel].self, from: d)
                    let keep = Set(["light","switch","fan","cover","lock","sensor","binary_sensor",
                                    "climate","media_player","person","device_tracker","vacuum","humidifier"])
                    let filtered = ms.filter { m in
                        let d = m.entityId.split(separator: ".").first.map(String.init) ?? ""
                        return keep.contains(d)
                    }
                    self.allEntities = filtered
                    let devices: [(id: String, name: String, domain: String)] = filtered.map { m in
                        let d = m.entityId.split(separator: ".").first.map(String.init) ?? ""
                        let n = m.attributes?["friendly_name"]?.value as? String ?? m.entityId
                        return (m.entityId, n, d)
                    }
                    self.sidebar.updateDevices(devices)
                    self.allGroups = DeviceGroup.loadAll()
                    self.sidebar.updateGroups(self.allGroups)
                    // 更新已有组件
                    for (id, v) in self.widgetViews {
                        if let w = self.widgets.first(where: { $0.id == id }) {
                            self.updateWidgetData(v, widget: w)
                        }
                    }
                    self.statusLabel.textColor = UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.5)
                    self.statusLabel.text = showLoading ? "\(filtered.count) 个设备在线" : self.statusLabel.text
                    // 首次连接成功自动隐藏状态
                    if showLoading {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            self.statusLabel.alpha = 1
                            UIView.animate(withDuration: 0.5) {
                                self.statusLabel.alpha = 0
                            }
                        }
                    }
                } catch {
                    self.statusLabel.textColor = UIColor(red: 1, green: 0.3, blue: 0.3, alpha: 0.6)
                    self.statusLabel.text = "数据解析失败"
                }
            }
        }.resume()
    }

    // MARK: - 设备控制

    private func toggleDevice(_ entityId: String) {
        guard !pending.contains(entityId) else { return }
        pending.insert(entityId)
        let domain = entityId.split(separator: ".").first.map(String.init) ?? ""
        let isOn = allEntities.first(where: { $0.entityId == entityId })?.state == "on"
        let svc = isOn ? "turn_off" : "turn_on"
        guard let u = URL(string: "\(cleanedBaseURL)/api/services/\(domain)/\(svc)") else { return }
        var r = URLRequest(url: u); r.httpMethod = "POST"
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["entity_id": entityId])
        r.timeoutInterval = 10
        urlSession.dataTask(with: r) { [weak self] _, _, _ in
            DispatchQueue.main.async { self?.pending.remove(entityId); self?.loadEntities(showLoading: false) }
        }.resume()
    }

    // MARK: - 交互

    @objc private func toggleSidebar() {
        sidebar.toggle(show: nil, animated: true)
    }

    @objc private func didTapCanvas() {
        if sidebar.isVisible { sidebar.toggle(show: false, animated: true) }
    }
}

// MARK: - CanvasSidebarDelegate

extension CanvasViewController: CanvasSidebarDelegate {
    func sidebarDidRequestAddDevice(_ deviceId: String, deviceName: String, at point: CGPoint?) {
        let domain = deviceId.split(separator: ".").first.map(String.init) ?? ""
        let wType: WidgetType = (domain == "climate") ? .temperature : .device

        var pos: CGPoint
        if let p = point {
            let canvasPt = canvasArea.convert(p, from: nil)
            pos = CGPoint(x: max(10, min(canvasPt.x - 80, canvasArea.bounds.width - 170)),
                          y: max(10, min(canvasPt.y - 30, canvasArea.bounds.height - 100)))
        } else {
            pos = randomCanvasPosition()
        }

        let widgetW: Double = wType == .temperature ? 180 : 160
        let widgetH: Double = wType == .temperature ? 180 : 80

        let w = CanvasWidget(
            id: UUID().uuidString,
            type: wType,
            entityId: deviceId,
            displayName: deviceName,
            x: Double(pos.x),
            y: Double(pos.y),
            width: widgetW,
            height: widgetH,
            zIndex: widgets.count
        )
        widgets.append(w)
        addWidgetView(w)
        updateEmptyHint()
        if sidebar.isVisible { sidebar.toggle(show: false, animated: true) }
    }

    func sidebarDidRequestAddGroup(_ groupId: String, groupName: String, at point: CGPoint?) {
        var pos: CGPoint
        if let p = point {
            let canvasPt = canvasArea.convert(p, from: nil)
            pos = CGPoint(x: max(10, min(canvasPt.x - 80, canvasArea.bounds.width - 170)),
                          y: max(10, min(canvasPt.y - 30, canvasArea.bounds.height - 100)))
        } else {
            pos = randomCanvasPosition()
        }

        let w = CanvasWidget(
            id: UUID().uuidString,
            type: .group,
            entityId: groupId,
            displayName: groupName,
            x: Double(pos.x),
            y: Double(pos.y),
            width: 160,
            height: 80,
            zIndex: widgets.count
        )
        widgets.append(w)
        addWidgetView(w)
        updateEmptyHint()
        if sidebar.isVisible { sidebar.toggle(show: false, animated: true) }
    }

    private func randomCanvasPosition() -> CGPoint {
        let margin: CGFloat = 20
        let area = canvasArea.bounds
        let maxX = max(margin, area.width - 200)
        let maxY = max(margin, area.height - 200)
        let baseX = CGFloat(widgets.count * 30).truncatingRemainder(dividingBy: max(maxX - 100, 1))
        let baseY = CGFloat(widgets.count * 50).truncatingRemainder(dividingBy: max(maxY - 100, 1))
        return CGPoint(x: margin + baseX, y: margin + baseY)
    }

    func sidebarDidToggle(_ visible: Bool) {
        hamburgerBtn.alpha = visible ? 0 : 1
    }

    func sidebarDidTapSettings() {
        let alert = UIAlertController(title: "设置", message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "关闭", style: .cancel))
        present(alert, animated: true)
    }

    func sidebarDidTapWallpaper() {
        let alert = UIAlertController(title: "选择壁纸", message: nil, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "📷  从相册选择", style: .default) { [weak self] _ in
            self?.showPhotoPicker()
        })
        let presets = ["深邃星空", "极光", "炭黑", "浅灰"]
        for name in presets {
            alert.addAction(UIAlertAction(title: "▪️  \(name)", style: .default) { [weak self] _ in
                var cfg = WallpaperConfig.load()
                cfg.imageName = name
                cfg.save()
                self?.loadWallpaper()
            })
        }
        alert.addAction(UIAlertAction(title: "纯色背景", style: .default) { [weak self] _ in
            var cfg = WallpaperConfig.load()
            cfg.imageName = nil
            cfg.backgroundColor = "#1A1A2E"
            cfg.save()
            self?.loadWallpaper()
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        if let popover = alert.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: 20, y: 100, width: 1, height: 1)
        }
        present(alert, animated: true)
    }

    func sidebarDidRequestRefresh() {
        loadEntities()
    }

    func sidebarDidTapQuit() {
        dismiss(animated: true)
    }

    func sidebarDidTapGroup(_ groupId: String, groupName: String) {
        guard var group = allGroups.first(where: { $0.id == groupId }) else { return }
        
        // 创建临时 VC 做设备选择
        let picker = DeviceGroupPickerVC()
        picker.allEntities = allEntities
        picker.group = group
        picker.onSave = { [weak self] updatedGroup in
            guard let self = self else { return }
            var groups = DeviceGroup.loadAll()
            if let idx = groups.firstIndex(where: { $0.id == groupId }) {
                groups[idx] = updatedGroup
                DeviceGroup.saveAll(groups)
                self.allGroups = groups
                self.sidebar.updateGroups(groups)
            }
        }
        let nav = UINavigationController(rootViewController: picker)
        nav.modalPresentationStyle = .formSheet
        present(nav, animated: true)
    }
}

// MARK: - CanvasWidgetDelegate

extension CanvasViewController: CanvasWidgetDelegate {
    func widgetDidStartDrag(_ widget: CanvasWidgetView) {
        canvasArea.bringSubviewToFront(widget)
    }

    func widgetDidMove(_ widget: CanvasWidgetView, delta: CGPoint) {
        // 长按拖动已经直接在 widget 里处理了
    }

    func widgetDidEndDrag(_ widget: CanvasWidgetView) {
        if let idx = widgets.firstIndex(where: { $0.id == widget.dataId }) {
            widgets[idx].frame = widget.frame
        }
    }

    func widgetDidResize(_ widget: CanvasWidgetView, newSize: CGSize) {
        if let idx = widgets.firstIndex(where: { $0.id == widget.dataId }) {
            widgets[idx].frame = widget.frame
        }
    }

    func widgetDidLongPress(_ widget: CanvasWidgetView) {
        canvasArea.bringSubviewToFront(widget)
    }

    func widgetDidTap(_ widget: CanvasWidgetView) {
        switch widget.widgetType {
        case .device:
            let domain = widget.entityId.split(separator: ".").first.map(String.init) ?? ""
            if domain == "light" {
                // 灯光设备 → 显示调光面板
                if let entity = allEntities.first(where: { $0.entityId == widget.entityId }) {
                    let card = CardModel.build(from: entity)
                    let vc = LightControlVC(card: card, config: config) { [weak self] in
                        self?.loadEntities(showLoading: false)
                    }
                    present(vc, animated: true)
                }
            } else {
                toggleDevice(widget.entityId)
            }
        case .group:
            if let g = allGroups.first(where: { $0.id == widget.entityId }) {
                for devId in g.deviceIds { toggleDevice(devId) }
            }
        case .temperature:
            if let entity = allEntities.first(where: { $0.entityId == widget.entityId }) {
                let name = entity.attributes?["friendly_name"]?.value as? String ?? widget.entityId
                let alert = UIAlertController(title: name, message: "状态: \(entity.state)", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "确定", style: .default))
                present(alert, animated: true)
            }
        }
    }

    func widgetDidResize(_ widget: CanvasWidgetView, delta: CGPoint) {}
}

// MARK: - UIColor hex 扩展

extension UIColor {
    convenience init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s = String(s.dropFirst()) }
        guard s.count == 6, let v = UInt64(s, radix: 16) else { return nil }
        self.init(red: CGFloat((v >> 16) & 0xFF)/255, green: CGFloat((v >> 8) & 0xFF)/255, blue: CGFloat(v & 0xFF)/255, alpha: 1)
    }
}

// MARK: - 设备集合选择器

class DeviceGroupPickerVC: UITableViewController {

    var allEntities: [HAEntityModel] = []
    var group = DeviceGroup(id: "", name: "", deviceIds: [], icon: "📦")
    var onSave: ((DeviceGroup) -> Void)?

    private var sortedDevices: [(entityId: String, name: String, domain: String)] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = group.name
        view.backgroundColor = UIColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 1)

        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "完成 (\(group.deviceIds.count))", style: .done, target: self, action: #selector(saveAndDismiss))
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "取消", style: .plain, target: self, action: #selector(dismissSelf))

        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "c")
        tableView.backgroundColor = UIColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 1)
        tableView.separatorColor = UIColor(white: 0.12, alpha: 1)

        // 排序设备
        let domainOrder = ["light","switch","fan","cover","climate","sensor","media_player","lock","vacuum","person","binary_sensor","humidifier"]
        let orderMap = Dictionary(uniqueKeysWithValues: domainOrder.enumerated().map { ($0.element, $0.offset) })

        for e in allEntities {
            let d = e.entityId.split(separator: ".").first.map(String.init) ?? ""
            let n = e.attributes?["friendly_name"]?.value as? String ?? e.entityId
            sortedDevices.append((e.entityId, n, d))
        }
        sortedDevices.sort { a, b in
            let ad = orderMap[a.domain] ?? 99
            let bd = orderMap[b.domain] ?? 99
            if ad != bd { return ad < bd }
            return a.name < b.name
        }
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sortedDevices.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "c", for: indexPath)
        let dev = sortedDevices[indexPath.row]
        let isSelected = group.deviceIds.contains(dev.entityId)

        cell.textLabel?.text = "\(isSelected ? "✅" : "  ")  \(dev.name)"
        cell.textLabel?.textColor = .white
        cell.textLabel?.font = .systemFont(ofSize: 14)
        cell.backgroundColor = UIColor(white: 0.09, alpha: 1)
        cell.tintColor = UIColor(red: 0, green: 0.78, blue: 1, alpha: 1)
        cell.selectionStyle = .none
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let dev = sortedDevices[indexPath.row]
        if let idx = group.deviceIds.firstIndex(of: dev.entityId) {
            group.deviceIds.remove(at: idx)
        } else {
            group.deviceIds.append(dev.entityId)
        }
        tableView.reloadRows(at: [indexPath], with: .none)
        navigationItem.rightBarButtonItem?.title = "完成 (\(group.deviceIds.count))"
    }

    @objc private func saveAndDismiss() {
        onSave?(group)
        dismiss(animated: true)
    }

    @objc private func dismissSelf() {
        dismiss(animated: true)
    }
}
