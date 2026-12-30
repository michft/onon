import SwiftUI

struct ReportButton: View {
    let workflow: BugReport.Workflow
    @State private var presenting = false

    var body: some View {
        Button { presenting = true } label: {
            Label("Report a bug", systemImage: "ladybug")
        }
        .sheet(isPresented: $presenting) {
            BugReportView(draft: BugReport(workflow: workflow))
                .labelStyle(.titleAndIcon)
        }
    }
}

private struct BugReportView: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: BugReport
    @State private var copied = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Where?", selection: $draft.workflow) {
                        ForEach(BugReport.Workflow.allCases, id: \.self) { workflow in
                            Text(workflow.rawValue).tag(workflow)
                        }
                    }
                } footer: {
                    Text("Leave out locations, names, server addresses and QR codes. Onon adds only the app and iOS versions. No logs or screenshots are attached.")
                }
                Section("What did you do?") {
                    TextField("Steps to reproduce", text: $draft.steps, axis: .vertical).lineLimit(2...8)
                }
                Section("What did you expect?") {
                    TextField("Expected result", text: $draft.expected, axis: .vertical).lineLimit(2...6)
                }
                Section("What happened instead?") {
                    TextField("Actual result", text: $draft.actual, axis: .vertical).lineLimit(2...8)
                }
                NavigationLink("Review report") {
                    review(draft.text(build: AppBuild.label, system: UIDevice.current.systemVersion))
                }
                .disabled(!draft.isComplete)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Report a bug")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func review(_ report: String) -> some View {
        List {
            Section("Check before sharing") {
                Text(report).textSelection(.enabled)
            }
            Section {
                ShareLink(item: report) { Label("Share report", systemImage: "square.and.arrow.up") }
                Button {
                    UIPasteboard.general.setItems([["public.utf8-plain-text": report]],
                        options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(300)])
                    copied = true
                } label: {
                    Label(copied ? "Copied for 5 minutes" : "Copy report", systemImage: "doc.on.doc")
                }
            }
            Section {
                Text("GitHub issues are public. Copy the report, open the form, paste and review it before posting. You’ll need a GitHub account.")
                Link("Open public GitHub form", destination: BugReport.issueForm)
            }
        }
        .onAppear { copied = false }
        .navigationTitle("Review report")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
        }
    }
}
