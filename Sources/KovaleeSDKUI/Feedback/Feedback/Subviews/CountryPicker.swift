#if os(iOS) || os(visionOS)
import SwiftUI

@available(iOS 17, *)
struct CountryPicker: View {
	@Environment(\.locale) private var locale
	@Binding var selectedCountryCode: String
	let style: KovaleeUIStyle

	private var selectedCountry: Country? {
        Country.country(using: selectedCountryCode)
	}

	var body: some View {
		Menu {
			ForEach(Country.localizedCountries(in: locale), id: \.code) { country in
				Button(action: {
					selectedCountryCode = country.code
				}) {
					Text(verbatim: "\(country.flag) \(country.phoneCode) \(country.name)")
						.foregroundStyle(.primary)
				}
			}
		} label: {
			HStack(spacing: 4) {
                Text(verbatim: selectedCountry?.flag ?? Country.placeholder.flag)
				Text(verbatim: selectedCountry?.phoneCode ?? Country.placeholder.phoneCode)
					.foregroundColor(style.secondaryColor)
			}
			.font(.body)
			.padding(.horizontal, 12)
			.padding(.vertical, 12)
			.background(style.secondaryBackgroundColor)
			.cornerRadius(8)
		}
	}
}
#endif
