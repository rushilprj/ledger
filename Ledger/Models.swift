//
//  Models.swift
//  Ledger
//
//  Developed by rushil_prj
//  Source: https://github.com/rushilprj/ledger
//

import Foundation
import Combine
import SwiftUI

enum TransactionCategory: String, CaseIterable, Codable, Identifiable, Hashable {
    case food = "Food & Dining"
    case groceries = "Groceries"
    case transport = "Transport"
    case shopping = "Shopping"
    case bills = "Bills & Utilities"
    case entertainment = "Entertainment"
    case health = "Health"
    case travel = "Travel"
    case salary = "Salary"
    case freelance = "Freelance"
    case investment = "Investment"
    case other = "Other"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .food: return "fork.knife"
        case .groceries: return "cart.fill"
        case .transport: return "car.fill"
        case .shopping: return "bag.fill"
        case .bills: return "bolt.fill"
        case .entertainment: return "tv.fill"
        case .health: return "heart.fill"
        case .travel: return "airplane"
        case .salary: return "briefcase.fill"
        case .freelance: return "laptopcomputer"
        case .investment: return "chart.line.uptrend.xyaxis"
        case .other: return "square.grid.2x2.fill"
        }
    }

    var color: Color {
        switch self {
        case .food: return .orange
        case .groceries: return .green
        case .transport: return .blue
        case .shopping: return .pink
        case .bills: return .yellow
        case .entertainment: return .purple
        case .health: return .red
        case .travel: return .cyan
        case .salary: return .mint
        case .freelance: return .teal
        case .investment: return .indigo
        case .other: return .gray
        }
    }

    var isTypicalIncome: Bool {
        switch self {
        case .salary, .freelance, .investment: return true
        default: return false
        }
    }

    static var expenseCategories: [TransactionCategory] {
        [.food, .groceries, .transport, .shopping, .bills, .entertainment, .health, .travel, .other]
    }

    static var incomeCategories: [TransactionCategory] {
        [.salary, .freelance, .investment, .other]
    }
}

struct Transaction: Identifiable, Codable, Hashable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case expense
        case income
        var id: String { rawValue }
        var title: String { rawValue.capitalized }
    }

    let id: UUID
    var kind: Kind
    var category: TransactionCategory
    var merchant: String
    var note: String
    var date: Date
    var amount: Double
    var isRecurring: Bool

    var categoryIcon: String { category.icon }

    init(
        id: UUID = UUID(),
        kind: Kind,
        category: TransactionCategory = .other,
        merchant: String,
        note: String = "",
        date: Date = Date(),
        amount: Double,
        isRecurring: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.category = category
        self.merchant = merchant
        self.note = note
        self.date = date
        self.amount = amount
        self.isRecurring = isRecurring
    }
}

struct CategoryBudget: Identifiable, Codable, Hashable {
    let id: UUID
    var category: TransactionCategory
    var monthlyLimit: Double

    init(id: UUID = UUID(), category: TransactionCategory, monthlyLimit: Double) {
        self.id = id
        self.category = category
        self.monthlyLimit = monthlyLimit
    }
}

struct SavingsGoal: Identifiable, Codable, Hashable {
    enum GoalTint: String, CaseIterable, Codable, Identifiable {
        case indigo, emerald, coral, amber, cyan, purple
        var id: String { rawValue }
        var color: Color {
            switch self {
            case .indigo: return .indigo
            case .emerald: return .green
            case .coral: return .red
            case .amber: return .orange
            case .cyan: return .cyan
            case .purple: return .purple
            }
        }
    }

    let id: UUID
    var title: String
    var icon: String
    var tint: GoalTint
    var targetAmount: Double
    var currentAmount: Double
    var deadline: Date

    var progress: Double {
        guard targetAmount > 0 else { return 0 }
        return min(max(currentAmount / targetAmount, 0), 1)
    }

    var isCompleted: Bool { currentAmount >= targetAmount && targetAmount > 0 }

    init(
        id: UUID = UUID(),
        title: String,
        icon: String = "star.fill",
        tint: GoalTint = .indigo,
        targetAmount: Double,
        currentAmount: Double = 0,
        deadline: Date = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
    ) {
        self.id = id
        self.title = title
        self.icon = icon
        self.tint = tint
        self.targetAmount = targetAmount
        self.currentAmount = currentAmount
        self.deadline = deadline
    }
}

struct DashboardSummary {
    var totalBalance: Double
    var monthlyIncome: Double
    var monthlyExpense: Double
    var netMonthly: Double { monthlyIncome - monthlyExpense }
    var savingsRate: Double {
        guard monthlyIncome > 0 else { return 0 }
        return max(((monthlyIncome - monthlyExpense) / monthlyIncome) * 100, -999)
    }
}

struct DailyCashflowPoint: Identifiable {
    let id = UUID()
    let date: Date
    let label: String
    let type: String
    let amount: Double
}

struct CategorySpendPoint: Identifiable {
    var id: TransactionCategory { category }
    let category: TransactionCategory
    let amount: Double
    let percentage: Double
}

private struct PersistedLedgerPayload: Codable {
    var transactions: [Transaction]
    var budgets: [CategoryBudget]
    var goals: [SavingsGoal]
}

@MainActor
final class DataStore: ObservableObject {
    @Published var transactions: [Transaction] = []
    @Published var budgets: [CategoryBudget] = []
    @Published var goals: [SavingsGoal] = []

    private let storageURL: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.storageURL = docs.appendingPathComponent("ledger_store_v1.json")
        load()
    }

    // MARK: - Computed Metrics
    func summary(for referenceDate: Date = Date()) -> DashboardSummary {
        let cal = Calendar.current
        let month = cal.component(.month, from: referenceDate)
        let year = cal.component(.year, from: referenceDate)

        let totalIncome = transactions.filter { $0.kind == .income }.reduce(0) { $0 + $1.amount }
        let totalExpense = transactions.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amount }

        let monthly = transactions.filter {
            cal.component(.month, from: $0.date) == month && cal.component(.year, from: $0.date) == year
        }
        let monthlyIncome = monthly.filter { $0.kind == .income }.reduce(0) { $0 + $1.amount }
        let monthlyExpense = monthly.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amount }

        return DashboardSummary(
            totalBalance: totalIncome - totalExpense,
            monthlyIncome: monthlyIncome,
            monthlyExpense: monthlyExpense
        )
    }

    var dashboard: DashboardSummary {
        summary(for: Date())
    }

    func spent(for category: TransactionCategory, in referenceDate: Date = Date()) -> Double {
        let cal = Calendar.current
        let month = cal.component(.month, from: referenceDate)
        let year = cal.component(.year, from: referenceDate)
        return transactions
            .filter {
                $0.kind == .expense &&
                $0.category == category &&
                cal.component(.month, from: $0.date) == month &&
                cal.component(.year, from: $0.date) == year
            }
            .reduce(0) { $0 + $1.amount }
    }

    func categoryBreakdown(in referenceDate: Date = Date()) -> [CategorySpendPoint] {
        let cal = Calendar.current
        let month = cal.component(.month, from: referenceDate)
        let year = cal.component(.year, from: referenceDate)
        let monthlyExpenses = transactions.filter {
            $0.kind == .expense &&
            cal.component(.month, from: $0.date) == month &&
            cal.component(.year, from: $0.date) == year
        }
        let total = monthlyExpenses.reduce(0) { $0 + $1.amount }
        guard total > 0 else { return [] }

        var grouped: [TransactionCategory: Double] = [:]
        for tx in monthlyExpenses {
            grouped[tx.category, default: 0] += tx.amount
        }

        return grouped
            .map { CategorySpendPoint(category: $0.key, amount: $0.value, percentage: ($0.value / total) * 100) }
            .sorted { $0.amount > $1.amount }
    }

    func last7DaysCashflow() -> [DailyCashflowPoint] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"

        var points: [DailyCashflowPoint] = []
        for offset in stride(from: 6, through: 0, by: -1) {
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
            let dayTransactions = transactions.filter { cal.isDate($0.date, inSameDayAs: day) }
            let income = dayTransactions.filter { $0.kind == .income }.reduce(0) { $0 + $1.amount }
            let expense = dayTransactions.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amount }
            let label = formatter.string(from: day)
            points.append(DailyCashflowPoint(date: day, label: label, type: "Income", amount: income))
            points.append(DailyCashflowPoint(date: day, label: label, type: "Expense", amount: expense))
        }
        return points
    }

    var totalBudgetLimit: Double {
        budgets.reduce(0) { $0 + $1.monthlyLimit }
    }

    var totalBudgetSpent: Double {
        budgets.reduce(0) { $0 + spent(for: $1.category) }
    }

    var financialHealthScore: Int {
        let s = dashboard
        var score = 55
        if s.savingsRate >= 30 { score += 25 }
        else if s.savingsRate >= 15 { score += 15 }
        else if s.savingsRate > 0 { score += 8 }

        if totalBudgetLimit > 0 && totalBudgetSpent <= totalBudgetLimit {
            score += 12
        }
        if goals.contains(where: { $0.currentAmount > 0 }) {
            score += 8
        }
        return min(max(score, 20), 100)
    }

    // MARK: - Mutations
    func addTransaction(_ tx: Transaction) {
        transactions.insert(tx, at: 0)
        transactions.sort { $0.date > $1.date }
        save()
    }

    func updateTransaction(_ tx: Transaction) {
        guard let idx = transactions.firstIndex(where: { $0.id == tx.id }) else { return }
        transactions[idx] = tx
        transactions.sort { $0.date > $1.date }
        save()
    }

    func deleteTransaction(id: UUID) {
        transactions.removeAll { $0.id == id }
        save()
    }

    func importTransactions(_ imported: [ImportedTransaction]) {
        let mapped = imported.map { item in
            Transaction(
                kind: item.kind == .income ? .income : .expense,
                category: mapCategory(item.category, isIncome: item.kind == .income),
                merchant: item.merchant,
                note: "Imported",
                date: item.date,
                amount: item.amount
            )
        }
        transactions.insert(contentsOf: mapped, at: 0)
        transactions.sort { $0.date > $1.date }
        save()
    }

    func upsertBudget(category: TransactionCategory, limit: Double) {
        if let idx = budgets.firstIndex(where: { $0.category == category }) {
            budgets[idx].monthlyLimit = limit
        } else {
            budgets.append(CategoryBudget(category: category, monthlyLimit: limit))
        }
        save()
    }

    func deleteBudget(id: UUID) {
        budgets.removeAll { $0.id == id }
        save()
    }

    func addGoal(_ goal: SavingsGoal) {
        goals.append(goal)
        save()
    }

    func contribute(to goalID: UUID, amount: Double, logAsTransaction: Bool = true) {
        guard let idx = goals.firstIndex(where: { $0.id == goalID }) else { return }
        goals[idx].currentAmount = max(0, goals[idx].currentAmount + amount)
        if logAsTransaction && amount > 0 {
            let tx = Transaction(
                kind: .expense,
                category: .investment,
                merchant: "Goal: \(goals[idx].title)",
                note: "Savings contribution",
                date: Date(),
                amount: amount
            )
            transactions.insert(tx, at: 0)
        }
        save()
    }

    func deleteGoal(id: UUID) {
        goals.removeAll { $0.id == id }
        save()
    }

    func resetToSampleData() {
        transactions = SampleData.transactions
        budgets = SampleData.budgets
        goals = SampleData.goals
        save()
    }

    func clearAllData() {
        transactions = []
        budgets = []
        goals = []
        save()
    }

    func exportCSV() -> String {
        let df = ISO8601DateFormatter()
        var lines = ["Date,Type,Category,Merchant,Amount,Note"]
        for tx in transactions {
            let safeMerchant = tx.merchant.replacingOccurrences(of: ",", with: " ")
            let safeNote = tx.note.replacingOccurrences(of: ",", with: " ")
            lines.append("\(df.string(from: tx.date)),\(tx.kind.rawValue),\(tx.category.rawValue),\(safeMerchant),\(String(format: "%.2f", tx.amount)),\(safeNote)")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Persistence
    private func load() {
        guard let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode(PersistedLedgerPayload.self, from: data) else {
            resetToSampleData()
            return
        }
        self.transactions = decoded.transactions.sorted { $0.date > $1.date }
        self.budgets = decoded.budgets
        self.goals = decoded.goals
    }

    private func save() {
        let payload = PersistedLedgerPayload(transactions: transactions, budgets: budgets, goals: goals)
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: storageURL, options: [.atomic])
        }
    }

    private func mapCategory(_ raw: String, isIncome: Bool) -> TransactionCategory {
        let lower = raw.lowercased()
        if isIncome {
            if lower.contains("payroll") || lower.contains("salary") { return .salary }
            if lower.contains("freelance") { return .freelance }
            return .salary
        }
        if lower.contains("food") || lower.contains("coffee") || lower.contains("dining") { return .food }
        if lower.contains("grocery") { return .groceries }
        if lower.contains("travel") || lower.contains("flight") { return .travel }
        if lower.contains("transport") || lower.contains("uber") { return .transport }
        if lower.contains("shop") { return .shopping }
        if lower.contains("bill") || lower.contains("util") { return .bills }
        if lower.contains("health") { return .health }
        return .other
    }
}

enum SampleData {
    static var transactions: [Transaction] {
        let now = Date()
        let cal = Calendar.current
        func ago(days: Int, hours: Int = 0) -> Date {
            let d = cal.date(byAdding: .day, value: -days, to: now) ?? now
            return cal.date(byAdding: .hour, value: -hours, to: d) ?? d
        }

        return [
            Transaction(kind: .expense, category: .food, merchant: "Blue Bottle Coffee", note: "Morning oat latte", date: ago(days: 0, hours: 2), amount: 6.75),
            Transaction(kind: .expense, category: .groceries, merchant: "Trader Joe's", note: "Weekly groceries", date: ago(days: 0, hours: 5), amount: 78.40),
            Transaction(kind: .income, category: .salary, merchant: "Acme Corp Payroll", note: "Monthly salary", date: ago(days: 1, hours: 1), amount: 4650.00, isRecurring: true),
            Transaction(kind: .expense, category: .transport, merchant: "Uber", note: "Airport ride", date: ago(days: 1, hours: 4), amount: 24.50),
            Transaction(kind: .expense, category: .bills, merchant: "City Fiber Internet", note: "Monthly broadband", date: ago(days: 2, hours: 3), amount: 69.99, isRecurring: true),
            Transaction(kind: .expense, category: .entertainment, merchant: "Apple One", note: "Family subscription", date: ago(days: 3, hours: 2), amount: 25.95, isRecurring: true),
            Transaction(kind: .income, category: .freelance, merchant: "Studio UI Audit", note: "Design sprint", date: ago(days: 4, hours: 1), amount: 850.00),
            Transaction(kind: .expense, category: .shopping, merchant: "Uniqlo", note: "Winter jacket", date: ago(days: 4, hours: 6), amount: 119.00),
            Transaction(kind: .expense, category: .health, merchant: "Equinox Gym", note: "Monthly membership", date: ago(days: 5, hours: 2), amount: 95.00, isRecurring: true),
            Transaction(kind: .expense, category: .food, merchant: "Sweetgreen", note: "Lunch bowl", date: ago(days: 6, hours: 3), amount: 17.85)
        ]
    }

    static var budgets: [CategoryBudget] {
        [
            CategoryBudget(category: .food, monthlyLimit: 350),
            CategoryBudget(category: .groceries, monthlyLimit: 500),
            CategoryBudget(category: .transport, monthlyLimit: 200),
            CategoryBudget(category: .shopping, monthlyLimit: 300),
            CategoryBudget(category: .entertainment, monthlyLimit: 120)
        ]
    }

    static var goals: [SavingsGoal] {
        [
            SavingsGoal(title: "Emergency Fund", icon: "shield.checkered", tint: .emerald, targetAmount: 10000, currentAmount: 6400),
            SavingsGoal(title: "Japan Trip", icon: "airplane", tint: .cyan, targetAmount: 4000, currentAmount: 1850),
            SavingsGoal(title: "MacBook Pro Upgrade", icon: "laptopcomputer", tint: .indigo, targetAmount: 2500, currentAmount: 2100)
        ]
    }
}
