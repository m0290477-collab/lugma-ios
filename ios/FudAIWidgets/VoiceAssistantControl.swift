import AppIntents
import SwiftUI
import WidgetKit

/// A Control Center (and Lock Screen) control that opens Lugma straight into a
/// voice conversation. `TalkToFudAIIntent` is shared with the app target, which
/// runs it when the app opens.
@available(iOS 18.0, *)
struct VoiceAssistantControl: ControlWidget {
    static let kind = "com.irqus.lugma.voiceAssistant"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: TalkToFudAIIntent()) {
                Label("Talk to Lugma", systemImage: "waveform.circle.fill")
            }
        }
        .displayName("Talk to Lugma")
        .description("Opens Lugma straight into a voice conversation.")
    }
}
