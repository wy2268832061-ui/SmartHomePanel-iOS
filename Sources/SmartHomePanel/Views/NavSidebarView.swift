import UIKit

// MARK: - 滑动侧边栏（设备/设置/组编辑）

protocol CanvasSidebarDelegate: AnyObject {
    func sidebarDidRequestAddDevice(_ deviceId: String, deviceName: String, at point: CGPoint?)
    func sidebarDidRequestAddGroup(_ groupId: String, groupName: String, at point: CGPoint?)
    func sidebarDidTapGroup(_ groupId: String, groupName: String)
    func sidebarDidToggle(_ visible: Bool)
    func sidebarDidTapSettings()
    func sidebarDidTapWallpaper()
    func sidebarDidRequestRefresh()
    func sidebarDidTapQuit()
}

class CanvasSidebarView: UIView {

    weak var delegate: CanvasSidebarDelegate?

    // MARK: 设备数据
    private var allDevices: [(id: String, name: String, domain: String)] = []
    private var allGroups: [DeviceGroup] = []
    private var isDeviceExpanded = false
    private var isGroupExpanded = false

    // MARK: 子视图
    private let backgroundView = UIView()
    private let contentView = UIView()
    private let scrollView = UIScrollView()
    private let stack = UIStackView()

    // 按钮稍后附加到 stack
    private let deviceContainer = UIStackView()
    private let groupContainer = UIStackView()
    private var deviceHeaderCount = UILabel()
    private var groupHeaderCount = UILabel()
    private let addGroupBtn = UIButton(type: .system)
    private let settingsBtn = UIButton(type: .system)
    private let wallpaperBtn = UIButton(type: .system)
    private let refreshBtn = UIButton(type: .system)
    private let quitBtn = UIButton(type: .system)

    // 侧栏状态
    private(set) var isVisible = false
    private let visibleWidth: CGFloat = 280
    private var hiddenLeading: CGFloat = -280
    private let dragThreshold: CGFloat = 40

    override init(frame: CGRect) { super.init(frame: frame); setup() }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }

    private func setup() {
        backgroundView.backgroundColor = UIColor(red: 0.06, green: 0.06, blue: 0.08, alpha: 0.95)
        backgroundView.layer.cornerRadius = 0
        backgroundView.clipsToBounds = true
        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(backgroundView)

        scrollView.showsVerticalScrollIndicator = false
        scrollView.bounces = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)

        stack.axis = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        // === 标题 ===
        stack.addArrangedSubview(makeSectionHeader("设备控制中心", isTitle: true))

        // === 设备区 ===
        let deviceTapArea = UIButton(type: .system)
        deviceTapArea.setTitle("  📋  设备", for: .normal)
        deviceTapArea.setTitleColor(UIColor(white: 0.6, alpha: 1), for: .normal)
        deviceTapArea.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        deviceTapArea.contentHorizontalAlignment = .left
        deviceTapArea.contentEdgeInsets = UIEdgeInsets(top: 12, left: 16, bottom: 6, right: 16)
        deviceTapArea.addTarget(self, action: #selector(toggleDevices), for: .touchUpInside)
        // 附加设备计数
        deviceHeaderCount = UILabel()
        deviceHeaderCount.font = .systemFont(ofSize: 11)
        deviceHeaderCount.textColor = UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.6)
        deviceHeaderCount.translatesAutoresizingMaskIntoConstraints = false
        deviceTapArea.addSubview(deviceHeaderCount)
        deviceHeaderCount.trailingAnchor.constraint(equalTo: deviceTapArea.trailingAnchor, constant: -16).isActive = true
        deviceHeaderCount.centerYAnchor.constraint(equalTo: deviceTapArea.centerYAnchor).isActive = true
        stack.addArrangedSubview(deviceTapArea)

        deviceContainer.axis = .vertical
        deviceContainer.spacing = 2
        deviceContainer.isHidden = true
        stack.addArrangedSubview(deviceContainer)

        // === 设备组区 ===
        let groupTapArea = UIButton(type: .system)
        groupTapArea.setTitle("  🔲  设备集合", for: .normal)
        groupTapArea.setTitleColor(UIColor(white: 0.6, alpha: 1), for: .normal)
        groupTapArea.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        groupTapArea.contentHorizontalAlignment = .left
        groupTapArea.contentEdgeInsets = UIEdgeInsets(top: 16, left: 16, bottom: 6, right: 16)
        groupTapArea.addTarget(self, action: #selector(toggleGroups), for: .touchUpInside)
        // 附加组计数
        groupHeaderCount = UILabel()
        groupHeaderCount.font = .systemFont(ofSize: 11)
        groupHeaderCount.textColor = UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.6)
        groupHeaderCount.translatesAutoresizingMaskIntoConstraints = false
        groupTapArea.addSubview(groupHeaderCount)
        groupHeaderCount.trailingAnchor.constraint(equalTo: groupTapArea.trailingAnchor, constant: -16).isActive = true
        groupHeaderCount.centerYAnchor.constraint(equalTo: groupTapArea.centerYAnchor).isActive = true
        stack.addArrangedSubview(groupTapArea)

        groupContainer.axis = .vertical
        groupContainer.spacing = 2
        groupContainer.isHidden = true
        stack.addArrangedSubview(groupContainer)

        addGroupBtn.setTitle("  ➕  创建新集合", for: .normal)
        addGroupBtn.setTitleColor(UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.7), for: .normal)
        addGroupBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        addGroupBtn.contentHorizontalAlignment = .left
        addGroupBtn.contentEdgeInsets = UIEdgeInsets(top: 8, left: 20, bottom: 8, right: 16)
        addGroupBtn.addTarget(self, action: #selector(createGroup), for: .touchUpInside)
        addGroupBtn.isHidden = true
        stack.addArrangedSubview(addGroupBtn)

        // === 设置 ===
        stack.addArrangedSubview(makeSeparator())

        settingsBtn.setTitle("  ⚙️  设置", for: .normal)
        settingsBtn.setTitleColor(UIColor(white: 0.5, alpha: 1), for: .normal)
        settingsBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .regular)
        settingsBtn.contentHorizontalAlignment = .left
        settingsBtn.contentEdgeInsets = UIEdgeInsets(top: 12, left: 20, bottom: 6, right: 16)
        settingsBtn.addTarget(self, action: #selector(didTapSettings), for: .touchUpInside)
        stack.addArrangedSubview(settingsBtn)

        wallpaperBtn.setTitle("  🖼  壁纸", for: .normal)
        wallpaperBtn.setTitleColor(UIColor(white: 0.5, alpha: 1), for: .normal)
        wallpaperBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .regular)
        wallpaperBtn.contentHorizontalAlignment = .left
        wallpaperBtn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 20, bottom: 6, right: 16)
        wallpaperBtn.addTarget(self, action: #selector(didTapWallpaper), for: .touchUpInside)
        stack.addArrangedSubview(wallpaperBtn)

        stack.addArrangedSubview(makeSeparator())

        refreshBtn.setTitle("  🔄  刷新设备", for: .normal)
        refreshBtn.setTitleColor(UIColor(white: 0.4, alpha: 1), for: .normal)
        refreshBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .regular)
        refreshBtn.contentHorizontalAlignment = .left
        refreshBtn.contentEdgeInsets = UIEdgeInsets(top: 8, left: 20, bottom: 8, right: 16)
        refreshBtn.addTarget(self, action: #selector(didTapRefresh), for: .touchUpInside)
        stack.addArrangedSubview(refreshBtn)

        quitBtn.setTitle("  ✕  断开", for: .normal)
        quitBtn.setTitleColor(UIColor(white: 0.25, alpha: 1), for: .normal)
        quitBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .regular)
        quitBtn.contentHorizontalAlignment = .left
        quitBtn.contentEdgeInsets = UIEdgeInsets(top: 8, left: 20, bottom: 20, right: 16)
        quitBtn.addTarget(self, action: #selector(didTapQuit), for: .touchUpInside)
        stack.addArrangedSubview(quitBtn)

        // 布局
        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: topAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: bottomAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: trailingAnchor),

            scrollView.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),

            stack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            stack.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
        ])

        // 边缘滑入手势
        let edgePan = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(handleEdgePan(_:)))
        edgePan.edges = .left
        addGestureRecognizer(edgePan)

        // 滑出手势（在侧边栏上向左滑）
        let hidePan = UIPanGestureRecognizer(target: self, action: #selector(handleHidePan(_:)))
        addGestureRecognizer(hidePan)
    }

    // MARK: 设备列表

    func updateDevices(_ devices: [(id: String, name: String, domain: String)]) {
        let oldIds = allDevices.map { $0.id }.sorted()
        let newIds = devices.map { $0.id }.sorted()
        if oldIds == newIds && allDevices.count == devices.count {
            allDevices = devices
            return
        }
        self.allDevices = devices
        deviceHeaderCount.text = "\(devices.count)"
        rebuildDeviceList()
    }

    func updateGroups(_ groups: [DeviceGroup]) {
        let oldCount = allGroups.count
        self.allGroups = groups
        groupHeaderCount.text = "\(groups.count)"
        if oldCount != groups.count {
            rebuildGroupList()
        }
    }

    private func rebuildDeviceList() {
        deviceContainer.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for dev in allDevices.sorted(by: { $0.name < $1.name }) {
            let row = makeDeviceRow(id: dev.id, name: dev.name, domain: dev.domain)
            deviceContainer.addArrangedSubview(row)
        }
    }

    private func rebuildGroupList() {
        groupContainer.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for g in allGroups {
            let row = makeGroupRow(g)
            groupContainer.addArrangedSubview(row)
        }
        addGroupBtn.isHidden = !isGroupExpanded
    }

    private func makeDeviceRow(id: String, name: String, domain: String) -> UIView {
        let icon = iconForDomain(domain)
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 10
        row.alignment = .center
        row.layoutMargins = UIEdgeInsets(top: 8, left: 20, bottom: 8, right: 16)
        row.isLayoutMarginsRelativeArrangement = true

        let iconL = UILabel(); iconL.text = icon; iconL.font = .systemFont(ofSize: 18)
        iconL.setContentHuggingPriority(.required, for: .horizontal)
        row.addArrangedSubview(iconL)

        let nameL = UILabel(); nameL.text = name; nameL.font = .systemFont(ofSize: 13, weight: .medium)
        nameL.textColor = UIColor(white: 0.8, alpha: 1); nameL.numberOfLines = 1
        nameL.lineBreakMode = .byTruncatingTail
        row.addArrangedSubview(nameL)

        let dragHint = UILabel(); dragHint.text = "↔"; dragHint.font = .systemFont(ofSize: 10)
        dragHint.textColor = UIColor(white: 0.3, alpha: 1)
        dragHint.setContentHuggingPriority(.required, for: .horizontal)
        row.addArrangedSubview(dragHint)

        // 点击添加
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleDeviceTap(_:)))
        row.addGestureRecognizer(tap)
        // 拖拽（在 window 层追踪）
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handleDeviceDrag(_:)))
        row.addGestureRecognizer(pan)
        row.isUserInteractionEnabled = true

        return row
    }

    private func makeGroupRow(_ g: DeviceGroup) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal; row.spacing = 10; row.alignment = .center
        row.layoutMargins = UIEdgeInsets(top: 8, left: 20, bottom: 8, right: 16)
        row.isLayoutMarginsRelativeArrangement = true

        let iconL = UILabel(); iconL.text = g.icon; iconL.font = .systemFont(ofSize: 16)
        iconL.setContentHuggingPriority(.required, for: .horizontal)
        row.addArrangedSubview(iconL)

        let nameL = UILabel(); nameL.text = g.name; nameL.font = .systemFont(ofSize: 13, weight: .medium)
        nameL.textColor = UIColor(white: 0.8, alpha: 1)
        row.addArrangedSubview(nameL)

        let countL = UILabel(); countL.text = "\(g.deviceIds.count)台"
        countL.font = .systemFont(ofSize: 10); countL.textColor = UIColor(white: 0.4, alpha: 1)
        countL.setContentHuggingPriority(.required, for: .horizontal)
        row.addArrangedSubview(countL)

        let dragHint = UILabel(); dragHint.text = "↔"; dragHint.font = .systemFont(ofSize: 10)
        dragHint.textColor = UIColor(white: 0.3, alpha: 1)
        dragHint.setContentHuggingPriority(.required, for: .horizontal)
        row.addArrangedSubview(dragHint)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleGroupTap(_:)))
        row.addGestureRecognizer(tap)
        row.isUserInteractionEnabled = true

        return row
    }

    // MARK: 拖拽处理

    @objc private func handleDeviceTap(_ g: UITapGestureRecognizer) {
        guard let row = g.view, let idx = deviceContainer.arrangedSubviews.firstIndex(of: row), idx < allDevices.count else { return }
        let dev = allDevices[idx]
        delegate?.sidebarDidRequestAddDevice(dev.id, deviceName: dev.name, at: nil)
    }

    @objc private func handleDeviceDrag(_ g: UIPanGestureRecognizer) {
        guard let row = g.view, let idx = deviceContainer.arrangedSubviews.firstIndex(of: row), idx < allDevices.count else { return }
        let dev = allDevices[idx]
        handleDrag(g, id: dev.id, name: dev.name, snapshot: row.snapshotView(afterScreenUpdates: false) ?? row,
                   tapHandler: { [weak self] in self?.handleDeviceTap(UITapGestureRecognizer()) })
    }

    @objc private func handleGroupTap(_ g: UITapGestureRecognizer) {
        guard let row = g.view, let idx = groupContainer.arrangedSubviews.firstIndex(of: row), idx < allGroups.count else { return }
        let grp = allGroups[idx]
        delegate?.sidebarDidTapGroup(grp.id, groupName: grp.name)
    }

    @objc private func handleGroupDrag(_ g: UIPanGestureRecognizer) {
        guard let row = g.view, let idx = groupContainer.arrangedSubviews.firstIndex(of: row), idx < allGroups.count else { return }
        let grp = allGroups[idx]
        handleDrag(g, id: grp.id, name: grp.name, snapshot: row.snapshotView(afterScreenUpdates: false) ?? row,
                   tapHandler: { [weak self] in self?.handleGroupTap(UITapGestureRecognizer()) })
    }

    private func handleDrag(_ g: UIPanGestureRecognizer, id: String, name: String, snapshot: UIView, tapHandler: (() -> Void)? = nil) {
        // 简单拖拽处理：结束时回调 delegate 添加组件
        switch g.state {
        case .ended, .cancelled:
            let loc = g.location(in: window ?? UIApplication.shared.keyWindow)
            delegate?.sidebarDidRequestAddDevice(id, deviceName: name, at: loc)
        default:
            break
        }
    }

    // MARK: 展开/收起

    @objc private func toggleDevices() {
        isDeviceExpanded.toggle()
        UIView.animate(withDuration: 0.25) {
            self.deviceContainer.isHidden = !self.isDeviceExpanded
            self.layoutIfNeeded() // 强制更新滚动区域
        }
    }

    @objc private func toggleGroups() {
        isGroupExpanded.toggle()
        UIView.animate(withDuration: 0.25) {
            self.groupContainer.isHidden = !self.isGroupExpanded
            self.addGroupBtn.isHidden = !self.isGroupExpanded
            self.layoutIfNeeded()
        }
    }

    // MARK: 侧栏滑入滑出

    @objc private func handleEdgePan(_ g: UIScreenEdgePanGestureRecognizer) {
        let t = g.translation(in: superview)
        switch g.state {
        case .changed:
            let newX = max(-visibleWidth, min(0, t.x - visibleWidth))
            frame.origin.x = newX
        case .ended, .cancelled:
            let shouldShow = frame.origin.x > -visibleWidth + dragThreshold
            toggle(show: shouldShow, animated: true)
        default: break
        }
    }

    @objc private func handleHidePan(_ g: UIPanGestureRecognizer) {
        guard isVisible else { return }
        let t = g.translation(in: superview)
        switch g.state {
        case .changed:
            frame.origin.x = min(0, t.x)
        case .ended, .cancelled:
            let shouldHide = frame.origin.x < -dragThreshold
            toggle(show: !shouldHide, animated: true)
        default: break
        }
    }

    func toggle(show: Bool? = nil, animated: Bool = true) {
        let target = show ?? !isVisible
        isVisible = target
        delegate?.sidebarDidToggle(target)
        UIView.animate(withDuration: animated ? 0.3 : 0, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.5) {
            self.frame.origin.x = target ? 0 : self.hiddenLeading
        }
    }

    // MARK: 按钮事件

    @objc private func createGroup() {
        // 弹出创建组弹窗
        let alert = UIAlertController(title: "新建设备集合", message: "输入集合名称", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "例如：客厅灯光组" }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "创建", style: .default) { [weak self] _ in
            guard let n = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespaces), !n.isEmpty else { return }
            let g = DeviceGroup(id: UUID().uuidString, name: n, deviceIds: [], icon: "📦")
            var gs = DeviceGroup.loadAll()
            gs.append(g)
            DeviceGroup.saveAll(gs)
            self?.updateGroups(gs)
            // 通知 VC
        })
        // find VC to present
        if let vc = self.parentViewController() {
            vc.present(alert, animated: true)
        }
    }

    @objc private func didTapSettings() { delegate?.sidebarDidTapSettings() }
    @objc private func didTapWallpaper() { delegate?.sidebarDidTapWallpaper() }
    @objc private func didTapRefresh() { delegate?.sidebarDidRequestRefresh() }
    @objc private func didTapQuit() { delegate?.sidebarDidTapQuit() }

    // MARK: 工具

    private func makeSectionHeader(_ title: String, isTitle: Bool = false) -> UIView {
        let l = UILabel()
        l.text = title
        l.font = isTitle ? .systemFont(ofSize: 18, weight: .bold) : .systemFont(ofSize: 12, weight: .medium)
        l.textColor = isTitle ? UIColor(red: 0, green: 0.78, blue: 1, alpha: 1) : UIColor(white: 0.4, alpha: 1)
        if isTitle {
            return wrapH(l, insets: UIEdgeInsets(top: 16, left: 18, bottom: 4, right: 16))
        }
        return wrapH(l, insets: UIEdgeInsets(top: 8, left: 18, bottom: 4, right: 16))
    }

    private func wrapH(_ v: UIView, insets: UIEdgeInsets) -> UIView {
        let w = UIView()
        w.addSubview(v); v.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: w.topAnchor, constant: insets.top),
            v.bottomAnchor.constraint(equalTo: w.bottomAnchor, constant: -insets.bottom),
            v.leadingAnchor.constraint(equalTo: w.leadingAnchor, constant: insets.left),
            v.trailingAnchor.constraint(equalTo: w.trailingAnchor, constant: -insets.right),
        ])
        return w
    }

    private func makeSeparator() -> UIView {
        let s = UIView(); s.backgroundColor = UIColor(white: 0.12, alpha: 1)
        s.translatesAutoresizingMaskIntoConstraints = false
        s.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        return wrapH(s, insets: UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16))
    }

    private func makeAttr(_ text: String, count: String) -> NSAttributedString {
        let s = NSMutableAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: 14, weight: .semibold),
            .foregroundColor: UIColor(white: 0.6, alpha: 1)
        ])
        s.append(NSAttributedString(string: "  \(count)", attributes: [
            .font: UIFont.systemFont(ofSize: 11),
            .foregroundColor: UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.6)
        ]))
        return s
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
}

// MARK: - 获取父 VC

extension UIView {
    func parentViewController() -> UIViewController? {
        var r: UIResponder? = self
        while let n = r?.next { r = n; if let vc = n as? UIViewController { return vc } }
        return nil
    }
}
