import UIKit

// MARK: - 基础环形仪表盘（单弧）
@IBDesignable
class CircularGaugeView: UIView {
    // MARK: 公开属性
    @IBInspectable var value: CGFloat = 0 { didSet { updateLayers() } }
    @IBInspectable var minValue: CGFloat = 0
    @IBInspectable var maxValue: CGFloat = 100
    @IBInspectable var trackColor: UIColor = UIColor(white: 0.15, alpha: 1)
    @IBInspectable var progressColor: UIColor = UIColor(red: 0, green: 0.78, blue: 1, alpha: 1)
    @IBInspectable var lineWidth: CGFloat = 12
    @IBInspectable var startAngle: CGFloat = -0.75 * .pi  // 底部开始
    @IBInspectable var endAngle: CGFloat = 0.75 * .pi     // 底部对称结束
    @IBInspectable var animationDuration: CFTimeInterval = 0.6

    var centerText: String? { didSet { label?.text = centerText } }
    var centerSubtext: String? { didSet { sublabel?.text = centerSubtext } }

    // MARK: 内部
    private let trackLayer = CAShapeLayer()
    private let progressLayer = CAShapeLayer()
    private let glowLayer = CAShapeLayer()
    private var label: UILabel?
    private var sublabel: UILabel?
    private var hasSetup = false

    override init(frame: CGRect) { super.init(frame: frame); setup() }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }

    private func setup() {
        backgroundColor = .clear

        trackLayer.fillColor = nil
        trackLayer.strokeColor = trackColor.cgColor
        trackLayer.lineCap = .round
        layer.addSublayer(trackLayer)

        glowLayer.fillColor = nil
        glowLayer.strokeColor = progressColor.withAlphaComponent(0.2).cgColor
        glowLayer.lineCap = .round
        layer.addSublayer(glowLayer)

        progressLayer.fillColor = nil
        progressLayer.strokeColor = progressColor.cgColor
        progressLayer.lineCap = .round
        layer.addSublayer(progressLayer)

        let lbl = UILabel()
        lbl.textAlignment = .center; lbl.font = .monospacedDigitSystemFont(ofSize: 32, weight: .thin)
        lbl.textColor = .white; lbl.adjustsFontSizeToFitWidth = true
        lbl.minimumScaleFactor = 0.5; lbl.translatesAutoresizingMaskIntoConstraints = false
        addSubview(lbl); self.label = lbl

        let sl = UILabel()
        sl.textAlignment = .center; sl.font = .systemFont(ofSize: 11, weight: .medium)
        sl.textColor = UIColor(white: 0.5, alpha: 1); sl.translatesAutoresizingMaskIntoConstraints = false
        addSubview(sl); self.sublabel = sl

        NSLayoutConstraint.activate([
            lbl.centerXAnchor.constraint(equalTo: centerXAnchor),
            lbl.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -4),
            lbl.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 8),
            lbl.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            sl.topAnchor.constraint(equalTo: lbl.bottomAnchor, constant: 0),
            sl.centerXAnchor.constraint(equalTo: centerXAnchor),
        ])

        hasSetup = true
        updateLayers()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateLayers()
    }

    private func updateLayers() {
        guard hasSetup else { return }
        let r = (bounds.width - lineWidth) / 2
        let center = CGPoint(x: bounds.midX, y: bounds.midY)

        let arcStart = startAngle
        let arcEnd = endAngle

        let path = UIBezierPath(arcCenter: center, radius: r, startAngle: arcStart, endAngle: arcEnd, clockwise: true)

        trackLayer.path = path.cgPath
        trackLayer.lineWidth = lineWidth

        // 发光层（略宽）
        glowLayer.path = path.cgPath
        glowLayer.lineWidth = lineWidth + 4
        glowLayer.opacity = 0

        // 进度弧
        let clamped = max(minValue, min(maxValue, value))
        let frac = maxValue > minValue ? (clamped - minValue) / (maxValue - minValue) : 0
        let progEnd = arcStart + frac * (arcEnd - arcStart)

        let progPath = UIBezierPath(arcCenter: center, radius: r, startAngle: arcStart, endAngle: progEnd, clockwise: true)
        progressLayer.path = progPath.cgPath
        progressLayer.lineWidth = lineWidth

        // 带动画的发光效果
        let wantsGlow = frac > 0
        if wantsGlow && glowLayer.opacity < 0.5 {
            let anim = CABasicAnimation(keyPath: "opacity")
            anim.toValue = 0.6; anim.duration = 0.4; anim.fillMode = .forwards; anim.isRemovedOnCompletion = false
            glowLayer.add(anim, forKey: nil)
        } else if !wantsGlow && glowLayer.opacity > 0.1 {
            let anim = CABasicAnimation(keyPath: "opacity")
            anim.toValue = 0; anim.duration = 0.3; anim.fillMode = .forwards; anim.isRemovedOnCompletion = false
            glowLayer.add(anim, forKey: nil)
        }
    }

    /// 数据模型接口
    func updateWithModel(min: CGFloat, max: CGFloat, value: CGFloat, color: UIColor, label: String? = nil, sublabel: String? = nil) {
        self.minValue = min; self.maxValue = max; self.value = value
        self.progressColor = color; self.centerText = label; self.centerSubtext = sublabel
    }
}

// MARK: - 双环温度控制
@IBDesignable
class TemperatureRingView: UIView {
    // 数据
    var currentTemp: CGFloat = 24.5 { didSet { rebuild() } }
    var targetTemp: CGFloat = 26.0 { didSet { rebuild() } }
    var minTemp: CGFloat = 16
    var maxTemp: CGFloat = 32
    var tempUnit: String = "°C"

    // 回调
    var onTempChange: ((CGFloat) -> Void)?

    // 视觉
    private let outerTrack = CAShapeLayer()
    private let outerProgress = CAShapeLayer()
    private let innerTrack = CAShapeLayer()
    private let innerProgress = CAShapeLayer()
    private let tickLayer = CAShapeLayer()
    private let tempLabel = UILabel()
    private let tempSublabel = UILabel()
    private var hasSetup = false

    // 触摸
    private var isDragging = false

    override init(frame: CGRect) { super.init(frame: frame); setup() }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }

    private func setup() {
        backgroundColor = .clear

        // 内环轨道
        innerTrack.fillColor = nil
        innerTrack.strokeColor = UIColor(white: 0.12, alpha: 1).cgColor
        innerTrack.lineCap = .round
        layer.addSublayer(innerTrack)

        innerProgress.fillColor = nil
        innerProgress.strokeColor = UIColor(red: 0, green: 0.8, blue: 0.6, alpha: 1).cgColor
        innerProgress.lineCap = .round
        layer.addSublayer(innerProgress)

        // 刻度
        tickLayer.fillColor = nil
        tickLayer.strokeColor = UIColor(white: 0.25, alpha: 1).cgColor
        layer.addSublayer(tickLayer)

        // 外环轨道（温度刻度背景）
        outerTrack.fillColor = nil
        outerTrack.strokeColor = UIColor(white: 0.12, alpha: 1).cgColor
        outerTrack.lineCap = .round
        layer.addSublayer(outerTrack)

        outerProgress.fillColor = nil
        outerProgress.strokeColor = UIColor(red: 1, green: 0.5, blue: 0.2, alpha: 1).cgColor
        outerProgress.lineCap = .round
        layer.addSublayer(outerProgress)

        // 温度标签
        tempLabel.textAlignment = .center
        tempLabel.font = .monospacedDigitSystemFont(ofSize: 42, weight: .ultraLight)
        tempLabel.textColor = .white
        tempLabel.adjustsFontSizeToFitWidth = true
        tempLabel.minimumScaleFactor = 0.4
        tempLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tempLabel)

        tempSublabel.textAlignment = .center
        tempSublabel.font = .systemFont(ofSize: 11, weight: .regular)
        tempSublabel.textColor = UIColor(white: 0.45, alpha: 1)
        tempSublabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tempSublabel)

        NSLayoutConstraint.activate([
            tempLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            tempLabel.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -4),
            tempLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 12),
            tempLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -12),
            tempSublabel.topAnchor.constraint(equalTo: tempLabel.bottomAnchor, constant: 0),
            tempSublabel.centerXAnchor.constraint(equalTo: centerXAnchor),
        ])

        // 触摸手势
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        addGestureRecognizer(pan)

        hasSetup = true
        rebuild()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if hasSetup { rebuild() }
    }

    private func rebuild() {
        guard hasSetup, bounds.width > 0 else { return }

        let w = bounds.width
        let h = bounds.height
        let r = min(w, h) / 2

        // 外环参数
        let outerR = r - 4
        let outerWidth: CGFloat = 6
        let innerR = r - 16
        let innerWidth: CGFloat = 10

        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let startA: CGFloat = -0.8 * .pi
        let endA: CGFloat = 0.8 * .pi

        // 外弧（温度范围指示）
        let outerPath = UIBezierPath(arcCenter: center, radius: outerR, startAngle: startA, endAngle: endA, clockwise: true)
        outerTrack.path = outerPath.cgPath; outerTrack.lineWidth = outerWidth

        let tempFrac = (currentTemp - minTemp) / (maxTemp - minTemp)
        let currentEnd = startA + tempFrac * (endA - startA)
        let currentPath = UIBezierPath(arcCenter: center, radius: outerR, startAngle: startA, endAngle: currentEnd, clockwise: true)
        outerProgress.path = currentPath.cgPath; outerProgress.lineWidth = outerWidth

        // 内弧（目标温度设置）
        let innerPath = UIBezierPath(arcCenter: center, radius: innerR, startAngle: startA, endAngle: endA, clockwise: true)
        innerTrack.path = innerPath.cgPath; innerTrack.lineWidth = innerWidth

        let targetFrac = (targetTemp - minTemp) / (maxTemp - minTemp)
        let targetEnd = startA + targetFrac * (endA - startA)
        let targetPath = UIBezierPath(arcCenter: center, radius: innerR, startAngle: startA, endAngle: targetEnd, clockwise: true)
        innerProgress.path = targetPath.cgPath; innerProgress.lineWidth = innerWidth

        // 刻度
        let tickPath = UIBezierPath()
        let tickStart: CGFloat = startA
        let tickRange = endA - startA
        let tickCount = Int(maxTemp - minTemp)  // 每度一个刻度
        for i in 0...tickCount {
            let angle = tickStart + tickRange * CGFloat(i) / CGFloat(tickCount)
            let tickLen: CGFloat = i % 5 == 0 ? 8 : 4
            let outerP = CGPoint(x: center.x + (outerR + 2) * cos(angle),
                                 y: center.y + (outerR + 2) * sin(angle))
            let innerP = CGPoint(x: center.x + (outerR - tickLen) * cos(angle),
                                 y: center.y + (outerR - tickLen) * sin(angle))
            tickPath.move(to: outerP); tickPath.addLine(to: innerP)
        }
        tickLayer.path = tickPath.cgPath; tickLayer.lineWidth = 1

        // 标签
        tempLabel.text = String(format: "%.1f", currentTemp) + tempUnit
        tempSublabel.text = "目标 " + String(format: "%.0f", targetTemp) + tempUnit
    }

    @objc private func handlePan(_ g: UIPanGestureRecognizer) {
        let loc = g.location(in: self)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let dx = loc.x - center.x; let dy = loc.y - center.y
        let dist = sqrt(dx * dx + dy * dy)

        guard dist > 10 else { return }

        // 计算角度
        var angle = atan2(dy, dx)
        let startA: CGFloat = -0.8 * .pi
        let endA: CGFloat = 0.8 * .pi

        // 将 angle 归一化到 [startA, endA]
        if angle < startA { angle += 2 * .pi }

        let frac = (angle - startA) / (endA - startA)
        let clamped = max(0, min(1, frac))
        let newTemp = minTemp + clamped * (maxTemp - minTemp)
        let snapped = round(newTemp * 2) / 2  // 0.5° 步长

        if g.state == .began {
            isDragging = true
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }

        targetTemp = snapped
        onTempChange?(snapped)

        if g.state == .ended || g.state == .cancelled {
            isDragging = false
        }
    }

    /// 数据模型接口
    func updateWithModel(current: CGFloat, target: CGFloat, min: CGFloat, max: CGFloat, unit: String = "°C") {
        currentTemp = current; targetTemp = target; minTemp = min; maxTemp = max; tempUnit = unit
    }
}
