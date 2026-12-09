import SwiftUI
import Combine

struct TextFoodInputView: View {
    var draft: Binding<String>? = nil
    @State private var temporaryText = ""
    private var foodDescription: String { draft?.wrappedValue ?? temporaryText }
    @State private var placeholderIndex = 0
    @FocusState private var isFocused: Bool

    var onCancel: () -> Void
    var onSubmit: (String) -> Void

    var placeholders = IraqiDishes.placeholders
    /// Iraqi / Arab dish shortcuts under the box (food logging only).
    var showsDishChips = true

    private func addDish(_ dish: IraqiDish) {
        let piece = IraqiDishes.entryText(dish)
        let current = foodDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        let joiner = IraqiDishes.prefersArabic ? "، " : ", "
        let next = current.isEmpty ? piece : current + joiner + piece
        if let draft { draft.wrappedValue = next } else { temporaryText = next }
    }

    private let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 20) {
            ZStack(alignment: .topLeading) {
                if foodDescription.isEmpty {
                    Text(placeholders[placeholderIndex])
                        .foregroundStyle(.tertiary)
                        .font(.body)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 10)
                        .transition(.asymmetric(
                            insertion: .move(edge: .bottom).combined(with: .opacity),
                            removal: .move(edge: .top).combined(with: .opacity)
                        ))
                        .id(placeholderIndex)
                        .allowsHitTesting(false)
                }

                TextField("", text: draft ?? $temporaryText, axis: .vertical)
                    .font(.body)
                    .lineLimit(2...5)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .focused($isFocused)
                    .accessibilityIdentifier("food.description")
                    .padding(.horizontal, 6)
                    .padding(.vertical, 10)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.quaternarySystemFill))
            )

            if showsDishChips {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(IraqiDishes.all) { dish in
                            Button {
                                addDish(dish)
                            } label: {
                                Text(verbatim: IraqiDishes.chipTitle(dish))
                                    .font(.subheadline.weight(.medium))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(AppColors.calorie.opacity(0.14), in: Capsule())
                                    .foregroundStyle(AppColors.calorie)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 2)
                }
                .accessibilityIdentifier("food.dishChips")
            }

            Button {
                onSubmit(foodDescription)
            } label: {
                Text("Analyze")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppColors.calorie)
            .controlSize(.large)
            .disabled(foodDescription.trimmingCharacters(in: .whitespaces).isEmpty)

            Button("Cancel") {
                onCancel()
            }
            .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 320)
        .onAppear { isFocused = true }
        .onReceive(timer) { _ in
            guard foodDescription.isEmpty else { return }
            withAnimation(.easeInOut(duration: 0.3)) {
                placeholderIndex = (placeholderIndex + 1) % placeholders.count
            }
        }
    }
}
