//  Taiga Stream (tvOS)
//  github.com/andrewmichaelpowell

import Foundation
import SwiftUI

struct KEXPProvider: MetadataProvider {
	var pollInterval: TimeInterval? { 15 }

	func matches(streamUrl: URL) -> Bool {
		guard let host = streamUrl.host?.lowercased() else { return false }
		return host.contains("kexp")
	}

	func poll(streamUrl: URL, completion: @escaping (String, String) -> Void) {
		guard let apiUrl = URL(string: "https://api.kexp.org/v2/plays/?limit=5")
		else { return }

		URLSession.shared.dataTask(with: .noCacheRequest(url: apiUrl)) {
			data,
			_,
			error in
			guard let data, error == nil,
				let json = try? JSONSerialization.jsonObject(with: data)
					as? [String: Any],
				let results = json["results"] as? [[String: Any]],
				let play = results.first(where: {
					($0["play_type"] as? String) == "trackplay"
				})
			else { return }

			let artist = (play["artist"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			let title = (play["song"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			guard !title.isEmpty,
				!StreamInfo.shared.junkMetadata(title)
			else { return }

			let imageString =
				[play["image_uri"], play["thumbnail_uri"]]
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
