import UIKit

// MARK: - 可复用设备卡片

@objc protocol DeviceCardDelegate: AnyObject {
    @objc optional func deviceCardDidToggle(_ card: DeviceCardView)
    @objc optional func deviceCardDidLongPress(_ card: DeviceCardView)
}

class DeviceCardView: UIView {
    weak var delegate: DeviceCardDelegate?

    // 数据
    private var model: CardModel?
    private var isShowingDetail = false

    // 子视图
    private let vibrancyView = UIVisualEffectView(effect: UIBlurEffect(style: .dark))
    private let iconLabel = UILabel()
    private let nameLabel = UILabel()
    private let detailLabel = UILabel()
    private let stateIndicator = UIView()
    private let glowLayer = CALayer()

    override init(frame: CGRect) { super.init(frame: frame); setup() }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }

    private func setup() {
        // 磨砂背景
        vibrancyView.layer.cornerRadius = 16
        vibrancyView.clipsToBounds = true
        vibrancyView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(vibrancyView)

        // 发光指示层
        glowLayer.cornerRadius = 16
        glowLayer.opacity = 0
        vibrancyView.contentView.layer.insertSublayer(glowLayer, at: 0)

        // 图标
        iconLabel.font = .systemFont(ofSize: 26)
        iconLabel.textAlignment = .center
        iconLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconLabel)

        // 名称
        nameLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        nameLabel.textColor = .white
        nameLabel.numberOfLines = 1
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nameLabel)

        // 详情
        detailLabel.font = .systemFont(ofSize: 11, weight: .medium)
        detailLabel.textColor = UIColor(white: 0.45, alpha: 1)
        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(detailLabel)

        // 状态指示点
        stateIndicator.layer.cornerRadius = 4
        stateIndicator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stateIndicator)

        // 约束
        NSLayoutConstraint.activate([
            vibrancyView.topAnchor.constraint(equalTo: topAnchor),
            vibrancyView.bottomAnchor.constraint(equalTo: bottomAnchor),
            vibrancyView.leadingAnchor.constraint(equalTo: leadingAnchor),
            vibrancyView.trailingAnchor.constraint(equalTo: trailingAnchor),

            iconLabel.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -8),
            iconLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            iconLabel.widthAnchor.constraint(equalToConstant: 36),
            iconLabel.heightAnchor.constraint(equalToConstant: 36),

            nameLabel.bottomAnchor.constraint(equalTo: centerYAnchor, constant: -1),
            nameLabel.leadingAnchor.constraint(equalTo: iconLabel.trailingAnchor, constant: 10),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),

            detailLabel.topAnchor.constraint(equalTo: centerYAnchor, constant: 1),
            detailLabel.leadingAnchor.constraint(equalTo: iconLabel.trailingAnchor, constant: 10),
            detailLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),

            stateIndicator.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            stateIndicator.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stateIndicator.widthAnchor.constraint(equalToConstant: 8),
            stateIndicator.heightAnchor.constraint(equalToConstant: 8),
        ])

        // 点击手势
        let tap = UITapGestureRecognizer(target: self, action: #selector(didTap))
        addGestureRecognizer(tap)

        let long = UILongPressGestureRecognizer(target: self, action: #selector(didLongPress(_:)))
        long.minimumPressDuration = 0.5
        addGestureRecognizer(long)
    }

    // MARK: 配置接口

    /// 数据模型接口 - 外部唯一入口
    func updateWithModel(_ card: CardModel) {
        self.model = card
        iconLabel.text = card.icon
        nameLabel.text = card.name
        detailLabel.text = card.detail

        if card.isOn {
            iconLabel.alpha = 1
            nameLabel.alpha = 1
            stateIndicator.backgroundColor = card.accent
            stateIndicator.isHidden = false
            detailLabel.textColor = card.accent
            glowLayer.backgroundColor = card.accent.withAlphaComponent(0.15).cgColor
            glowLayer.opacity = 1
            nameLabel.textColor = .white
        } else if card.isTogglable {
            iconLabel.alpha = 0.4
            nameLabel.alpha = 0.55
            stateIndicator.backgroundColor = UIColor(white: 0.2, alpha: 1)
            stateIndicator.isHidden = false
            detailLabel.textColor = UIColor(white: 0.35, alpha: 1)
            glowLayer.opacity = 0
            nameLabel.textColor = UIColor(white: 0.6, alpha: 1)
        } else {
            iconLabel.alpha = 0.6
            nameLabel.alpha = 0.7
            stateIndicator.isHidden = true
            detailLabel.textColor = UIColor(white: 0.45, alpha: 1)
            glowLayer.opacity = 0
            nameLabel.textColor = UIColor(white: 0.8, alpha: 1)
        }
    }

    var cardModel: CardModel? { model }

    // MARK: 交互

    @objc private func didTap() {
        guard let m = model, m.isTogglable else { return }
        tapFeedback()
        delegate?.deviceCardDidToggle?(self)
    }

    @objc private func didLongPress(_ g: UILongPressGestureRecognizer) {
        if g.state == .began {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            delegate?.deviceCardDidLongPress?(self)
        }
    }

    private func tapFeedback() {
        UIView.animate(withDuration: 0.1) { self.transform = CGAffineTransform(scaleX: 0.95, y: 0.95) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.8) {
                self.transform = .identity
            }
        }
    }
}

// MARK: - 场景卡片（水平布局：触发源 → 动作）

@objc protocol SceneCardDelegate: AnyObject {
    @objc optional func sceneCardDidTap(_ view: SceneCardView)
}

class SceneCardView: UIView {
    weak var delegate: SceneCardDelegate?

    private let vibrancyView = UIVisualEffectView(effect: UIBlurEffect(style: .dark))
    private let row = UIStackView()
    private let triggerLabel = UILabel()
    private let arrowLabel = UILabel()
    private let actionLabel = UILabel()
    private let nameLabel = UILabel()

    override init(frame: CGRect) { super.init(frame: frame); setup() }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }

    private func setup() {
        vibrancyView.layer.cornerRadius = 14
        vibrancyView.clipsToBounds = true
        vibrancyView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(vibrancyView)

        nameLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        nameLabel.textColor = .white
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nameLabel)

        // 水平行: 触发 → → 动作
        row.axis = .horizontal
        row.spacing = 4
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        let tIcon = UILabel()
        tIcon.font = .systemFont(ofSize: 16)
        tIcon.setContentHuggingPriority(.required, for: .horizontal)
        tIcon.translatesAutoresizingMaskIntoConstraints = false
        row.addArrangedSubview(tIcon)

        triggerLabel.font = .systemFont(ofSize: 10, weight: .medium)
        triggerLabel.textColor = UIColor(white: 0.45, alpha: 1)
        triggerLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        triggerLabel.translatesAutoresizingMaskIntoConstraints = false
        row.addArrangedSubview(triggerLabel)

        arrowLabel.text = "→"
        arrowLabel.font = .systemFont(ofSize: 14, weight: .light)
        arrowLabel.textColor = UIColor(red: 0, green: 0.78, blue: 1, alpha: 0.5)
        arrowLabel.translatesAutoresizingMaskIntoConstraints = false
        row.addArrangedSubview(arrowLabel)

        let aIcon = UILabel()
        aIcon.font = .systemFont(ofSize: 16)
        aIcon.setContentHuggingPriority(.required, for: .horizontal)
        aIcon.translatesAutoresizingMaskIntoConstraints = false
        row.addArrangedSubview(aIcon)

        actionLabel.font = .systemFont(ofSize: 10, weight: .medium)
        actionLabel.textColor = UIColor(white: 0.45, alpha: 1)
        actionLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        actionLabel.translatesAutoresizingMaskIntoConstraints = false
        row.addArrangedSubview(actionLabel)

        NSLayoutConstraint.activate([
            vibrancyView.topAnchor.constraint(equalTo: topAnchor),
            vibrancyView.bottomAnchor.constraint(equalTo: bottomAnchor),
            vibrancyView.leadingAnchor.constraint(equalTo: leadingAnchor),
            vibrancyView.trailingAnchor.constraint(equalTo: trailingAnchor),

            nameLabel.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            nameLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),

            row.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 6),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(didTap))
        addGestureRecognizer(tap)
        isUserInteractionEnabled = true
    }

    @objc private func didTap() {
        tapFeedback()
        delegate?.sceneCardDidTap?(self)
    }

    private func tapFeedback() {
        UIView.animate(withDuration: 0.1) { self.transform = CGAffineTransform(scaleX: 0.95, y: 0.95) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.8) {
                self.transform = .identity
            }
        }
    }

    /// 数据模型接口
    func updateWithModel(name: String, triggerIcon: String = "⏰", triggerText: String = "日落",
                         actionIcon: String = "💡", actionText: String = "开灯") {
        self.nameLabel.text = name
        if let firstLabel = row.arrangedSubviews.first as? UILabel { firstLabel.text = triggerIcon }
        self.triggerLabel.text = triggerText
        // arrow label stays "→"
        if row.arrangedSubviews.count >= 4, let ai = row.arrangedSubviews[3] as? UILabel { ai.text = actionIcon }
        self.actionLabel.text = actionText
    }
}
