//
//  AuthViewModel.swift
//  Ledger
//
//  Developed by rushil_prj
//  Source: https://github.com/rushilprj/ledger
//

import Foundation
import Combine
import LocalAuthentication

@MainActor
final class AuthViewModel: ObservableObject {
    @Published var isAuthenticated: Bool = false
    @Published var needsPINSetup: Bool = false
    @Published var hasPIN: Bool = false
    @Published var userName: String {
        didSet { UserDefaults.standard.set(userName, forKey: "ledger_user_name") }
    }
    @Published var userEmail: String {
        didSet { UserDefaults.standard.set(userEmail, forKey: "ledger_user_email") }
    }

    private var storedPIN: String? {
        get { UserDefaults.standard.string(forKey: "pin_code") }
        set { UserDefaults.standard.set(newValue, forKey: "pin_code") }
    }

    init() {
        self.hasPIN = UserDefaults.standard.string(forKey: "pin_code") != nil
        self.userName = UserDefaults.standard.string(forKey: "ledger_user_name") ?? "Rushil"
        self.userEmail = UserDefaults.standard.string(forKey: "ledger_user_email") ?? "rushil@ledger.app"
    }

    func login(username: String, password: String) async {
        try? await Task.sleep(nanoseconds: 250_000_000)
        if !username.trimmingCharacters(in: .whitespaces).isEmpty {
            userEmail = username.trimmingCharacters(in: .whitespaces)
            if let namePart = userEmail.split(separator: "@").first, !namePart.isEmpty {
                userName = String(namePart).capitalized
            }
        }
        if storedPIN == nil {
            needsPINSetup = true
            hasPIN = false
        } else {
            isAuthenticated = true
            hasPIN = true
        }
    }

    func continueAsDemo() {
        isAuthenticated = true
    }

    func setPIN(_ pin: String) {
        storedPIN = pin
        hasPIN = true
        needsPINSetup = false
        isAuthenticated = true
    }

    func clearPIN() {
        storedPIN = nil
        hasPIN = false
    }

    func verifyPIN(_ pin: String) -> Bool {
        storedPIN == pin
    }

    func logout() {
        isAuthenticated = false
    }

    func authenticateWithBiometrics() async -> Bool {
        let context = LAContext()
        var error: NSError?
        let reason = "Unlock Ledger with Face ID or Touch ID"
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return false
        }
        do {
            let success = try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)
            if success { isAuthenticated = true }
            return success
        } catch {
            return false
        }
    }
}
