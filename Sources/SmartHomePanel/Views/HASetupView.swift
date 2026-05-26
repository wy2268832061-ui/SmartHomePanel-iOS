import UIKit

class SetupViewController: UIViewController {
    private let urlField = UITextField()
    private let tokenField = UITextField()
    private let connectBtn = UIButton(type: .system)
    private let statusLabel = UILabel()
    private let scanner = HALanScanner()
    private var discoveryTable: UITableView?
    private var discoveredServers: [(String, Int)] = []
    
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        
        let scroll = UIScrollView()
        let content = UIView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        scroll.addSubview(content)
        
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            content.topAnchor.constraint(equalTo: scroll.topAnchor),
            content.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            content.widthAnchor.constraint(equalTo: scroll.widthAnchor)
        ])
        
        let icon = UILabel(); icon.text = "\u{1F3E0}"; icon.font = .systemFont(ofSize: 40)
        icon.textAlignment = .center; icon.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(icon)
        
        let title = UILabel(); title.text = "连接 HomeAssistant"
        title.font = .systemFont(ofSize: 20, weight: .bold)
        title.textColor = .white; title.textAlignment = .center
        title.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(title)
        
        let discLabel = UILabel()
        discLabel.text = "扫描局域网"
        discLabel.font = .systemFont(ofSize: 12, weight: .medium)
        discLabel.textColor = UIColor(red: 0, green: 0.8, blue: 0.8, alpha: 1)
        discLabel.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(discLabel)
        
        let discStatus = UILabel()
        discStatus.text = "正在扫描..."
        discStatus.font = .systemFont(ofSize: 11)
        discStatus.textColor = .gray
        discStatus.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(discStatus)
        
        let table = UITableView(frame: .zero, style: .plain)
        table.backgroundColor = UIColor(white: 0.08, alpha: 1)
        table.layer.cornerRadius = 10
        table.isScrollEnabled = false
        table.delegate = self; table.dataSource = self
        table.translatesAutoresizingMaskIntoConstraints = false
        table.register(UITableViewCell.self, forCellReuseIdentifier: "c")
        content.addSubview(table)
        self.discoveryTable = table
        
        let urlLabel = makeLabel("服务器地址")
        content.addSubview(urlLabel)
        styleField(urlField)
        urlField.placeholder = "192.168.1.100:8123"
        urlField.keyboardType = .URL
        urlField.autocapitalizationType = .none
        urlField.autocorrectionType = .no
        content.addSubview(urlField)
        
        let tokenLabel = makeLabel("长期访问令牌")
        content.addSubview(tokenLabel)
        styleField(tokenField)
        tokenField.placeholder = "eyJ..."
        tokenField.isSecureTextEntry = true
        tokenField.autocapitalizationType = .none
        tokenField.autocorrectionType = .no
        content.addSubview(tokenField)
        
        connectBtn.setTitle("连接", for: .normal)
        connectBtn.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
        connectBtn.backgroundColor = UIColor(red: 0, green: 0.8, blue: 0.8, alpha: 1)
        connectBtn.setTitleColor(.black, for: .normal)
        connectBtn.layer.cornerRadius = 14
        connectBtn.translatesAutoresizingMaskIntoConstraints = false
        connectBtn.addTarget(self, action: #selector(doConnect), for: .touchUpInside)
        content.addSubview(connectBtn)
        
        statusLabel.font = .systemFont(ofSize: 14); statusLabel.textColor = .gray
        statusLabel.textAlignment = .center; statusLabel.numberOfLines = 0
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(statusLabel)
        
        let help = UILabel()
        help.text = "令牌生成: HA Web → 用户名 → 安全 → 长期访问令牌"
        help.font = .systemFont(ofSize: 11); help.textColor = .darkGray
        help.textAlignment = .center; help.numberOfLines = 0
        help.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(help)
        
        NSLayoutConstraint.activate([
            icon.topAnchor.constraint(equalTo: content.topAnchor, constant: 30),
            icon.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            title.topAnchor.constraint(equalTo: icon.bottomAnchor, constant: 8),
            title.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            
            discLabel.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 20),
            discLabel.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            discStatus.topAnchor.constraint(equalTo: discLabel.bottomAnchor, constant: 2),
            discStatus.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            
            table.topAnchor.constraint(equalTo: discStatus.bottomAnchor, constant: 6),
            table.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            table.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            table.heightAnchor.constraint(equalToConstant: 44),
            
            urlLabel.topAnchor.constraint(equalTo: table.bottomAnchor, constant: 12),
            urlLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 40),
            urlField.topAnchor.constraint(equalTo: urlLabel.bottomAnchor, constant: 4),
            urlField.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 40),
            urlField.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -40),
            urlField.heightAnchor.constraint(equalToConstant: 44),
            
            tokenLabel.topAnchor.constraint(equalTo: urlField.bottomAnchor, constant: 14),
            tokenLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 40),
            tokenField.topAnchor.constraint(equalTo: tokenLabel.bottomAnchor, constant: 4),
            tokenField.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 40),
            tokenField.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -40),
            tokenField.heightAnchor.constraint(equalToConstant: 44),
            
            connectBtn.topAnchor.constraint(equalTo: tokenField.bottomAnchor, constant: 20),
            connectBtn.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 40),
            connectBtn.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -40),
            connectBtn.heightAnchor.constraint(equalToConstant: 48),
            
            statusLabel.topAnchor.constraint(equalTo: connectBtn.bottomAnchor, constant: 12),
            statusLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 40),
            statusLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -40),
            
            help.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 16),
            help.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 40),
            help.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -40),
            help.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -30)
        ])
        
        let saved = HAConfig.load()
        urlField.text = saved.baseURL; tokenField.text = saved.token
        
        // 启动扫描
        scanner.onFound = { [weak self] host, port in
            self?.addServer(host, port)
        }
        scanner.start()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
            if self?.discoveredServers.isEmpty == true {
                discStatus.text = "未发现，请手动输入地址:端口"
            }
        }
    }
    
    private func addServer(_ host: String, _ port: Int) {
        if discoveredServers.contains(where: { $0.0 == host }) { return }
        discoveredServers.append((host, port))
        discoveryTable?.reloadData()
    }
    
    private func makeLabel(_ t: String) -> UILabel {
        let l = UILabel(); l.text = t; l.font = .systemFont(ofSize: 13, weight: .medium)
        l.textColor = .gray; l.translatesAutoresizingMaskIntoConstraints = false; return l
    }
    private func styleField(_ f: UITextField) {
        f.font = .systemFont(ofSize: 15); f.textColor = .white
        f.backgroundColor = UIColor(white: 0.15, alpha: 1); f.layer.cornerRadius = 12
        f.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 44))
        f.leftViewMode = .always; f.translatesAutoresizingMaskIntoConstraints = false
    }
    
    @objc private func doConnect() {
        guard let rawURL = urlField.text?.trimmingCharacters(in: .whitespaces), !rawURL.isEmpty,
              let token = tokenField.text?.trimmingCharacters(in: .whitespaces), !token.isEmpty else {
            statusLabel.text = "请输入服务器地址和令牌"
            statusLabel.textColor = .orange; return
        }
        view.endEditing(true)
        statusLabel.text = "连接中..."; statusLabel.textColor = .white; connectBtn.isEnabled = false
        
        var cleanURL = rawURL
        if cleanURL.hasSuffix("/") { cleanURL = String(cleanURL.dropLast()) }
        if cleanURL.hasSuffix("/api") { cleanURL = String(cleanURL.dropLast(4)) }
        if !cleanURL.hasPrefix("http") { cleanURL = "http://" + cleanURL }
        
        let cfg = HAConfig(baseURL: cleanURL, token: token)
        HomeAssistantService(config: cfg).testConnection { [weak self] ok, err in
            DispatchQueue.main.async {
                self?.connectBtn.isEnabled = true
                if ok {
                    cfg.save()
                    self?.statusLabel.text = "\u{2705} 连接成功"
                    self?.statusLabel.textColor = .green
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        let vc = AnthologyMainVC(config: cfg)
                        vc.modalPresentationStyle = .fullScreen
                        self?.present(vc, animated: true)
                    }
                } else {
                    self?.statusLabel.text = err ?? "连接失败"
                    self?.statusLabel.textColor = .orange
                }
            }
        }
    }
}

// MARK: - 发现列表
extension SetupViewController: UITableViewDelegate, UITableViewDataSource {
    func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int {
        discoveredServers.count
    }
    func tableView(_ tv: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tv.dequeueReusableCell(withIdentifier: "c", for: indexPath)
        let s = discoveredServers[indexPath.row]
        let label = s.1 == 8123 ? s.0 : "\(s.0):\(s.1)"
        cell.textLabel?.text = "\u{1F3E0} \(label)"
        cell.textLabel?.textColor = .white
        cell.textLabel?.font = .systemFont(ofSize: 14)
        cell.backgroundColor = UIColor(white: 0.1, alpha: 1)
        cell.selectionStyle = .none
        cell.tag = indexPath.row
        for g in (cell.gestureRecognizers ?? []) { cell.removeGestureRecognizer(g) }
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapServer(_:)))
        cell.addGestureRecognizer(tap)
        return cell
    }
    func tableView(_ tv: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat { 40 }
    
    @objc private func tapServer(_ g: UITapGestureRecognizer) {
        guard let cell = g.view as? UITableViewCell else { return }
        let s = discoveredServers[cell.tag]
        urlField.text = s.1 == 8123 ? s.0 : "\(s.0):\(s.1)"
    }
}
