// DictusApp/Views/ActiveModelCard.swift
// Home's "Active model" card: the engine that dictates now, with its size and a check mark.
import SwiftUI
import DictusCore

/// The model's name and size, or Apple's engine and what it says instead of a size.
///
/// On an iPhone it takes one line (#1440). Its texts are never cut: when they do not fit side
/// by side (a long name, a longer language, larger text), the name goes to a second line, and
/// when even that is too wide, everything stacks and wraps as it does on an iPad.
struct ActiveModelCard: View {
    let name: Text
    let detail: Text?
    /// `HomeCardsLayout.isCompact`: false is the three-line card an iPad keeps.
    let isCompact: Bool

    var body: some View {
        Group {
            if isCompact {
                // `lineLimit(1)` cuts nothing here: `ViewThatFits` compares each row's full
                // width with the card's, and only draws a row that fits whole.
                ViewThatFits(in: .horizontal) {
                    oneLine
                    twoLines
                    stacked
                }
            } else {
                stacked
            }
        }
        .dictusGlass()
    }

    private var oneLine: some View {
        HStack(spacing: 8) {
            label
            title
            Spacer(minLength: 0)
            detailLine
            checkmark(.title3)
        }
        .lineLimit(1)
        .padding(.horizontal)
        .padding(.vertical, 12)
    }

    private var twoLines: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    label
                    Spacer(minLength: 0)
                    detailLine
                }
                title
            }
            checkmark(.title3)
        }
        .lineLimit(1)
        .padding(.horizontal)
        .padding(.vertical, 12)
    }

    private var stacked: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                label
                title
                detailLine
            }
            Spacer()
            checkmark(.title2)
        }
        .padding()
    }

    private var label: some View {
        Text("Active model")
            .font(.dictusCaption)
            .foregroundColor(.secondary)
    }

    private var title: some View {
        name.font(.dictusSubheading)
    }

    private var detailLine: some View {
        detail
            .font(.dictusCaption)
            .foregroundColor(.secondary)
    }

    private func checkmark(_ font: Font) -> some View {
        Image(systemName: "checkmark.circle.fill")
            .font(font)
            .foregroundColor(.dictusSuccess)
    }
}
