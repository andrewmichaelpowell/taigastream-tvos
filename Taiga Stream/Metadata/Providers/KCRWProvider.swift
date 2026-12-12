//  Taiga Stream (tvOS)
//  github.com/andrewmichaelpowell

import Foundation
import SwiftUI

struct KCRWProvider: MetadataProvider {
	var pollInterval: TimeInterval? { 15 }

	func matches(streamUrl: URL) -> Bool {
		guard let host = streamUrl.host?.lowercased() else { return false }
		guard host.contains("kcrw") else { return false }
		return !streamUrl.absoluteString.lowercased().contains("news24")
	}

	private func apiUrl(from streamUrl: URL) -> URL? {
		let s = streamUrl.absoluteString.lowercased()
		if s.contains("e24") || s.contains("eclectic") {
			return URL(string: "https://tracklist-api.kcrw.com/Music")
		}
		return URL(string: "https://tracklist-api.kcrw.com/Simulcast")
	}

	func poll(streamUrl: URL, completion: @escaping (String, String) -> Void) {
		guard let apiUrl = apiUrl(from: streamUrl) else { return }

		URLSession.shared.dataTask(with: .noCacheRequest(url: apiUrl)) {
			data,
			_,
			error in
			guard let data, error == nil,
				let json = try? JSONSerialization.jsonObject(with: data)
					as? [String: Any]
			else { return }

			let artist = (json["artist"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			let title = (json["title"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			guard !title.isEmpty,
				!StreamInfo.shared.junkMetadata(title)
			else { return }

			let imageString =
				[json["albumImageLarge"], json["albumImage"]]
				.compactMap { $0 as? String }
				.first(where: { !$0.isEmpty })

			if let imageString, let imageUrl = URL(string: imageString) {
				URLSession.shared.dataTask(with: .noCacheRequest(url: imageUrl))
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
