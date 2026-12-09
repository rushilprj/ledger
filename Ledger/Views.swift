import SwiftUI
import Charts
import PhotosUI

// MARK: - Formatting Helpers
private func formattedMoney(_ amount: Double, currencyCode: String, hidden: Bool = false) -> String {
    if hidden { return "••••••" }
    return amount.formatted(.currency(code: currencyCode))
}

// MARK: - Dashboard
struct DashboardView: View {
    @Binding var selectedTab: MainTabView.Tab
    let onQuickAdd: (Transaction.Kind) -> Void

    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var theme: ThemeViewModel
    @EnvironmentObject private var auth: AuthViewModel
    @Environment(\.transactionsPipeline) private var pipeline

    @State private var appeared = false
    @State private var selectedReceiptItem: PhotosPickerItem?
    @State private var selectedCategoryPoint: CategorySpendPoint?
    @State private var editingTransaction: Transaction?
    @State private var statusToast: String?
    @State private var toastTrigger = false

    private var summary: DashboardSummary { store.dashboard }
    private var cashflow: [DailyCashflowPoint] { store.last7DaysCashflow() }
    private var breakdown: [CategorySpendPoint] { store.categoryBreakdown() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    headerGreeting
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 10)

                    HeroBalanceCard(
                        summary: summary,
                        currencyCode: theme.currencyCode,
                        accentColor: theme.accentColor,
                        hideBalances: $theme.hideBalances
                    )
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 14)

                    quickActionsBar
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 18)

                    CashflowChartCard(points: cashflow, currencyCode: theme.currencyCode)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 22)

                    if !breakdown.isEmpty {
                        CategoryDonutCard(
                            points: breakdown,
                            currencyCode: theme.currencyCode,
                            hideBalances: theme.hideBalances,
                            selectedPoint: $selectedCategoryPoint
                        )
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 26)
                    }

                    if !store.goals.isEmpty {
                        GoalsSnapshotCard(goals: store.goals, currencyCode: theme.currencyCode, hideBalances: theme.hideBalances) {
                            selectedTab = .plan
                        }
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 30)
                    }

                    RecentTransactionsCard(
                        transactions: Array(store.transactions.prefix(6)),
                        currencyCode: theme.currencyCode,
                        hideBalances: theme.hideBalances,
                        onSelect: { editingTransaction = $0 },
                        onSeeAll: { selectedTab = .transactions }
                    )
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 34)
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 96)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Overview")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                }
            }
            .overlay(alignment: .top) {
                if let toast = statusToast {
                    ToastBanner(message: toast, accent: theme.accentColor)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .padding(.top, 8)
                }
            }
            .onAppear {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.82)) {
                    appeared = true
                }
            }
            .onChange(of: selectedReceiptItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let imported = await pipeline.extractReceipt(from: data) {
                        store.importTransactions([imported])
                        showToast("Scanned \(imported.merchant): \(formattedMoney(imported.amount, currencyCode: theme.currencyCode))")
                    } else {
                        showToast("Could not read receipt total")
                    }
                    selectedReceiptItem = nil
                }
            }
            .sheet(item: $editingTransaction) { tx in
                TransactionEditorSheet(editing: tx)
            }
            .sensoryFeedback(.success, trigger: toastTrigger)
        }
    }

    private var headerGreeting: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Hello, \(auth.userName)")
                    .font(.title3.bold())
                Text(Date().formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "heart.text.square.fill")
                    .foregroundStyle(scoreColor(store.financialHealthScore))
                Text("Score \(store.financialHealthScore)")
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: Capsule())
        }
    }

    private var quickActionsBar: some View {
        let accent = theme.accentColor
        return GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                QuickActionTile(title: "Expense", icon: "arrow.up.right", tint: .red) {
                    onQuickAdd(.expense)
                }
                QuickActionTile(title: "Income", icon: "arrow.down.left", tint: .green) {
                    onQuickAdd(.income)
                }
                PhotosPicker(selection: $selectedReceiptItem, matching: .images) {
                    VStack(spacing: 6) {
                        Image(systemName: "doc.viewfinder.fill")
                            .font(.headline)
                            .foregroundStyle(accent)
                        Text("Scan")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
                }
                QuickActionTile(title: "Sync Demo", icon: "arrow.triangle.2.circlepath", tint: theme.accentColor) {
                    Task {
                        let imported = await pipeline.importFromPlaidJSON(demoPlaidJSON())
                        if !imported.isEmpty {
                            store.importTransactions(imported)
                            showToast("Synced \(imported.count) demo transactions")
                        }
                    }
                }
            }
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            statusToast = text
        }
        toastTrigger.toggle()
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            withAnimation(.easeOut(duration: 0.25)) {
                statusToast = nil
            }
        }
    }

    private func scoreColor(_ score: Int) -> Color {
        if score >= 80 { return .green }
        if score >= 60 { return .orange }
        return .red
    }

    private func demoPlaidJSON() -> Data {
        let today = ISO8601DateFormatter()
        today.formatOptions = [.withFullDate]
        let dateString = today.string(from: Date())
        let json = """
        {"transactions": [
            {"amount": 14.80, "merchant_name": "Philz Coffee", "name": "PHILZ COFFEE", "category": ["Food"], "date": "\(dateString)"},
            {"amount": 42.50, "merchant_name": "Whole Foods", "name": "WHOLE FOODS", "category": ["Groceries"], "date": "\(dateString)"},
            {"amount": -620.00, "merchant_name": "Stripe Payout", "name": "FREELANCE PAYOUT", "category": ["Freelance"], "date": "\(dateString)"}
        ]}
        """
        return Data(json.utf8)
    }
}

private struct QuickActionTile: View {
    let title: String
    let icon: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.headline)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

private struct HeroBalanceCard: View {
    let summary: DashboardSummary
    let currencyCode: String
    let accentColor: Color
    @Binding var hideBalances: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Total Net Balance")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                    Text(formattedMoney(summary.totalBalance, currencyCode: currencyCode, hidden: hideBalances))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: summary.totalBalance)
                }
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        hideBalances.toggle()
                    }
                } label: {
                    Image(systemName: hideBalances ? "eye.slash.fill" : "eye.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(10)
                        .background(.white.opacity(0.18), in: Circle())
                }
                .sensoryFeedback(.selection, trigger: hideBalances)
            }

            HStack(spacing: 10) {
                HeroMetricPill(
                    title: "Income",
                    value: formattedMoney(summary.monthlyIncome, currencyCode: currencyCode, hidden: hideBalances),
                    icon: "arrow.down.circle.fill",
                    tint: .mint
                )
                HeroMetricPill(
                    title: "Expense",
                    value: formattedMoney(summary.monthlyExpense, currencyCode: currencyCode, hidden: hideBalances),
                    icon: "arrow.up.circle.fill",
                    tint: .orange
                )
                HeroMetricPill(
                    title: "Savings",
                    value: hideBalances ? "••%" : "\(String(format: "%.0f", max(0, summary.savingsRate)))%",
                    icon: "sparkles",
                    tint: .yellow
                )
            }
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [accentColor, accentColor.opacity(0.75), Color.black.opacity(0.55)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .shadow(color: accentColor.opacity(0.32), radius: 16, y: 8)
    }
}

private struct HeroMetricPill: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.8))
            }
            Text(value)
                .font(.subheadline.bold())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct CashflowChartCard: View {
    let points: [DailyCashflowPoint]
    let currencyCode: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("7-Day Cashflow")
                    .font(.headline)
                Spacer()
                HStack(spacing: 12) {
                    Label("Income", systemImage: "circle.fill")
                        .font(.caption2)
                        .foregroundStyle(.green)
                    Label("Expense", systemImage: "circle.fill")
                        .font(.caption2)
                        .foregroundStyle(.red)
                }
            }

            Chart(points) { pt in
                BarMark(
                    x: .value("Day", pt.label),
                    y: .value("Amount", pt.amount)
                )
                .foregroundStyle(by: .value("Type", pt.type))
                .position(by: .value("Type", pt.type))
                .cornerRadius(5)
            }
            .chartForegroundStyleScale([
                "Income": Color.green.gradient,
                "Expense": Color.red.opacity(0.85).gradient
            ])
            .chartLegend(.hidden)
            .chartYAxis {
                AxisMarks(position: .leading) { val in
                    AxisGridLine().foregroundStyle(.secondary.opacity(0.15))
                    AxisValueLabel {
                        if let d = val.as(Double.self) {
                            Text(d >= 1000 ? "\(Int(d / 1000))k" : "\(Int(d))")
                                .font(.caption2)
                        }
                    }
                }
            }
            .frame(height: 170)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct CategoryDonutCard: View {
    let points: [CategorySpendPoint]
    let currencyCode: String
    let hideBalances: Bool
    @Binding var selectedPoint: CategorySpendPoint?

    private var totalSpent: Double { points.reduce(0) { $0 + $1.amount } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Spending Breakdown")
                    .font(.headline)
                Spacer()
                if selectedPoint != nil {
                    Button("Reset") {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            selectedPoint = nil
                        }
                    }
                    .font(.caption.weight(.semibold))
                }
            }

            HStack(spacing: 16) {
                ZStack {
                    Chart(points) { pt in
                        SectorMark(
                            angle: .value("Amount", pt.amount),
                            innerRadius: .ratio(0.62),
                            outerRadius: selectedPoint?.category == pt.category ? .ratio(1.0) : .ratio(0.90),
                            angularInset: 2
                        )
                        .cornerRadius(4)
                        .foregroundStyle(pt.category.color.gradient)
                        .opacity(selectedPoint == nil || selectedPoint?.category == pt.category ? 1 : 0.4)
                    }
                    .frame(width: 135, height: 135)

                    VStack(spacing: 2) {
                        Text(selectedPoint?.category.rawValue ?? "This Month")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text(formattedMoney(selectedPoint?.amount ?? totalSpent, currencyCode: currencyCode, hidden: hideBalances))
                            .font(.caption.bold())
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(width: 76)
                }

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(points.prefix(4)) { pt in
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                                selectedPoint = (selectedPoint?.category == pt.category) ? nil : pt
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(pt.category.color)
                                    .frame(width: 8, height: 8)
                                Text(pt.category.rawValue)
                                    .font(.caption)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(Int(pt.percentage.rounded()))%")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 3)
                            .padding(.horizontal, 6)
                            .background(
                                selectedPoint?.category == pt.category ? pt.category.color.opacity(0.14) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 8)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct GoalsSnapshotCard: View {
    let goals: [SavingsGoal]
    let currencyCode: String
    let hideBalances: Bool
    let onOpenPlan: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Savings Goals")
                    .font(.headline)
                Spacer()
                Button("Manage", action: onOpenPlan)
                    .font(.caption.weight(.semibold))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(goals) { goal in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: goal.icon)
                                    .foregroundStyle(goal.tint.color)
                                Spacer()
                                Text("\(Int(goal.progress * 100))%")
                                    .font(.caption2.bold())
                                    .foregroundStyle(goal.tint.color)
                            }
                            Text(goal.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            ProgressView(value: goal.progress)
                                .tint(goal.tint.color)
                            Text(formattedMoney(goal.currentAmount, currencyCode: currencyCode, hidden: hideBalances))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(12)
                        .frame(width: 155)
                        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct RecentTransactionsCard: View {
    let transactions: [Transaction]
    let currencyCode: String
    let hideBalances: Bool
    let onSelect: (Transaction) -> Void
    let onSeeAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent Activity")
                    .font(.headline)
                Spacer()
                Button("See All", action: onSeeAll)
                    .font(.caption.weight(.semibold))
            }

            if transactions.isEmpty {
                ContentUnavailableView(
                    "No Transactions Yet",
                    systemImage: "tray",
                    description: Text("Tap + to log your first expense or income.")
                )
                .frame(height: 150)
            } else {
                ForEach(transactions) { tx in
                    Button {
                        onSelect(tx)
                    } label: {
                        TransactionRowView(tx: tx, currencyCode: currencyCode, hideBalances: hideBalances)
                    }
                    .buttonStyle(.plain)

                    if tx.id != transactions.last?.id {
                        Divider().padding(.leading, 52)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct TransactionRowView: View {
    let tx: Transaction
    let currencyCode: String
    let hideBalances: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: tx.categoryIcon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tx.category.color)
                .frame(width: 40, height: 40)
                .background(tx.category.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(tx.merchant)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if tx.isRecurring {
                        Image(systemName: "repeat")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Text("\(tx.category.rawValue) • \(tx.date.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Text("\(tx.kind == .income ? "+" : "-")\(formattedMoney(tx.amount, currencyCode: currencyCode, hidden: hideBalances))")
                .font(.subheadline.bold())
                .foregroundStyle(tx.kind == .income ? .green : .primary)
        }
        .padding(.vertical, 4)
    }
}

private struct ToastBanner: View {
    let message: String
    let accent: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(accent)
            Text(message)
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .capsule)
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
    }
}

// MARK: - Transactions Activity View
struct TransactionsView: View {
    enum TypeFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case expense = "Expenses"
        case income = "Income"
        var id: String { rawValue }
    }

    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var theme: ThemeViewModel

    @State private var searchText = ""
    @State private var typeFilter: TypeFilter = .all
    @State private var categoryFilter: TransactionCategory?
    @State private var showingAddSheet = false
    @State private var editingTransaction: Transaction?
    @Namespace private var filterNS

    private var filteredTransactions: [Transaction] {
        store.transactions.filter { tx in
            let matchesType: Bool = switch typeFilter {
            case .all: true
            case .expense: tx.kind == .expense
            case .income: tx.kind == .income
            }
            let matchesCat = categoryFilter == nil || tx.category == categoryFilter
            let matchesQuery = searchText.isEmpty ||
                tx.merchant.localizedCaseInsensitiveContains(searchText) ||
                tx.category.rawValue.localizedCaseInsensitiveContains(searchText) ||
                tx.note.localizedCaseInsensitiveContains(searchText)
            return matchesType && matchesCat && matchesQuery
        }
    }

    private var groupedByDay: [(day: Date, items: [Transaction])] {
        let cal = Calendar.current
        let dict = Dictionary(grouping: filteredTransactions) { cal.startOfDay(for: $0.date) }
        return dict.keys.sorted(by: >).map { ($0, dict[$0] ?? []) }
    }

    private var netFiltered: Double {
        filteredTransactions.reduce(0) { $0 + ($1.kind == .income ? $1.amount : -$1.amount) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filterHeader

                if filteredTransactions.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                        .frame(maxHeight: .infinity)
                } else {
                    List {
                        Section {
                            HStack {
                                Text("\(filteredTransactions.count) transactions")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("Net: \(formattedMoney(netFiltered, currencyCode: theme.currencyCode, hidden: theme.hideBalances))")
                                    .font(.caption.bold())
                                    .foregroundStyle(netFiltered >= 0 ? .green : .red)
                                    .contentTransition(.numericText())
                            }
                        }

                        ForEach(groupedByDay, id: \.day) { group in
                            Section(dayHeaderTitle(group.day)) {
                                ForEach(group.items) { tx in
                                    Button {
                                        editingTransaction = tx
                                    } label: {
                                        TransactionRowView(
                                            tx: tx,
                                            currencyCode: theme.currencyCode,
                                            hideBalances: theme.hideBalances
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                        Button(role: .destructive) {
                                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                                store.deleteTransaction(id: tx.id)
                                            }
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Activity")
            .searchable(text: $searchText, prompt: "Search merchant, category, note")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ShareLink(item: store.exportCSV()) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) {
                TransactionEditorSheet()
            }
            .sheet(item: $editingTransaction) { tx in
                TransactionEditorSheet(editing: tx)
            }
        }
    }

    private var filterHeader: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(TypeFilter.allCases) { filter in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            typeFilter = filter
                        }
                    } label: {
                        Text(filter.rawValue)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(typeFilter == filter ? .white : .primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background {
                                if typeFilter == filter {
                                    Capsule()
                                        .fill(theme.accentColor)
                                        .matchedGeometryEffect(id: "typePill", in: filterNS)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Color(.secondarySystemGroupedBackground), in: Capsule())
            .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    CategoryChip(
                        title: "All Categories",
                        icon: "line.3.horizontal.decrease.circle",
                        tint: theme.accentColor,
                        isSelected: categoryFilter == nil
                    ) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            categoryFilter = nil
                        }
                    }

                    ForEach(TransactionCategory.allCases) { cat in
                        CategoryChip(
                            title: cat.rawValue,
                            icon: cat.icon,
                            tint: cat.color,
                            isSelected: categoryFilter == cat
                        ) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                categoryFilter = (categoryFilter == cat) ? nil : cat
                            }
                        }
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 8)
        .background(Color(.systemGroupedBackground))
    }

    private func dayHeaderTitle(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
    }
}

private struct CategoryChip: View {
    let title: String
    let icon: String
    let tint: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption2)
                Text(title)
                    .font(.caption.weight(.medium))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .foregroundStyle(isSelected ? .white : .primary)
            .background(isSelected ? tint : Color(.secondarySystemGroupedBackground), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Add / Edit Transaction Sheet
struct TransactionEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.transactionsPipeline) private var pipeline
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var theme: ThemeViewModel

    let editing: Transaction?

    @State private var kind: Transaction.Kind
    @State private var category: TransactionCategory
    @State private var amountText: String
    @State private var merchant: String
    @State private var note: String
    @State private var date: Date
    @State private var isRecurring: Bool
    @State private var receiptPickerItem: PhotosPickerItem?
    @State private var ocrBanner: String?
    @State private var saveTrigger = false
    @Namespace private var kindNS

    init(editing: Transaction? = nil, initialKind: Transaction.Kind = .expense) {
        self.editing = editing
        let k = editing?.kind ?? initialKind
        _kind = State(initialValue: k)
        _category = State(initialValue: editing?.category ?? (k == .income ? .salary : .food))
        _amountText = State(initialValue: editing.map { String(format: "%.2f", $0.amount) } ?? "")
        _merchant = State(initialValue: editing?.merchant ?? "")
        _note = State(initialValue: editing?.note ?? "")
        _date = State(initialValue: editing?.date ?? Date())
        _isRecurring = State(initialValue: editing?.isRecurring ?? false)
    }

    private var availableCategories: [TransactionCategory] {
        kind == .expense ? TransactionCategory.expenseCategories : TransactionCategory.incomeCategories
    }

    private var parsedAmount: Double? {
        Double(amountText.replacingOccurrences(of: ",", with: "."))
    }

    private var canSave: Bool {
        guard let amt = parsedAmount, amt > 0 else { return false }
        return !merchant.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Expense / Income Switcher
                    HStack(spacing: 6) {
                        ForEach(Transaction.Kind.allCases) { k in
                            Button {
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                                    kind = k
                                    if !availableCategories.contains(category) {
                                        category = availableCategories.first ?? .other
                                    }
                                }
                            } label: {
                                Text(k.title)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(kind == k ? .white : .primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background {
                                        if kind == k {
                                            Capsule()
                                                .fill(k == .expense ? Color.red : Color.green)
                                                .matchedGeometryEffect(id: "kindPill", in: kindNS)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(Color(.secondarySystemGroupedBackground), in: Capsule())

                    // Amount Card
                    VStack(spacing: 12) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(theme.currency.symbol)
                                .font(.title.bold())
                                .foregroundStyle(.secondary)
                            TextField("0.00", text: $amountText)
                                .font(.system(size: 44, weight: .bold, design: .rounded))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: true, vertical: false)
                        }

                        HStack(spacing: 8) {
                            ForEach([10, 50, 100, 500], id: \.self) { delta in
                                Button("+\(delta)") {
                                    let current = parsedAmount ?? 0
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                                        amountText = String(format: "%.2f", current + Double(delta))
                                    }
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(theme.accentColor.opacity(0.14), in: Capsule())
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                    // Receipt OCR button
                    let accent = theme.accentColor
                    PhotosPicker(selection: $receiptPickerItem, matching: .images) {
                        Label("Auto-Fill from Receipt Photo", systemImage: "doc.viewfinder.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                    }

                    if let ocrBanner {
                        Text(ocrBanner)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    // Category Grid
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Category")
                            .font(.subheadline.bold())
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                            ForEach(availableCategories) { cat in
                                let selected = category == cat
                                Button {
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) {
                                        category = cat
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        Image(systemName: cat.icon)
                                            .font(.headline)
                                            .foregroundStyle(selected ? .white : cat.color)
                                        Text(cat.rawValue)
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(selected ? .white : .primary)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(
                                        selected ? cat.color : Color(.secondarySystemGroupedBackground),
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    )
                                    .scaleEffect(selected ? 1.03 : 1.0)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Details
                    VStack(spacing: 12) {
                        TextField("Merchant or Title (e.g. Starbucks)", text: $merchant)
                            .padding(14)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

                        TextField("Note (optional)", text: $note)
                            .padding(14)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

                        DatePicker("Date", selection: $date, displayedComponents: [.date, .hourAndMinute])
                            .padding(14)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

                        Toggle("Recurring Monthly", isOn: $isRecurring)
                            .padding(14)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                    }

                    if let editing {
                        Button(role: .destructive) {
                            store.deleteTransaction(id: editing.id)
                            dismiss()
                        } label: {
                            Label("Delete Transaction", systemImage: "trash")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                        }
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(editing == nil ? "New Transaction" : "Edit Transaction")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                    .bold()
                    .disabled(!canSave)
                }
            }
            .onChange(of: receiptPickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let extracted = await pipeline.extractReceipt(from: data) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            amountText = String(format: "%.2f", extracted.amount)
                            merchant = extracted.merchant
                            date = extracted.date
                            kind = .expense
                            ocrBanner = "Extracted from receipt: \(extracted.merchant)"
                        }
                    } else {
                        ocrBanner = "Could not detect receipt text clearly."
                    }
                }
            }
            .sensoryFeedback(.success, trigger: saveTrigger)
        }
    }

    private func save() {
        guard let amount = parsedAmount, amount > 0 else { return }
        let trimmedMerchant = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let editing {
            let updated = Transaction(
                id: editing.id,
                kind: kind,
                category: category,
                merchant: trimmedMerchant,
                note: trimmedNote,
                date: date,
                amount: amount,
                isRecurring: isRecurring
            )
            store.updateTransaction(updated)
        } else {
            let created = Transaction(
                kind: kind,
                category: category,
                merchant: trimmedMerchant,
                note: trimmedNote,
                date: date,
                amount: amount,
                isRecurring: isRecurring
            )
            store.addTransaction(created)
        }
        saveTrigger.toggle()
        dismiss()
    }
}

// MARK: - Budget & Goals
struct BudgetGoalsView: View {
    enum PlanTab: String, CaseIterable, Identifiable {
        case budgets = "Budgets"
        case goals = "Goals"
        var id: String { rawValue }
    }

    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var theme: ThemeViewModel

    @State private var activeTab: PlanTab = .budgets
    @State private var showingAddBudget = false
    @State private var showingAddGoal = false
    @State private var contributingGoal: SavingsGoal?
    @Namespace private var planNS

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack(spacing: 6) {
                    ForEach(PlanTab.allCases) { tab in
                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                                activeTab = tab
                            }
                        } label: {
                            Text(tab.rawValue)
                                .font(.subheadline.bold())
                                .foregroundStyle(activeTab == tab ? .white : .primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background {
                                    if activeTab == tab {
                                        Capsule()
                                            .fill(theme.accentColor)
                                            .matchedGeometryEffect(id: "planPill", in: planNS)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(Color(.secondarySystemGroupedBackground), in: Capsule())
                .padding(.horizontal)

                ScrollView {
                    if activeTab == .budgets {
                        budgetsContent
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    } else {
                        goalsContent
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Plan")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if activeTab == .budgets {
                            showingAddBudget = true
                        } else {
                            showingAddGoal = true
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showingAddBudget) {
                AddBudgetSheet()
            }
            .sheet(isPresented: $showingAddGoal) {
                AddGoalSheet()
            }
            .sheet(item: $contributingGoal) { goal in
                ContributeGoalSheet(goal: goal)
            }
        }
    }

    private var budgetsContent: some View {
        VStack(spacing: 14) {
            let totalLimit = store.totalBudgetLimit
            let totalSpent = store.totalBudgetSpent
            let ratio = totalLimit > 0 ? min(totalSpent / totalLimit, 1) : 0

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Monthly Budget Overview")
                        .font(.headline)
                    Spacer()
                    Text("\(Int(ratio * 100))% used")
                        .font(.caption.bold())
                        .foregroundStyle(totalSpent > totalLimit ? .red : theme.accentColor)
                }

                ProgressView(value: ratio)
                    .tint(totalSpent > totalLimit ? .red : theme.accentColor)
                    .scaleEffect(y: 1.6)
                    .padding(.vertical, 4)

                HStack {
                    Text("Spent: \(formattedMoney(totalSpent, currencyCode: theme.currencyCode, hidden: theme.hideBalances))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Limit: \(formattedMoney(totalLimit, currencyCode: theme.currencyCode, hidden: theme.hideBalances))")
                        .font(.caption.bold())
                }
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            if store.budgets.isEmpty {
                ContentUnavailableView(
                    "No Category Budgets",
                    systemImage: "chart.bar.doc.horizontal",
                    description: Text("Tap + to set a monthly spending cap per category.")
                )
                .padding(.top, 30)
            } else {
                ForEach(store.budgets) { budget in
                    let spent = store.spent(for: budget.category)
                    let progress = budget.monthlyLimit > 0 ? min(spent / budget.monthlyLimit, 1) : 0
                    let barColor: Color = spent > budget.monthlyLimit ? .red : (progress >= 0.8 ? .orange : budget.category.color)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: budget.category.icon)
                                .foregroundStyle(budget.category.color)
                                .frame(width: 34, height: 34)
                                .background(budget.category.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(budget.category.rawValue)
                                    .font(.subheadline.bold())
                                Text("\(formattedMoney(max(0, budget.monthlyLimit - spent), currencyCode: theme.currencyCode, hidden: theme.hideBalances)) remaining")
                                    .font(.caption)
                                    .foregroundStyle(spent > budget.monthlyLimit ? .red : .secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    store.deleteBudget(id: budget.id)
                                }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        ProgressView(value: progress)
                            .tint(barColor)
                            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: progress)

                        HStack {
                            Text(formattedMoney(spent, currencyCode: theme.currencyCode, hidden: theme.hideBalances))
                                .font(.caption.bold())
                            Spacer()
                            Text("of \(formattedMoney(budget.monthlyLimit, currencyCode: theme.currencyCode, hidden: theme.hideBalances))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(16)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
        }
        .padding()
    }

    private var goalsContent: some View {
        VStack(spacing: 14) {
            if store.goals.isEmpty {
                ContentUnavailableView(
                    "No Savings Goals",
                    systemImage: "target",
                    description: Text("Tap + to create a savings goal and track progress.")
                )
                .padding(.top, 40)
            } else {
                ForEach(store.goals) { goal in
                    GoalDetailCard(
                        goal: goal,
                        currencyCode: theme.currencyCode,
                        hideBalances: theme.hideBalances,
                        onContribute: { contributingGoal = goal },
                        onDelete: {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                store.deleteGoal(id: goal.id)
                            }
                        }
                    )
                }
            }
        }
        .padding()
    }
}

private struct GoalDetailCard: View {
    let goal: SavingsGoal
    let currencyCode: String
    let hideBalances: Bool
    let onContribute: () -> Void
    let onDelete: () -> Void

    @State private var animatedProgress: Double = 0

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(goal.tint.color.opacity(0.18), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: animatedProgress)
                    .stroke(goal.tint.color.gradient, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int(goal.progress * 100))%")
                    .font(.caption.bold())
            }
            .frame(width: 68, height: 68)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: goal.icon)
                        .foregroundStyle(goal.tint.color)
                    Text(goal.title)
                        .font(.headline)
                    if goal.isCompleted {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                    }
                }
                Text("\(formattedMoney(goal.currentAmount, currencyCode: currencyCode, hidden: hideBalances)) of \(formattedMoney(goal.targetAmount, currencyCode: currencyCode, hidden: hideBalances))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Target: \(goal.deadline.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    Button("+ Add Funds", action: onContribute)
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(goal.tint.color.opacity(0.16), in: Capsule())
                        .foregroundStyle(goal.tint.color)

                    Button(role: .destructive, action: onDelete) {
                        Image(systemName: "trash")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 4)
            }
            Spacer()
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.8)) {
                animatedProgress = goal.progress
            }
        }
        .onChange(of: goal.progress) { _, newValue in
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                animatedProgress = newValue
            }
        }
    }
}

private struct AddBudgetSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var theme: ThemeViewModel

    @State private var category: TransactionCategory = .food
    @State private var limitText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Category") {
                    Picker("Category", selection: $category) {
                        ForEach(TransactionCategory.expenseCategories) { cat in
                            Label(cat.rawValue, systemImage: cat.icon).tag(cat)
                        }
                    }
                }
                Section("Monthly Limit (\(theme.currency.symbol))") {
                    TextField("e.g. 400", text: $limitText)
                        .keyboardType(.decimalPad)
                }
            }
            .navigationTitle("Set Budget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let val = Double(limitText), val > 0 {
                            store.upsertBudget(category: category, limit: val)
                            dismiss()
                        }
                    }
                    .bold()
                    .disabled((Double(limitText) ?? 0) <= 0)
                }
            }
        }
    }
}

private struct AddGoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var theme: ThemeViewModel

    @State private var title = ""
    @State private var targetText = ""
    @State private var initialText = ""
    @State private var icon = "star.fill"
    @State private var tint: SavingsGoal.GoalTint = .indigo
    @State private var deadline = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()

    private let icons = ["star.fill", "airplane", "car.fill", "house.fill", "laptopcomputer", "shield.checkered", "gift.fill", "graduationcap.fill"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Goal Info") {
                    TextField("Goal title (e.g. New Car)", text: $title)
                    TextField("Target amount (\(theme.currency.symbol))", text: $targetText)
                        .keyboardType(.decimalPad)
                    TextField("Starting saved amount (optional)", text: $initialText)
                        .keyboardType(.decimalPad)
                    DatePicker("Target Date", selection: $deadline, displayedComponents: .date)
                }

                Section("Icon") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(icons, id: \.self) { ic in
                                Button {
                                    icon = ic
                                } label: {
                                    Image(systemName: ic)
                                        .font(.title3)
                                        .foregroundStyle(icon == ic ? .white : tint.color)
                                        .frame(width: 42, height: 42)
                                        .background(icon == ic ? tint.color : tint.color.opacity(0.14), in: Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Color") {
                    Picker("Accent", selection: $tint) {
                        ForEach(SavingsGoal.GoalTint.allCases) { t in
                            Text(t.rawValue.capitalized).tag(t)
                        }
                    }
                }
            }
            .navigationTitle("New Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        if let target = Double(targetText), target > 0 {
                            let initial = Double(initialText) ?? 0
                            store.addGoal(SavingsGoal(
                                title: title.trimmingCharacters(in: .whitespaces),
                                icon: icon,
                                tint: tint,
                                targetAmount: target,
                                currentAmount: initial,
                                deadline: deadline
                            ))
                            dismiss()
                        }
                    }
                    .bold()
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || (Double(targetText) ?? 0) <= 0)
                }
            }
        }
    }
}

private struct ContributeGoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var theme: ThemeViewModel

    let goal: SavingsGoal
    @State private var amountText = "100"
    @State private var logTransaction = true
    @State private var hapticTrigger = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: goal.icon)
                    .font(.system(size: 40))
                    .foregroundStyle(goal.tint.color)
                    .padding(20)
                    .background(goal.tint.color.opacity(0.14), in: Circle())

                Text(goal.title)
                    .font(.title3.bold())

                TextField("Amount", text: $amountText)
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

                HStack(spacing: 10) {
                    ForEach([50, 100, 250, 500], id: \.self) { preset in
                        Button("+\(theme.currency.symbol)\(preset)") {
                            amountText = "\(preset)"
                        }
                        .font(.subheadline.bold())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(goal.tint.color.opacity(0.15), in: Capsule())
                        .foregroundStyle(goal.tint.color)
                    }
                }

                Toggle("Also record as Activity transaction", isOn: $logTransaction)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))

                Spacer()

                Button {
                    if let amount = Double(amountText), amount > 0 {
                        store.contribute(to: goal.id, amount: amount, logAsTransaction: logTransaction)
                        hapticTrigger.toggle()
                        dismiss()
                    }
                } label: {
                    Text("Add Contribution")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(goal.tint.color, in: RoundedRectangle(cornerRadius: 16))
                }
                .disabled((Double(amountText) ?? 0) <= 0)
            }
            .padding()
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Add Funds")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .sensoryFeedback(.success, trigger: hapticTrigger)
        }
    }
}

// MARK: - Profile
struct ProfileView: View {
    @EnvironmentObject private var auth: AuthViewModel
    @EnvironmentObject private var store: DataStore
    @EnvironmentObject private var theme: ThemeViewModel

    @State private var confirmReset = false
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Text(String(auth.userName.prefix(1)).uppercased())
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                            .frame(width: 56, height: 56)
                            .background(theme.accentColor.gradient, in: Circle())

                        VStack(alignment: .leading, spacing: 3) {
                            Text(auth.userName)
                                .font(.headline)
                            Text(auth.userEmail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("Health Score: \(store.financialHealthScore)/100")
                                .font(.caption2.bold())
                                .foregroundStyle(theme.accentColor)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Summary") {
                    LabeledContent("Total Transactions", value: "\(store.transactions.count)")
                    LabeledContent("Active Budgets", value: "\(store.budgets.count)")
                    LabeledContent("Savings Goals", value: "\(store.goals.count)")
                }

                Section("Preferences & Data") {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Label("Appearance & Settings", systemImage: "paintbrush.fill")
                    }

                    ShareLink(item: store.exportCSV()) {
                        Label("Export Transactions CSV", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        confirmReset = true
                    } label: {
                        Label("Restore Demo Data", systemImage: "arrow.counterclockwise")
                    }

                    Button(role: .destructive) {
                        confirmClear = true
                    } label: {
                        Label("Clear All Ledger Data", systemImage: "trash")
                    }
                }

                Section {
                    Button("Lock / Log Out", role: .destructive) {
                        auth.logout()
                    }
                } header: {
                    Text("Account")
                } footer: {
                    Text("Ledger • Developed by rushil_prj")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 12)
                }
            }
            .navigationTitle("Profile")
            .confirmationDialog("Restore sample transactions, budgets, and goals?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Restore Demo Data") { store.resetToSampleData() }
                Button("Cancel", role: .cancel) {}
            }
            .confirmationDialog("Delete all transactions, budgets, and goals?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear Everything", role: .destructive) { store.clearAllData() }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}

// MARK: - Settings
struct SettingsView: View {
    @EnvironmentObject private var theme: ThemeViewModel
    @EnvironmentObject private var auth: AuthViewModel
    @State private var notificationsEnabled: Bool = true

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Theme", selection: $theme.theme) {
                    ForEach(ThemeViewModel.Theme.allCases) { t in
                        Text(t.rawValue.capitalized).tag(t)
                    }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Accent Color")
                        .font(.subheadline)
                    HStack(spacing: 14) {
                        ForEach(ThemeViewModel.AccentPreset.allCases) { preset in
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                    theme.accentPreset = preset
                                }
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(preset.color)
                                        .frame(width: 32, height: 32)
                                    if theme.accentPreset == preset {
                                        Image(systemName: "checkmark")
                                            .font(.caption.bold())
                                            .foregroundStyle(.white)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Picker("Currency", selection: $theme.currency) {
                    ForEach(ThemeViewModel.CurrencyOption.allCases) { option in
                        Text("\(option.symbol) \(option.rawValue)").tag(option)
                    }
                }

                Toggle("Hide Balances on Dashboard", isOn: $theme.hideBalances)
            }

            Section("Notifications") {
                Toggle("Budget Alerts", isOn: $notificationsEnabled)
            }

            Section("Security") {
                NavigationLink(auth.hasPIN ? "Change 4-Digit PIN" : "Set 4-Digit PIN") {
                    PinSetupView()
                }
                if auth.hasPIN {
                    Button("Disable PIN Lock", role: .destructive) {
                        auth.clearPIN()
                    }
                }
            }

            Section {
                HStack {
                    Label("Developer", systemImage: "hammer.fill")
                    Spacer()
                    Text("rushil_prj")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.accentColor)
                }
                HStack {
                    Label("Version", systemImage: "sparkles")
                    Spacer()
                    Text("1.0.0")
                        .foregroundStyle(.secondary)
                }
                if let repoURL = URL(string: "https://github.com/rushilprj/ledger") {
                    Link(destination: repoURL) {
                        HStack {
                            Label("GitHub Source", systemImage: "chevron.left.forwardslash.chevron.right")
                            Spacer()
                            Text("rushilprj/ledger")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("About")
            } footer: {
                Text("Developed by rushil_prj • rushilprj.vercel.app")
                    .font(.caption)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 8)
            }
        }
        .navigationTitle("Settings")
    }
}

// MARK: - Auth Views
struct LoginView: View {
    @EnvironmentObject private var auth: AuthViewModel
    @EnvironmentObject private var theme: ThemeViewModel
    @State private var username = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var appear = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 12) {
                Image(systemName: "wallet.bifold.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(.white)
                    .padding(24)
                    .background(theme.accentColor.gradient, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .shadow(color: theme.accentColor.opacity(0.35), radius: 16, y: 8)
                    .scaleEffect(appear ? 1 : 0.85)

                Text("Ledger")
                    .font(.largeTitle.bold())
                Text("Smart personal finance, budgets & goals.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 12) {
                TextField("Email", text: $username)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding()
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))

                SecureField("Password", text: $password)
                    .textContentType(.password)
                    .padding()
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
            }

            VStack(spacing: 12) {
                Button {
                    Task {
                        isLoading = true
                        await auth.login(username: username, password: password)
                        isLoading = false
                    }
                } label: {
                    HStack {
                        if isLoading { ProgressView().tint(.white) } else { Text("Sign In").bold() }
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(theme.accentColor, in: RoundedRectangle(cornerRadius: 14))
                    .foregroundStyle(.white)
                }
                .disabled(isLoading || username.isEmpty || password.isEmpty)

                Button {
                    auth.continueAsDemo()
                } label: {
                    Text("Continue Instantly (Demo)")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(theme.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
                        .foregroundStyle(theme.accentColor)
                }

                Button {
                    Task { _ = await auth.authenticateWithBiometrics() }
                } label: {
                    Label("Use Face ID / Touch ID", systemImage: "faceid")
                        .font(.subheadline.weight(.medium))
                }
                .padding(.top, 4)
            }

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "chevron.left.forwardslash.chevron.right")
                    .font(.caption2.bold())
                    .foregroundStyle(theme.accentColor)
                Text("Developed by ")
                    .foregroundStyle(.secondary)
                + Text("rushil_prj")
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.accentColor)
            }
            .font(.caption)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(theme.accentColor.opacity(0.10), in: Capsule())
        }
        .padding(24)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
                appear = true
            }
        }
    }
}

struct PinSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var auth: AuthViewModel
    @EnvironmentObject private var theme: ThemeViewModel
    @State private var pin: String = ""

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 46))
                .foregroundStyle(theme.accentColor)

            Text("Set a 4-digit PIN")
                .font(.title3.bold())

            HStack(spacing: 14) {
                ForEach(0..<4, id: \.self) { index in
                    Circle()
                        .fill(index < pin.count ? theme.accentColor : Color.secondary.opacity(0.25))
                        .frame(width: 16, height: 16)
                        .scaleEffect(index < pin.count ? 1.15 : 1.0)
                        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: pin.count)
                }
            }

            SecureField("4-digit PIN", text: $pin)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .onChange(of: pin) { _, newValue in
                    let digits = newValue.filter(\.isNumber)
                    pin = String(digits.prefix(4))
                }
                .padding()
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))

            Button("Save PIN") {
                guard pin.count == 4 else { return }
                auth.setPIN(pin)
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .disabled(pin.count != 4)

            Spacer()
        }
        .padding(24)
        .navigationTitle("PIN Code")
    }
}

struct PinVerifyView: View {
    @EnvironmentObject private var auth: AuthViewModel
    @EnvironmentObject private var theme: ThemeViewModel
    @State private var pin: String = ""
    @State private var error: String?
    @State private var shakeOffset: CGFloat = 0
    @State private var errorTrigger = false

    var body: some View {
        VStack(spacing: 22) {
            Spacer()

            Image(systemName: "lock.fill")
                .font(.system(size: 42))
                .foregroundStyle(theme.accentColor)

            Text("Unlock Ledger")
                .font(.title2.bold())

            HStack(spacing: 14) {
                ForEach(0..<4, id: \.self) { index in
                    Circle()
                        .fill(index < pin.count ? theme.accentColor : Color.secondary.opacity(0.25))
                        .frame(width: 16, height: 16)
                        .scaleEffect(index < pin.count ? 1.15 : 1.0)
                        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: pin.count)
                }
            }
            .offset(x: shakeOffset)

            SecureField("Enter 4-digit PIN", text: $pin)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .onChange(of: pin) { _, newValue in
                    let digits = newValue.filter(\.isNumber)
                    pin = String(digits.prefix(4))
                    if pin.count == 4 {
                        verify()
                    }
                }
                .padding()
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))

            if let error {
                Text(error)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.red)
            }

            Button("Unlock") {
                verify()
            }
            .buttonStyle(.borderedProminent)
            .disabled(pin.count != 4)

            Button {
                Task { _ = await auth.authenticateWithBiometrics() }
            } label: {
                Label("Use Face ID / Touch ID", systemImage: "faceid")
                    .font(.subheadline)
            }

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "chevron.left.forwardslash.chevron.right")
                    .font(.caption2.bold())
                    .foregroundStyle(theme.accentColor)
                Text("Developed by ")
                    .foregroundStyle(.secondary)
                + Text("rushil_prj")
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.accentColor)
            }
            .font(.caption)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(theme.accentColor.opacity(0.10), in: Capsule())
        }
        .padding(24)
        .sensoryFeedback(.error, trigger: errorTrigger)
    }

    private func verify() {
        if auth.verifyPIN(pin) {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                auth.isAuthenticated = true
            }
        } else {
            error = "Incorrect PIN"
            pin = ""
            errorTrigger.toggle()
            withAnimation(.spring(response: 0.15, dampingFraction: 0.3)) {
                shakeOffset = 12
            }
            Task {
                try? await Task.sleep(nanoseconds: 120_000_000)
                withAnimation(.spring(response: 0.2, dampingFraction: 0.5)) {
                    shakeOffset = 0
                }
            }
        }
    }
}
