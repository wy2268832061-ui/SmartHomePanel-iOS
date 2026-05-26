import UIKit

// MARK: - Lumina Home — Main Dashboard (iOS 12 Native)

class LuminaMainVC: UIViewController {

    // MARK: 状态
    private let config: HAConfig
    private var cleanedURL: String { didSet { refresh() } }
    private var entities: [HAEntityModel] = []
    private var activePage: Int = 0 // 0=dash, 1=lights, 2=climate, 3=security, 4=settings
    private var isRefreshing = false
    private var pendingToggles = Set<String>()

    // MARK: 侧栏
    private let sidebar = UIView()
    private let contentArea = UIView()
    private var sidebarLeading: NSLayoutConstraint!
    private var isSidebarOpen = true

    // MARK: 子页面
    private let dashView = UIScrollView()
    private let lightsView = UIScrollView()
    private let climateView = UIScrollView()
    private let securityView = UIScrollView()
    private lazy var settingsVC: SettingsVC = {
        let svc = SettingsVC()
        svc.config = config
        svc.onReconnect = { [weak self] cfg in
            guard let self = self else { return }
            var u = cfg.baseURL.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if !u.hasPrefix("http") { u = "http://" + u }
            self.cleanedURL = u
        }
        return svc
    }()

    // MARK: 导航
    private let navItems: [(icon: String, name: String)] = [
        ("📊","Dashboard"), ("💡","Lights"), ("🌡","Climate"),
        ("🔒","Security"), ("⚙","Settings")
    ]
    private var navButtons: [UIButton] = []

    // MARK: 初始化
    init(config: HAConfig) {
        self.config = config
        var url = config.baseURL.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !url.hasPrefix("http") { url = "http://" + url }
        self.cleanedURL = url
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.05, green: 0.05, blue: 0.07, alpha: 1)
        setupSidebar()
        setupContentArea()
        buildDashboard()
        buildLightsPage()
        buildClimatePage()
        buildSecurityPage()
        // Settings is already a separate VC
        addChild(settingsVC)
        settingsVC.view.translatesAutoresizingMaskIntoConstraints = false
        contentArea.addSubview(settingsVC.view)
        NSLayoutConstraint.activate([
            settingsVC.view.topAnchor.constraint(equalTo: contentArea.topAnchor),
            settingsVC.view.bottomAnchor.constraint(equalTo: contentArea.bottomAnchor),
            settingsVC.view.leadingAnchor.constraint(equalTo: contentArea.leadingAnchor),
            settingsVC.view.trailingAnchor.constraint(equalTo: contentArea.trailingAnchor),
        ])
        settingsVC.didMove(toParent: self)
        settingsVC.view.isHidden = true

        // 默认显示 lights 或 dashboard
        showPage(0)

        // 加载数据
        refresh()
    }

    // MARK: - 侧栏

    private func setupSidebar() {
        sidebar.backgroundColor = UIColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 0.95)
        sidebar.translatesAutoresizingMaskIntoConstraints = false
        sidebar.layer.borderWidth = 0.5
        sidebar.layer.borderColor = UIColor(white: 1, alpha: 0.08).cgColor
        view.addSubview(sidebar)

        // 汉堡按钮控制侧栏
        let hamburger = UIButton(type: .system)
        hamburger.setTitle("☰", for: .normal)
        hamburger.titleLabel?.font = .systemFont(ofSize: 22)
        hamburger.setTitleColor(UIColor(white: 0.7, alpha: 1), for: .normal)
        hamburger.addTarget(self, action: #selector(toggleSidebar), for: .touchUpInside)
        hamburger.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hamburger)

        // 用户头像 + 标题
        let avatar = UIView()
        avatar.backgroundColor = UIColor(red: 1, green: 0.58, blue: 0, alpha: 0.3)
        avatar.layer.cornerRadius = 24
        avatar.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(avatar)

        let avatarL = UILabel()
        avatarL.text = "👤"
        avatarL.font = .systemFont(ofSize: 22)
        avatarL.translatesAutoresizingMaskIntoConstraints = false
        avatar.addSubview(avatarL)

        let homeL = UILabel()
        homeL.text = "Our Home"
        homeL.font = .systemFont(ofSize: 22, weight: .semibold)
        homeL.textColor = UIColor(white: 0.9, alpha: 1)
        homeL.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(homeL)

        let subL = UILabel()
        subL.text = "All systems normal"
        subL.font = .systemFont(ofSize: 13)
        subL.textColor = UIColor(white: 0.5, alpha: 1)
        subL.translatesAutoresizingMaskIntoConstraints = false
        sidebar.addSubview(subL)

        // 导航按钮
        var prevBtn: UIButton?
        for (i, item) in navItems.enumerated() {
            let btn = UIButton(type: .system)
            btn.tag = i
            btn.setTitle("  \(item.icon)  \(item.name)", for: .normal)
            btn.titleLabel?.font = i == 0 ? .systemFont(ofSize: 13, weight: .bold) : .systemFont(ofSize: 15)
            btn.contentHorizontalAlignment = .left
            btn.addTarget(self, action: #selector(navTap(_:)), for: .touchUpInside)
            btn.translatesAutoresizingMaskIntoConstraints = false
            btn.layer.cornerRadius = 10
            sidebar.addSubview(btn)
            navButtons.append(btn)

            NSLayoutConstraint.activate([
                btn.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 16),
                btn.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor, constant: -16),
                btn.heightAnchor.constraint(equalToConstant: 48),
            ])
            if let p = prevBtn {
                btn.topAnchor.constraint(equalTo: p.bottomAnchor, constant: 2).isActive = true
            } else {
                btn.topAnchor.constraint(equalTo: avatar.bottomAnchor, constant: 24).isActive = true
            }
            prevBtn = btn
        }

        NSLayoutConstraint.activate([
            sidebar.topAnchor.constraint(equalTo: view.topAnchor),
            sidebar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: 260),

            hamburger.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            hamburger.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            hamburger.widthAnchor.constraint(equalToConstant: 40),
            hamburger.heightAnchor.constraint(equalToConstant: 40),

            avatar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            avatar.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 20),
            avatar.widthAnchor.constraint(equalToConstant: 48),
            avatar.heightAnchor.constraint(equalToConstant: 48),

            avatarL.centerXAnchor.constraint(equalTo: avatar.centerXAnchor),
            avatarL.centerYAnchor.constraint(equalTo: avatar.centerYAnchor),

            homeL.topAnchor.constraint(equalTo: avatar.topAnchor, constant: 4),
            homeL.leadingAnchor.constraint(equalTo: avatar.trailingAnchor, constant: 12),

            subL.topAnchor.constraint(equalTo: homeL.bottomAnchor, constant: 2),
            subL.leadingAnchor.constraint(equalTo: avatar.trailingAnchor, constant: 12),
        ])

        sidebarLeading = sidebar.leadingAnchor.constraint(equalTo: view.leadingAnchor)
        sidebarLeading.isActive = true
        updateNavStyles()
    }

    @objc private func toggleSidebar() {
        isSidebarOpen.toggle()
        let target: CGFloat = isSidebarOpen ? 0 : -270
        UIView.animate(withDuration: 0.25) {
            self.sidebarLeading.constant = target
            self.view.layoutIfNeeded()
        }
    }

    @objc private func navTap(_ sender: UIButton) {
        showPage(sender.tag)
    }

    private func showPage(_ idx: Int) {
        activePage = idx
        updateNavStyles()
        dashView.isHidden = idx != 0
        lightsView.isHidden = idx != 1
        climateView.isHidden = idx != 2
        securityView.isHidden = idx != 3
        settingsVC.view.isHidden = idx != 4
    }

    private func updateNavStyles() {
        for (i, btn) in navButtons.enumerated() {
            if i == activePage {
                btn.backgroundColor = UIColor(red: 1, green: 0.58, blue: 0, alpha: 0.15)
                btn.setTitleColor(UIColor(red: 1, green: 0.58, blue: 0, alpha: 1), for: .normal)
                btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
            } else {
                btn.backgroundColor = .clear
                btn.setTitleColor(UIColor(white: 0.55, alpha: 1), for: .normal)
                btn.titleLabel?.font = .systemFont(ofSize: 15, weight: .regular)
            }
        }
    }

    // MARK: - 内容区

    private func setupContentArea() {
        contentArea.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(contentArea)

        NSLayoutConstraint.activate([
            contentArea.topAnchor.constraint(equalTo: view.topAnchor),
            contentArea.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentArea.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            contentArea.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    // MARK: - 构建 Dashboard 页

    private func buildDashboard() {
        dashView.backgroundColor = .clear
        dashView.showsVerticalScrollIndicator = false
        dashView.translatesAutoresizingMaskIntoConstraints = false
        contentArea.addSubview(dashView)
        NSLayoutConstraint.activate([
            dashView.topAnchor.constraint(equalTo: contentArea.topAnchor),
            dashView.bottomAnchor.constraint(equalTo: contentArea.bottomAnchor),
            dashView.leadingAnchor.constraint(equalTo: contentArea.leadingAnchor),
            dashView.trailingAnchor.constraint(equalTo: contentArea.trailingAnchor),
        ])

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        dashView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: dashView.topAnchor, constant: 60),
            stack.leadingAnchor.constraint(equalTo: dashView.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: dashView.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: dashView.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: dashView.widthAnchor, constant: -48),
        ])

        // 标题
        let titleL = UILabel()
        titleL.text = "SmartHome"
        titleL.font = .systemFont(ofSize: 34, weight: .bold)
        titleL.textColor = UIColor(white: 0.9, alpha: 1)
        stack.addArrangedSubview(titleL)

        // 问候
        let greetCard = GlassView()
        greetCard.layer.cornerRadius = 20
        stack.addArrangedSubview(greetCard)
        greetCard.translatesAutoresizingMaskIntoConstraints = false
        greetCard.heightAnchor.constraint(equalToConstant: 80).isActive = true

        let greetL = UILabel()
        greetL.text = "Good Morning, User"
        greetL.font = .systemFont(ofSize: 18, weight: .semibold)
        greetL.textColor = UIColor(white: 0.9, alpha: 1)
        greetL.translatesAutoresizingMaskIntoConstraints = false
        greetCard.addSubview(greetL)

        let greetSub = UILabel()
        greetSub.text = "Ready to start your day?"
        greetSub.font = .systemFont(ofSize: 13)
        greetSub.textColor = UIColor(white: 0.5, alpha: 1)
        greetSub.translatesAutoresizingMaskIntoConstraints = false
        greetCard.addSubview(greetSub)

        NSLayoutConstraint.activate([
            greetL.topAnchor.constraint(equalTo: greetCard.topAnchor, constant: 18),
            greetL.leadingAnchor.constraint(equalTo: greetCard.leadingAnchor, constant: 20),
            greetSub.topAnchor.constraint(equalTo: greetL.bottomAnchor, constant: 4),
            greetSub.leadingAnchor.constraint(equalTo: greetCard.leadingAnchor, constant: 20),
        ])

        // 场景
        let sceneH = UILabel()
        sceneH.text = "Quick Scenes"
        sceneH.font = .systemFont(ofSize: 20, weight: .semibold)
        sceneH.textColor = UIColor(white: 0.9, alpha: 1)
        stack.addArrangedSubview(sceneH)

        let sceneScroll = UIScrollView()
        sceneScroll.showsHorizontalScrollIndicator = false
        stack.addArrangedSubview(sceneScroll)
        sceneScroll.translatesAutoresizingMaskIntoConstraints = false
        sceneScroll.heightAnchor.constraint(equalToConstant: 100).isActive = true

        let sceneRow = UIStackView()
        sceneRow.axis = .horizontal
        sceneRow.spacing = 12
        sceneRow.translatesAutoresizingMaskIntoConstraints = false
        sceneScroll.addSubview(sceneRow)
        NSLayoutConstraint.activate([
            sceneRow.topAnchor.constraint(equalTo: sceneScroll.topAnchor),
            sceneRow.bottomAnchor.constraint(equalTo: sceneScroll.bottomAnchor),
            sceneRow.leadingAnchor.constraint(equalTo: sceneScroll.leadingAnchor),
            sceneRow.trailingAnchor.constraint(equalTo: sceneScroll.trailingAnchor),
        ])

        let scenes = [
            ("Arrive Home", "🏠", UIColor(red: 0.3, green: 0.5, blue: 1, alpha: 0.3)),
            ("Leave Home", "🚪", UIColor(white: 0.2, alpha: 1)),
            ("Movie Night", "🎬", UIColor(red: 0.2, green: 0.8, blue: 0.3, alpha: 0.3)),
            ("Sleep", "🌙", UIColor(white: 0.15, alpha: 1)),
        ]
        for (n, icon, bg) in scenes {
            let c = SceneCard(name: n, icon: icon, bgColor: bg)
            c.translatesAutoresizingMaskIntoConstraints = false
            c.widthAnchor.constraint(equalToConstant: 160).isActive = true
            sceneRow.addArrangedSubview(c)
        }

        // 设备网格区
        let devH = UILabel()
        devH.text = "Active Devices"
        devH.font = .systemFont(ofSize: 20, weight: .semibold)
        devH.textColor = UIColor(white: 0.9, alpha: 1)
        stack.addArrangedSubview(devH)

        let devGrid = UIView()
        devGrid.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(devGrid)
        deviceGrid = devGrid

        // 标签存储引用
        self.dashStack = stack
    }

    private weak var dashStack: UIStackView?
    private weak var deviceGrid: UIView?
    private var deviceCardList: [DeviceCard] = []

    // MARK: - 构建 Lights 页

    private func buildLightsPage() {
        lightsView.backgroundColor = .clear
        lightsView.showsVerticalScrollIndicator = false
        lightsView.translatesAutoresizingMaskIntoConstraints = false
        contentArea.addSubview(lightsView)
        NSLayoutConstraint.activate([
            lightsView.topAnchor.constraint(equalTo: contentArea.topAnchor),
            lightsView.bottomAnchor.constraint(equalTo: contentArea.bottomAnchor),
            lightsView.leadingAnchor.constraint(equalTo: contentArea.leadingAnchor),
            lightsView.trailingAnchor.constraint(equalTo: contentArea.trailingAnchor),
        ])

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        lightsView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: lightsView.topAnchor, constant: 60),
            stack.leadingAnchor.constraint(equalTo: lightsView.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: lightsView.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: lightsView.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: lightsView.widthAnchor, constant: -48),
        ])

        let title = UILabel()
        title.text = "💡 Lights"
        title.font = .systemFont(ofSize: 28, weight: .bold)
        title.textColor = UIColor(white: 0.9, alpha: 1)
        stack.addArrangedSubview(title)

        lightsStack = stack
    }

    private weak var lightsStack: UIStackView?

    // MARK: - 构建 Climate 页

    private func buildClimatePage() {
        climateView.backgroundColor = .clear
        climateView.showsVerticalScrollIndicator = false
        climateView.translatesAutoresizingMaskIntoConstraints = false
        contentArea.addSubview(climateView)
        NSLayoutConstraint.activate([
            climateView.topAnchor.constraint(equalTo: contentArea.topAnchor),
            climateView.bottomAnchor.constraint(equalTo: contentArea.bottomAnchor),
            climateView.leadingAnchor.constraint(equalTo: contentArea.leadingAnchor),
            climateView.trailingAnchor.constraint(equalTo: contentArea.trailingAnchor),
        ])

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        climateView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: climateView.topAnchor, constant: 60),
            stack.leadingAnchor.constraint(equalTo: climateView.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: climateView.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: climateView.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: climateView.widthAnchor, constant: -48),
        ])

        let title = UILabel()
        title.text = "🌡 Climate"
        title.font = .systemFont(ofSize: 28, weight: .bold)
        title.textColor = UIColor(white: 0.9, alpha: 1)
        stack.addArrangedSubview(title)

        climateStack = stack
    }

    private weak var climateStack: UIStackView?

    // MARK: - 构建 Security 页

    private func buildSecurityPage() {
        securityView.backgroundColor = .clear
        securityView.showsVerticalScrollIndicator = false
        securityView.translatesAutoresizingMaskIntoConstraints = false
        contentArea.addSubview(securityView)
        NSLayoutConstraint.activate([
            securityView.topAnchor.constraint(equalTo: contentArea.topAnchor),
            securityView.bottomAnchor.constraint(equalTo: contentArea.bottomAnchor),
            securityView.leadingAnchor.constraint(equalTo: contentArea.leadingAnchor),
            securityView.trailingAnchor.constraint(equalTo: contentArea.trailingAnchor),
        ])

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        securityView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: securityView.topAnchor, constant: 60),
            stack.leadingAnchor.constraint(equalTo: securityView.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: securityView.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: securityView.bottomAnchor, constant: -24),
            stack.widthAnchor.constraint(equalTo: securityView.widthAnchor, constant: -48),
        ])

        let title = UILabel()
        title.text = "🔒 Security"
        title.font = .systemFont(ofSize: 28, weight: .bold)
        title.textColor = UIColor(white: 0.9, alpha: 1)
        stack.addArrangedSubview(title)

        securityStack = stack
    }

    private weak var securityStack: UIStackView?

    // MARK: - 数据加载

    @objc private func refresh() {
        guard !isRefreshing else { return }
        isRefreshing = true
        var r = URLRequest(url: URL(string: "\(cleanedURL)/api/states")!)
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.timeoutInterval = 10

        let dlg = SelfCertDelegate()
        URLSession(configuration: .default, delegate: dlg, delegateQueue: nil)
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
                        self.entities = ms.filter {
                            let dom = $0.entityId.split(separator: ".").first.map(String.init) ?? ""
                            return keep.contains(dom)
                        }
                        self.reloadAllViews()
                    } catch {}
                }
            }.resume()
    }

    private func reloadAllViews() {
        reloadDashboard()
        reloadLights()
        reloadClimate()
        reloadSecurity()
    }

    // MARK: - 更新 Dashboard

    private func reloadDashboard() {
        guard let grid = deviceGrid else { return }
        // 清空
        grid.subviews.forEach { $0.removeFromSuperview() }
        deviceCardList.removeAll()

        let topDevices = Array(entities.prefix(6))
        let cols: CGFloat = 2
        let gap: CGFloat = 10
        let totalW = grid.frame.width > 0 ? grid.frame.width : contentArea.frame.width - 48

        var prevBottom: NSLayoutYAxisAnchor = grid.topAnchor
        var rowViews: [UIView] = []

        for (i, entity) in topDevices.enumerated() {
            let card = DeviceCard()
            card.set(entity: entity)
            card.translatesAutoresizingMaskIntoConstraints = false
            grid.addSubview(card)
            deviceCardList.append(card)

            let cardW = (totalW - gap) / cols
            let col = i % Int(cols)
            let row = i / Int(cols)

            NSLayoutConstraint.activate([
                card.widthAnchor.constraint(equalToConstant: cardW),
                card.heightAnchor.constraint(equalToConstant: cardW * 1.05),
            ])

            if col == 0 {
                card.leadingAnchor.constraint(equalTo: grid.leadingAnchor).isActive = true
            } else {
                card.leadingAnchor.constraint(equalTo: rowViews[row * Int(cols)].trailingAnchor, constant: gap).isActive = true
            }

            if row == 0 {
                card.topAnchor.constraint(equalTo: grid.topAnchor).isActive = true
            } else {
                card.topAnchor.constraint(equalTo: rowViews[(row-1) * Int(cols) + col].bottomAnchor, constant: gap).isActive = true
            }

            if i == topDevices.count - 1 {
                card.bottomAnchor.constraint(equalTo: grid.bottomAnchor).isActive = true
            }

            // 点击
            let tap = UITapGestureRecognizer(target: self, action: #selector(cardTapped(_:)))
            card.addGestureRecognizer(tap)
            card.isUserInteractionEnabled = true
            card.tag = i

            rowViews.append(card)
        }
    }

    // MARK: - 更新 Lights

    private func reloadLights() {
        guard let stack = lightsStack else { return }
        // 移除旧卡片（保留标题）
        while stack.arrangedSubviews.count > 1 {
            stack.arrangedSubviews.last?.removeFromSuperview()
        }
        let lights = entities.filter { $0.entityId.hasPrefix("light.") }
        if lights.isEmpty {
            let l = UILabel()
            l.text = "No lights found"
            l.textColor = UIColor(white: 0.4, alpha: 1)
            l.font = .systemFont(ofSize: 15)
            stack.addArrangedSubview(l)
        }
        for e in lights {
            let card = DeviceCard()
            card.set(entity: e)
            stack.addArrangedSubview(card)
            card.translatesAutoresizingMaskIntoConstraints = false
            card.heightAnchor.constraint(equalToConstant: 100).isActive = true
            let tap = UITapGestureRecognizer(target: self, action: #selector(cardTapped(_:)))
            card.addGestureRecognizer(tap)
            card.isUserInteractionEnabled = true
            card.tag = entities.firstIndex(where: { $0.entityId == e.entityId }) ?? 0
        }
    }

    // MARK: - 更新 Climate

    private func reloadClimate() {
        guard let stack = climateStack else { return }
        while stack.arrangedSubviews.count > 1 {
            stack.arrangedSubviews.last?.removeFromSuperview()
        }
        let climates = entities.filter { $0.entityId.hasPrefix("climate.") }
        if climates.isEmpty {
            let l = UILabel()
            l.text = "No climate devices found"
            l.textColor = UIColor(white: 0.4, alpha: 1)
            l.font = .systemFont(ofSize: 15)
            stack.addArrangedSubview(l)
        }
        for e in climates {
            let card = DeviceCard()
            card.set(entity: e)
            stack.addArrangedSubview(card)
            card.translatesAutoresizingMaskIntoConstraints = false
            card.heightAnchor.constraint(equalToConstant: 100).isActive = true
            let tap = UITapGestureRecognizer(target: self, action: #selector(cardTapped(_:)))
            card.addGestureRecognizer(tap)
            card.isUserInteractionEnabled = true
            card.tag = entities.firstIndex(where: { $0.entityId == e.entityId }) ?? 0
        }
    }

    // MARK: - 更新 Security

    private func reloadSecurity() {
        guard let stack = securityStack else { return }
        while stack.arrangedSubviews.count > 1 {
            stack.arrangedSubviews.last?.removeFromSuperview()
        }
        let sec = entities.filter {
            $0.entityId.hasPrefix("lock.") || $0.entityId.hasPrefix("binary_sensor.")
            || $0.entityId.hasPrefix("device_tracker.") || $0.entityId.hasPrefix("person.")
        }
        if sec.isEmpty {
            let l = UILabel()
            l.text = "No security devices found"
            l.textColor = UIColor(white: 0.4, alpha: 1)
            l.font = .systemFont(ofSize: 15)
            stack.addArrangedSubview(l)
        }
        for e in sec {
            let card = DeviceCard()
            card.set(entity: e)
            stack.addArrangedSubview(card)
            card.translatesAutoresizingMaskIntoConstraints = false
            card.heightAnchor.constraint(equalToConstant: 100).isActive = true
            let tap = UITapGestureRecognizer(target: self, action: #selector(cardTapped(_:)))
            card.addGestureRecognizer(tap)
            card.isUserInteractionEnabled = true
            card.tag = entities.firstIndex(where: { $0.entityId == e.entityId }) ?? 0
        }
    }

    // MARK: - 设备操作

    @objc private func cardTapped(_ g: UITapGestureRecognizer) {
        guard let card = g.view as? DeviceCard, card.tag < entities.count else { return }
        let e = entities[card.tag]
        let d = e.entityId.split(separator: ".").first.map(String.init) ?? ""

        if d == "light" {
            let cm = CardModel.build(from: e)
            let pop = LightControlPopup(card: cm, config: config) { [weak self] in
                self?.refresh()
            }
            present(pop, animated: true)
        } else {
            toggleDevice(e.entityId, card: card)
        }
    }

    private func toggleDevice(_ eid: String, card: DeviceCard?) {
        guard !pendingToggles.contains(eid) else { return }
        pendingToggles.insert(eid)
        let d = eid.split(separator: ".").first.map(String.init) ?? ""
        let on = entities.first(where: { $0.entityId == eid })?.state == "on"
        let svc = on ? "turn_off" : "turn_on"
        var r = URLRequest(url: URL(string: "\(cleanedURL)/api/services/\(d)/\(svc)")!)
        r.httpMethod = "POST"
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["entity_id": eid])
        r.timeoutInterval = 5
        let dlg = SelfCertDelegate()
        URLSession(configuration: .default, delegate: dlg, delegateQueue: nil)
            .dataTask(with: r) { [weak self] _, _, _ in
                DispatchQueue.main.async {
                    self?.pendingToggles.remove(eid)
                    self?.refresh()
                }
            }.resume()
    }
}

// MARK: - Settings View (嵌入页面)

class SettingsVC: UIViewController {
    var config: HAConfig?
    var onReconnect: ((HAConfig) -> Void)?

    private let urlField = UITextField()
    private let tokenField = UITextField()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        let label = UILabel()
        label.text = "HA Connection"
        label.font = .systemFont(ofSize: 20, weight: .semibold)
        label.textColor = UIColor(white: 0.9, alpha: 1)
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)

        urlField.placeholder = "HA Server URL"
        urlField.text = config?.baseURL
        urlField.textColor = .white
        urlField.backgroundColor = UIColor(white: 0.15, alpha: 1)
        urlField.layer.cornerRadius = 10
        urlField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 0))
        urlField.leftViewMode = .always
        urlField.font = .systemFont(ofSize: 14)
        urlField.autocapitalizationType = .none
        urlField.autocorrectionType = .no
        urlField.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(urlField)

        tokenField.placeholder = "Long-Lived Token"
        tokenField.text = config?.token
        tokenField.textColor = .white
        tokenField.backgroundColor = UIColor(white: 0.15, alpha: 1)
        tokenField.layer.cornerRadius = 10
        tokenField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 0))
        tokenField.leftViewMode = .always
        tokenField.font = .systemFont(ofSize: 14)
        tokenField.isSecureTextEntry = true
        tokenField.autocapitalizationType = .none
        tokenField.autocorrectionType = .no
        tokenField.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tokenField)

        let btn = UIButton(type: .system)
        btn.setTitle("Reconnect", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        btn.backgroundColor = UIColor(red: 1, green: 0.58, blue: 0, alpha: 0.2)
        btn.setTitleColor(UIColor(red: 1, green: 0.58, blue: 0, alpha: 1), for: .normal)
        btn.layer.cornerRadius = 12
        btn.addTarget(self, action: #selector(reconnectTap), for: .touchUpInside)
        btn.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(btn)

        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 60),
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),

            urlField.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 20),
            urlField.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            urlField.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            urlField.heightAnchor.constraint(equalToConstant: 44),

            tokenField.topAnchor.constraint(equalTo: urlField.bottomAnchor, constant: 12),
            tokenField.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            tokenField.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            tokenField.heightAnchor.constraint(equalToConstant: 44),

            btn.topAnchor.constraint(equalTo: tokenField.bottomAnchor, constant: 20),
            btn.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            btn.widthAnchor.constraint(equalToConstant: 200),
            btn.heightAnchor.constraint(equalToConstant: 48),
        ])
    }

    @objc private func reconnectTap() {
        guard let u = urlField.text, !u.isEmpty, let t = tokenField.text, !t.isEmpty else { return }
        let cfg = HAConfig(baseURL: u, token: t)
        onReconnect?(cfg)
    }
}
