//
//  ContentView.swift
//  Ledger
//
//  Created by rushil prajapati on 08/08/26.
//  Developed by rushil_prj
//  Source: https://github.com/rushilprj/ledger
//

import SwiftUI

struct ContentView: View {
    @StateObject private var theme = ThemeViewModel()
    @StateObject private var auth = AuthViewModel()
    @StateObject private var store = DataStore()

    var body: some View {
        ZStack {
            if auth.isAuthenticated {
                MainTabView()
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .opacity
                    ))
            } else {
                AuthFlowView()
                    .transition(.asymmetric(
                        insertion: .opacity,
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: auth.isAuthenticated)
        .environmentObject(theme)
        .environmentObject(auth)
        .environmentObject(store)
        .preferredColorScheme(theme.selectedScheme)
        .tint(theme.accentColor)
    }
}

// MARK: - Main TabView
struct MainTabView: View {
    enum Tab: Hashable {
        case dashboard, transactions, plan, profile
    }

    @EnvironmentObject private var theme: ThemeViewModel
    @EnvironmentObject private var store: DataStore
    @State private var selectedTab: Tab = .dashboard
    @State private var showingQuickAdd = false
    @State private var quickAddKind: Transaction.Kind = .expense

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $selectedTab) {
                DashboardView(selectedTab: $selectedTab) { kind in
                    quickAddKind = kind
                    showingQuickAdd = true
                }
                .tabItem {
                    Label("Overview", systemImage: "sparkles.rectangle.stack.fill")
                }
                .tag(Tab.dashboard)

                TransactionsView()
                    .tabItem {
                        Label("Activity", systemImage: "list.bullet.rectangle.portrait.fill")
                    }
                    .tag(Tab.transactions)

                BudgetGoalsView()
                    .tabItem {
                        Label("Plan", systemImage: "target")
                    }
                    .tag(Tab.plan)

                ProfileView()
                    .tabItem {
                        Label("Profile", systemImage: "person.crop.circle.fill")
                    }
                    .tag(Tab.profile)
            }

            if selectedTab == .dashboard || selectedTab == .transactions {
                GlassEffectContainer {
                    Button {
                        quickAddKind = .expense
                        showingQuickAdd = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 56, height: 56)
                            .background(theme.accentColor.gradient, in: Circle())
                    }
                    .glassEffect(.regular.interactive(), in: .circle)
                    .shadow(color: theme.accentColor.opacity(0.35), radius: 12, y: 6)
                }
                .padding(.trailing, 20)
                .padding(.bottom, 76)
                .transition(.scale.combined(with: .opacity))
                .sensoryFeedback(.impact(weight: .medium), trigger: showingQuickAdd)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: selectedTab)
        .sheet(isPresented: $showingQuickAdd) {
            TransactionEditorSheet(initialKind: quickAddKind)
        }
    }
}

// MARK: - Auth Flow
struct AuthFlowView: View {
    @EnvironmentObject private var auth: AuthViewModel

    var body: some View {
        NavigationStack {
            Group {
                if auth.hasPIN {
                    PinVerifyView()
                } else {
                    LoginView()
                }
            }
            .navigationDestination(isPresented: $auth.needsPINSetup) {
                PinSetupView()
            }
        }
    }
}

#Preview {
    ContentView()
}
