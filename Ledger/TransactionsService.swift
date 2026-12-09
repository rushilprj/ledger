//
//  TransactionsService.swift
//  Ledger
//
//  Developed by rushil_prj
//  Source: https://github.com/rushilprj/ledger
//

import Foundation
import Combine
import CoreData
import SwiftUI
import Vision

// MARK: - DTOs
struct PlaidTransactionDTO: Decodable {
    let amount: Double
    let merchant_name: String?
    let name: String?
    let category: [String]?
    let date: String
}

struct PlaidWebhookEnvelope: Decodable {
    let webhook_type: String
    let webhook_code: String
    let item_id: String?
    let environment: String?
    let new_transactions: Int?
    let removed_transactions: [String]?
}

// MARK: - Domain Model
struct ImportedTransaction: Identifiable {
    enum Kind { case income, expense }
    let id = UUID()
    let kind: Kind
    let amount: Double
    let merchant: String
    let category: String
    let date: Date
}

// MARK: - Plaid Parser
enum PlaidParser {
    static func parseTransactions(from data: Data) throws -> [ImportedTransaction] {
        struct Envelope: Decodable { let transactions: [PlaidTransactionDTO] }
        let decoded = try JSONDecoder().decode(Envelope.self, from: data)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return decoded.transactions.map { dto in
            let date = formatter.date(from: dto.date) ?? Date()
            let merchant = dto.merchant_name ?? dto.name ?? "Unknown"
            let cat = dto.category?.first ?? "General"
            let kind: ImportedTransaction.Kind = dto.amount >= 0 ? .expense : .income
            let amount = abs(dto.amount)
            return ImportedTransaction(kind: kind, amount: amount, merchant: merchant, category: cat, date: date)
        }
    }

    static func parseWebhook(_ data: Data) throws -> PlaidWebhookEnvelope {
        try JSONDecoder().decode(PlaidWebhookEnvelope.self, from: data)
    }
}

// MARK: - Vision OCR Fallback
final class ReceiptOCRExtractor {
    func extract(from imageData: Data) async throws -> ImportedTransaction? {
        let handler = VNImageRequestHandler(data: imageData, options: [:])
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        try handler.perform([request])
        guard let observations = request.results else { return nil }
        let lines: [String] = observations.compactMap { $0.topCandidates(1).first?.string }
        return parse(lines: lines)
    }

    private func parse(lines: [String]) -> ImportedTransaction? {
        var amount: Double?
        var merchant: String?
        var date: Date?

        let currencyPattern = /([$€£₹]?\s?)(\d{1,3}(?:[\.,]\d{3})*|\d+)([\.,]\d{2})/
        let dateFormats = ["yyyy-MM-dd", "MM/dd/yyyy", "dd/MM/yyyy"]
        let dateFormatters: [DateFormatter] = dateFormats.map { f in
            let df = DateFormatter()
            df.dateFormat = f
            return df
        }

        for line in lines {
            if let match = try? currencyPattern.firstMatch(in: line) {
                let number = String(match.2).replacingOccurrences(of: ",", with: "") + String(match.3).replacingOccurrences(of: ",", with: ".")
                if let val = Double(number) {
                    amount = max(amount ?? 0, val)
                }
            }
            if date == nil {
                for df in dateFormatters {
                    if let d = df.date(from: line.trimmingCharacters(in: .whitespaces)) {
                        date = d
                        break
                    }
                }
            }
        }

        merchant = lines.first(where: { $0.range(of: "[A-Za-z]", options: .regularExpression) != nil && $0 == $0.uppercased() }) ?? lines.first

        guard let amount, let merchant else { return nil }
        return ImportedTransaction(kind: .expense, amount: amount, merchant: merchant, category: "Food", date: date ?? Date())
    }
}

// MARK: - Persistence Glue
protocol TransactionsPersisting {
    func saveImported(_ items: [ImportedTransaction]) async throws
}

final class CoreDataTransactionsPersister: TransactionsPersisting {
    private let contextProvider: () -> NSManagedObjectContext
    init(contextProvider: @escaping () -> NSManagedObjectContext) { self.contextProvider = contextProvider }

    func saveImported(_ items: [ImportedTransaction]) async throws {
        let context = contextProvider()
        try await context.perform {
            for it in items {
                let item = Item(context: context)
                item.timestamp = it.date
            }
            if context.hasChanges { try context.save() }
        }
    }
}

// MARK: - Pipeline
@MainActor
final class TransactionsPipeline: ObservableObject {
    @Published private(set) var lastImportCount: Int = 0

    private let persister: TransactionsPersisting
    private let ocr = ReceiptOCRExtractor()

    init(persister: TransactionsPersisting) {
        self.persister = persister
    }

    func importFromPlaidJSON(_ data: Data) async -> [ImportedTransaction] {
        do {
            let items = try PlaidParser.parseTransactions(from: data)
            try? await persister.saveImported(items)
            lastImportCount += items.count
            return items
        } catch {
            print("Plaid import error: \(error)")
            return []
        }
    }

    func extractReceipt(from data: Data) async -> ImportedTransaction? {
        do {
            if let item = try await ocr.extract(from: data) {
                try? await persister.saveImported([item])
                lastImportCount += 1
                return item
            }
        } catch {
            print("OCR import error: \(error)")
        }
        return nil
    }
}
