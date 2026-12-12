//  Taiga Stream (tvOS)
//  github.com/andrewmichaelpowell

import Foundation
import SwiftUI

struct RadioParadiseProvider: MetadataProvider {
	var pollInterval: TimeInterval? { 15 }

	private static let slugToChannel: [(pattern: String, channel: String)] = [
		("world-etc", "3"),
		("parasoul", "13"),
		("serenity", "42"),
		("mellow", "1"),
		("global", "3"),
		("beyond", "5"),
		("velvet", "9"),
		("rock", "2"),
		("kfat", "945"),
	]

	func matches(streamUrl: URL) -> Bool {
		guard let host = streamUrl.host?.lowercased() else { return false }
		return host.contains("radioparadise.com")
	}

	private func channelId(from streamUrl: URL) -> String {
		let components = streamUrl.pathComponents
		if let chanIndex = components.firstIndex(of: "chan"),
			chanIndex + 1 < components.count,
			Int(components[chanIndex + 1]) != nil
		{
			return components[chanIndex + 1]
		}

		let path = streamUrl.path.lowercased()
		if let match = Self.slugToChannel.first(where: {
			path.contains($0.pattern)
		}) {
			return match.channel
		}

		return "0"
	}

	func poll(streamUrl: URL, completion: @escaping (String, String) -> Void) {
		let channel = channelId(from: streamUrl)
		guard
			let apiUrl = URL(
				string:
					"https://api.radioparadise.com/api/now_playing?chan=\(channel)"
			)
		else { return }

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

			if let coverString = json["cover"] as? String,
				!coverString.isEmpty,
				!coverString.hasSuffix("/0.jpg"),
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
