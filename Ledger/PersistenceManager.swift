//
//  PersistenceManager.swift
//  Ledger
//
//  Developed by rushil_prj
//  Source: https://github.com/rushilprj/ledger
//

import Foundation
import CoreData
import SwiftUI

struct PersistenceManager {
    static var shared = PersistenceManager()

    var viewContext: NSManagedObjectContext {
        PersistenceController.shared.container.viewContext
    }
}

struct TransactionsPipelineKey: EnvironmentKey {
    static var defaultValue: TransactionsPipeline {
        MainActor.assumeIsolated {
            TransactionsPipeline(persister: CoreDataTransactionsPersister { PersistenceManager.shared.viewContext })
        }
    }
}

extension EnvironmentValues {
    var transactionsPipeline: TransactionsPipeline {
        get { self[TransactionsPipelineKey.self] }
        set { self[TransactionsPipelineKey.self] = newValue }
    }
}
