import Foundation

// MARK: - HA 连接测试（支持自签名证书）

class HomeAssistantService: NSObject {
    let config: HAConfig
    init(config: HAConfig) { self.config = config }
    
    func testConnection(completion: @escaping (Bool, String?) -> Void) {
        // 清理并补全 URL
        var baseURL = config.baseURL.trimmingCharacters(in: .whitespaces)
        baseURL = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        
        // 如果没有协议前缀，自动补 http://
        if !baseURL.hasPrefix("http") {
            baseURL = "http://" + baseURL
        }
        
        guard let url = URL(string: baseURL + "/api/") else {
            completion(false, "无效地址: \(baseURL)")
            return
        }
        
        var r = URLRequest(url: url)
        r.httpMethod = "GET"
        r.setValue("Bearer \(config.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.timeoutInterval = 10
        
        // 用自定义 delegate session 来处理自签名证书
        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        session.dataTask(with: r) { [weak self] data, resp, error in
            session.invalidateAndCancel()
            
            if let e = error {
                let ns = e as NSError
                let msg: String
                switch ns.code {
                case -1022: msg = "ATS 阻止了 HTTP 连接"
                case -1003, -1004: msg = "无法连接: \(baseURL)\n请确认服务器地址和端口正确"
                case -1001: msg = "连接超时"
                case -1200: msg = "SSL 证书错误"
                default: msg = "\(ns.localizedDescription) (\(ns.code))"
                }
                completion(false, msg)
                return
            }
            
            guard let h = resp as? HTTPURLResponse else {
                completion(false, "服务器无响应")
                return
            }
            
            switch h.statusCode {
            case 200: completion(true, nil)
            case 401: completion(false, "令牌无效")
            case 403: completion(false, "无权限访问")
            case 404: completion(false, "API 未找到 (检查地址)")
            case 500...599: completion(false, "服务器错误 (\(h.statusCode))")
            default: completion(false, "HTTP \(h.statusCode)")
            }
        }.resume()
    }
}

// 自签名证书处理
extension HomeAssistantService: URLSessionDelegate {
    func urlSession(_ session: URLSession,
                    didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

// MARK: - 局域网扫描（mDNS 失败时的降级方案）

// MARK: - 局域网扫描（测试常见地址）

class HALanScanner {
    var onFound: ((String, Int) -> Void)?
    
    private let commonNames = [
        "homeassistant.local",
        "hassio.local",
        "homeassistant",
        "hassio",
    ]
    
    private let commonIPs: [(prefix: String, port: Int)] = [
        ("192.168.1.", 8123),
        ("192.168.0.", 8123),
        ("192.168.2.", 8123),
        ("10.0.0.", 8123),
    ]
    
    func start() {
        // 尝试解析常见主机名
        for name in commonNames {
            checkHost(name, port: 8123)
        }
        // 扫描常见局域网段（只扫 .1, .100, .254 这几个常见地址）
        for ipCfg in commonIPs {
            for last in [1, 100, 254] {
                checkHost("\(ipCfg.prefix)\(last)", port: ipCfg.port)
            }
        }
    }
    
    private func checkHost(_ host: String, port: Int) {
        var req = URLRequest(url: URL(string: "http://\(host):\(port)/api/")!)
        req.httpMethod = "GET"
        req.timeoutInterval = 2
        
        URLSession.shared.dataTask(with: req) { [weak self] data, resp, error in
            if error == nil, let h = resp as? HTTPURLResponse {
                // HA API 无论是否认证都会返回 200 或 401
                if h.statusCode == 200 || h.statusCode == 401 {
                    DispatchQueue.main.async {
                        self?.onFound?(host, port)
                    }
                }
            }
        }.resume()
    }
}
