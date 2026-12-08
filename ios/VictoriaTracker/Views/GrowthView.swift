import Charts
import SwiftUI

private struct ReferenceCurvePoint: Identifiable {
  let day: Int
  let label: String
  let weight: Double
  var id: String { "\(label)-\(day)" }
}
private struct WeightPoint: Identifiable {
  let event: BabyEvent
  let day: Int
  let weight: Double
  var id: UUID { event.id }
}
struct GrowthView: View {
  @Bindable var model: AppModel
  @State private var reference: GrowthReference?
  @State private var referenceKey = ""
  @State private var range = 24
  @State private var selectedMonth: Double?
  @State private var recording = false
  @State private var editing: BabyEvent?
  @State private var profile = false
  @State private var showingHeight = false
  var body: some View {
    Group {
      if let child = model.child {
        Group {
          if showingHeight {
            HeightGrowthView(model: model, child: child, showingHeight: $showingHeight)
              .id("\(child.id)-\(child.profileVersion ?? 1)")
          } else {
            content(child)
          }
        }
          .task(id: "\(child.id)-\(child.profileVersion ?? 1)") {
            referenceKey = "\(child.id)-\(child.profileVersion ?? 1)"
            reference =
              canUseReference(child)
              ? try? GrowthReference.load(sex: child.growthReferenceSex ?? "") : nil
          }
          .sheet(isPresented: $recording) {
            RecordView(model: model, child: child, initialKind: "weight")
          }
          .sheet(item: $editing) { event in EditCareView(model: model, child: child, event: event) }
          .sheet(isPresented: $profile) { ChildProfileView(model: model, existing: child) }
      } else {
        BabySelectionPrompt(model: model)
      }
    }.navigationTitle("Growth")
  }
  private func canUseReference(_ c: Child) -> Bool {
    c.dateOfBirth != nil && c.growthReferenceConfirmed == true && c.wasPremature == false
      && ["female", "male"].contains(c.growthReferenceSex ?? "")
  }
  private func dateString(_ e: BabyEvent) -> String {
    e.measurementDate ?? CalendarDate.string(e.occurredAt)
  }
  private func points(_ c: Child) -> [WeightPoint] {
    guard let birth = c.dateOfBirth else { return [] }
    return model.weights.compactMap { e in
      guard let w = e.weightKG, let d = CalendarDate.days(from: birth, to: dateString(e)) else {
        return nil
      }
      return WeightPoint(event: e, day: d, weight: w)
    }
  }
  private func percentile(_ e: BabyEvent, child: Child) -> Double? {
    guard canUseReference(child), referenceKey == "\(child.id)-\(child.profileVersion ?? 1)",
      let b = child.dateOfBirth, let d = CalendarDate.days(from: b, to: dateString(e)),
      let w = e.weightKG
    else { return nil }
    return reference?.parameters(day: d)?.percentile(weight: w)
  }
  private func content(_ child: Child) -> some View {
    List {
      growthMetricPicker($showingHeight)
      Section(child.name) {
        Button("Record weight", systemImage: "plus.circle") { recording = true }
        Button("Growth profile", systemImage: "person.crop.circle") { profile = true }
        if !canUseReference(child) {
          Text(
            child.wasPremature == true
              ? "Measurements are saved here. Percentiles need a supported reference and age approach for premature babies."
              : "Add a birth date, choose a WHO chart and complete the birth profile to show percentile curves."
          )
          .font(.footnote).foregroundStyle(.secondary)
        } else if reference == nil {
          Text("The growth reference couldn’t be loaded. Measurements remain available.").font(
            .footnote
          ).foregroundStyle(.secondary)
        }
      }
      if child.dateOfBirth != nil {
        Section("Weight over time") {
          VStack(alignment: .leading, spacing: 6) {
            Picker("Age from birth", selection: $range) {
              Text("Birth–6 mo").tag(6)
              Text("Birth–2 yr").tag(24)
              Text("Birth–5 yr").tag(60)
            }.pickerStyle(.segmented)
            Text("Baby’s age from birth")
              .font(.caption).foregroundStyle(.secondary)
          }
          weightChart(child)
          if let selectedMonth,
            let nearest = points(child).filter({ $0.day <= dayLimit }).min(by: {
              abs(Double($0.day) / 30.4375 - selectedMonth)
                < abs(Double($1.day) / 30.4375 - selectedMonth)
            })
          {
            Text(
              "\(nearest.weight.formatted()) kg · \(CalendarDate.localDate(dateString(nearest.event))?.formatted(date:.abbreviated,time:.omitted) ?? dateString(nearest.event))"
            ).font(.caption)
          }
          Text(
            "WHO weight-for-age reference · age in months. Points are recorded measurements; curves are reference percentiles, not targets."
          ).font(.caption).foregroundStyle(.secondary)
          if model.weights.count == 1 {
            Text(
              "One measurement is a starting point. A trajectory appears as more measurements are recorded."
            ).font(.footnote).foregroundStyle(.secondary)
          }
          if points(child).contains(where: { $0.day > 1856 }) {
            Text(
              "Some measurements are beyond this WHO reference’s age range; they remain in the list below."
            ).font(.footnote).foregroundStyle(.secondary)
          }
        }
      }
      Section("Measurements") {
        if model.weights.isEmpty {
          Text(
            "Record a weight whenever you have a measurement. Daily weighing isn’t required by this app."
          ).foregroundStyle(.secondary)
        }
        ForEach(model.weights.reversed()) { e in
          Button {
            editing = e
          } label: {
            HStack {
              VStack(alignment: .leading, spacing: 4) {
                Text("\((e.weightKG ?? 0).formatted()) kg").font(.headline)
                Text(
                  CalendarDate.localDate(dateString(e))?.formatted(
                    date: .abbreviated, time: .omitted) ?? dateString(e)
                ).font(.caption).foregroundStyle(.secondary)
              }
              Spacer()
              if let p = percentile(e, child: child) {
                Text("Percentile \(p.formatted(.number.precision(.fractionLength(0...1))))").font(
                  .caption
                ).foregroundStyle(.secondary)
              }
              Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }.foregroundStyle(Color.primary)
          }.buttonStyle(.plain)
        }
      }
      Section {
        Text(
          "Growth measurements and reference curves help describe change over time. They do not diagnose a condition or assign a good or bad percentile."
        ).font(.footnote).foregroundStyle(.secondary)
        Link(
          "WHO reference source",
          destination: URL(
            string: "https://www.who.int/toolkits/child-growth-standards/standards/weight-for-age")!
        )
        StatusMessages(model: model)
      }
    }.refreshable { await model.refresh() }
  }
  private var dayLimit: Int { Int(Double(range) * 30.4375) }
  private func curves() -> [ReferenceCurvePoint] {
    guard let child = model.child, canUseReference(child),
      referenceKey == "\(child.id)-\(child.profileVersion ?? 1)", let reference
    else { return [] }
    return GrowthReference.curves.flatMap { curve in
      reference.rows.filter {
        $0.day <= dayLimit && ($0.day <= 31 || $0.day % 7 == 0 || $0.day == dayLimit)
      }.compactMap { row in
        row.weight(z: curve.z).map {
          ReferenceCurvePoint(day: row.day, label: curve.label, weight: $0)
        }
      }
    }
  }
  private func weightChart(_ child: Child) -> some View {
    Chart {
      ForEach(curves()) { p in
        LineMark(
          x: .value("Age (months)", Double(p.day) / 30.4375), y: .value("Weight (kg)", p.weight),
          series: .value("Percentile", p.label)
        )
        .foregroundStyle(by: .value("Percentile", p.label)).lineStyle(
          StrokeStyle(lineWidth: 1, dash: p.label == "50th" ? [] : [3, 3]))
      }
      ForEach(points(child).filter { $0.day <= dayLimit }) { p in
        PointMark(
          x: .value("Age (months)", Double(p.day) / 30.4375), y: .value("Weight (kg)", p.weight)
        ).foregroundStyle(.pink).symbolSize(40)
      }
    }
    .chartForegroundStyleScale(
      domain: ["3rd", "15th", "50th", "85th", "97th"],
      range: [
        Color.gray, Color.gray.opacity(0.7), Color.pink.opacity(0.7), Color.gray.opacity(0.7),
        Color.gray,
      ]
    )
    .chartXScale(domain: 0...Double(range)).chartXAxisLabel("Age (months)")
    .chartYAxisLabel("kg")
    .chartXSelection(value: $selectedMonth).frame(height: 250)
    .accessibilityLabel(
      "Recorded weights against WHO weight-for-age reference curves. Exact measurements are listed below."
    )
  }
}

private func growthMetricPicker(_ showingHeight: Binding<Bool>) -> some View {
  Picker("Growth measurement", selection: showingHeight) {
    Text("Weight").tag(false)
    Text("Length / height").tag(true)
  }.pickerStyle(.segmented)
}

private struct HeightGrowthView: View {
  let model: AppModel
  let child: Child
  @Binding var showingHeight: Bool
  @State private var measurements: [HeightMeasurement] = []
  @State private var reference: GrowthReference?
  @State private var loaded = false
  @State private var loadError: String?
  @State private var range = 24
  @State private var recording = false
  @State private var editing: HeightMeasurement?
  @State private var profile = false

  private var supportsReference: Bool {
    child.dateOfBirth != nil && child.growthReferenceConfirmed == true
      && child.wasPremature == false && ["female", "male"].contains(child.growthReferenceSex ?? "")
  }

  var body: some View {
    List {
      growthMetricPicker($showingHeight)
      Section(child.name) {
        Button("Record length or height", systemImage: "plus.circle") { recording = true }
        Button("Growth profile", systemImage: "person.crop.circle") { profile = true }
        if !supportsReference {
          Text("WHO curves require a confirmed birth date and reference profile for a full-term baby.")
            .font(.footnote).foregroundStyle(.secondary)
        } else if reference == nil {
          Text("The WHO length/height reference couldn’t be loaded.")
            .font(.footnote).foregroundStyle(.secondary)
        }
      }
      if child.dateOfBirth != nil {
        Section("Length / height over time") {
          Picker("Age from birth", selection: $range) {
            Text("Birth–6 mo").tag(6)
            Text("Birth–2 yr").tag(24)
            Text("Birth–5 yr").tag(60)
          }.pickerStyle(.segmented)
          chart
          Text("WHO uses lying-down length through day 730 and standing height from day 731. The chart adjusts measurements taken in the other position by 0.7 cm.")
            .font(.caption).foregroundStyle(.secondary)
        }
      }
      Section("Measurements") {
        if let loadError {
          Text(loadError).foregroundStyle(.secondary)
          Button("Retry") { Task { await reload() } }
        } else if !loaded {
          ProgressView()
        } else if measurements.isEmpty {
          Text("Record a length or height whenever you have a measurement.")
            .foregroundStyle(.secondary)
        }
        ForEach(measurements) { measurement in
          Button {
            editing = measurement
          } label: {
            VStack(alignment: .leading, spacing: 4) {
              Text("\(measurement.centimetres.formatted()) cm")
                .font(.headline)
              Text("\(displayDate(measurement.measuredOn)) · \(measurement.position.label)")
                .font(.caption).foregroundStyle(.secondary)
              if let percentile = percentile(measurement) {
                Text("WHO percentile \(percentile.formatted(.number.precision(.fractionLength(0...1))))")
                  .font(.caption).foregroundStyle(.secondary)
              }
            }
            .foregroundStyle(Color.primary)
          }
          .buttonStyle(.plain)
        }
      }
      Link(
        "WHO length/height-for-age reference",
        destination: URL(string: "https://www.who.int/tools/child-growth-standards/standards/length-height-for-age")!
      )
    }
    .task {
      if supportsReference, let sex = child.growthReferenceSex {
        reference = try? GrowthReference.load(sex: sex, height: true)
      }
      await reload()
    }
    .refreshable { await reload() }
    .sheet(isPresented: $recording) { editor(nil) }
    .sheet(item: $editing) { editor($0) }
    .sheet(isPresented: $profile) { ChildProfileView(model: model, existing: child) }
  }

  private var dayLimit: Int {
    range == 60 ? 1856 : range == 24 ? 730 : Int(Double(range) * 30.4375)
  }

  private var curves: [ReferenceCurvePoint] {
    guard let reference else { return [] }
    return GrowthReference.curves.flatMap { curve in
      reference.rows.filter {
        $0.day <= dayLimit
          && ($0.day <= 31 || $0.day % 7 == 0 || $0.day == 730 || $0.day == 731 || $0.day == dayLimit)
      }.compactMap { row in
        row.value(z: curve.z).map { ReferenceCurvePoint(day: row.day, label: curve.label, weight: $0) }
      }
    }
  }

  private var chart: some View {
    Chart {
      ForEach(curves) { point in
        LineMark(
          x: .value("Age (months)", Double(point.day) / 30.4375),
          y: .value("Length / height (cm)", point.weight),
          series: .value("Reference", "\(point.label)-\(point.day < 731)")
        )
        .foregroundStyle(by: .value("Percentile", point.label))
        .lineStyle(StrokeStyle(lineWidth: 1, dash: point.label == "50th" ? [] : [3, 3]))
      }
      ForEach(measurements) { measurement in
        if let day = ageDays(on: measurement.measuredOn), (0...dayLimit).contains(day) {
          PointMark(
            x: .value("Age (months)", Double(day) / 30.4375),
            y: .value("Length / height (cm)", reference == nil
              ? measurement.centimetres
              : measurement.position.referenceValue(centimetres: measurement.centimetres, ageDays: day))
          )
          .foregroundStyle(.pink)
          .symbolSize(40)
        }
      }
    }
    .chartXScale(domain: 0...max(Double(range), Double(dayLimit) / 30.4375))
    .chartXAxisLabel("Age (months)")
    .chartYAxisLabel("cm")
    .frame(height: 250)
    .accessibilityLabel("Length and height by age. Original measurements are listed below.")
  }

  private func ageDays(on date: String) -> Int? {
    child.dateOfBirth.flatMap { CalendarDate.days(from: $0, to: date) }
  }

  private func percentile(_ measurement: HeightMeasurement) -> Double? {
    guard let day = ageDays(on: measurement.measuredOn),
      let parameters = reference?.parameters(day: day)
    else { return nil }
    return parameters.percentile(
      value: measurement.position.referenceValue(centimetres: measurement.centimetres, ageDays: day))
  }

  private func displayDate(_ date: String) -> String {
    CalendarDate.localDate(date)?.formatted(date: .abbreviated, time: .omitted) ?? date
  }

  private func reload() async {
    do {
      let result = try await Backend.shared.heights(child: child)
      guard !Task.isCancelled else { return }
      measurements = result
      loaded = true
      loadError = nil
    } catch {
      guard !Task.isCancelled else { return }
      loadError = error.localizedDescription
    }
  }

  @ViewBuilder private func editor(_ measurement: HeightMeasurement?) -> some View {
    if let userID = model.userID {
      HeightMeasurementEditor(child: child, userID: userID, measurement: measurement, onSave: reload)
    }
  }
}

private struct HeightMeasurementEditor: View {
  let child: Child
  let userID: UUID
  let measurement: HeightMeasurement?
  let onSave: () async -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var date: Date
  @State private var amount: String
  @State private var position: HeightMeasurement.Position?
  @State private var id = UUID()
  @State private var saving = false
  @State private var error: String?
  @State private var confirmation: Bool?
  @State private var showingConfirmation = false

  init(child: Child, userID: UUID, measurement: HeightMeasurement?, onSave: @escaping () async -> Void) {
    self.child = child
    self.userID = userID
    self.measurement = measurement
    self.onSave = onSave
    _date = State(initialValue: measurement.flatMap { CalendarDate.localDate($0.measuredOn) } ?? .now)
    _amount = State(initialValue: measurement.map { $0.centimetres.formatted() } ?? "")
    _position = State(initialValue: measurement?.position)
  }

  private var centimetres: Double? { try? Double(amount, format: .number) }

  var body: some View {
    NavigationStack {
      Form {
        Section(child.name) {
          DatePicker("Measurement date", selection: $date, in: ...Date.now, displayedComponents: .date)
          TextField("Centimetres", text: $amount).keyboardType(.decimalPad)
          Picker("Measured", selection: $position) {
            Text("Select position").tag(nil as HeightMeasurement.Position?)
            ForEach(HeightMeasurement.Position.allCases, id: \.self) { position in
              Text(position.label).tag(Optional(position))
            }
          }
        }
        if let error { Text(error).foregroundStyle(.secondary) }
        if measurement != nil {
          Button("Remove measurement", role: .destructive) {
            confirmation = true
            showingConfirmation = true
          }
          .disabled(saving)
        }
      }
      .navigationTitle(measurement == nil ? "Record length or height" : "Edit measurement")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }.disabled(saving)
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") {
            if measurement == nil {
              Task { await save(removing: false) }
            } else {
              confirmation = false
              showingConfirmation = true
            }
          }
          .disabled(saving || position == nil || !(centimetres.map(HeightMeasurement.isValid) ?? false))
        }
      }
      .interactiveDismissDisabled(saving)
      .confirmationDialog(
        confirmation == true ? "Remove this measurement?" : "Update this measurement?",
        isPresented: $showingConfirmation, titleVisibility: .visible
      ) {
        if let removing = confirmation {
          Button(removing ? "Remove measurement" : "Update measurement", role: removing ? .destructive : nil) {
            Task { await save(removing: removing) }
          }
        }
      } message: {
        if let measurement {
          Text("\(child.name) · \(measurement.measuredOn) · \(measurement.centimetres.formatted()) cm")
        }
      }
    }
  }

  private func save(removing: Bool) async {
    guard !saving else { return }
    let dateString = removing ? measurement?.measuredOn : CalendarDate.string(date)
    let value = removing ? measurement?.centimetres : centimetres
    let posture = removing ? measurement?.position : position
    guard let dateString, let value, let posture, HeightMeasurement.isValid(centimetres: value)
    else { return }
    saving = true
    defer { saving = false }
    do {
      try await Backend.shared.saveHeight(
        child: child, id: measurement?.id ?? id, date: dateString, centimetres: value,
        position: posture, expectedRevision: measurement?.revision, void: removing, expectedUser: userID)
      await onSave()
      dismiss()
    } catch {
      self.error = error.localizedDescription
    }
  }
}
