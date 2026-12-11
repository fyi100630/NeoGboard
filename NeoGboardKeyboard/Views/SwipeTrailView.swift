import UIKit

final class SwipeTrailView: UIView {
    private var points: [CGPoint] = []
    private var trailColor: UIColor = .systemBlue

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
        isOpaque = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func applyTheme(_ theme: KeyboardTheme) {
        trailColor = theme.swipeTrail
    }

    func update(points: [CGPoint]) {
        self.points = points
        alpha = 1.0
        setNeedsDisplay()
    }

    func fadeOutAndClear() {
        guard !points.isEmpty else { return }
        UIView.animate(withDuration: 0.16, animations: {
            self.alpha = 0.0
        }, completion: { _ in
            self.points.removeAll()
            self.alpha = 1.0
            self.setNeedsDisplay()
        })
    }

    override func draw(_ rect: CGRect) {
        guard points.count >= 2, let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        // Draw tapered ribbon: newer segments are thicker and brighter
        let recent = Array(points.suffix(36))
        let total = recent.count
        for i in 1..<total {
            let progress = CGFloat(i) / CGFloat(max(total - 1, 1))
            let width = 2.0 + progress * 6.5
            ctx.setStrokeColor(trailColor.withAlphaComponent(0.20 + progress * 0.72).cgColor)
            ctx.setLineWidth(width)
            ctx.beginPath()
            ctx.move(to: recent[i - 1])
            ctx.addLine(to: recent[i])
            ctx.strokePath()
        }
    }
}
