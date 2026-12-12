//  Taiga Stream (tvOS)
//  github.com/andrewmichaelpowell

import Foundation
import SwiftUI

struct NTSRadioProvider: MetadataProvider {
	var pollInterval: TimeInterval? { 30 }

	func matches(streamUrl: URL) -> Bool {
		guard let host = streamUrl.host?.lowercased() else { return false }
		guard host.contains("ntslive.net") else { return false }
		let path = streamUrl.path.lowercased()
		return path == "/stream" || path == "/stream2"
			|| path.hasPrefix("/stream/") || path.hasPrefix("/stream2/")
	}

	private func channelNumber(from streamUrl: URL) -> String {
		streamUrl.path.lowercased().contains("stream2") ? "2" : "1"
	}

	func poll(streamUrl: URL, completion: @escaping (String, String) -> Void) {
		guard let apiUrl = URL(string: "https://www.nts.live/api/v2/live")
		else { return }
		let channel = channelNumber(from: streamUrl)

		URLSession.shared.dataTask(with: .noCacheRequest(url: apiUrl)) {
			data,
			_,
			error in
			guard let data, error == nil,
				let json = try? JSONSerialization.jsonObject(with: data)
					as? [String: Any],
				let results = json["results"] as? [[String: Any]],
				let match = results.first(where: {
					($0["channel_name"] as? String) == channel
				}),
				let now = match["now"] as? [String: Any]
			else { return }

			let title = (now["broadcast_title"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			guard !title.isEmpty,
				!StreamInfo.shared.junkMetadata(title)
			else { return }

			let artist = "NTS \(channel)"

			let media =
				((now["embeds"] as? [String: Any])?["details"]
				as? [String: Any])?["media"] as? [String: Any]
			let imageString =
				[media?["picture_medium_large"], media?["picture_large"]]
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
