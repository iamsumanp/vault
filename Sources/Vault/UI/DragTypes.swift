import Foundation
import UniformTypeIdentifiers
import AppKit

extension UTType {
    /// In-process identifier used so the panel can distinguish internal row reorder
    /// from an external file URL drop coming from Finder/another app.
    static let vaultItemID = UTType(exportedAs: "com.iamsumanp.vault.item-id")

    /// Marker attached to drags originating from inside the panel (Browse rows,
    /// nested children, Spotlight hits) so the pinned-area drop zone can reject
    /// them — dragging a panel row back into the panel shouldn't pin it.
    static let vaultPanelSource = UTType(exportedAs: "com.iamsumanp.vault.panel-source")
}

enum DragKind { case file, folder }

/// Build an item provider that:
///   • exposes the underlying file URL so a row can be dragged OUT into Finder,
///     Slack, Mail, etc. (standard file drag-out behavior)
///   • additionally registers a private data type with the pinned-item id so
///     internal drop targets in the panel can resolve it for reorder/swap.
@MainActor
func makeRowItemProvider(item: PinnedItem) -> NSItemProvider {
    // NSItemProvider(contentsOf:) detects the file's UTI and registers the
    // representations Finder/Mail/Slack expect, so dragging the row OUT
    // performs a normal file drag.
    let provider = NSItemProvider(contentsOf: item.url) ?? NSItemProvider()

    // Internal — used by sibling rows to perform reorder.
    let id = item.id
    provider.registerDataRepresentation(
        forTypeIdentifier: UTType.vaultItemID.identifier,
        visibility: .ownProcess
    ) { completion in
        completion(Data(id.utf8), nil)
        return nil
    }

    provider.suggestedName = item.name
    return provider
}

/// Item provider for rows that aren't pinned items (Browse / nested children /
/// Spotlight hits). Drags out to Finder/Mail/Slack normally, but carries a
/// `vaultPanelSource` marker so the panel's pinned-area drop zone can reject
/// it — the user dragging a Browse row back into the panel shouldn't pin.
@MainActor
func makePanelSourceProvider(url: URL) -> NSItemProvider {
    let provider = NSItemProvider(contentsOf: url) ?? NSItemProvider()
    provider.registerDataRepresentation(
        forTypeIdentifier: UTType.vaultPanelSource.identifier,
        visibility: .ownProcess
    ) { completion in
        completion(Data(), nil)
        return nil
    }
    return provider
}
