import AppKit
import Foundation

struct PopoverLayout {
    let width: CGFloat
    let height: CGFloat
    let headerHeight: CGFloat
    let graphHeight: CGFloat
    let dishHeight: CGFloat
    let alertHeight: CGFloat
    let footerHeight: CGFloat
    let horizontalPadding: CGFloat
    let graphPadding: CGFloat
    let iconSize: CGSize
    let headerTitleFont: CGFloat
    let headerSubtitleFont: CGFloat
    let statusFont: CGFloat
    let labelFont: CGFloat
    let metricFont: CGFloat
    let detailFont: CGFloat
    let alertFont: CGFloat
    let footerFont: CGFloat
    let sparklineHeight: CGFloat

    var contentSize: NSSize {
        NSSize(width: width, height: height)
    }

    init(fontSize: AppFontSize) {
        switch fontSize {
        case .normal:
            width = 560
            height = 432
            headerHeight = 50
            graphHeight = 70
            dishHeight = 78
            alertHeight = 38
            footerHeight = 42
            horizontalPadding = 14
            graphPadding = 12
            iconSize = CGSize(width: 28, height: 26)
            headerTitleFont = 18
            headerSubtitleFont = 12
            statusFont = 14
            labelFont = 12
            metricFont = 20
            detailFont = 11
            alertFont = 14
            footerFont = 13
            sparklineHeight = 13
        case .large:
            width = 620
            height = 478
            headerHeight = 56
            graphHeight = 78
            dishHeight = 88
            alertHeight = 42
            footerHeight = 46
            horizontalPadding = 16
            graphPadding = 13
            iconSize = CGSize(width: 31, height: 29)
            headerTitleFont = 21
            headerSubtitleFont = 13
            statusFont = 16
            labelFont = 13
            metricFont = 23
            detailFont = 12
            alertFont = 16
            footerFont = 14
            sparklineHeight = 14
        case .extraLarge:
            width = 680
            height = 520
            headerHeight = 62
            graphHeight = 86
            dishHeight = 98
            alertHeight = 46
            footerHeight = 50
            horizontalPadding = 18
            graphPadding = 14
            iconSize = CGSize(width: 34, height: 32)
            headerTitleFont = 24
            headerSubtitleFont = 14
            statusFont = 18
            labelFont = 14
            metricFont = 26
            detailFont = 13
            alertFont = 18
            footerFont = 15
            sparklineHeight = 15
        }
    }
}
