//  Taiga Stream (tvOS)
//  github.com/andrewmichaelpowell

import Foundation
import SwiftUI

struct NPRCadenceProvider: MetadataProvider {
	var pollInterval: TimeInterval? { 15 }

	private static let streamToChannel: [String: String] = [
		"streams.kut.org/4428": "b90e054f-2565-42b1-aff5-c744bc8fc70d",
		"kut.streamguys1.com/kutx": "b90e054f-2565-42b1-aff5-c744bc8fc70d",
		"wrti-live.streamguys1.com/classical":
			"9064fc5b-5e49-461c-ba7a-046a3c4feb39",
		"wrti-live.streamguys1.com/jazz":
			"de0b00b0-4f64-4461-a573-86fd4aa6dcc1",
		"cdnstream1.com/3629": "cdfdb56e-fb92-4c34-adbc-3797f96e98b0",
		"wbgo.streamguys1.com/wbgo": "cdfdb56e-fb92-4c34-adbc-3797f96e98b0",
		"securenetsystems.net/wmot": "7a234791-0a81-4493-b0e7-d6a6d594dd3e",
		"streamtheworld.com/api/livestream-redirect/wmot":
			"7a234791-0a81-4493-b0e7-d6a6d594dd3e",
		"streamtheworld.com/wmot": "7a234791-0a81-4493-b0e7-d6a6d594dd3e",
		"wgbh-live.streamguys1.com/classical":
			"3adfc9d0-293b-4f41-80b5-a6e9a1c71385",
		"wgbh.org/classical": "3adfc9d0-293b-4f41-80b5-a6e9a1c71385",
		"cdnstream1.com/2557": "d969d497-6e65-4dba-9da9-637bb8006c44",
		"wyep.org/stream": "d969d497-6e65-4dba-9da9-637bb8006c44",
		"knkx-live-a.edge.audiocdn.com/6285":
			"bb30d893-0fce-4f2a-aa51-f73eb2cdd8c7",
		"jazz24aac": "bb30d893-0fce-4f2a-aa51-f73eb2cdd8c7",
		"knkx-live-a.edge.audiocdn.com/6284":
			"0dec512e-f616-4d6e-a217-e81ae3bef37b",
	]

	private static let sortedKeys = streamToChannel.keys.sorted {
		$0.count > $1.count
	}

	func matches(streamUrl: URL) -> Bool {
		let s = streamUrl.absoluteString.lowercased()
		return Self.sortedKeys.contains { s.contains($0) }
	}

	private func channelId(from streamUrl: URL) -> String? {
		let s = streamUrl.absoluteString.lowercased()
		guard let key = Self.sortedKeys.first(where: { s.contains($0) }) else {
			return nil
		}
		return Self.streamToChannel[key]
	}

	func poll(streamUrl: URL, completion: @escaping (String, String) -> Void) {
		guard let channelId = channelId(from: streamUrl),
			let apiUrl = URL(
				string:
					"https://cadence.nprstations.org/api/cadence/widget/\(channelId)"
			)
		else { return }

		URLSession.shared.dataTask(with: .noCacheRequest(url: apiUrl)) {
			data,
			_,
			error in
			guard let data, error == nil,
				let json = try? JSONSerialization.jsonObject(with: data)
					as? [String: Any],
				let song = json["currentlyPlayingSong"] as? [String: Any]
			else { return }

			let title = (song["title"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			guard !title.isEmpty,
				!StreamInfo.shared.junkMetadata(title)
			else { return }

			let artists = (song["artist"] as? [String] ?? [])
				.map { $0.trimmingCharacters(in: .whitespaces) }
				.filter { !$0.isEmpty }
			let composer = (song["composer"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			let artist =
				!artists.isEmpty ? artists.joined(separator: ", ") : composer

			if let artworkString = song["artworkUrl"] as? String,
				!artworkString.isEmpty,
				let artworkUrl = URL(string: artworkString)
			{
				URLSession.shared.dataTask(
					with: .noCacheRequest(url: artworkUrl)
				) { imageData, _, imageError in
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
