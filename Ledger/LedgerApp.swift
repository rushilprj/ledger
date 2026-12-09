//
//  LedgerApp.swift
//  Ledger
//
//  Created by rushil prajapati on 08/08/26.
//  Developed by rushil_prj
//  Source: https://github.com/rushilprj/ledger
//

import SwiftUI
import CoreData

@main
struct LedgerApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
