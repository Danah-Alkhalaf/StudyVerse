import SwiftUI

// Small building blocks shared by the admin insight screens
// (Performance and User Activity): the bar chart, a progress row,
// the aqua card around a chart and the CSV file used by Export.

// MARK: - Bar chart (Figma "05 Admin Performance" / "07 Admin User Activity")

// Rounded bars (radius 8): Indigo 30% bars, the highest bar in Indigo with its
// value above it, and a small label under the bars.
struct AdminBarChart: View {
    let buckets: [AdminChartBucket]
    /// What one unit is, for VoiceOver ("new users", "users").
    let valueName: String
    /// Height of the tallest bar.
    var maxBarHeight: CGFloat = 80

    var body: some View {
        let maxValue = max(buckets.map(\.count).max() ?? 0, 1)
        let highestID = buckets.max { $0.count < $1.count }.flatMap { $0.count > 0 ? $0.id : nil }
        // with many bars only every second label fits under them
        let labelStep = buckets.count > 8 ? 2 : 1

        HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(buckets.enumerated()), id: \.element.id) { index, bucket in
                let isHighest = bucket.id == highestID
                let showsLabel = index % labelStep == 0 || index == buckets.count - 1
                VStack(spacing: 0) {
                    Text(bucket.count.formatted())
                        .font(AdminFont.footnoteSemibold)
                        .foregroundStyle(AdminTheme.text)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.bottom, 2)
                        .opacity(isHighest ? 1 : 0)
                    RoundedRectangle(cornerRadius: AdminTheme.barRadius, style: .continuous)
                        .fill(isHighest ? AdminTheme.indigo : AdminTheme.muted)
                        .frame(height: max(maxBarHeight * CGFloat(bucket.count) / CGFloat(maxValue), 8))
                        .frame(maxWidth: 30)
                        .padding(.horizontal, buckets.count > 8 ? 1.5 : 3)
                    Text(showsLabel ? bucket.label : " ")
                        .font(AdminFont.footnote)
                        .foregroundStyle(AdminTheme.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .fixedSize(horizontal: buckets.count > 8, vertical: false)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4.5)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(bucket.label): \(bucket.count) \(valueName)")
            }
        }
        .frame(height: maxBarHeight + 44, alignment: .bottom)
        .animation(.snappy(duration: 0.3), value: buckets)
    }
}

// MARK: - Progress row ("Quiz completion  72%")

struct AdminProgressRow: View {
    let title: String
    /// 0...1
    let value: Double
    var detail: String? = nil

    var body: some View {
        let clamped = min(max(value, 0), 1)
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(AdminFont.subheadline)
                    .foregroundStyle(AdminTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                Text(detail ?? clamped.formatted(.percent.precision(.fractionLength(0))))
                    .font(AdminFont.subheadlineSemibold)
                    .foregroundStyle(AdminTheme.text)
                    .monospacedDigit()
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(AdminTheme.muted)
                    Capsule().fill(AdminTheme.indigo)
                        .frame(width: proxy.size.width * clamped)
                }
            }
            .frame(height: 8)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(detail ?? clamped.formatted(.percent.precision(.fractionLength(0))))")
    }
}

// MARK: - Card around a chart

struct AdminChartCard<Badge: View>: View {
    let title: String
    let subtitle: String
    let buckets: [AdminChartBucket]
    let valueName: String
    var maxBarHeight: CGFloat = 80
    let badge: Badge

    init(title: String, subtitle: String, buckets: [AdminChartBucket], valueName: String,
         maxBarHeight: CGFloat = 80, @ViewBuilder badge: () -> Badge) {
        self.title = title
        self.subtitle = subtitle
        self.buckets = buckets
        self.valueName = valueName
        self.maxBarHeight = maxBarHeight
        self.badge = badge()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(AdminFont.headline)
                        .foregroundStyle(AdminTheme.text)
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle)
                        .font(AdminFont.footnote)
                        .foregroundStyle(AdminTheme.secondaryText)
                }
                Spacer(minLength: 8)
                badge
            }
            AdminBarChart(buckets: buckets, valueName: valueName, maxBarHeight: maxBarHeight)
                .padding(.top, 6)
        }
        .padding(.horizontal, 16)
        .padding(.top, 9)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
    }
}

extension AdminChartCard where Badge == EmptyView {
    init(title: String, subtitle: String, buckets: [AdminChartBucket], valueName: String, maxBarHeight: CGFloat = 80) {
        self.init(title: title, subtitle: subtitle, buckets: buckets, valueName: valueName,
                  maxBarHeight: maxBarHeight) { EmptyView() }
    }
}

// yellow badge such as "+12%"
struct AdminBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(AdminFont.caption)
            .foregroundStyle(AdminTheme.text)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(AdminTheme.yellow, in: RoundedRectangle(cornerRadius: AdminTheme.tagRadius, style: .continuous))
            .padding(.top, 3)
    }
}

// MARK: - CSV file for Export

enum AdminCSVFile {
    /// Writes the CSV text to a temporary .csv file so ShareLink can send it as a real file
    /// (Files, Mail, AirDrop, Excel, Numbers, Google Sheets). nil if it couldn't be written.
    static func write(_ csv: String, name: String) -> URL? {
        let safeName = name
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(safeName + ".csv")
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            print("❌ Admin CSV export error:", error.localizedDescription)
            return nil
        }
    }

    /// "2026-12-12" for file names.
    static var today: String {
        Date.now.formatted(.iso8601.year().month().day())
    }
}
