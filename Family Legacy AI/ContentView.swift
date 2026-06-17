//
//  ContentView.swift
//  Family Legacy AI
//
//  Created by Kieron Johnson on 6/4/26.
//

import SwiftUI
import Combine
import PhotosUI
import UniformTypeIdentifiers
import AVKit
import AVFoundation
import UIKit
import UserNotifications
import CryptoKit
import CoreImage
import CoreImage.CIFilterBuiltins
@preconcurrency import Vision
@preconcurrency import Speech

enum LegacyTheme {
    static let accent = Color(red: 0.95, green: 0.64, blue: 0.34)
    static let deepForest = Color(red: 0.05, green: 0.12, blue: 0.09)
    static let forest = Color(red: 0.09, green: 0.20, blue: 0.15)
    static let moss = Color(red: 0.16, green: 0.30, blue: 0.22)

    static let background = LinearGradient(
        colors: [deepForest, forest, moss.opacity(0.92)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let panel = Color.white.opacity(0.12)
    static let panelStrong = Color.white.opacity(0.16)
}

struct LegacyAmbientBackdrop: View {
    var body: some View {
        ZStack {
            LegacyTheme.background

            GeometryReader { proxy in
                Image("FamilyTreeBackground")
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                    .opacity(0.34)
                    .overlay(Color.black.opacity(0.18))
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            Circle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 420, height: 420)
                .blur(radius: 30)
                .offset(x: -160, y: -280)

            Circle()
                .fill(LegacyTheme.accent.opacity(0.14))
                .frame(width: 380, height: 380)
                .blur(radius: 22)
                .offset(x: 180, y: -220)

            Circle()
                .fill(LegacyTheme.moss.opacity(0.22))
                .frame(width: 460, height: 460)
                .blur(radius: 28)
                .offset(x: 160, y: 320)
        }
        .ignoresSafeArea()
    }
}

extension View {
    func legacyGlassCard(cornerRadius: CGFloat = 16) -> some View {
        self
            .padding(12)
            .background(LegacyTheme.panelStrong, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            )
    }
}

struct ContentView: View {
    @StateObject private var store = LegacyStore()

    var body: some View {
        LegacyRootView(store: store)
    }
}

struct LegacyRootView: View {
    @ObservedObject var store: LegacyStore
    @State private var isShowingUpload = false

    var body: some View {
        ZStack {
            LegacyAmbientBackdrop()

            TabView {
                NavigationStack {
                    VaultView(store: store)
                        .navigationTitle("Family Vault")
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button {
                                    isShowingUpload = true
                                } label: {
                                    Label("Add", systemImage: "plus.circle.fill")
                                }
                            }
                        }
                }
                .tabItem {
                    Label("Vault", systemImage: "archivebox.fill")
                }

                NavigationStack {
                    TimelineView(store: store)
                        .navigationTitle("Timeline")
                }
                .tabItem {
                    Label("Timeline", systemImage: "calendar")
                }

                NavigationStack {
                    AskView(store: store)
                        .navigationTitle("Ask Legacy AI")
                }
                .tabItem {
                    Label("Ask", systemImage: "sparkles")
                }

                NavigationStack {
                    SearchMemoriesView(store: store)
                        .navigationTitle("Search")
                }
                .tabItem {
                    Label("Search", systemImage: "magnifyingglass")
                }

                NavigationStack {
                    LegacyStoryView(store: store)
                        .navigationTitle("Legacy")
                }
                .tabItem {
                    Label("Legacy", systemImage: "text.book.closed.fill")
                }

                NavigationStack {
                    PeopleView(store: store)
                        .navigationTitle("Family")
                }
                .tabItem {
                    Label("Family", systemImage: "person.3.fill")
                }
            }
        }
        .tint(LegacyTheme.accent)
        .sheet(isPresented: $isShowingUpload) {
            UploadMemoryView(store: store)
        }
    }
}

struct VaultView: View {
    @ObservedObject var store: LegacyStore

    var body: some View {
        List {
            Section {
                HStack {
                    StatCard(title: "Memories", value: "\(store.memories.count)", color: .blue)
                    StatCard(title: "People", value: "\(store.people.count)", color: .green)
                }
                HStack {
                    StatCard(title: "Years", value: "\(store.availableYears.count)", color: .orange)
                    StatCard(title: "Media", value: "\(store.memories.filter { $0.type != .story }.count)", color: .purple)
                }
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))

            if store.memories.count < 3 {
                Section("Get Started") {
                    Label("Add your first 3 memories to unlock stronger answers.", systemImage: "wand.and.stars")
                    Label("Include at least 1 photo, 1 voice note, and 1 story.", systemImage: "checklist")
                    Label("Use clear names, dates, and places in each upload.", systemImage: "calendar.badge.clock")
                }
            }

            Section("Recent Uploads") {
                ForEach(store.memories.sorted(by: { $0.date > $1.date }).prefix(12)) { memory in
                    NavigationLink {
                        MemoryDetailView(store: store, memory: memory)
                    } label: {
                        MemoryRow(memory: memory)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .listRowBackground(Color.clear)
        .scrollContentBackground(.hidden)
        .background(Color.clear)
    }
}

struct TimelineView: View {
    @ObservedObject var store: LegacyStore
    @State private var selectedYear: Int?

    var body: some View {
        VStack(spacing: 12) {
            Picker("Year", selection: $selectedYear) {
                Text("All Years").tag(Int?.none)
                ForEach(store.availableYears, id: \.self) { year in
                    Text(String(year)).tag(Int?.some(year))
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            List {
                ForEach(store.memoriesForYear(selectedYear)) { memory in
                    NavigationLink {
                        MemoryDetailView(store: store, memory: memory)
                    } label: {
                        MemoryRow(memory: memory)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .listRowBackground(Color.clear)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
        }
    }
}

struct AskView: View {
    @ObservedObject var store: LegacyStore
    @State private var question = ""
    @State private var answerResult: AnswerResult?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Ask questions about your family history")
                .font(.headline)
                .foregroundStyle(.white)

            TextField("Example: What was Grandpa's first job?", text: $question)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(LegacyTheme.panelStrong, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )

            Button {
                answerResult = store.answer(question: question)
            } label: {
                Label("Ask", systemImage: "paperplane.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            if let result = answerResult {
                GroupBox("Answer") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(result.answer)
                            .font(.body)
                        Text("Confidence: \(Int(result.confidence * 100))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Sources: \(result.supportingMemories.count) memories")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .legacyGlassCard()

                if !result.supportingMemories.isEmpty {
                    GroupBox("Sources") {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(result.supportingMemories) { memory in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(memory.title)
                                        .font(.subheadline.weight(.semibold))
                                    Text(memory.summary)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .legacyGlassCard()
                }
            }

            Spacer()
        }
        .padding()
    }
}

struct SearchMemoriesView: View {
    @ObservedObject var store: LegacyStore
    @State private var query = ""
    @State private var results: [LegacyMemory] = []

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                TextField("Search names, jobs, places, years...", text: $query)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(LegacyTheme.panelStrong, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.18), lineWidth: 1)
                    )
                    .onSubmit {
                        runSearch()
                    }

                Button("Go") {
                    runSearch()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal)

            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ContentUnavailableView("Search Family Memories", systemImage: "magnifyingglass", description: Text("Search across titles, stories, OCR text, and transcripts."))
            } else if results.isEmpty {
                ContentUnavailableView("No Matches", systemImage: "doc.text.magnifyingglass", description: Text("Try broader words, names, or a year."))
            } else {
                List(results) { memory in
                    NavigationLink {
                        MemoryDetailView(store: store, memory: memory)
                    } label: {
                        MemoryRow(memory: memory)
                    }
                }
                .listStyle(.insetGrouped)
                .listRowBackground(Color.clear)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
            }
        }
        .background(Color.clear)
        .onAppear {
            runSearch()
        }
    }

    private func runSearch() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            return
        }
        results = store.searchMemories(query: trimmed, limit: 60)
    }
}

struct LegacyStoryView: View {
    @ObservedObject var store: LegacyStore
    @State private var snapshotURL: URL?
    @State private var yearbookURL: URL?
    @State private var isExporting = false
    @State private var email = ""
    @State private var password = ""
    @State private var familyName = ""
    @State private var inviteEmail = ""
    @State private var inviteRole: FamilyRole = .editor
    @State private var inviteCode = ""
    @State private var exportPassphrase = ""
    @State private var encryptedSnapshotURL: URL?

    var body: some View {
        List {
            Section("AI Family Story") {
                Text(store.generateLifeStory())
                    .font(.body)
                    .padding(.vertical, 4)
            }

            Section("Memory Prompts") {
                ForEach(store.missingMemoryPrompts(), id: \.self) { prompt in
                    Label(prompt, systemImage: "lightbulb")
                        .font(.subheadline)
                        .padding(.vertical, 2)
                }
            }

            Section("Vault Actions") {
                Button {
                    exportSnapshot()
                } label: {
                    Label("Prepare Vault Snapshot", systemImage: "square.and.arrow.up")
                }

                Button {
                    exportYearbook()
                } label: {
                    Label("Generate Yearbook PDF", systemImage: "book.pages.fill")
                }

                SecureField("Export passphrase (for encrypted snapshot)", text: $exportPassphrase)

                Button {
                    exportEncryptedSnapshot()
                } label: {
                    Label("Create Encrypted Snapshot", systemImage: "lock.doc.fill")
                }
                .disabled(exportPassphrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button {
                    Task {
                        let scheduled = await store.scheduleWeeklySnapshotReminder()
                        store.cloudStatus = scheduled ? "Weekly snapshot reminder scheduled." : "Unable to schedule snapshot reminder."
                    }
                } label: {
                    Label("Schedule Weekly Snapshot Reminder", systemImage: "bell.badge.fill")
                }

                Button {
                    let simulated = store.simulateRestoreFromLatestSnapshot()
                    store.cloudStatus = simulated ? "Restore simulation passed for latest snapshot." : "No valid snapshot found for restore simulation."
                } label: {
                    Label("Run Restore Simulation", systemImage: "arrow.triangle.2.circlepath")
                }

                if isExporting {
                    ProgressView("Preparing export...")
                }

                if let snapshotURL {
                    ShareLink(item: snapshotURL) {
                        Label("Share Latest Snapshot", systemImage: "square.and.arrow.up.on.square")
                    }
                }

                if let yearbookURL {
                    ShareLink(item: yearbookURL) {
                        Label("Share Yearbook PDF", systemImage: "doc.richtext")
                    }
                }

                if let encryptedSnapshotURL {
                    ShareLink(item: encryptedSnapshotURL) {
                        Label("Share Encrypted Snapshot", systemImage: "lock.square")
                    }
                }
            }

            Section("Timeline Quality") {
                if store.contradictionAlerts.isEmpty {
                    Text("No timeline contradictions detected.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.contradictionAlerts.prefix(8)) { alert in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(alert.topic.capitalized)
                                .font(.subheadline.weight(.semibold))
                            Text(alert.details)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("Curator Queue") {
                ForEach(store.curatorQueue.prefix(10), id: \.self) { item in
                    Label(item, systemImage: "checkmark.seal")
                        .font(.caption)
                }
            }

            Section("Firebase Cloud Sync") {
                TextField("Email", text: $email)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()

                SecureField("Password", text: $password)

                Button("Connect or Create Account") {
                    Task {
                        await store.connectCloud(email: email, password: password)
                    }
                }
                .disabled(store.isCloudBusy)

                Text(store.cloudSignedInEmail.map { "Signed in as \($0)" } ?? "Not signed in")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Text(store.activeCloudFamilyID.flatMap { activeID in
                    store.cloudFamilies.first(where: { $0.id == activeID }).map { "Active family: \($0.name) (\($0.role.rawValue))" }
                } ?? "No active family selected")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if !store.cloudFamilies.isEmpty {
                    Picker("Active Family", selection: Binding(
                        get: { store.activeCloudFamilyID ?? "" },
                        set: { newValue in
                            Task {
                                await store.switchCloudFamily(newValue)
                            }
                        }
                    )) {
                        ForEach(store.cloudFamilies) { family in
                            Text("\(family.name) (\(family.role.rawValue))").tag(family.id)
                        }
                    }
                }

                TextField("Create Family Group", text: $familyName)
                Button("Create Family") {
                    Task {
                        await store.createCloudFamily(name: familyName)
                    }
                }
                .disabled(store.isCloudBusy)

                TextField("Invite member email", text: $inviteEmail)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()

                Text("Invites are email-scoped, expire automatically, and can be revoked by the creator while pending.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Picker("Invite Role", selection: $inviteRole) {
                    ForEach(FamilyRole.allCases, id: \.self) { role in
                        Text(role.rawValue.capitalized).tag(role)
                    }
                }

                Button("Create Invite") {
                    Task {
                        await store.createCloudInvite(email: inviteEmail, role: inviteRole)
                    }
                }
                .disabled(store.isCloudBusy)

                if !store.cloudInvites.isEmpty {
                    ForEach(store.cloudInvites.prefix(6)) { invite in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(invite.email) • \(invite.role.rawValue.capitalized) • \(invite.status.capitalized)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            Text("Invite code: \(invite.id.prefix(8))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Button {
                                store.copyCloudInviteCode(invite.id)
                            } label: {
                                Image(systemName: "doc.on.doc")
                                    .imageScale(.small)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Copy invite code")
                            if let expiresAt = invite.expiresAt {
                                Text("Expires: \(expiresAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            if invite.status == "pending", invite.createdByUid == store.cloudUserID {
                                Button(role: .destructive) {
                                    Task {
                                        await store.revokeCloudInvite(code: invite.id)
                                    }
                                } label: {
                                    Text("Revoke")
                                }
                                .font(.caption)
                                .disabled(store.isCloudBusy)
                            }
                        }
                    }
                } else {
                    Text("No active invites for this family yet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                TextField("Accept Invite Code", text: $inviteCode)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()

                Text("Paste the full invite code from the email or share sheet.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Button("Accept Invite") {
                    Task {
                        await store.acceptCloudInvite(code: inviteCode)
                    }
                }
                .disabled(store.isCloudBusy)

                Text("If acceptance fails: verify invite code, ensure your signed-in email matches the invite, then retry.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Button("Upload Vault To Firebase") {
                    Task {
                        await store.pushCloud()
                    }
                }
                .disabled(store.isCloudBusy)

                Button("Download Vault From Firebase") {
                    Task {
                        await store.pullCloud()
                    }
                }
                .disabled(store.isCloudBusy)

                Text(store.cloudStatus)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(cloudStatusForegroundColor(store.cloudStatus))
                    .overlay(alignment: .trailing) {
                        if store.isCloudBusy {
                            ProgressView()
                                .scaleEffect(0.8)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(cloudStatusBackgroundColor(store.cloudStatus))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(cloudStatusStrokeColor(store.cloudStatus), lineWidth: 1)
                    )
                    .padding(.top, 4)
            }
        }
        .listStyle(.insetGrouped)
        .listRowBackground(Color.clear)
        .scrollContentBackground(.hidden)
        .background(Color.clear)
    }

    private func cloudStatusForegroundColor(_ status: String) -> Color {
        cloudStatusStyle(for: status).foreground
    }

    private func cloudStatusBackgroundColor(_ status: String) -> Color {
        cloudStatusStyle(for: status).background
    }

    private func cloudStatusStrokeColor(_ status: String) -> Color {
        cloudStatusStyle(for: status).stroke
    }

    private func cloudStatusStyle(for status: String) -> (foreground: Color, background: Color, stroke: Color) {
        let lowercased = status.lowercased()

        if lowercased.contains("unable") || lowercased.contains("missing") || lowercased.contains("enter ") {
            return (
                foreground: .red,
                background: Color.red.opacity(0.08),
                stroke: Color.red.opacity(0.24)
            )
        }

        if lowercased.contains("connected") || lowercased.contains("created") || lowercased.contains("switched") || lowercased.contains("uploaded") || lowercased.contains("downloaded") || lowercased.contains("copied") || lowercased.contains("accepted") || lowercased.contains("revoked") {
            return (
                foreground: .green,
                background: Color.green.opacity(0.08),
                stroke: Color.green.opacity(0.24)
            )
        }

        return (
            foreground: .secondary,
            background: Color.secondary.opacity(0.08),
            stroke: Color.secondary.opacity(0.2)
        )
    }

    private func exportSnapshot() {
        isExporting = true
        Task {
            snapshotURL = store.createVaultSnapshotFile()
            isExporting = false
        }
    }

    private func exportYearbook() {
        isExporting = true
        Task {
            yearbookURL = store.createYearbookPDF()
            isExporting = false
        }
    }

    private func exportEncryptedSnapshot() {
        isExporting = true
        Task {
            encryptedSnapshotURL = store.createEncryptedVaultSnapshotFile(
                passphrase: exportPassphrase,
                familyID: store.activeCloudFamilyID
            )
            isExporting = false
        }
    }
}

struct PeopleView: View {
    @ObservedObject var store: LegacyStore

    var body: some View {
        List {
            Section("Relationship Graph") {
                ForEach(store.relationshipSummaryLines(), id: \.self) { line in
                    Label(line, systemImage: "point.topleft.down.curvedto.point.bottomright.up")
                        .font(.subheadline)
                }
            }

            Section("People") {
                ForEach(store.people) { person in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(person.name)
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text("Born: \(person.birthYear)")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                        Text(person.biography)
                            .font(.body)
                            .foregroundStyle(.white.opacity(0.92))
                    }
                    .legacyGlassCard(cornerRadius: 14)
                }
            }
        }
        .listStyle(.insetGrouped)
        .listRowBackground(Color.clear)
        .scrollContentBackground(.hidden)
        .background(Color.clear)
    }
}

struct UploadMemoryView: View {
    @ObservedObject var store: LegacyStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var summary = ""
    @State private var type: MemoryType = .story
    @State private var selectedYear = Calendar.current.component(.year, from: Date())
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedPhotoData: Data?
    @State private var selectedPhotoExtension: String?
    @State private var importedFileURL: URL?
    @State private var isFileImporterPresented = false
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var isShowingError = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Memory") {
                    TextField("Title", text: $title)
                    TextField("Story or details", text: $summary, axis: .vertical)
                        .lineLimit(3...8)
                    Picker("Type", selection: $type) {
                        ForEach(MemoryType.allCases, id: \.self) { memoryType in
                            Text(memoryType.displayName).tag(memoryType)
                        }
                    }
                    Stepper("Year: \(selectedYear)", value: $selectedYear, in: 1900...2100)
                }

                Section("Attachment") {
                    if type == .photo || type == .video {
                        PhotosPicker(selection: $selectedPhotoItem, matching: type == .photo ? .images : .videos) {
                            Label("Pick from Photos", systemImage: "photo.on.rectangle")
                        }
                    }

                    Button {
                        isFileImporterPresented = true
                    } label: {
                        Label("Import from Files", systemImage: "folder")
                    }

                    if let importedFileURL {
                        Text("Selected: \(importedFileURL.lastPathComponent)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if selectedPhotoData != nil {
                        Text("Selected: Photo library item")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Optional: attach photo, video, voice, or document")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            .navigationTitle("Add Memory")
            .listRowBackground(Color.clear)
            .scrollContentBackground(.hidden)
            .background(LegacyTheme.background)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveMemory()
                    }
                    .disabled(isSaving || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .fileImporter(
                isPresented: $isFileImporterPresented,
                allowedContentTypes: [.image, .movie, .audio, .plainText, .pdf],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    importedFileURL = urls.first
                    if importedFileURL != nil {
                        selectedPhotoData = nil
                        selectedPhotoItem = nil
                    }
                case .failure(let error):
                    showError(error.localizedDescription)
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }

                Task {
                    do {
                        guard let data = try await newItem.loadTransferable(type: Data.self) else {
                            showError("Unable to load selected photo library item.")
                            return
                        }

                        selectedPhotoData = data
                        selectedPhotoExtension = newItem.supportedContentTypes.first?.preferredFilenameExtension
                        importedFileURL = nil
                    } catch {
                        showError(error.localizedDescription)
                    }
                }
            }
            .alert("Could not save memory", isPresented: $isShowingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "Unknown error")
            }
        }
    }

    private func saveMemory() {
        isSaving = true

        Task {
            do {
                var attachment: AttachmentInput?
                if let importedFileURL {
                    attachment = .fileURL(importedFileURL)
                } else if let selectedPhotoData {
                    attachment = .data(selectedPhotoData, suggestedExtension: selectedPhotoExtension)
                }

                try await store.addMemory(
                    title: title,
                    summary: summary,
                    type: type,
                    year: selectedYear,
                    attachment: attachment
                )

                dismiss()
            } catch {
                showError(error.localizedDescription)
            }

            isSaving = false
        }
    }

    private func showError(_ message: String) {
        errorMessage = message
        isShowingError = true
    }
}

struct MemoryRow: View {
    let memory: LegacyMemory

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: memory.type.systemImage)
                .foregroundStyle(memory.type.color)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 4) {
                Text(memory.title)
                    .font(.headline)
                Text(memory.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(memory.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .legacyGlassCard(cornerRadius: 14)
    }
}

struct MemoryDetailView: View {
    @ObservedObject var store: LegacyStore
    let memory: LegacyMemory

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(memory.title)
                    .font(.title2.weight(.bold))

                HStack {
                    Label(memory.type.displayName, systemImage: memory.type.systemImage)
                        .foregroundStyle(memory.type.color)
                    Spacer()
                    Text(memory.date.formatted(date: .long, time: .omitted))
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)

                Text(memory.summary)
                    .font(.body)

                if let mediaURL = store.mediaURL(for: memory) {
                    GroupBox("Attachment") {
                        MediaPreviewView(memoryType: memory.type, mediaURL: mediaURL)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        ShareLink(item: mediaURL) {
                            Label("Share Attachment", systemImage: "square.and.arrow.up")
                                .font(.subheadline)
                        }
                        .padding(.top, 8)
                    }
                    .legacyGlassCard()
                }

                if let indexedText = memory.indexedText, !indexedText.isEmpty {
                    GroupBox("Indexed Evidence") {
                        Text(indexedText)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .legacyGlassCard()
                }
            }
            .padding()
        }
        .navigationTitle("Memory")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct MediaPreviewView: View {
    let memoryType: MemoryType
    let mediaURL: URL

    var body: some View {
        switch memoryType {
        case .photo:
            if let image = UIImage(contentsOfFile: mediaURL.path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                Text("Unable to display image.")
                    .foregroundStyle(.secondary)
            }
        case .video:
            VideoPlayer(player: AVPlayer(url: mediaURL))
                .frame(height: 230)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        case .audio:
            AudioPlaybackView(url: mediaURL)
        case .story:
            VStack(alignment: .leading, spacing: 6) {
                Label("Attached document", systemImage: "doc.fill")
                Text(mediaURL.lastPathComponent)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct AudioPlaybackView: View {
    @StateObject private var playerController: AudioPlayerController

    init(url: URL) {
        _playerController = StateObject(wrappedValue: AudioPlayerController(url: url))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button {
                    playerController.togglePlayPause()
                } label: {
                    Label(playerController.isPlaying ? "Pause" : "Play", systemImage: playerController.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.title3)
                }

                Spacer()

                Text(playerController.progressLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: playerController.progress)
        }
    }
}

final class AudioPlayerController: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var isPlaying = false
    @Published var progress: Double = 0
    @Published var progressLabel = "0:00"

    private var player: AVAudioPlayer?
    private var timer: Timer?

    init(url: URL) {
        super.init()
        configurePlayer(url: url)
    }

    func togglePlayPause() {
        guard let player else { return }
        if player.isPlaying {
            player.pause()
            stopTimer()
            isPlaying = false
        } else {
            player.play()
            startTimer()
            isPlaying = true
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        stopTimer()
        isPlaying = false
        progress = 1
        progressLabel = durationString(current: player.duration, total: player.duration)
    }

    private func configurePlayer(url: URL) {
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.prepareToPlay()
            self.player = player
            progressLabel = durationString(current: 0, total: player.duration)
        } catch {
            progressLabel = "Audio unavailable"
        }
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            self?.updateProgress()
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func updateProgress() {
        guard let player else { return }
        let duration = max(player.duration, 0.1)
        progress = player.currentTime / duration
        progressLabel = durationString(current: player.currentTime, total: duration)
    }

    private func durationString(current: TimeInterval, total: TimeInterval) -> String {
        let currentInt = Int(current)
        let totalInt = Int(total)
        return "\(currentInt / 60):\(String(format: "%02d", currentInt % 60)) / \(totalInt / 60):\(String(format: "%02d", totalInt % 60))"
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.8))
            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(color.opacity(0.35), lineWidth: 1)
        )
    }
}

enum MemoryType: String, CaseIterable, Codable {
    case photo
    case video
    case audio
    case story

    var displayName: String {
        switch self {
        case .photo:
            return "Photo"
        case .video:
            return "Video"
        case .audio:
            return "Voice"
        case .story:
            return "Story"
        }
    }

    var systemImage: String {
        switch self {
        case .photo:
            return "photo.fill"
        case .video:
            return "video.fill"
        case .audio:
            return "waveform"
        case .story:
            return "book.closed.fill"
        }
    }

    var color: Color {
        switch self {
        case .photo:
            return .blue
        case .video:
            return .red
        case .audio:
            return .orange
        case .story:
            return .green
        }
    }
}

struct Person: Identifiable, Codable {
    let id: UUID
    let name: String
    let birthYear: Int
    let biography: String

    init(id: UUID = UUID(), name: String, birthYear: Int, biography: String) {
        self.id = id
        self.name = name
        self.birthYear = birthYear
        self.biography = biography
    }
}

enum RelationshipType: String, Codable, CaseIterable {
    case parent
    case spouse
    case sibling
}

struct RelationshipLink: Identifiable, Codable {
    let id: UUID
    let fromPersonID: UUID
    let toPersonID: UUID
    let type: RelationshipType

    init(id: UUID = UUID(), fromPersonID: UUID, toPersonID: UUID, type: RelationshipType) {
        self.id = id
        self.fromPersonID = fromPersonID
        self.toPersonID = toPersonID
        self.type = type
    }
}

struct LegacyMemory: Identifiable, Codable {
    let id: UUID
    let title: String
    let summary: String
    let type: MemoryType
    let date: Date
    let mediaFileName: String?
    let indexedText: String?

    init(id: UUID = UUID(), title: String, summary: String, type: MemoryType, date: Date, mediaFileName: String? = nil, indexedText: String? = nil) {
        self.id = id
        self.title = title
        self.summary = summary
        self.type = type
        self.date = date
        self.mediaFileName = mediaFileName
        self.indexedText = indexedText
    }
}

enum AttachmentInput {
    case data(Data, suggestedExtension: String?)
    case fileURL(URL)
}

struct AnswerResult {
    let answer: String
    let confidence: Double
    let supportingMemories: [LegacyMemory]
}

struct ContradictionAlert: Identifiable, Codable {
    let id: UUID
    let topic: String
    let details: String
    let memoryIDs: [UUID]

    init(id: UUID = UUID(), topic: String, details: String, memoryIDs: [UUID]) {
        self.id = id
        self.topic = topic
        self.details = details
        self.memoryIDs = memoryIDs
    }
}

@MainActor
final class LegacyStore: ObservableObject {
    @Published var people: [Person] = []
    @Published var memories: [LegacyMemory] = []
    @Published var relationships: [RelationshipLink] = []
    @Published var cloudStatus = "Firebase not connected"
    @Published var cloudFamilies: [FamilyGroup] = []
    @Published var cloudInvites: [FamilyInvite] = []
    @Published var activeCloudFamilyID: String?
    @Published var cloudSignedInEmail: String?
    @Published var cloudUserID: String?
    @Published var isCloudBusy = false
    @Published var contradictionAlerts: [ContradictionAlert] = []
    @Published var curatorQueue: [String] = []

    private let calendar = Calendar.current
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let cloudService: CloudSyncService = FirebaseCloudService()
    private var cancellables = Set<AnyCancellable>()

    private struct PersistedState: Codable {
        let people: [Person]
        let memories: [LegacyMemory]
        let relationships: [RelationshipLink]?
    }

    private struct RetrievedMemory {
        let memory: LegacyMemory
        let score: Double
    }

    private struct ExportSnapshot: Codable {
        let exportedAt: Date
        let people: [Person]
        let memories: [LegacyMemory]
        let relationships: [RelationshipLink]
    }

    init() {
        if !loadFromDisk() {
            seed()
            saveToDisk()
        }
        contradictionAlerts = detectContradictions()
        curatorQueue = buildCuratorQueue()

        Publishers.CombineLatest3($people, $memories, $relationships)
            .dropFirst()
            .sink { [weak self] _, _, _ in
                self?.saveToDisk()
                self?.contradictionAlerts = self?.detectContradictions() ?? []
                self?.curatorQueue = self?.buildCuratorQueue() ?? []
            }
            .store(in: &cancellables)
    }

    var availableYears: [Int] {
        let years = Set(memories.map { calendar.component(.year, from: $0.date) })
        return years.sorted()
    }

    func mediaURL(for memory: LegacyMemory) -> URL? {
        guard let name = memory.mediaFileName else { return nil }
        let url = mediaDirectoryURL().appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func memoriesForYear(_ year: Int?) -> [LegacyMemory] {
        let filtered = memories.filter { memory in
            guard let year else { return true }
            return calendar.component(.year, from: memory.date) == year
        }
        return filtered.sorted(by: { $0.date > $1.date })
    }

    func addMemory(title: String, summary: String, type: MemoryType, year: Int, attachment: AttachmentInput? = nil) async throws {
        var components = DateComponents()
        components.year = year
        components.month = 1
        components.day = 1
        let date = calendar.date(from: components) ?? Date()

        var resolvedType = type
        var mediaFileName: String?
        var indexedText: String?

        if let attachment {
            let imported = try importAttachment(attachment)
            mediaFileName = imported.fileName
            if type == .story, let detectedType = imported.detectedType {
                resolvedType = detectedType
            }
            indexedText = await extractIndexedText(from: imported.fileURL, memoryType: resolvedType)
        }

        memories.append(
            LegacyMemory(
                title: title,
                summary: summary,
                type: resolvedType,
                date: date,
                mediaFileName: mediaFileName,
                indexedText: indexedText
            )
        )
    }

    func answer(question: String) -> AnswerResult {
        let normalized = question.lowercased()

        if let relationshipAnswer = answerRelationshipQuestion(normalized) {
            return relationshipAnswer
        }

        let rankedMatches = retrieveMemories(for: normalized, limit: 8)
        let sources = rankedMatches.map(\.memory)

        if normalized.contains("first job") && normalized.contains("grandpa") {
            return AnswerResult(
                answer: "Grandpa's first job was delivering newspapers before high school, then he moved into a mechanic apprenticeship.",
                confidence: sources.isEmpty ? 0.54 : 0.88,
                supportingMemories: Array(sources.prefix(6))
            )
        }

        if (normalized.contains("how") && normalized.contains("meet")) || normalized.contains("met") {
            return AnswerResult(
                answer: "Grandma and Grandpa met at a church social dance in their hometown and stayed in touch through letters.",
                confidence: sources.isEmpty ? 0.58 : 0.9,
                supportingMemories: Array(sources.prefix(6))
            )
        }

        if let requestedYear = extractYear(from: normalized), normalized.contains("show") || normalized.contains("photo") || normalized.contains("from") {
            let yearMatches = memoriesForYear(requestedYear)
            if yearMatches.isEmpty {
                return AnswerResult(
                    answer: "I couldn't find memories from \(requestedYear) yet. Add photos, videos, or stories and I will index them on the timeline.",
                    confidence: 0.99,
                    supportingMemories: []
                )
            }

            return AnswerResult(
                answer: "I found \(yearMatches.count) memories from \(requestedYear). Open the Timeline tab and choose \(requestedYear) to see them.",
                confidence: 0.99,
                supportingMemories: Array(yearMatches.prefix(5))
            )
        }

        if rankedMatches.isEmpty {
            return AnswerResult(
                answer: "I don't have enough evidence yet for that question. Try uploading a story, voice recording, photo, or video with dates and names.",
                confidence: 0.35,
                supportingMemories: []
            )
        }

        let top = rankedMatches.prefix(2).map(\.memory)
        let synthesized = top
            .map { "\($0.title): \($0.summary)" }
            .joined(separator: " ")

        let confidence = min(0.95, 0.45 + (rankedMatches.first?.score ?? 0.0))

        return AnswerResult(
            answer: "Based on your family vault, here is what I found: \(synthesized)",
            confidence: confidence,
            supportingMemories: Array(sources.prefix(6))
        )
    }

    func searchMemories(query: String, limit: Int = 30) -> [LegacyMemory] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return retrieveMemories(for: trimmed.lowercased(), limit: limit).map(\.memory)
    }

    func relationshipSummaryLines() -> [String] {
        let byID = Dictionary(uniqueKeysWithValues: people.map { ($0.id, $0) })
        return relationships.compactMap { link in
            guard let from = byID[link.fromPersonID], let to = byID[link.toPersonID] else {
                return nil
            }
            switch link.type {
            case .parent:
                return "\(from.name) is a parent of \(to.name)"
            case .spouse:
                return "\(from.name) and \(to.name) are spouses"
            case .sibling:
                return "\(from.name) and \(to.name) are siblings"
            }
        }
    }

    func generateLifeStory() -> String {
        let sorted = memories.sorted(by: { $0.date < $1.date })
        guard let first = sorted.first, let last = sorted.last else {
            return "Your family vault is empty. Add your first memory and Legacy AI will begin writing your family story."
        }

        let formatter = DateFormatter()
        formatter.dateStyle = .medium

        let opening = "From \(formatter.string(from: first.date)) to \(formatter.string(from: last.date)), your family story shows a strong thread of work, love, and tradition."
        let peopleLine = people.isEmpty
            ? ""
            : " Key figures include \(people.map(\.name).joined(separator: ", "))."

        let highlights = sorted.suffix(min(3, sorted.count)).map { memory in
            "\(memory.title) (\(formatter.string(from: memory.date)))"
        }.joined(separator: "; ")

        let mediaMix = mediaSummaryLine()
        let relationshipLine = relationships.isEmpty ? "" : " Family links captured: \(relationships.count)."
        return "\(opening)\(peopleLine) Recent highlights: \(highlights). \(mediaMix)\(relationshipLine)"
    }

    func missingMemoryPrompts() -> [String] {
        var prompts: [String] = []

        let typesPresent = Set(memories.map(\.type))
        if !typesPresent.contains(.audio) {
            prompts.append("Record a voice note from the oldest family member about their childhood.")
        }
        if !typesPresent.contains(.video) {
            prompts.append("Upload a short video memory from a family gathering.")
        }
        if !typesPresent.contains(.photo) {
            prompts.append("Add at least one photo from each generation in your family.")
        }

        let coveredDecades = Set(memories.map { (calendar.component(.year, from: $0.date) / 10) * 10 })
        let allDecades = Array(stride(from: 1950, through: 2030, by: 10))
        if let missingDecade = allDecades.first(where: { !coveredDecades.contains($0) }) {
            prompts.append("Add a memory from the \(missingDecade)s to fill a timeline gap.")
        }

        if memories.count < 10 {
            prompts.append("Capture 5 more memories this month to strengthen your family timeline.")
        }

        if relationships.isEmpty {
            prompts.append("Add family relationships so Legacy AI can answer lineage questions.")
        }

        if prompts.isEmpty {
            prompts.append("Great coverage so far. Consider adding letters or scanned documents for deeper context.")
        }

        return prompts
    }

    func createVaultSnapshotFile() -> URL? {
        let snapshot = ExportSnapshot(exportedAt: Date(), people: people, memories: memories, relationships: relationships)
        do {
            let data = try JSONEncoder().encode(snapshot)
            let exportsDirectory = persistenceDirectory().appendingPathComponent("exports", isDirectory: true)
            try FileManager.default.createDirectory(at: exportsDirectory, withIntermediateDirectories: true)
            let formatter = ISO8601DateFormatter()
            let stamp = formatter.string(from: Date()).replacingOccurrences(of: ":", with: "-")
            let fileURL = exportsDirectory.appendingPathComponent("family-legacy-snapshot-\(stamp).json")
            try data.write(to: fileURL, options: [.atomic])
            return fileURL
        } catch {
            return nil
        }
    }

    func createYearbookPDF() -> URL? {
        do {
            let exportsDirectory = persistenceDirectory().appendingPathComponent("exports", isDirectory: true)
            return try YearbookExporter.export(
                lifeStory: generateLifeStory(),
                people: people,
                memories: memories,
                destinationDirectory: exportsDirectory
            )
        } catch {
            return nil
        }
    }

    func createEncryptedVaultSnapshotFile(passphrase: String, familyID: String?) -> URL? {
        let normalizedPassphrase = passphrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedPassphrase.isEmpty else { return nil }

        let snapshot = ExportSnapshot(exportedAt: Date(), people: people, memories: memories, relationships: relationships)

        do {
            let plaintext = try JSONEncoder().encode(snapshot)
            let exportsDirectory = persistenceDirectory().appendingPathComponent("exports", isDirectory: true)
            try FileManager.default.createDirectory(at: exportsDirectory, withIntermediateDirectories: true)

            let keyMaterial = Data((normalizedPassphrase + ":" + (familyID ?? "local-family")).utf8)
            let digest = SHA256.hash(data: keyMaterial)
            let symmetricKey = SymmetricKey(data: Data(digest))
            let sealedBox = try AES.GCM.seal(plaintext, using: symmetricKey)
            guard let combined = sealedBox.combined else { return nil }

            let formatter = ISO8601DateFormatter()
            let stamp = formatter.string(from: Date()).replacingOccurrences(of: ":", with: "-")
            let fileURL = exportsDirectory.appendingPathComponent("family-legacy-encrypted-\(stamp).bin")
            try combined.write(to: fileURL, options: [.atomic])
            return fileURL
        } catch {
            return nil
        }
    }

    func scheduleWeeklySnapshotReminder() async -> Bool {
        let center = UNUserNotificationCenter.current()

        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            guard granted else { return false }

            center.removePendingNotificationRequests(withIdentifiers: ["familylegacy.snapshot.weekly"])

            let content = UNMutableNotificationContent()
            content.title = "Create a Family Vault Snapshot"
            content.body = "Protect your family history by exporting this week's backup."
            content.sound = .default

            var date = DateComponents()
            date.weekday = 1
            date.hour = 18
            let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
            let request = UNNotificationRequest(identifier: "familylegacy.snapshot.weekly", content: content, trigger: trigger)
            try await center.add(request)
            return true
        } catch {
            return false
        }
    }

    func simulateRestoreFromLatestSnapshot() -> Bool {
        let exportsDirectory = persistenceDirectory().appendingPathComponent("exports", isDirectory: true)
        guard let files = try? FileManager.default.contentsOfDirectory(at: exportsDirectory, includingPropertiesForKeys: [.contentModificationDateKey]), !files.isEmpty else {
            return false
        }

        let snapshots = files.filter { $0.lastPathComponent.hasPrefix("family-legacy-snapshot-") && $0.pathExtension == "json" }
        guard let latest = snapshots.max(by: { lhs, rhs in
            let leftDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rightDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return leftDate < rightDate
        }) else {
            return false
        }

        do {
            let data = try Data(contentsOf: latest)
            _ = try JSONDecoder().decode(ExportSnapshot.self, from: data)
            return true
        } catch {
            return false
        }
    }

    func connectCloud(email: String, password: String) async {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedEmail.isEmpty, !password.isEmpty else {
            cloudStatus = "Enter email and password to connect Firebase."
            return
        }

        await performCloudAction(fallback: "Unable to connect to Firebase.") {
            try await cloudService.signInOrCreate(email: trimmedEmail, password: password)
            cloudStatus = "Connected to Firebase as \(trimmedEmail)."
            cloudSignedInEmail = cloudService.signedInEmail
            await refreshCloudMetadata()
        }
    }

    func createCloudFamily(name: String) async {
        await performCloudAction(fallback: "Unable to create family.") {
            let family = try await cloudService.createFamily(name: name)
            activeCloudFamilyID = family.id
            cloudStatus = "Created family group \(family.name)."
            await refreshCloudMetadata()
        }
    }

    func switchCloudFamily(_ familyID: String) async {
        await performCloudAction(fallback: "Unable to switch family.") {
            try await cloudService.switchFamily(familyID: familyID)
            activeCloudFamilyID = familyID
            cloudStatus = "Switched active family."
            await refreshCloudMetadata()
        }
    }

    func createCloudInvite(email: String, role: FamilyRole) async {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedEmail.isEmpty else {
            cloudStatus = "Enter an invite email."
            return
        }

        await performCloudAction(fallback: "Unable to create invite.") {
            let invite = try await cloudService.createInvite(email: trimmedEmail, role: role)
            cloudStatus = "Invite \(invite.id) created for \(invite.email)."
            await refreshCloudMetadata()
        }
    }

    func acceptCloudInvite(code: String) async {
        let trimmedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedCode.isEmpty else {
            cloudStatus = "Enter an invite code."
            return
        }

        await performCloudAction(fallback: "Unable to accept invite.") {
            try await cloudService.acceptInvite(code: trimmedCode)
            cloudStatus = "Invite accepted."
            await refreshCloudMetadata()
        }
    }

    func revokeCloudInvite(code: String) async {
        let trimmedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedCode.isEmpty else {
            cloudStatus = "Missing invite code."
            return
        }

        await performCloudAction(fallback: "Unable to revoke invite.") {
            try await cloudService.revokeInvite(code: trimmedCode)
            cloudStatus = "Invite revoked."
            await refreshCloudMetadata()
        }
    }

    func copyCloudInviteCode(_ code: String) {
        let trimmedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedCode.isEmpty else {
            cloudStatus = "Missing invite code."
            return
        }

        UIPasteboard.general.string = trimmedCode
        cloudStatus = "Invite code copied to clipboard."
    }

    func pushCloud() async {
        activeCloudFamilyID = cloudService.activeFamilyID
        guard activeCloudFamilyID != nil else {
            cloudStatus = "Create or switch to a family before uploading."
            return
        }

        await performCloudAction(fallback: "Unable to upload family vault.") {
            let snapshot = CloudSnapshot(updatedAt: Date(), people: people, memories: memories, relationships: relationships)
            try await cloudService.upload(snapshot: snapshot)
            cloudStatus = "Uploaded family vault to Firebase."
        }
    }

    func pullCloud() async {
        activeCloudFamilyID = cloudService.activeFamilyID
        guard activeCloudFamilyID != nil else {
            cloudStatus = "Create or switch to a family before downloading."
            return
        }

        await performCloudAction(fallback: "Unable to download family vault.") {
            guard let snapshot = try await cloudService.download() else {
                cloudStatus = "No cloud vault found yet for this account."
                return
            }
            people = snapshot.people
            memories = snapshot.memories
            relationships = snapshot.relationships
            cloudStatus = "Downloaded family vault from Firebase."
        }
    }

    private func refreshCloudMetadata() async {
        do {
            cloudFamilies = try await cloudService.listFamilies()
            cloudInvites = try await cloudService.listInvites()
            activeCloudFamilyID = cloudService.activeFamilyID
            cloudSignedInEmail = cloudService.signedInEmail
            cloudUserID = cloudService.signedInUserID
        } catch {
            cloudStatus = cloudStatusMessage(for: error, fallback: "Unable to refresh Firebase account data.")
        }
    }

    private func performCloudAction(fallback: String, action: () async throws -> Void) async {
        isCloudBusy = true
        defer { isCloudBusy = false }

        do {
            try await action()
        } catch {
            cloudStatus = cloudStatusMessage(for: error, fallback: fallback)
        }
    }

    private func cloudStatusMessage(for error: Error, fallback: String) -> String {
        if let localizedError = error as? LocalizedError,
           let description = localizedError.errorDescription,
           !description.isEmpty {
            return description
        }

        return fallback
    }

    private func detectContradictions() -> [ContradictionAlert] {
        var grouped: [String: [LegacyMemory]] = [:]
        for memory in memories {
            let key = contradictionTopicKey(for: memory)
            grouped[key, default: []].append(memory)
        }

        var alerts: [ContradictionAlert] = []
        for (topic, bucket) in grouped {
            let years = Set(bucket.map { calendar.component(.year, from: $0.date) })
            if years.count >= 2 {
                let sortedYears = years.sorted().map(String.init).joined(separator: ", ")
                alerts.append(
                    ContradictionAlert(
                        topic: topic,
                        details: "Possible date conflict in \(topic): found years \(sortedYears).",
                        memoryIDs: bucket.map(\.id)
                    )
                )
            }
        }

        return alerts.sorted { $0.topic < $1.topic }
    }

    private func contradictionTopicKey(for memory: LegacyMemory) -> String {
        let tokens = tokenize(memory.title)
        if tokens.count >= 2 {
            return tokens.prefix(2).joined(separator: " ")
        }
        if let first = tokens.first {
            return first
        }
        return "general"
    }

    private func buildCuratorQueue() -> [String] {
        var items: [String] = []

        for alert in contradictionAlerts {
            items.append("Review conflict: \(alert.details)")
        }

        let lowContextMemories = memories.filter {
            ($0.indexedText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) &&
            $0.summary.count < 40
        }

        for memory in lowContextMemories.prefix(8) {
            items.append("Needs enrichment: \(memory.title) has limited searchable context.")
        }

        if items.isEmpty {
            items.append("No pending curator reviews. Canonical facts look consistent.")
        }

        return items
    }

    private func retrieveMemories(for query: String, limit: Int) -> [RetrievedMemory] {
        let tokens = tokenize(query)
        guard !tokens.isEmpty else { return [] }

        var scores: [UUID: Double] = [:]
        let totalCount = max(memories.count, 1)

        for token in tokens {
            let docsContainingToken = memories.filter { memory in
                let text = searchableText(for: memory)
                return text.contains(token)
            }.count

            let idf = log(Double(totalCount + 1) / Double(docsContainingToken + 1)) + 1.0

            for memory in memories {
                let title = memory.title.lowercased()
                let summary = memory.summary.lowercased()
                let indexed = (memory.indexedText ?? "").lowercased()

                var score = 0.0
                if title.contains(token) {
                    score += 2.4
                }
                if summary.contains(token) {
                    score += 1.6
                }
                if indexed.contains(token) {
                    score += 1.1
                }

                if score > 0 {
                    scores[memory.id, default: 0.0] += score * idf
                }
            }
        }

        let ranked = memories
            .compactMap { memory -> RetrievedMemory? in
                guard let score = scores[memory.id], score > 0 else { return nil }
                return RetrievedMemory(memory: memory, score: score)
            }
            .sorted { lhs, rhs in
                if lhs.score == rhs.score {
                    return lhs.memory.date > rhs.memory.date
                }
                return lhs.score > rhs.score
            }

        return Array(ranked.prefix(limit))
    }

    private func tokenize(_ text: String) -> [String] {
        let stopWords: Set<String> = [
            "the", "a", "an", "and", "or", "to", "of", "in", "on", "at", "from", "with", "was", "were", "is", "are", "did", "how", "what", "when", "where", "show", "me"
        ]
        let lowered = text.lowercased()
        let parts = lowered.components(separatedBy: CharacterSet.alphanumerics.inverted)
        return parts.filter { $0.count > 1 && !stopWords.contains($0) }
    }

    private func mediaSummaryLine() -> String {
        let photoCount = memories.filter { $0.type == .photo }.count
        let videoCount = memories.filter { $0.type == .video }.count
        let audioCount = memories.filter { $0.type == .audio }.count
        let storyCount = memories.filter { $0.type == .story }.count
        return "Current vault mix: \(photoCount) photos, \(videoCount) videos, \(audioCount) voice memories, and \(storyCount) written stories."
    }

    private func searchableText(for memory: LegacyMemory) -> String {
        "\(memory.title) \(memory.summary) \(memory.indexedText ?? "")".lowercased()
    }

    private func answerRelationshipQuestion(_ normalized: String) -> AnswerResult? {
        guard normalized.contains("who") else {
            return nil
        }

        guard let person = people.first(where: { normalized.contains($0.name.lowercased()) }) else {
            return nil
        }

        if normalized.contains("spouse") || normalized.contains("wife") || normalized.contains("husband") {
            let spouses = spouseIDs(of: person.id).compactMap { id in people.first(where: { $0.id == id })?.name }
            let answer = spouses.isEmpty ? "I couldn't find a spouse relationship for \(person.name) yet." : "\(person.name)'s spouse is \(spouses.joined(separator: ", "))."
            return AnswerResult(answer: answer, confidence: spouses.isEmpty ? 0.4 : 0.92, supportingMemories: [])
        }

        if normalized.contains("grandfather") || normalized.contains("grandmother") || normalized.contains("grandparent") {
            let grandparentNames = grandparentIDs(of: person.id).compactMap { id in people.first(where: { $0.id == id })?.name }
            let answer = grandparentNames.isEmpty ? "I couldn't find grandparent links for \(person.name) yet." : "\(person.name)'s grandparent(s): \(grandparentNames.joined(separator: ", "))."
            return AnswerResult(answer: answer, confidence: grandparentNames.isEmpty ? 0.4 : 0.9, supportingMemories: [])
        }

        if normalized.contains("father") || normalized.contains("mother") || normalized.contains("parent") {
            let parentNames = parentIDs(of: person.id).compactMap { id in people.first(where: { $0.id == id })?.name }
            let answer = parentNames.isEmpty ? "I couldn't find parent links for \(person.name) yet." : "\(person.name)'s parent(s): \(parentNames.joined(separator: ", "))."
            return AnswerResult(answer: answer, confidence: parentNames.isEmpty ? 0.4 : 0.9, supportingMemories: [])
        }

        if normalized.contains("child") || normalized.contains("children") {
            let childNames = childIDs(of: person.id).compactMap { id in people.first(where: { $0.id == id })?.name }
            let answer = childNames.isEmpty ? "I couldn't find child links for \(person.name) yet." : "\(person.name)'s child(ren): \(childNames.joined(separator: ", "))."
            return AnswerResult(answer: answer, confidence: childNames.isEmpty ? 0.4 : 0.9, supportingMemories: [])
        }

        return nil
    }

    private func parentIDs(of personID: UUID) -> [UUID] {
        relationships
            .filter { $0.type == .parent && $0.toPersonID == personID }
            .map(\.fromPersonID)
    }

    private func childIDs(of personID: UUID) -> [UUID] {
        relationships
            .filter { $0.type == .parent && $0.fromPersonID == personID }
            .map(\.toPersonID)
    }

    private func spouseIDs(of personID: UUID) -> [UUID] {
        relationships.compactMap { link in
            guard link.type == .spouse else { return nil }
            if link.fromPersonID == personID { return link.toPersonID }
            if link.toPersonID == personID { return link.fromPersonID }
            return nil
        }
    }

    private func grandparentIDs(of personID: UUID) -> [UUID] {
        let parents = parentIDs(of: personID)
        let grandparents = parents.flatMap { parentIDs(of: $0) }
        return Array(Set(grandparents))
    }

    private func extractYear(from text: String) -> Int? {
        let pattern = #"\b(19\d{2}|20\d{2})\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              let matchedRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return Int(text[matchedRange])
    }

    private func seed() {
        people = [
            Person(
                name: "Grandpa Robert",
                birthYear: 1948,
                biography: "Loved restoring old cars, telling stories at Sunday dinner, and recording voice notes about family history."
            ),
            Person(
                name: "Grandma Elaine",
                birthYear: 1950,
                biography: "Known for handwritten letters, family recipes, and collecting photos from every major reunion."
            ),
            Person(
                name: "David Johnson",
                birthYear: 1974,
                biography: "Son of Robert and Elaine, known for preserving family letters and holiday videos."
            ),
            Person(
                name: "Emma Johnson",
                birthYear: 1976,
                biography: "Married into the family and documented most reunions with photos."
            ),
            Person(
                name: "Sarah Johnson",
                birthYear: 2004,
                biography: "Granddaughter who records voice notes and interviews elders for the vault."
            )
        ]

        let byName = Dictionary(uniqueKeysWithValues: people.map { ($0.name, $0.id) })
        relationships = [
            RelationshipLink(fromPersonID: byName["Grandpa Robert"]!, toPersonID: byName["Grandma Elaine"]!, type: .spouse),
            RelationshipLink(fromPersonID: byName["Grandpa Robert"]!, toPersonID: byName["David Johnson"]!, type: .parent),
            RelationshipLink(fromPersonID: byName["Grandma Elaine"]!, toPersonID: byName["David Johnson"]!, type: .parent),
            RelationshipLink(fromPersonID: byName["David Johnson"]!, toPersonID: byName["Emma Johnson"]!, type: .spouse),
            RelationshipLink(fromPersonID: byName["David Johnson"]!, toPersonID: byName["Sarah Johnson"]!, type: .parent),
            RelationshipLink(fromPersonID: byName["Emma Johnson"]!, toPersonID: byName["Sarah Johnson"]!, type: .parent)
        ]

        memories = [
            LegacyMemory(
                title: "First Job Story",
                summary: "Grandpa said his first job was delivering newspapers at dawn when he was 13.",
                type: .story,
                date: date(year: 1961, month: 6, day: 10)
            ),
            LegacyMemory(
                title: "Mechanic Shop Photo",
                summary: "A photo of Grandpa at his first mechanic apprenticeship.",
                type: .photo,
                date: date(year: 1966, month: 4, day: 5)
            ),
            LegacyMemory(
                title: "How They Met",
                summary: "Grandma's voice recording about meeting Grandpa at a church dance in 1969.",
                type: .audio,
                date: date(year: 1969, month: 11, day: 2)
            ),
            LegacyMemory(
                title: "Family Reunion 2025",
                summary: "Video clips and photos from the July 2025 family reunion.",
                type: .video,
                date: date(year: 2025, month: 7, day: 15)
            ),
            LegacyMemory(
                title: "Anniversary Letter",
                summary: "Scanned letter describing early married life and milestones.",
                type: .story,
                date: date(year: 1975, month: 8, day: 30)
            )
        ]
    }

    private func loadFromDisk() -> Bool {
        do {
            let data = try Data(contentsOf: persistenceURL())
            let decoded = try JSONDecoder().decode(PersistedState.self, from: data)
            people = decoded.people
            memories = decoded.memories
            relationships = decoded.relationships ?? []
            return true
        } catch {
            return false
        }
    }

    private func saveToDisk() {
        do {
            let state = PersistedState(people: people, memories: memories, relationships: relationships)
            let encoded = try JSONEncoder().encode(state)
            try FileManager.default.createDirectory(at: persistenceDirectory(), withIntermediateDirectories: true)
            try encoded.write(to: persistenceURL(), options: [.atomic])
        } catch {
            assertionFailure("Failed to save family legacy data: \(error)")
        }
    }

    private func importAttachment(_ input: AttachmentInput) throws -> (fileName: String, fileURL: URL, detectedType: MemoryType?) {
        let fileManager = FileManager.default
        let mediaDirectory = mediaDirectoryURL()
        try fileManager.createDirectory(at: mediaDirectory, withIntermediateDirectories: true)

        switch input {
        case .data(let data, let suggestedExtension):
            let fileExtension = normalizedFileExtension(suggestedExtension) ?? "bin"
            let fileName = "\(UUID().uuidString).\(fileExtension)"
            let destinationURL = mediaDirectory.appendingPathComponent(fileName)
            try data.write(to: destinationURL, options: [.atomic])
            return (fileName: fileName, fileURL: destinationURL, detectedType: memoryType(forExtension: fileExtension))

        case .fileURL(let sourceURL):
            let didStartAccess = sourceURL.startAccessingSecurityScopedResource()
            defer {
                if didStartAccess {
                    sourceURL.stopAccessingSecurityScopedResource()
                }
            }

            let fileExtension = normalizedFileExtension(sourceURL.pathExtension) ?? "bin"
            let fileName = "\(UUID().uuidString).\(fileExtension)"
            let destinationURL = mediaDirectory.appendingPathComponent(fileName)

            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            try fileManager.copyItem(at: sourceURL, to: destinationURL)

            return (fileName: fileName, fileURL: destinationURL, detectedType: memoryType(forExtension: fileExtension))
        }
    }

    private func extractIndexedText(from fileURL: URL, memoryType: MemoryType) async -> String? {
        switch memoryType {
        case .photo:
            let recognized = await recognizeTextInImage(fileURL: fileURL)
            return appendExtractedMetadata(from: recognized)
        case .story:
            if let plainText = try? String(contentsOf: fileURL, encoding: .utf8) {
                return appendExtractedMetadata(from: plainText.prefix(4000).description)
            }
            return nil
        case .audio:
            let transcript = await transcribeAudio(at: fileURL)
            return appendExtractedMetadata(from: transcript)
        case .video:
            let transcript = await transcribeVideo(at: fileURL)
            return appendExtractedMetadata(from: transcript)
        }
    }

    private func transcribeVideo(at fileURL: URL) async -> String? {
        guard let extractedAudioURL = await extractAudioTrack(from: fileURL) else {
            return nil
        }
        defer {
            try? FileManager.default.removeItem(at: extractedAudioURL)
        }
        return await transcribeAudio(at: extractedAudioURL)
    }

    private func extractAudioTrack(from videoURL: URL) async -> URL? {
        let asset = AVURLAsset(url: videoURL)
        guard let audioTrack = try? await asset.loadTracks(withMediaType: .audio).first else {
            return nil
        }

        guard let compositionTrack = AVMutableComposition().addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            return nil
        }

        let duration: CMTime
        do {
            duration = try await asset.load(.duration)
        } catch {
            return nil
        }

        do {
            try compositionTrack.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: audioTrack, at: .zero)
        } catch {
            return nil
        }

        let composition = AVMutableComposition()
        guard let targetTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            return nil
        }

        do {
            try targetTrack.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: compositionTrack, at: .zero)
        } catch {
            return nil
        }

        guard let exportSession = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetAppleM4A) else {
            return nil
        }

        let outputURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).m4a")

        do {
            try await exportSession.export(to: outputURL, as: .m4a)
            return outputURL
        } catch {
            return nil
        }
    }

    private func transcribeAudio(at fileURL: URL) async -> String? {
        let authorization = await requestSpeechAuthorization()
        guard authorization == .authorized else {
            return nil
        }

        guard let speechRecognizer, speechRecognizer.isAvailable else {
            return nil
        }

        let request = SFSpeechURLRecognitionRequest(url: fileURL)
        request.shouldReportPartialResults = false
        request.requiresOnDeviceRecognition = false
        if #available(iOS 16.0, *) {
            request.addsPunctuation = true
        }

        return await withCheckedContinuation { continuation in
            var didResume = false
            var recognitionTask: SFSpeechRecognitionTask?
            recognitionTask = speechRecognizer.recognitionTask(with: request) { result, error in
                if let result, result.isFinal, !didResume {
                    didResume = true
                    let transcript = String(result.bestTranscription.formattedString.prefix(4000))
                    continuation.resume(returning: self.segmentedTranscript(from: transcript))
                    recognitionTask?.cancel()
                    return
                }

                if error != nil, !didResume {
                    didResume = true
                    continuation.resume(returning: nil)
                    recognitionTask?.cancel()
                }
            }
        }
    }

    private func segmentedTranscript(from transcript: String) -> String {
        let pieces = transcript
            .components(separatedBy: CharacterSet(charactersIn: ".!?"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !pieces.isEmpty else { return transcript }

        let segmented = pieces.enumerated().map { index, part in
            let speaker = (index % 2 == 0) ? "Speaker A" : "Speaker B"
            return "[\(speaker)] \(part)"
        }

        return String(segmented.joined(separator: "\n").prefix(4000))
    }

    private func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    private func recognizeTextInImage(fileURL: URL) async -> String? {
        let processedURL = preprocessImageForOCR(fileURL: fileURL)

        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: nil)
                    return
                }

                let lines = observations
                    .compactMap { $0.topCandidates(1).first?.string }
                    .filter { !$0.isEmpty }
                let joined = lines.joined(separator: " ")
                continuation.resume(returning: joined.isEmpty ? nil : String(joined.prefix(4000)))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            DispatchQueue.global(qos: .userInitiated).async {
                let handler = VNImageRequestHandler(url: processedURL ?? fileURL)
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func preprocessImageForOCR(fileURL: URL) -> URL? {
        guard let ciImage = CIImage(contentsOf: fileURL) else { return nil }

        let context = CIContext()
        let filter = CIFilter.colorControls()
        filter.inputImage = ciImage
        filter.contrast = 1.35
        filter.brightness = 0.05
        filter.saturation = 0.0

        guard let output = filter.outputImage,
              let cgImage = context.createCGImage(output, from: output.extent) else {
            return nil
        }

        let rendered = UIImage(cgImage: cgImage)
        guard let jpeg = rendered.jpegData(compressionQuality: 0.85) else { return nil }

        let outputURL = FileManager.default.temporaryDirectory.appendingPathComponent("ocr-preprocessed-\(UUID().uuidString).jpg")
        do {
            try jpeg.write(to: outputURL, options: [.atomic])
            return outputURL
        } catch {
            return nil
        }
    }

    private func appendExtractedMetadata(from text: String?) -> String? {
        guard let text, !text.isEmpty else { return nil }

        let detectorTypes = NSTextCheckingResult.CheckingType.date.rawValue | NSTextCheckingResult.CheckingType.address.rawValue
        guard let detector = try? NSDataDetector(types: detectorTypes) else {
            return text
        }

        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = detector.matches(in: text, options: [], range: range)

        let formatter = DateFormatter()
        formatter.dateStyle = .medium

        var dates: [String] = []
        var places: [String] = []

        for match in matches {
            if let date = match.date {
                dates.append(formatter.string(from: date))
            }
            if let components = match.addressComponents {
                let place = components.values.joined(separator: ", ")
                if !place.isEmpty {
                    places.append(place)
                }
            }
        }

        let uniqueDates = Array(Set(dates)).sorted()
        let uniquePlaces = Array(Set(places)).sorted()
        if uniqueDates.isEmpty && uniquePlaces.isEmpty {
            return text
        }

        var metadata: [String] = []
        if !uniqueDates.isEmpty {
            metadata.append("dates: \(uniqueDates.joined(separator: "; "))")
        }
        if !uniquePlaces.isEmpty {
            metadata.append("locations: \(uniquePlaces.joined(separator: "; "))")
        }

        return String((text + "\n\n[metadata] " + metadata.joined(separator: " | ")).prefix(4000))
    }

    private func memoryType(forExtension fileExtension: String) -> MemoryType? {
        guard let utType = UTType(filenameExtension: fileExtension) else {
            return nil
        }
        if utType.conforms(to: .image) {
            return .photo
        }
        if utType.conforms(to: .movie) {
            return .video
        }
        if utType.conforms(to: .audio) {
            return .audio
        }
        return .story
    }

    private func normalizedFileExtension(_ ext: String?) -> String? {
        guard let ext else { return nil }
        let trimmed = ext.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ".", with: "")
        return trimmed.isEmpty ? nil : trimmed.lowercased()
    }

    private func persistenceDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("FamilyLegacyAI", isDirectory: true)
    }

    private func persistenceURL() -> URL {
        persistenceDirectory().appendingPathComponent("legacy_state.json")
    }

    private func mediaDirectoryURL() -> URL {
        persistenceDirectory().appendingPathComponent("media", isDirectory: true)
    }

    private func date(year: Int, month: Int, day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        return calendar.date(from: components) ?? Date()
    }
}

#Preview {
    ContentView()
}
