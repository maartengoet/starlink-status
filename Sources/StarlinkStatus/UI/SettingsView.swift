import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    let close: () -> Void

    private var l10n: L10n {
        L10n(language: settings.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(l10n.settingsTitle)
                .font(.system(size: 18, weight: .semibold))

            VStack(alignment: .leading, spacing: 12) {
                settingRow(title: l10n.languageLabel) {
                    Picker("", selection: $settings.language) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 180)
                }

                settingRow(title: l10n.fontSize) {
                    Picker("", selection: $settings.fontSize) {
                        ForEach(AppFontSize.allCases) { fontSize in
                            Text(l10n.fontSizeTitle(fontSize)).tag(fontSize)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                }

                settingRow(title: l10n.notifications) {
                    VStack(alignment: .leading, spacing: 4) {
                        Toggle(l10n.warningNotifications, isOn: $settings.notificationsEnabled)
                            .toggleStyle(.switch)

                        if settings.notificationsEnabled && settings.notificationsPermissionDenied {
                            Text(l10n.notificationsDeniedHelp)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(width: 220, alignment: .leading)
                }

                settingRow(title: l10n.startAtLogin) {
                    VStack(alignment: .leading, spacing: 4) {
                        Toggle(l10n.startAtLoginToggle, isOn: $settings.launchAtLoginEnabled)
                            .toggleStyle(.switch)

                        if settings.launchAtLoginEnabled && settings.launchAtLoginRequiresApproval {
                            Text(l10n.startAtLoginApprovalHelp)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(width: 220, alignment: .leading)
                }

                settingRow(title: l10n.dishEndpoint) {
                    TextField("", text: $settings.dishEndpoint)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 220)
                }
            }

            Text(l10n.realProviderPending)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Spacer()
                Button(l10n.done, action: close)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 430)
    }

    private func settingRow<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 130, alignment: .leading)
            Spacer()
            content()
        }
    }
}
