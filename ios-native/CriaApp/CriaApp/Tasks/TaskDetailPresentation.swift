import CriaKit
import Observation
import PhotosUI
import QuickLook
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import UniformTypeIdentifiers

/// What the task detail sections present, and the failures they report. TaskDetailView owns it and attaches every
/// sheet, dialog and alert outside the Form: a modifier on a lazily created Form row stops working once that row
/// scrolls off screen.
@MainActor @Observable
final class TaskDetailPresentation {
    var composingComment = false
    var editingComment: CommentRecord?
    /// The comment a reply quotes, while its composer is open.
    var replyingTo: CommentRecord?
    /// The server id of a comment to scroll to (a quote's jump arrow). Cleared once scrolled.
    var jumpToComment: Int?
    var deletingComment: CommentRecord?
    var choosingPhoto = false
    var photo: PhotosPickerItem?
    var choosingFile = false
    var takingPhoto = false
    var preview: URL?
    var deletingAttachment: AttachmentRecord?
    var attachmentError: String?
    var addingRelation = false
    var suggestingSubtasks = false
    /// Titles of the subtasks there when suggestions were asked for, so the model's repeats are dropped.
    var existingSubtasks: [String] = []
    var assigning = false
    var addingRelativeReminder = false
    /// The time the "Custom…" reminder sheet opens on, while it is up.
    var customReminderStart: Date?
    /// A short confirmation ("Link copied") shown over the screen for a moment.
    var notice: String?
    /// The user picked in the assign sheet, saved once the sheet has gone.
    var pickedAssignee: UserResponse?
    var failure: String?
    /// Counts comment and attachment deletes, for the warning haptic.
    var deletions = 0

    /// True while the optional at `keyPath` holds a value; setting false clears it.
    func isSet<Value>(_ keyPath: ReferenceWritableKeyPath<TaskDetailPresentation, Value?>) -> Binding<Bool> {
        Binding(get: { self[keyPath: keyPath] != nil }, set: { if !$0 { self[keyPath: keyPath] = nil } })
    }

    /// Puts the address on the clipboard and confirms it with a haptic, a spoken announcement and a brief notice.
    func copyLink(_ url: URL, notice message: String = "Link copied") {
        copyText(url.absoluteString, notice: message)
    }

    func copyText(_ text: String, notice message: String) {
        Pasteboard.copy(text)
        Haptics.success()
        notice = message
        PlatformApp.announce(message)
    }

    /// Subscribes to or unsubscribes from the task. Online only, so a failure is reported and nothing changes.
    func toggleSubscription(_ task: TaskRecord, services: AppServices) {
        let subscribe = !task.isSubscribed
        Task { [weak self] in
            do {
                try await services.setTaskSubscribed(localId: task.localId, subscribed: subscribe)
                self?.notice = subscribe ? "Subscribed" : "Unsubscribed"
            } catch {
                self?.failure = "Could not change the subscription. It needs a connection and a synced task."
            }
        }
    }

    /// False (with the error shown) when `work` failed.
    @discardableResult
    func attempt(_ work: () throws -> Void) -> Bool {
        do {
            try work()
            return true
        } catch {
            failure = ErrorMessage.text(for: error)
            return false
        }
    }
}

/// The live lists of the task detail sections. Observed from TaskDetailView itself, not from a row, so they keep
/// updating whichever rows are on screen.
@MainActor
final class TaskDetailFeeds {
    let comments: LiveValue<[CommentRecord]>
    let attachments: LiveValue<[AttachmentRecord]>
    let relations: LiveValue<[RelationRecord]>
    let reminders: LiveValue<[ReminderRecord]>
    let assignees: LiveValue<[AssigneeRecord]>

    init(store: CriaStore, taskLocalId: String) {
        comments = LiveValue(initial: []) {
            observeStore(store, kinds: [.comments]) { reading in try reading.comments(forTask: taskLocalId) }
        }
        attachments = LiveValue(initial: []) {
            observeStore(store, kinds: [.tasks, .outbox]) { reading in try reading.attachments(forTask: taskLocalId) }
        }
        relations = LiveValue(initial: []) {
            observeStore(store, kinds: [.tasks]) { reading in try reading.relations(forTask: taskLocalId) }
        }
        reminders = LiveValue(initial: []) {
            observeStore(store, kinds: [.tasks]) { reading in try reading.reminders(forTask: taskLocalId) }
        }
        assignees = LiveValue(initial: []) {
            observeStore(store, kinds: [.tasks]) { reading in try reading.assignees(forTask: taskLocalId) }
        }
    }
}

/// Sheets, pickers and covers of the task detail sections.
struct TaskDetailSheets: ViewModifier {
    let services: AppServices
    let taskLocalId: String
    @Bindable var state: TaskDetailPresentation

    private var actions: AttachmentActions {
        AttachmentActions(services: services, taskLocalId: taskLocalId, state: state)
    }

    /// Who is assigned now, so the search marks them.
    let assigned: Set<Int>

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $state.composingComment) {
                CommentComposerSheet(
                    services: services, taskLocalId: taskLocalId, title: "New comment", initialHTML: ""
                ) { html in
                    _ = try services.store.createComment(taskLocalId: taskLocalId, comment: html)
                }
            }
            .sheet(item: $state.replyingTo) { replySheet($0) }
            .sheet(item: $state.editingComment) { comment in
                CommentComposerSheet(
                    services: services, taskLocalId: taskLocalId, title: "Edit comment", initialHTML: comment.comment
                ) { html in
                    try services.store.updateComment(localId: comment.localId, comment: html)
                }
            }
            .sheet(isPresented: $state.addingRelativeReminder) {
                RelativeReminderSheet(services: services, taskLocalId: taskLocalId)
            }
            .sheet(isPresented: state.isSet(\.customReminderStart)) {
                FixedReminderSheet(services: services, taskLocalId: taskLocalId, old: nil, start: state.customReminderStart)
            }
            .sheet(isPresented: $state.addingRelation) {
                RelationPickerSheet(services: services, taskLocalId: taskLocalId)
            }
            .sheet(isPresented: $state.suggestingSubtasks) {
                SubtaskSuggestionsSheet(services: services, taskLocalId: taskLocalId, existing: state.existingSubtasks)
            }
            .sheet(isPresented: $state.assigning, onDismiss: assignPicked) {
                AssigneePickerSheet(services: services, taskLocalId: taskLocalId, assigned: assigned) { state.pickedAssignee = $0 }
            }
            .photosPicker(isPresented: $state.choosingPhoto, selection: $state.photo, matching: .images)
            .onChange(of: state.photo) { _, item in
                guard let item else { return }
                let actions = actions
                Task { await actions.attachPhoto(item) }
            }
            .fileImporter(isPresented: $state.choosingFile, allowedContentTypes: [.item]) { result in
                if case .success(let url) = result { actions.attachFile(url) }
            }
            .fullScreenCover(isPresented: $state.takingPhoto) {
                CameraPicker { data in
                    actions.queue(name: "camera-\(Int(Date().timeIntervalSince1970)).jpg", mime: "image/jpeg", data: data)
                }
                .ignoresSafeArea()
            }
            .quickLookPreview($state.preview)
    }

    /// A reply: the composer with the parent quoted above it; the quote goes in front of the text on send.
    private func replySheet(_ parent: CommentRecord) -> some View {
        CommentComposerSheet(
            services: services, taskLocalId: taskLocalId, title: "Reply", initialHTML: "",
            quote: CommentComposerQuote(author: parent.authorName ?? "You", html: parent.comment)
        ) { html in
            let reply = CommentQuote.reply(quoting: parent.comment, commentId: parent.serverId, body: html)
            _ = try services.store.createComment(taskLocalId: taskLocalId, comment: reply)
        }
    }

    /// After the sheet has gone, so a failure can show in the screen's alert.
    private func assignPicked() {
        guard let user = state.pickedAssignee else { return }
        state.pickedAssignee = nil
        state.attempt { try services.store.addAssignee(taskLocalId: taskLocalId, userId: user.id, username: user.username) }
    }
}

/// Comment and attachment delete confirmations and the shared error alert of the task detail screen. Centred alerts, not confirmation
/// dialogs: on iOS 26 a dialog is a popover anchored to the view it hangs off, which here is the whole screen.
struct TaskDetailDialogs: ViewModifier {
    let services: AppServices
    let taskLocalId: String
    @Bindable var state: TaskDetailPresentation

    func body(content: Content) -> some View {
        content
            .alert("Delete this comment?", isPresented: state.isSet(\.deletingComment), presenting: state.deletingComment) { comment in
                Button("Delete", role: .destructive) {
                    state.attempt {
                        try services.store.deleteComment(localId: comment.localId)
                        state.deletions += 1
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert(
                "Delete this attachment?", isPresented: state.isSet(\.deletingAttachment), presenting: state.deletingAttachment
            ) { attachment in
                Button("Delete", role: .destructive) {
                    AttachmentActions(services: services, taskLocalId: taskLocalId, state: state).remove(attachment)
                }
                Button("Cancel", role: .cancel) {}
            } message: { attachment in
                Text(attachment.fileName)
            }
            .sensoryFeedback(.warning, trigger: state.deletions)
            .errorHaptic(state.failure)
            .alert("Could not save", isPresented: state.isSet(\.failure)) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(state.failure ?? "")
            }
    }
}
