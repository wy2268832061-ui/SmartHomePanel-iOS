import UIKit

// MARK: - Anthology Home — Editorial Smart Home Dashboard

class AnthologyMainVC: UIViewController {

    // MARK: 状态
    private let config: HAConfig
    private var cleanedURL: String { didSet { loadData() } }
    private var entities: [HAEntityModel] = []
    private var activeTab = "dashboard"
    private var isRefreshing = false
    private var isEditingDashboard = false
    private var dashDeviceIds: Set<String> = []
    private var pendingToggles = Set<String>()

    // MARK: 导航
    private let navItems: [(id: String, icon: String, label: String, sub: String)] = [
        ("dashboard", "📊", "主控制面板", "MAIN PANEL"),
        ("lights", "💡", "灯光管理", "LIGHTS"),
        ("climate", "🌡", "环境控制", "CLIMATE"),
        ("security", "🔒", "安防监控", "SECURITY"),
    ]

    // MARK: 视图
    private let sidebar = UIView()
    private let contentScroll = UIScrollView()
    private var sidebarLead: NSLayoutConstraint!
    private var isSidebarOpen = true
    private var navBtns: [UIButton] = []

    private let dashPage = UIScrollView()
    private let lightsPage = UIScrollView()
    private let climatePage = UIScrollView()
    private let securityPage = UIScrollView()

    private var dashStack: UIStackView!
    private var lightsStack: UIStackView!
    private var climateStack: UIStackView!
    private var securityStack: UIStackView!

    init(config: HAConfig) {
        self.config = config
        self.cleanedURL = cleanedBase(config.baseURL)
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = bgCream
        setupSidebar()
        setupContent()
        buildDashboard()
        buildLightsPage()
        buildClimatePage()
        buildSecurityPage()
        showTab("dashboard")
        loadDashboardDevices()
        loadData()
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            guard let self = self, !self.isRefreshing else { return }
            self.loadData()
        }
    }

    // MARK: - UserDefaults 仪表盘设备

    private func loadDashboardDevices() {
        if let ids = UserDefaults.standard.array(forKey: "dash_device_ids") as? [String] {
            dashDeviceIds = Set(ids)
        }
    }
    private func saveDashboardDevices() {
        UserDefaults.standard.set(Array(dashDeviceIds), forKey: "dash_device_ids")
    }

    // MARK: - 侧栏

    private func setupSidebar() {
        sidebar.backgroundColor = darkGlass
        sidebar.translatesAutoresizingMaskIntoConstraints = false
        sidebar.layer.borderWidth = 0.5
        sidebar.layer.borderColor = UIColor(white: 1, alpha: 0.06).cgColor
        view.addSubview(sidebar)

        let ham = UIButton(type: .system)
        ham.setTitle("☰", for: .normal)
        ham.titleLabel?.font = .systemFont(ofSize: 18)
        ham.setTitleColor(UIColor(white: 0.7, alpha: 1), for: .normal)
        ham.addTarget(self, action: #selector(toggleSidebar), for: .touchUpInside)
        ham.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(ham)

        let edL = UILabel()
        edL.text = "Anthology Home"
        edL.font = .systemFont(ofSize: 18, weight: .light)
        edL.textColor = accentOrange
        edL.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(edL)

        let issueL = UILabel()
        issueL.text = "Issue No. 04"
        issueL.font = .systemFont(ofSize: 9, weight: .bold)
        issueL.textColor = UIColor(white: 0.4, alpha: 1)
        issueL.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(issueL)

        let av = UIView()
        av.backgroundColor = whiteGlass
        av.layer.cornerRadius = 24
        av.layer.borderWidth = 0.5
        av.layer.borderColor = UIColor(white: 1, alpha: 0.08).cgColor
        av.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(av)

        let avL = UILabel()
        avL.text = "👤"; avL.font = .systemFont(ofSize: 22)
        avL.translatesAutoresizingMaskIntoConstraints = false
        av.addSubview(avL)

        let homeL = UILabel()
        homeL.text = "智能家居舱"
        homeL.font = .systemFont(ofSize: 15, weight: .bold)
        homeL.textColor = UIColor(white: 0.9, alpha: 1)
        homeL.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(homeL)

        let onlineL = UILabel()
        onlineL.text = "Online"; onlineL.font = .systemFont(ofSize: 9, weight: .semibold)
        onlineL.textColor = UIColor(red: 0.3, green: 0.8, blue: 0.4, alpha: 0.8)
        onlineL.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(onlineL)

        let dot = UIView()
        dot.backgroundColor = UIColor(red: 0.3, green: 0.8, blue: 0.4, alpha: 1)
        dot.layer.cornerRadius = 4
        dot.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(dot)

        var prevBtn: UIButton?
        for (idx, item) in navItems.enumerated() {
            let btn = UIButton(type: .system)
            btn.tag = idx
            btn.translatesAutoresizingMaskIntoConstraints = false
            btn.layer.cornerRadius = 6
            btn.addTarget(self, action: #selector(navTap(_:)), for: .touchUpInside)
            sidebar.addSubview(btn)
            navBtns.append(btn)

            let icon = UILabel()
            icon.text = item.icon; icon.font = .systemFont(ofSize: 16)
            icon.translatesAutoresizingMaskIntoConstraints = false
            btn.addSubview(icon)

            let label = UILabel()
            label.text = item.label; label.font = .systemFont(ofSize: 11, weight: .bold)
            label.textColor = UIColor(white: 0.5, alpha: 1)
            label.translatesAutoresizingMaskIntoConstraints = false
            btn.addSubview(label)

            let sub = UILabel()
            sub.text = item.sub; sub.font = .systemFont(ofSize: 8, weight: .bold)
            sub.textColor = UIColor(white: 0.3, alpha: 1)
            sub.translatesAutoresizingMaskIntoConstraints = false
            btn.addSubview(sub)

            NSLayoutConstraint.activate([
                btn.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 16),
                btn.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor, constant: -16),
                btn.heightAnchor.constraint(equalToConstant: 56),
                icon.centerYAnchor.constraint(equalTo: btn.centerYAnchor),
                icon.leadingAnchor.constraint(equalTo: btn.leadingAnchor, constant: 14),
                icon.widthAnchor.constraint(equalToConstant: 24),
                label.topAnchor.constraint(equalTo: btn.topAnchor, constant: 12),
                label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
                sub.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 2),
                sub.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            ])
            if let p = prevBtn {
                btn.topAnchor.constraint(equalTo: p.bottomAnchor, constant: 2).isActive = true
            } else {
                btn.topAnchor.constraint(equalTo: av.bottomAnchor, constant: 28).isActive = true
            }
            prevBtn = btn
        }

        sidebarLead = sidebar.leadingAnchor.constraint(equalTo: view.leadingAnchor)
        NSLayoutConstraint.activate([
            sidebar.topAnchor.constraint(equalTo: view.topAnchor),
            sidebar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: 270),
            sidebarLead,

            ham.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            ham.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor, constant: -16),
            ham.widthAnchor.constraint(equalToConstant: 36), ham.heightAnchor.constraint(equalToConstant: 36),

            edL.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            edL.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 24),
            issueL.centerYAnchor.constraint(equalTo: edL.centerYAnchor),
            issueL.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor, constant: -24),

            av.topAnchor.constraint(equalTo: edL.bottomAnchor, constant: 24),
            av.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 24),
            av.widthAnchor.constraint(equalToConstant: 48), av.heightAnchor.constraint(equalToConstant: 48),
            avL.centerXAnchor.constraint(equalTo: av.centerXAnchor),
            avL.centerYAnchor.constraint(equalTo: av.centerYAnchor),

            homeL.topAnchor.constraint(equalTo: av.topAnchor, constant: 6),
            homeL.leadingAnchor.constraint(equalTo: av.trailingAnchor, constant: 12),
            dot.leadingAnchor.constraint(equalTo: av.trailingAnchor, constant: 12),
            dot.topAnchor.constraint(equalTo: homeL.bottomAnchor, constant: 6),
            dot.widthAnchor.constraint(equalToConstant: 8), dot.heightAnchor.constraint(equalToConstant: 8),
            onlineL.centerYAnchor.constraint(equalTo: dot.centerYAnchor),
            onlineL.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 4),
        ])

        updateNavStyles()
        let edgePan = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(edgeSwipe(_:)))
        edgePan.edges = .left
        view.addGestureRecognizer(edgePan)
    }

    @objc private func toggleSidebar() {
        isSidebarOpen.toggle()
        UIView.animate(withDuration: 0.25) {
            self.sidebarLead.constant = self.isSidebarOpen ? 0 : -280
            self.view.layoutIfNeeded()
        }
    }

    @objc private func edgeSwipe(_ g: UIScreenEdgePanGestureRecognizer) {
        if g.state == .recognized {
            isSidebarOpen = true
            UIView.animate(withDuration: 0.25) {
                self.sidebarLead.constant = 0
                self.view.layoutIfNeeded()
            }
        }
    }

    @objc private func navTap(_ sender: UIButton) { showTab(navItems[sender.tag].id) }
    private func showTab(_ id: String) {
        activeTab = id; updateNavStyles()
        dashPage.isHidden = id != "dashboard"
        lightsPage.isHidden = id != "lights"
        climatePage.isHidden = id != "climate"
        securityPage.isHidden = id != "security"
    }

    private func updateNavStyles() {
        for (i, btn) in navBtns.enumerated() {
            let isActive = activeTab == navItems[i].id
            btn.backgroundColor = isActive ? whiteGlass : .clear
            for sub in btn.subviews {
                if let l = sub as? UILabel, l.font.pointSize == 11 {
                    l.textColor = isActive ? accentOrange : UIColor(white: 0.5, alpha: 1)
                }
            }
        }
    }

    // MARK: - 内容区

    private func setupContent() {
        contentScroll.backgroundColor = .clear
        contentScroll.showsVerticalScrollIndicator = false
        contentScroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(contentScroll)

        NSLayoutConstraint.activate([
            contentScroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            contentScroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentScroll.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            contentScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])

        for page in [dashPage, lightsPage, climatePage, securityPage] {
            page.backgroundColor = .clear
            page.showsVerticalScrollIndicator = false
            page.translatesAutoresizingMaskIntoConstraints = false
            contentScroll.addSubview(page)
            NSLayoutConstraint.activate([
                page.topAnchor.constraint(equalTo: contentScroll.topAnchor),
                page.bottomAnchor.constraint(equalTo: contentScroll.bottomAnchor),
                page.leadingAnchor.constraint(equalTo: contentScroll.leadingAnchor),
                page.trailingAnchor.constraint(equalTo: contentScroll.trailingAnchor),
                page.widthAnchor.constraint(equalTo: contentScroll.widthAnchor),
                page.heightAnchor.constraint(greaterThanOrEqualTo: contentScroll.heightAnchor),
            ])
        }
    }

    // MARK: - 构建 Dashboard

    private func buildDashboard() {
        let stack = UIStackView()
        stack.axis = .vertical; stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        dashPage.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: dashPage.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: dashPage.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: dashPage.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: dashPage.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: dashPage.widthAnchor, constant: -48),
        ])
        dashStack = stack

        let catL = UILabel()
        catL.text = "MAISON CATALOGUE / VOLUME IV"
        catL.font = .systemFont(ofSize: 9, weight: .bold)
        catL.textColor = accentOrange.withAlphaComponent(0.7)
        stack.addArrangedSubview(catL)

        let titleL = UILabel()
        titleL.text = "早上好，用户"
        titleL.font = .systemFont(ofSize: 30, weight: .bold)
        titleL.textColor = textPrimary
        stack.addArrangedSubview(titleL)

        let subL = UILabel()
        subL.text = "今天是舒适的一天，室外气候宜人。"
        subL.font = .systemFont(ofSize: 13); subL.textColor = textSecondary
        stack.addArrangedSubview(subL)

        // Weather
        let weatherCard = DarkGlassView()
        weatherCard.translatesAutoresizingMaskIntoConstraints = false
        weatherCard.heightAnchor.constraint(equalToConstant: 72).isActive = true
        stack.addArrangedSubview(weatherCard)

        let wIcon = UILabel(); wIcon.text = "🌤"; wIcon.font = .systemFont(ofSize: 28)
        wIcon.translatesAutoresizingMaskIntoConstraints = false
        weatherCard.addSubview(wIcon)
        let wTemp = UILabel(); wTemp.text = "24°C"
        wTemp.font = .systemFont(ofSize: 22, weight: .bold)
        wTemp.textColor = UIColor(white: 0.9, alpha: 1)
        wTemp.translatesAutoresizingMaskIntoConstraints = false
        weatherCard.addSubview(wTemp)
        let wCond = UILabel(); wCond.text = "Sunny"; wCond.font = .systemFont(ofSize: 10, weight: .bold)
        wCond.textColor = UIColor(white: 0.5, alpha: 1)
        wCond.translatesAutoresizingMaskIntoConstraints = false
        weatherCard.addSubview(wCond)
        let sep = UIView(); sep.backgroundColor = UIColor(white: 1, alpha: 0.08)
        sep.translatesAutoresizingMaskIntoConstraints = false
        weatherCard.addSubview(sep)
        let huL = UILabel(); huL.text = "Humidity\n42%"
        huL.font = .systemFont(ofSize: 10); huL.textColor = UIColor(white: 0.5, alpha: 1)
        huL.numberOfLines = 2; huL.textAlignment = .center
        huL.translatesAutoresizingMaskIntoConstraints = false
        weatherCard.addSubview(huL)

        NSLayoutConstraint.activate([
            wIcon.centerYAnchor.constraint(equalTo: weatherCard.centerYAnchor),
            wIcon.leadingAnchor.constraint(equalTo: weatherCard.leadingAnchor, constant: 20),
            wTemp.topAnchor.constraint(equalTo: weatherCard.topAnchor, constant: 14),
            wTemp.leadingAnchor.constraint(equalTo: wIcon.trailingAnchor, constant: 14),
            wCond.topAnchor.constraint(equalTo: wTemp.bottomAnchor, constant: 2),
            wCond.leadingAnchor.constraint(equalTo: wIcon.trailingAnchor, constant: 14),
            sep.centerYAnchor.constraint(equalTo: weatherCard.centerYAnchor),
            sep.widthAnchor.constraint(equalToConstant: 1),
            sep.heightAnchor.constraint(equalToConstant: 32),
            sep.trailingAnchor.constraint(equalTo: weatherCard.trailingAnchor, constant: -80),
            huL.centerYAnchor.constraint(equalTo: weatherCard.centerYAnchor),
            huL.trailingAnchor.constraint(equalTo: weatherCard.trailingAnchor, constant: -16),
        ])

        // Scenes
        let sceneH = UILabel()
        sceneH.text = "快捷场景档案 / Quick-Scene Chronicles"
        sceneH.font = .systemFont(ofSize: 11, weight: .bold)
        sceneH.textColor = textPrimary
        stack.addArrangedSubview(sceneH)

        let sceneGrid = UIStackView()
        sceneGrid.axis = .horizontal; sceneGrid.spacing = 10
        sceneGrid.distribution = .fillEqually
        sceneGrid.translatesAutoresizingMaskIntoConstraints = false
        sceneGrid.heightAnchor.constraint(equalToConstant: 140).isActive = true
        stack.addArrangedSubview(sceneGrid)

        for (icon, name, sub) in [("🏠","我回家了","开启基本灯光与温控"),("🚪","我出门了","一键关闭用电设备"),("🎬","观影模式","适度调暗营造氛围"),("🌙","睡眠模式","安防布防维持室温")] {
            sceneGrid.addArrangedSubview(AnthologySceneCard(name: name, icon: icon, subtitle: sub))
        }

        // Device header + edit button
        let devHeaderRow = UIStackView()
        devHeaderRow.axis = .horizontal
        devHeaderRow.distribution = .equalSpacing
        devHeaderRow.alignment = .center
        stack.addArrangedSubview(devHeaderRow)

        let devH = UILabel()
        devH.text = "常用状态控制器 / Core Controls"
        devH.font = .systemFont(ofSize: 11, weight: .bold)
        devH.textColor = textPrimary
        devHeaderRow.addArrangedSubview(devH)

        let editBtn = UIButton(type: .system)
        editBtn.setTitle(isEditingDashboard ? "完成" : "编辑", for: .normal)
        editBtn.titleLabel?.font = .systemFont(ofSize: 11, weight: .bold)
        editBtn.setTitleColor(accentOrange, for: .normal)
        editBtn.addTarget(self, action: #selector(toggleEditMode), for: .touchUpInside)
        devHeaderRow.addArrangedSubview(editBtn)
        editDashBtn = editBtn

        let devGrid = UIView()
        devGrid.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(devGrid)
        deviceGridRef = devGrid
    }

    private weak var editDashBtn: UIButton?

    @objc private func toggleEditMode() {
        isEditingDashboard.toggle()
        editDashBtn?.setTitle(isEditingDashboard ? "完成" : "编辑", for: .normal)
        reloadDashboard()
    }

    // MARK: - 构建其他页面

    private func buildLightsPage() {
        let stack = UIStackView(); stack.axis = .vertical; stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        lightsPage.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: lightsPage.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: lightsPage.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: lightsPage.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: lightsPage.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: lightsPage.widthAnchor, constant: -48),
        ])
        lightsStack = stack
        let catL = UILabel(); catL.text = "ANTHOLOGY SERIES / LUMINARIES"
        catL.font = .systemFont(ofSize: 9, weight: .bold); catL.textColor = accentOrange.withAlphaComponent(0.7)
        stack.addArrangedSubview(catL)
        let t = UILabel(); t.text = "全屋灯光管理"; t.font = .systemFont(ofSize: 28, weight: .bold); t.textColor = textPrimary
        stack.addArrangedSubview(t)
        let s = UILabel(); s.text = "单击卡片直接开关 · 长按弹出调光面板"; s.font = .systemFont(ofSize: 13); s.textColor = textSecondary
        stack.addArrangedSubview(s)
    }

    private func buildClimatePage() {
        let stack = UIStackView(); stack.axis = .vertical; stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        climatePage.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: climatePage.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: climatePage.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: climatePage.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: climatePage.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: climatePage.widthAnchor, constant: -48),
        ])
        climateStack = stack
        let catL = UILabel(); catL.text = "ENVIRONMENT / THERMAL COMFORT"
        catL.font = .systemFont(ofSize: 9, weight: .bold); catL.textColor = accentOrange.withAlphaComponent(0.7)
        stack.addArrangedSubview(catL)
        let t = UILabel(); t.text = "环境控制"; t.font = .systemFont(ofSize: 28, weight: .bold); t.textColor = textPrimary
        stack.addArrangedSubview(t)
        let s = UILabel(); s.text = "智能温控系统"; s.font = .systemFont(ofSize: 13); s.textColor = textSecondary
        stack.addArrangedSubview(s)
    }

    private func buildSecurityPage() {
        let stack = UIStackView(); stack.axis = .vertical; stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        securityPage.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: securityPage.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: securityPage.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: securityPage.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: securityPage.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: securityPage.widthAnchor, constant: -48),
        ])
        securityStack = stack
        let catL = UILabel(); catL.text = "SECURITY / SURVEILLANCE"
        catL.font = .systemFont(ofSize: 9, weight: .bold); catL.textColor = accentOrange.withAlphaComponent(0.7)
        stack.addArrangedSubview(catL)
        let t = UILabel(); t.text = "安防监控"; t.font = .systemFont(ofSize: 28, weight: .bold); t.textColor = textPrimary
        stack.addArrangedSubview(t)
        let s = UILabel(); s.text = "实时监控与安全系统"; s.font = .systemFont(ofSize: 13); s.textColor = textSecondary
        stack.addArrangedSubview(s)
    }

    // MARK: - 数据

    private func loadData() {
        guard !isRefreshing else { return }
        isRefreshing = true
        var r = URLRequest(url: URL(string: "\(cleanedURL)/api/states")!)
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.timeoutInterval = 10
        URLSession(configuration: .default, delegate: SelfCertDelegate(), delegateQueue: nil)
            .dataTask(with: r) { [weak self] data, resp, error in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.isRefreshing = false
                    guard let d = data, let http = resp as? HTTPURLResponse, http.statusCode == 200 else { return }
                    do {
                        let ms = try JSONDecoder().decode([HAEntityModel].self, from: d)
                        let keep: Set = ["light","switch","fan","cover","lock","sensor",
                                         "binary_sensor","climate","media_player","person",
                                         "device_tracker","vacuum","humidifier"]
                        self.entities = ms.filter { keep.contains(domainOf($0.entityId)) }
                        self.reloadAll()
                    } catch {}
                }
            }.resume()
    }

    private func reloadAll() { reloadDashboard(); reloadLights(); reloadClimate(); reloadSecurity() }

    private weak var deviceGridRef: UIView?
    private var trackedCards: [UIView] = []

    // MARK: - Dashboard reload

    private func reloadDashboard() {
        guard let grid = deviceGridRef else { return }
        grid.subviews.forEach { $0.removeFromSuperview() }
        trackedCards.removeAll()

        let selectedEntities: [HAEntityModel]
        if dashDeviceIds.isEmpty {
            let top = Array(entities.prefix(6))
            dashDeviceIds = Set(top.map { $0.entityId })
            saveDashboardDevices()
            selectedEntities = top
        } else {
            selectedEntities = entities.filter { dashDeviceIds.contains($0.entityId) }
        }

        let w = (grid.superview?.frame.width ?? 300) - 48
        if w <= 0 || selectedEntities.isEmpty { return }
        let cardW = (w - 10) / 2

        for (i, e) in selectedEntities.enumerated() {
            let card = AnthologyCard()
            card.set(entity: e)
            card.translatesAutoresizingMaskIntoConstraints = false
            grid.addSubview(card)
            trackedCards.append(card)

            let col = i % 2; let row = i / 2
            NSLayoutConstraint.activate([
                card.widthAnchor.constraint(equalToConstant: cardW),
                card.heightAnchor.constraint(equalToConstant: cardW * 1.1),
            ])
            if col == 0 {
                card.leadingAnchor.constraint(equalTo: grid.leadingAnchor).isActive = true
            } else {
                card.trailingAnchor.constraint(equalTo: grid.trailingAnchor).isActive = true
            }
            card.topAnchor.constraint(equalTo: grid.topAnchor, constant: CGFloat(row) * (cardW * 1.1 + 10)).isActive = true
            if i == selectedEntities.count - 1 {
                card.bottomAnchor.constraint(equalTo: grid.bottomAnchor).isActive = true
            }

            // 单击 = 开关
            let tap = UITapGestureRecognizer(target: self, action: #selector(cardTapped(_:)))
            card.addGestureRecognizer(tap)
            card.isUserInteractionEnabled = true

            // 长按 = 调光弹窗 (仅 lights)
            if domainOf(e.entityId) == "light" {
                let long = UILongPressGestureRecognizer(target: self, action: #selector(cardLongPressed(_:)))
                long.minimumPressDuration = 0.4
                card.addGestureRecognizer(long)
            }

            // 编辑模式：删除圆钮
            if isEditingDashboard {
                let delBtn = UIButton(type: .system)
                delBtn.setTitle("✕", for: .normal)
                delBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
                delBtn.setTitleColor(UIColor(white: 0.4, alpha: 1), for: .normal)
                delBtn.backgroundColor = UIColor.black.withAlphaComponent(0.55)
                delBtn.layer.cornerRadius = 12
                delBtn.addTarget(self, action: #selector(deleteDashCard(_:)), for: .touchUpInside)
                delBtn.translatesAutoresizingMaskIntoConstraints = false
                card.addSubview(delBtn)
                NSLayoutConstraint.activate([
                    delBtn.topAnchor.constraint(equalTo: card.topAnchor, constant: 4),
                    delBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -4),
                    delBtn.widthAnchor.constraint(equalToConstant: 24),
                    delBtn.heightAnchor.constraint(equalToConstant: 24),
                ])
            }
        }

        // 编辑模式：底部添加按钮
        if isEditingDashboard {
            let addBtn = UIButton(type: .system)
            addBtn.setTitle("+ 添加设备", for: .normal)
            addBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
            addBtn.setTitleColor(accentOrange, for: .normal)
            addBtn.backgroundColor = UIColor(white: 0.05, alpha: 0.7)
            addBtn.layer.cornerRadius = 12
            addBtn.layer.borderWidth = 1
            addBtn.layer.borderColor = accentOrange.cgColor
            addBtn.addTarget(self, action: #selector(addDashDevice), for: .touchUpInside)
            addBtn.translatesAutoresizingMaskIntoConstraints = false
            grid.addSubview(addBtn)
            let addY = CGFloat((selectedEntities.count + 1) / 2) * (cardW * 1.1 + 10)
            NSLayoutConstraint.activate([
                addBtn.topAnchor.constraint(equalTo: grid.topAnchor, constant: addY),
                addBtn.leadingAnchor.constraint(equalTo: grid.leadingAnchor),
                addBtn.trailingAnchor.constraint(equalTo: grid.trailingAnchor),
                addBtn.heightAnchor.constraint(equalToConstant: 48),
                addBtn.bottomAnchor.constraint(equalTo: grid.bottomAnchor),
            ])
        }
    }

    @objc private func deleteDashCard(_ sender: UIButton) {
        guard let card = sender.superview as? AnthologyCard else { return }
        dashDeviceIds.remove(card.entityId); saveDashboardDevices(); reloadDashboard()
    }

    @objc private func addDashDevice() {
        let picker = DashDevicePickerVC(entities: entities, selected: dashDeviceIds) { [weak self] addedId in
            guard let self = self else { return }
            if self.dashDeviceIds.contains(addedId) { self.dashDeviceIds.remove(addedId) }
            else { self.dashDeviceIds.insert(addedId) }
            self.saveDashboardDevices(); self.reloadDashboard()
        }
        present(picker, animated: true)
    }

    // MARK: - 设备操作

    @objc private func cardTapped(_ g: UITapGestureRecognizer) {
        guard let card = g.view as? AnthologyCard, !card.entityId.isEmpty else { return }
        toggleDevice(card.entityId)
    }

    @objc private func cardLongPressed(_ g: UILongPressGestureRecognizer) {
        guard g.state == .began else { return }
        guard let card = g.view as? AnthologyCard, !card.entityId.isEmpty else { return }
        guard let entity = entities.first(where: { $0.entityId == card.entityId }) else { return }
        guard domainOf(entity.entityId) == "light" else { return }
        let pop = AnthologyLightPopup(entity: entity, config: config) { [weak self] in
            self?.loadData()
        }
        present(pop, animated: true)
    }

    private func toggleDevice(_ eid: String) {
        guard !pendingToggles.contains(eid) else { return }
        pendingToggles.insert(eid)
        let d = domainOf(eid)
        let on = entities.first(where: { $0.entityId == eid })?.state == "on"
        let svc = on ? "turn_off" : "turn_on"
        var r = URLRequest(url: URL(string: "\(cleanedURL)/api/services/\(d)/\(svc)")!)
        r.httpMethod = "POST"
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["entity_id": eid])
        r.timeoutInterval = 5
        URLSession(configuration: .default, delegate: SelfCertDelegate(), delegateQueue: nil)
            .dataTask(with: r) { [weak self] _, _, _ in
                DispatchQueue.main.async {
                    self?.pendingToggles.remove(eid)
                    self?.loadData()
                }
            }.resume()
    }

    // MARK: - 更新子页面

    private func reloadLights() {
        guard let stack = lightsStack else { return }
        while stack.arrangedSubviews.count > 4 { stack.arrangedSubviews.last?.removeFromSuperview() }
        let lights = entities.filter { domainOf($0.entityId) == "light" }
        if lights.isEmpty {
            let l = UILabel(); l.text = "No lights found"; l.textColor = textSecondary; l.font = .systemFont(ofSize: 13)
            stack.addArrangedSubview(l)
        }
        for e in lights {
            let card = AnthologyCard(); card.set(entity: e)
            card.translatesAutoresizingMaskIntoConstraints = false
            card.heightAnchor.constraint(equalToConstant: 80).isActive = true
            stack.addArrangedSubview(card)
            let tap = UITapGestureRecognizer(target: self, action: #selector(cardTapped(_:)))
            card.addGestureRecognizer(tap); card.isUserInteractionEnabled = true
            let long = UILongPressGestureRecognizer(target: self, action: #selector(cardLongPressed(_:)))
            long.minimumPressDuration = 0.4
            card.addGestureRecognizer(long)
        }
    }

    private func reloadClimate() {
        guard let stack = climateStack else { return }
        while stack.arrangedSubviews.count > 4 { stack.arrangedSubviews.last?.removeFromSuperview() }
        let cs = entities.filter { domainOf($0.entityId) == "climate" }
        if cs.isEmpty {
            let l = UILabel(); l.text = "No climate devices found"; l.textColor = textSecondary; l.font = .systemFont(ofSize: 13)
            stack.addArrangedSubview(l)
        }
        for e in cs {
            let card = AnthologyCard(); card.set(entity: e)
            card.translatesAutoresizingMaskIntoConstraints = false
            card.heightAnchor.constraint(equalToConstant: 80).isActive = true
            stack.addArrangedSubview(card)
            let tap = UITapGestureRecognizer(target: self, action: #selector(cardTapped(_:)))
            card.addGestureRecognizer(tap); card.isUserInteractionEnabled = true
        }
    }

    private func reloadSecurity() {
        guard let stack = securityStack else { return }
        while stack.arrangedSubviews.count > 4 { stack.arrangedSubviews.last?.removeFromSuperview() }
        let ss = entities.filter { ["lock","binary_sensor"].contains(domainOf($0.entityId)) }
        if ss.isEmpty {
            let l = UILabel(); l.text = "No security devices found"; l.textColor = textSecondary; l.font = .systemFont(ofSize: 13)
            stack.addArrangedSubview(l)
        }
        for e in ss {
            let card = AnthologyCard(); card.set(entity: e)
            card.translatesAutoresizingMaskIntoConstraints = false
            card.heightAnchor.constraint(equalToConstant: 80).isActive = true
            stack.addArrangedSubview(card)
            let tap = UITapGestureRecognizer(target: self, action: #selector(cardTapped(_:)))
            card.addGestureRecognizer(tap); card.isUserInteractionEnabled = true
        }
    }
}