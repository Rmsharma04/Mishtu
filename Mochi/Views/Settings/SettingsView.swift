import SwiftUI

struct SettingsView: View {
    @ObservedObject private var settingsManager = SettingsManager.shared
    @StateObject private var viewModel = SettingsViewModel()

    var body: some View {
        TabView {
            GeneralSettingsPane(settings: binding)
                .tabItem { Label("General", systemImage: "cat.fill") }

            BehaviourSettingsPane(settings: binding)
                .tabItem { Label("Behaviour", systemImage: "sparkles") }

            AudioSettingsPane(settings: binding)
                .tabItem { Label("Audio", systemImage: "speaker.wave.2.fill") }
        }
        .frame(width: 460, height: 340)
        .onAppear { viewModel.bind(to: settingsManager) }
    }

    private var binding: Binding<AppSettings> {
        Binding(
            get: { settingsManager.settings },
            set: { newValue in
                SettingsManager.shared.update { $0 = newValue }
            }
        )
    }
}

struct GeneralSettingsPane: View {
    @Binding var settings: AppSettings

    var body: some View {
        Form {
            Toggle("Show Mochi on desktop", isOn: $settings.catVisible)
            Toggle("Motivation quotes", isOn: $settings.motivationQuotesEnabled)
            HStack {
                Text("Quote interval")
                Slider(value: $settings.quoteIntervalMinutes, in: 5...60, step: 1)
                Text("\(Int(settings.quoteIntervalMinutes)) min")
                    .monospacedDigit()
                    .frame(width: 48, alignment: .trailing)
            }
            Toggle("Launch at login", isOn: $settings.launchAtLogin)
        }
        .formStyle(.grouped)
        .padding()
    }
}

struct BehaviourSettingsPane: View {
    @Binding var settings: AppSettings

    var body: some View {
        Form {
            HStack {
                Text("Cat scale")
                Slider(value: $settings.catScale, in: 0.5...1.5, step: 0.05)
                Text(String(format: "%.0f%%", settings.catScale * 100))
                    .monospacedDigit()
                    .frame(width: 48, alignment: .trailing)
            }
            HStack {
                Text("Animation speed")
                Slider(value: $settings.animationSpeed, in: 0.5...2.0, step: 0.1)
                Text(String(format: "%.1fx", settings.animationSpeed))
                    .monospacedDigit()
                    .frame(width: 48, alignment: .trailing)
            }
            Picker("Personality", selection: $settings.personality) {
                ForEach(Personality.allCases) { personality in
                    Text(personality.displayName).tag(personality)
                }
            }
            Button("Reset personality (random)") {
                SettingsManager.shared.resetPersonality()
                settings = SettingsManager.shared.settings
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

struct AudioSettingsPane: View {
    @Binding var settings: AppSettings

    var body: some View {
        Form {
            Toggle("Enable sounds", isOn: $settings.soundsEnabled)
            HStack {
                Text("Volume")
                Slider(value: $settings.volume, in: 0...1)
                Text("\(Int(settings.volume * 100))%")
                    .monospacedDigit()
                    .frame(width: 48, alignment: .trailing)
            }
            .disabled(!settings.soundsEnabled)
        }
        .formStyle(.grouped)
        .padding()
    }
}

#Preview {
    SettingsView()
}
