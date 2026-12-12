//  Taiga Stream (tvOS)
//  github.com/andrewmichaelpowell

import Foundation
import SwiftUI

struct RadioNovaProvider: MetadataProvider {
	var pollInterval: TimeInterval? { 15 }

	private static let streamToSlug: [String: String] = [
		"novazz.ice.infomaniak.ch": "nova",
		"nova-vnt.ice.infomaniak.ch": "nova-classics",
		"nova-nouvo.ice.infomaniak.ch": "nouvo-nova",
		"nova-dance.ice.infomaniak.ch": "nova-danse",
		"nova-reggae.ice.infomaniak.ch": "nova-reggae",
		"nova-soul.ice.infomaniak.ch": "nova-soul",
		"nova-odn.ice.infomaniak.ch": "nova-hip-hop",
		"nova-ln.ice.infomaniak.ch": "nova-lanuit",
		"novasanta.ice.infomaniak.ch": "nova-santa",
		"nova-world.nova-infra.fr": "nova-world",
	]

	func matches(streamUrl: URL) -> Bool {
		let s = streamUrl.absoluteString.lowercased()
		return Self.streamToSlug.keys.contains(where: { s.contains($0) })
	}

	private func slug(from streamUrl: URL) -> String? {
		let s = streamUrl.absoluteString.lowercased()
		return Self.streamToSlug.first(where: { s.contains($0.key) })?.value
	}

	func poll(streamUrl: URL, completion: @escaping (String, String) -> Void) {
		guard let slug = slug(from: streamUrl),
			let apiUrl = URL(string: "https://www.nova.fr/api/tracks")
		else { return }

		URLSession.shared.dataTask(with: .noCacheRequest(url: apiUrl)) {
			data,
			_,
			error in
			guard let data, error == nil,
				let json = try? JSONSerialization.jsonObject(with: data)
					as? [String: Any],
				let station = json[slug] as? [String: Any]
			else { return }

			let artist = (station["artist"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			let title = (station["title"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			guard !title.isEmpty,
				!StreamInfo.shared.junkMetadata(title)
			else { return }

			if let coverString = station["cover_url"] as? String,
				!coverString.isEmpty,
				let coverUrl = URL(string: coverString)
			{
				URLSession.shared.dataTask(with: .noCacheRequest(url: coverUrl))
				{ imageData, _, imageError in
					if let imageData, imageError == nil,
						let image = UIImage(data: imageData)
					{
						DispatchQueue.main.async {
							StreamInfo.shared.applyArtwork(image)
						}
					}
				}.resume()
			}

			completion(artist, title)
		}.resume()
	}
}
