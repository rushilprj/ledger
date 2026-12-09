//
//  ThemeViewModel.swift
//  Ledger
//
//  Developed by rushil_prj
//  Source: https://github.com/rushilprj/ledger
//

import SwiftUI
import Combine

@MainActor
final class ThemeViewModel: ObservableObject {
    enum Theme: String, CaseIterable, Identifiable {
        case system, light, dark
        var id: String { rawValue }
    }

    enum AccentPreset: String, CaseIterable, Identifiable {
        case indigo, emerald, coral, amber, violet, cyan
        var id: String { rawValue }

        var title: String { rawValue.capitalized }

        var color: Color {
            switch self {
            case .indigo: return Color(red: 0.35, green: 0.34, blue: 0.84)
            case .emerald: return Color(red: 0.08, green: 0.68, blue: 0.45)
            case .coral: return Color(red: 0.95, green: 0.36, blue: 0.34)
            case .amber: return Color(red: 0.95, green: 0.60, blue: 0.12)
            case .violet: return Color(red: 0.62, green: 0.30, blue: 0.90)
            case .cyan: return Color(red: 0.05, green: 0.65, blue: 0.85)
            }
        }
    }

    enum CurrencyOption: String, CaseIterable, Identifiable {
        case usd = "USD"
        case inr = "INR"
        case eur = "EUR"
        case gbp = "GBP"
        case jpy = "JPY"

        var id: String { rawValue }

        var symbol: String {
            switch self {
            case .usd: return "$"
            case .inr: return "₹"
            case .eur: return "€"
            case .gbp: return "£"
            case .jpy: return "¥"
            }
        }
    }

    @Published var theme: Theme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "ledger_theme") }
    }

    @Published var accentPreset: AccentPreset {
        didSet { UserDefaults.standard.set(accentPreset.rawValue, forKey: "ledger_accent") }
    }

    @Published var currency: CurrencyOption {
        didSet { UserDefaults.standard.set(currency.rawValue, forKey: "ledger_currency") }
    }

    @Published var hideBalances: Bool {
        didSet { UserDefaults.standard.set(hideBalances, forKey: "ledger_hide_balances") }
    }

    var accentColor: Color { accentPreset.color }
    var currencyCode: String { currency.rawValue }

    var selectedScheme: ColorScheme? {
        switch theme {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    init() {
        let savedTheme = UserDefaults.standard.string(forKey: "ledger_theme") ?? Theme.system.rawValue
        self.theme = Theme(rawValue: savedTheme) ?? .system

        let savedAccent = UserDefaults.standard.string(forKey: "ledger_accent") ?? AccentPreset.indigo.rawValue
        self.accentPreset = AccentPreset(rawValue: savedAccent) ?? .indigo

        let defaultCurrency = Locale.current.currency?.identifier ?? "USD"
        let savedCurrency = UserDefaults.standard.string(forKey: "ledger_currency") ?? defaultCurrency
        self.currency = CurrencyOption(rawValue: savedCurrency) ?? .usd

        self.hideBalances = UserDefaults.standard.bool(forKey: "ledger_hide_balances")
    }
}
