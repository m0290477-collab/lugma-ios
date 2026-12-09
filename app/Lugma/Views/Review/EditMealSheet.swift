import SwiftData
import SwiftUI

/// Edit a logged meal: name, portion, time; or delete it.
struct EditMealSheet: View {
    let meal: Meal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var item: FoodItem
    @State private var name: String
    @State private var date: Date
    @State private var confirmDelete = false

    init(meal: Meal) {
        self.meal = meal
        _item = State(initialValue: meal.item)
        _name = State(initialValue: meal.name)
        _date = State(initialValue: meal.date)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    nameRow
                    KcalBlock(item: item)
                    PortionPicker(item: $item)
                    MacroPills(nutrients: item.total)
                    timeRow
                    deleteButton
                }
                .padding(20)
            }
            .background(Palette.canvas.ignoresSafeArea())
            .navigationTitle(tr("Edit meal"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Cancel")) { dismiss() }
                        .accessibilityIdentifier("edit.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save"), action: save)
                        .fontWeight(.bold)
                        .accessibilityIdentifier("edit.save")
                }
            }
            .confirmationDialog(tr("Delete this meal?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(tr("Delete"), role: .destructive, action: delete)
                    .accessibilityIdentifier("edit.confirmDelete")
                Button(tr("Cancel"), role: .cancel) {}
            }
        }
        .presentationDetents([.large])
    }

    private var nameRow: some View {
        HStack(spacing: 14) {
            FoodThumb(photo: meal.photo, emoji: item.emoji, size: 64)
            VStack(alignment: .leading, spacing: 6) {
                TextField(tr("Meal name"), text: $name)
                    .font(LFont.title(20))
                    .foregroundStyle(Palette.ink)
                    .accessibilityIdentifier("edit.name")
                SourceTag(source: item.source)
            }
        }
        .glassCard(padding: 14)
    }

    private var timeRow: some View {
        HStack {
            Label(tr("Time"), systemImage: "clock").font(LFont.body(16)).foregroundStyle(Palette.ink)
            Spacer()
            DatePicker("", selection: $date, displayedComponents: [.date, .hourAndMinute])
                .labelsHidden()
        }
        .glassCard(padding: 14)
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            Haptic.warning()
            confirmDelete = true
        } label: {
            Label(tr("Delete meal"), systemImage: "trash")
                .font(LFont.body(16))
                .foregroundStyle(Palette.danger)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(RoundedRectangle(cornerRadius: 18).fill(Palette.danger.opacity(0.1)))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("edit.delete")
    }

    private func save() {
        var updated = item
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, trimmed != meal.name {
            updated.nameEn = trimmed
            updated.nameAr = trimmed
        }
        meal.apply(updated)
        meal.date = date
        try? context.save()
        Haptic.success()
        dismiss()
    }

    private func delete() {
        Haptic.success()
        // Close the sheet first; delete once it is gone so no view reads a deleted model.
        let target = meal
        let ctx = context
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            ctx.delete(target)
            try? ctx.save()
        }
    }
}
