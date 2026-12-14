import Foundation
import SwiftData

/// Demo data shown on first launch so the app is immediately explorable.
/// Mirrors the classic "one account, two pots (Car & House)" scenario.
enum SeedData {
    /// Wipes every account, pot, transaction and allocation, then inserts
    /// the demo data again.
    ///
    /// Objects are deleted one by one on purpose: the batch
    /// `context.delete(model:)` fails on these relationships ("mandatory OTO
    /// nullify inverse on Allocation/transaction"), which used to be swallowed
    /// and left every reset stacking a second copy of the demo data.
    /// Deleting every type (not just accounts) also cleans up any copies
    /// left behind by that old bug.
    static func reset(_ context: ModelContext) throws {
        try deleteEverything(in: context)
        insert(into: context)
        try context.save()
    }

    /// Marks every account, pot, transaction and allocation for deletion.
    /// The caller saves.
    static func deleteEverything(in context: ModelContext) throws {
        try deleteAll(Allocation.self, in: context)
        try deleteAll(Transaction.self, in: context)
        try deleteAll(Pot.self, in: context)
        try deleteAll(Account.self, in: context)
    }

    private static func deleteAll<T: PersistentModel>(_ type: T.Type, in context: ModelContext) throws {
        for object in try context.fetch(FetchDescriptor<T>()) {
            context.delete(object)
        }
    }

    static func insert(into context: ModelContext) {
        let account = Account(
            name: "Savings Account",
            bankName: "Maybank",
            icon: "building.columns.fill",
            colorHex: "#1A73E8",
            initialBalance: 0
        )
        let car = Pot(name: "Car", targetAmount: d("50000"), icon: "car.fill", colorHex: "#FF9500")
        let house = Pot(name: "House", targetAmount: d("200000"), icon: "house.fill", colorHex: "#00A896")

        account.pots = [car, house]
        context.insert(account)

        add(context, account: account, kind: .addMoney, amount: d("8000"), daysAgo: 60, note: "Salary", pots: [(car, d("2000")), (house, d("2000"))])
        add(context, account: account, kind: .addMoney, amount: d("500"), daysAgo: 50, note: "Grab refund")
        add(context, account: account, kind: .spend, amount: d("120.50"), daysAgo: 45, note: "Groceries")
        add(context, account: account, kind: .addMoney, amount: d("800"), daysAgo: 31, note: "Freelance project", pots: [(car, d("400")), (house, d("400"))])
        add(context, account: account, kind: .takeFromPot, amount: d("300"), daysAgo: 20, note: "Car service", sourcePot: car)
        add(context, account: account, kind: .addMoney, amount: d("1200"), daysAgo: 10, note: "Year-end bonus", pots: [(house, d("1200"))])
        add(context, account: account, kind: .spend, amount: d("45.90"), daysAgo: 2, note: "Lunch with client")
    }

    private static func add(
        _ context: ModelContext,
        account: Account,
        kind: TransactionKind,
        amount: Decimal,
        daysAgo: Int,
        note: String,
        pots: [(Pot, Decimal)] = [],
        sourcePot: Pot? = nil
    ) {
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now
        let transaction = Transaction(kind: kind, amount: amount, note: note, date: date)
        transaction.account = account
        transaction.relatedPot = sourcePot

        for (pot, amount) in pots {
            let allocation = Allocation(amount: amount, pot: pot)
            allocation.transaction = transaction
            transaction.allocations.append(allocation)
            context.insert(allocation)
        }

        context.insert(transaction)
    }

    private static func d(_ string: String) -> Decimal {
        Decimal(string: string) ?? 0
    }
}
