import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        NavigationStack {
            SettingsListContent()
                .navigationTitle("设置")
                .navigationBarTitleDisplayMode(.large)
        }
    }
}

struct SettingsListContent: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("isDarkMode") private var isDarkMode = false
    @Query(sort: \Tag.name) private var tags: [Tag]
    @State private var newTagName = ""
    @State private var showingAddTag = false
    @State private var showRecoverAlert = false
    @State private var recoverMessage = ""

    private var deletedCount: Int {
        let fd = FetchDescriptor<DeletedTransaction>(predicate: #Predicate { $0.recoveredAt == nil })
        return (try? modelContext.fetchCount(fd)) ?? 0
    }

    var body: some View {
        List {
            // Section: Personal Info
            Section("个人信息") {
                HStack(spacing: 12) {
                    Circle()
                        .fill(.linearGradient(colors: [.green, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 44, height: 44)
                        .overlay {
                            Image(systemName: "person.fill")
                                .font(.title3)
                                .foregroundColor(.white)
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("谷山创客")
                            .font(.subheadline.weight(.semibold))
                        Text("本地数据 · 离线记账")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            // Section: Theme
            Section("主题") {
                HStack {
                    Label("深色模式", systemImage: isDarkMode ? "moon.fill" : "sun.max.fill")
                        .foregroundColor(isDarkMode ? .yellow : .primary)
                    Spacer()
                    Toggle("", isOn: $isDarkMode)
                        .onChange(of: isDarkMode) { _, newValue in
                            updateTheme(newValue)
                        }
                }
            }

            // Section: Recycle Bin
            Section {
                NavigationLink {
                    RecycleBinView()
                } label: {
                    HStack {
                        Label("回收站", systemImage: "trash.fill")
                            .foregroundColor(.red)
                        Spacer()
                        if deletedCount > 0 {
                            Text("\(deletedCount)")
                                .font(.caption)
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.red)
                                .clipShape(Capsule())
                        }
                    }
                }
            }

            // Section: Tags
            Section("标签管理") {
                if tags.isEmpty {
                    Text("暂无标签")
                        .foregroundColor(.secondary)
                }
                ForEach(tags) { tag in
                    HStack {
                        Circle()
                            .fill(Color(hex: tag.color))
                            .frame(width: 10, height: 10)
                        Text(tag.name)
                            .font(.subheadline)
                    }
                }
                .onDelete { indexSet in
                    for index in indexSet {
                        modelContext.delete(tags[index])
                    }
                    try? modelContext.save()
                }

                if showingAddTag {
                    HStack {
                        TextField("标签名称", text: $newTagName)
                            .textFieldStyle(.roundedBorder)
                        Button("添加") {
                            guard !newTagName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                            let colors = ["#6b7280", "#f59e0b", "#ec4899", "#3b82f6", "#8b5cf6", "#14b8a6", "#f97316", "#ef4444"]
                            let tag = Tag(name: newTagName.trimmingCharacters(in: .whitespaces), color: colors.randomElement() ?? "#6b7280")
                            modelContext.insert(tag)
                            try? modelContext.save()
                            newTagName = ""
                            showingAddTag = false
                        }
                        .disabled(newTagName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }

                Button {
                    withAnimation { showingAddTag.toggle() }
                } label: {
                    Label("添加标签", systemImage: "plus")
                        .font(.subheadline)
                }
            }

            // Section: About
            Section("关于") {
                HStack {
                    Text("版本")
                    Spacer()
                    Text("1.0")
                        .foregroundColor(.secondary)
                }
                Text("谷山学校创客空间 · 记账系统")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .onAppear {
            // Sync AppStorage -> window on first appear
            if isDarkMode {
                updateTheme(true)
            }
        }
    }

    private func updateTheme(_ dark: Bool) {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else { return }
        window.overrideUserInterfaceStyle = dark ? .dark : .light
    }
}

// MARK: - Recycle Bin View
struct RecycleBinView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(
        filter: #Predicate<DeletedTransaction> { $0.recoveredAt == nil },
        sort: \DeletedTransaction.deletedAt, order: .reverse
    ) private var deletedItems: [DeletedTransaction]
    @State private var showAlert = false
    @State private var alertMessage = ""

    var body: some View {
        Group {
            if deletedItems.isEmpty {
                ContentUnavailableView(
                    "回收站为空",
                    systemImage: "trash.slash",
                    description: Text("删除的交易会出现在这里")
                )
            } else {
                List {
                    ForEach(deletedItems) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.desc)
                                .font(.subheadline.weight(.medium))
                            HStack(spacing: 6) {
                                Text(item.deletedAt.formatted(.dateTime.month().day().hour().minute()))
                                    .font(.caption2)
                                Text("·")
                                    .font(.caption2)
                                Text("¥\(formattedAmount(item: item))")
                                    .font(.caption2)
                            }
                            .foregroundColor(.secondary)

                            // Entry previews
                            if let entries = parseEntries(item.entriesJson) {
                                HStack(spacing: 6) {
                                    ForEach(entries.prefix(2), id: \.accountName) { entry in
                                        Text("\(entry.accountName) \(entry.amount < 0 ? "-" : "+")¥\(abs(entry.amount), specifier: "%.0f")")
                                            .font(.caption2)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(entry.amount < 0 ? Color.red.opacity(0.1) : Color.green.opacity(0.1))
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                        }
                    }
                    .onDelete { indexSet in
                        for index in indexSet {
                            modelContext.delete(deletedItems[index])
                        }
                        try? modelContext.save()
                    }
                }
                .toolbar {
                    EditButton()
                }
            }
        }
        .navigationTitle("回收站")
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .bottom) {
            if !deletedItems.isEmpty {
                Button {
                    recoverAll()
                } label: {
                    Label("恢复全部", systemImage: "arrow.uturn.backward")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(.green)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                }
            }
        }
        .alert(alertMessage, isPresented: $showAlert) {
            Button("确定", role: .cancel) {}
        }
    }

    private func recoverAll() {
        let items = deletedItems
        for item in items {
            try? LedgerService.recoverTransaction(deletedId: item.id, in: modelContext)
        }
        try? modelContext.save()
        alertMessage = "已恢复 \(items.count) 条记录"
        showAlert = true
    }

    private func formattedAmount(item: DeletedTransaction) -> String {
        guard let entries = parseEntries(item.entriesJson) else { return "0.00" }
        let total = entries.reduce(Decimal(0)) { $0 + Decimal(abs($1.amount)) }
        return String(format: "%.2f", NSDecimalNumber(decimal: total).doubleValue)
    }

    private func parseEntries(_ json: String) -> [(accountName: String, amount: Double)]? {
        struct Snap: Decodable { let accountName: String; let amount: Double }
        guard let data = json.data(using: .utf8),
              let snaps = try? JSONDecoder().decode([Snap].self, from: data) else { return nil }
        return snaps.map { ($0.accountName, $0.amount) }
    }
}

