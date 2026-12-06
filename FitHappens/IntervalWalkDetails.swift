import FitHappensCore
import SwiftUI

struct IntervalWalkDetails: View {
  var walk: IntervalWalkOverview

  var body: some View {
    Text(walk.name)
      .font(.headline)
    Text(walk.planText)
      .foregroundStyle(.secondary)
    Text(walk.totalMinutesText)
    if let notes = walk.notes {
      Text(notes)
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
  }
}
