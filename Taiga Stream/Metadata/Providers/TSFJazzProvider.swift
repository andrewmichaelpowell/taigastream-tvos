//  Taiga Stream (tvOS)
//  github.com/andrewmichaelpowell

import Foundation
import SwiftUI

struct TSFJazzProvider: MetadataProvider {
	var pollInterval: TimeInterval? { 15 }

	func matches(streamUrl: URL) -> Bool {
		guard let host = streamUrl.host?.lowercased() else { return false }
		return host.contains("tsfjazz.ice.infomaniak.ch")
	}

	func poll(streamUrl: URL, completion: @escaping (String, String) -> Void) {
		guard let apiUrl = URL(string: "https://www.tsfjazz.com/player/qect")
		else { return }

		var request = URLRequest.noCacheRequest(url: apiUrl)
		request.httpMethod = "POST"
		request.setValue(
			"XMLHttpRequest",
			forHTTPHeaderField: "X-Requested-With"
		)

		URLSession.shared.dataTask(with: request) { data, _, error in
			guard let data, error == nil,
				let json = try? JSONSerialization.jsonObject(with: data)
					as? [String: Any],
				let current = json["current"] as? [String: Any]
			else { return }

			let artist = (current["artist"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			let title = (current["title"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			guard !title.isEmpty,
				!StreamInfo.shared.junkMetadata(title)
			else { return }

			if let coverString = current["cover"] as? String,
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
