import SwiftUI

enum Theme {
    static let accent = Color("AccentColor")
    static let positive = Color.green
    static let negative = Color.red
}

/// Shared picker options for the account & pot editors.
enum Pickers {
    static let potIcons = [
        "car.fill", "house.fill", "airplane", "graduationcap.fill",
        "heart.fill", "gift.fill", "briefcase.fill", "star.fill",
        "bag.fill", "cart.fill", "creditcard.fill", "banknote.fill",
        "tray.fill", "chart.pie.fill"
    ]

    static let accountIcons = [
        "building.columns.fill", "banknote.fill", "creditcard.fill",
        "wallet.pass.fill", "folder.fill", "square.grid.2x2.fill"
    ]

    static let colors = [
        "#FF3B30", "#FF9500", "#FFCC00", "#34C759", "#00A896",
        "#1A73E8", "#5856D6", "#AF52DE", "#FF2D55", "#8E8E93"
    ]
}
