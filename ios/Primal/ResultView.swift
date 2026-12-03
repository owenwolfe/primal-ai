import SwiftUI

struct ResultView: View {
    let result: Evaluation

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PrimalPanel(
                title: result.status == "complete" ? "LABEL REPORT" : "INCOMPLETE MATCH",
                icon: "doc.text"
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(result.title)
                        .font(PrimalStyle.heading)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("resultTitle")
                    Text(summary)
                    Text("Rules: \(result.rulesVersion)")
                        .font(PrimalStyle.utility)
                        .foregroundStyle(PrimalStyle.muted)
                }
            }

            PrimalPanel(title: "INGREDIENT FINDINGS", icon: "list.bullet") {
                VStack(spacing: 0) {
                    ForEach(result.findings) { finding in
                        DisclosureGroup {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(finding.explanation)
                                Text(finding.basis == "preference" ? "Basis: draft product preference" : "Basis: no matching rule")
                                    .font(PrimalStyle.small)
                                    .foregroundStyle(PrimalStyle.muted)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.bottom, 12)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(finding.label).font(PrimalStyle.button)
                                    Text(finding.categoryTitle)
                                        .font(PrimalStyle.small)
                                        .foregroundStyle(PrimalStyle.muted)
                                }
                            } icon: {
                                Image(systemName: finding.isAligned ? "checkmark.square" : "questionmark.square")
                                    .accessibilityHidden(true)
                            }
                            .padding(.vertical, 9)
                            .frame(minHeight: 44)
                        }
                        if finding.id != result.findings.last?.id {
                            Rectangle().fill(PrimalStyle.rule).frame(height: 1)
                        }
                    }
                }
            }

            PrimalPanel(title: "ABOUT THE REPORT", icon: "info.square") {
                VStack(alignment: .leading, spacing: 10) {
                    DisclosureGroup("How this result works") {
                        Text(result.methodology).padding(.vertical, 10)
                    }
                    Text(result.notice)
                        .font(PrimalStyle.small)
                        .foregroundStyle(PrimalStyle.muted)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var summary: String {
        if result.status != "complete" {
            return "\(result.unmatchedIngredients.count) ingredient(s) need a closer look. We’ve held back the overall rating. Check the text and review the unmatched ingredients below."
        }
        if result.rating == "aligned" {
            return "Every ingredient matched a whole food or kitchen staple in the draft model. Quantities and nutrition aren’t assessed."
        }
        if result.rating == "review" {
            return "The draft model found an added sweetener or additive to review. Tap each ingredient to understand why it was highlighted."
        }
        return "This result uses an unfamiliar rating. Review the ingredient findings and methodology below."
    }
}
