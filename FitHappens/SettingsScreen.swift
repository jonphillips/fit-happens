import CloudSyncKit
import FitHappensCore
import FitHappensInboxKit
import SwiftUI

struct SettingsScreen: View {
  @Environment(ChatInboxModel.self) private var chatInbox
  let exportModel: ChatAccessExportModel
  let iCloudSyncModel: ICloudSyncModel
  let automaticBackupModel: AutomaticBackupModel

  var body: some View {
    NavigationStack {
      Form {
        chatAccessSection
        ICloudSection(syncModel: iCloudSyncModel, automaticBackupModel: automaticBackupModel)
      }
      .navigationTitle("Settings")
    }
  }

  private var chatAccessSection: some View {
    Section {
      Toggle("Chat Access", isOn: Binding(
        get: { exportModel.isEnabled },
        set: {
          exportModel.enabledChanged($0)
          chatInbox.enabledChanged($0)
        }
      ))
      if exportModel.isEnabled {
        Button("Refresh", systemImage: "arrow.clockwise") {
          exportModel.refreshButtonTapped()
        }
        if let lastExport = exportModel.lastExport {
          LabeledContent(
            "Last export",
            value: "\(lastExport.date.formatted(date: .abbreviated, time: .shortened)) · "
              + "\(lastExport.size.formatted()) bytes"
          )
        }
        if let exportStatus = exportModel.exportStatus {
          Text(exportStatus).font(.footnote).foregroundStyle(.secondary)
        }
      }
    } footer: {
      Text("Chat Access writes a read-only program, history, walks, and body-weight export to iCloud Drive.")
    }
  }
}
