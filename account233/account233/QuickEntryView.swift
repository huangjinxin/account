import SwiftUI
import SwiftData

struct QuickEntryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.name) private var expenseAccounts: [Account]
    @Query(sort: \Tag.name) private var tags: [Tag]

    @State private var inputText = ""
    @State private var amount: Decimal = 0
    @State private var note = ""
    @State private var selectedCategory: Account?
    @State private var transactionType: TransactionDisplay.TransactionType = .expense
    @State private var showSuccess = false
    @State private var errorMessage: String?
    @State private var isProcessing = false

    private var assetAccount: Account? {
        let fd = FetchDescriptor<Account>(predicate: #Predicate { $0.isDefault == true && $0.parent != nil })
        return try? modelContext.fetch(fd).first
    }

    private var categories: [Account] {
        expenseAccounts.filter { $0.type == .expense && $0.parent != nil }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Type toggle
                    Picker("类型", selection: $transactionType) {
                        Text("支出").tag(TransactionDisplay.TransactionType.expense)
                        Text("收入").tag(TransactionDisplay.TransactionType.income)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    // Amount + Note input
                    VStack(spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("¥")
                                .font(.system(size: 40, weight: .light))
                                .foregroundColor(transactionType == .expense ? .red : .green)
                            TextField("0", text: $inputText)
                                .font(.system(size: 40, weight: .light))
                                .keyboardType(.decimalPad)
                                .onChange(of: inputText) { _, newValue in
                                    parseInput(newValue)
                                }
                        }
                        Rectangle()
                            .fill((transactionType == .expense ? Color.red : Color.green).opacity(0.3))
                            .frame(height: 1)
                    }
                    .padding(.horizontal)

                    if let error = errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.red)
                    }

                    // Category grid
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 12) {
                        ForEach(categories) { cat in
                            Button {
                                selectedCategory = cat
                            } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: CategoryDisplay(account: cat).icon)
                                        .font(.title3)
                                    Text(cat.name)
                                        .font(.caption2)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(
                                    selectedCategory?.id == cat.id
                                        ? (transactionType == .expense ? Color.red.opacity(0.15) : Color.green.opacity(0.15))
                                        : Color(.systemGray6)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(selectedCategory?.id == cat.id ? (transactionType == .expense ? Color.red : Color.green) : Color.clear, lineWidth: 2)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)

                    // Note field
                    TextField("添加备注...", text: $note)
                        .textFieldStyle(.roundedBorder)
                        .padding(.horizontal)

                    // Confirm button
                    Button {
                        submit()
                    } label: {
                        HStack {
                            if isProcessing {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "checkmark.circle.fill")
                                Text("确认记账")
                            }
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            (amount > 0 && selectedCategory != nil)
                                ? (transactionType == .expense ? Color.red : Color.green)
                                : Color(.systemGray4)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .disabled(amount <= 0 || selectedCategory == nil || isProcessing)
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .navigationTitle("记账")
            .navigationBarTitleDisplayMode(.large)
            .overlay {
                if showSuccess {
                    successOverlay
                }
            }
        }
    }

    private var successOverlay: some View {
        VStack {
            Spacer()
            VStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 48))
                    .foregroundColor(.green)
                Text("已记录")
                    .font(.title3.weight(.medium))
                Text("\(note.isEmpty ? "记账" : note) ¥\(NSDecimalNumber(decimal: amount).doubleValue, specifier: "%.2f")")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(32)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 24))
            Spacer()
        }
        .background(Color.black.opacity(0.15))
        .transition(.opacity)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation {
                    showSuccess = false
                }
            }
        }
    }

    private func parseInput(_ text: String) {
        // Support "amount note" format (space separated)
        if let spaceIndex = text.firstIndex(of: " ") {
            let amountStr = text[..<spaceIndex]
            let noteStr = text[spaceIndex...].dropFirst()
            amount = Decimal(string: String(amountStr)) ?? 0
            note = String(noteStr)
        } else {
            amount = Decimal(string: text) ?? 0
            note = ""
        }
    }

    private func submit() {
        guard let asset = assetAccount, let category = selectedCategory, amount > 0 else { return }
        isProcessing = true
        errorMessage = nil

        do {
            try LedgerService.quickEntry(
                in: modelContext,
                type: transactionType,
                amount: amount,
                description: note.isEmpty ? "快速记账" : note,
                categoryId: category.id,
                assetAccountId: asset.id
            )
            try modelContext.save()

            withAnimation {
                showSuccess = true
            }
            // Reset
            inputText = ""
            amount = 0
            note = ""
            selectedCategory = nil
            isProcessing = false
        } catch {
            errorMessage = error.localizedDescription
            isProcessing = false
        }
    }
}

#Preview {
    QuickEntryView()
        .modelContainer(for: [Transaction.self, Account.self, Tag.self, Entry.self], inMemory: true)
}
