// DictusApp/Views/ModelCardTitle.swift
// A model's name with its engine and « Recommended » badges.
import DictusCore
import SwiftUI

/// The first line of a model card.
struct ModelCardTitle: View {
    let name: String
    /// The engine's short code ("WK", "PK").
    let engine: String
    let isRecommended: Bool

    /// Puts the badges under the name when they do not fit beside it (#1348): in a 300 pt grid
    /// card, « Parakeet v3 PK Recommandé » does not fit beside the corner buttons.
    /// Off everywhere else, so an iPhone card keeps its layout.
    var stacksWhenNarrow = false

    var body: some View {
        if stacksWhenNarrow {
            // `ViewThatFits` takes the first layout whose one-line width fits, else the last.
            ViewThatFits(in: .horizontal) {
                oneLine
                VStack(alignment: .leading, spacing: 4) {
                    nameText
                    HStack(spacing: 6) { badges }
                }
            }
        } else {
            oneLine
        }
    }

    private var oneLine: some View {
        HStack(spacing: 6) {
            nameText
            badges
        }
    }

    private var nameText: some View {
        Text(name)
            .font(.dictusSubheading)
    }

    @ViewBuilder
    private var badges: some View {
        // Engine badge pill (e.g. "WK" or "PK")
        Text(engine)
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.dictusAccentSurface)
            .foregroundColor(.dictusOnAccent)
            .cornerRadius(4)

        if isRecommended {
            Text("Recommended")
                .font(.caption2.bold())
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.dictusAccent.opacity(0.15))
                .foregroundColor(.dictusAccent)
                .cornerRadius(4)
        }
    }
}
