//  Taiga Stream (tvOS)
//  github.com/andrewmichaelpowell

import Foundation
import SwiftUI

struct BauerMediaProvider: MetadataProvider {
	var pollInterval: TimeInterval? { 15 }

	private static let mountToCode: [String: String] = [
		"absoluteclassicrock": "abc",
		"absolutecountry": "abk",
		"absoluteradio": "abr",
		"absolute70s": "ab7",
		"absolute80s": "ab8",
		"absolute90s": "ab9",
		"absolute00s": "ab0",
		"absolute10s": "ab1",
		"magicatthemusicals": "mmu",
		"magicmusicals": "mmu",
		"magicchristmas": "mca",
		"magicchilled": "hch",
		"magicmellow": "mel",
		"magicnational": "mag",
		"magicradio": "mag",
		"magicsoul": "mso",
		"kisstoryrb": "ktb",
		"kissnational": "ki1",
		"kissfresh": "ki3",
		"kissdance": "ki5",
		"kisstory": "ki2",
		"hitsradiopride": "hi4",
		"hitsradio90s": "h90",
		"hitsradio00s": "h00",
		"planetrock": "pln",
		"downtowncountry": "dco",
		"downtown": "dra",
		"northsound1": "no1",
		"kerrang": "ker",
		"clyde1": "cl1",
		"coolfm": "coo",
		"forth1": "fo1",
		"ghr60s": "g6s",
		"ghr70s": "70s",
		"ghr80s": "80s",
		"mfrfm": "mf1",
		"scala": "mrs",
		"tayfm": "ta1",
		"heat": "htr",
		"jazz": "jaz",
		"net2": "gh0",
		"net1": "hit",
	]

	private static let sortedKeys = mountToCode.keys.sorted {
		$0.count > $1.count
	}

	func matches(streamUrl: URL) -> Bool {
		guard let host = streamUrl.host?.lowercased() else { return false }
		let isBauerHost =
			host.contains("hellorayo.co.uk")
			|| host.contains("planetradio.co.uk")
			|| (host.contains("sharp-stream.com") && host.contains("bauer"))
		guard isBauerHost else { return false }
		return stationCode(from: streamUrl) != nil
	}

	private func stationCode(from streamUrl: URL) -> String? {
		if let items = URLComponents(
			url: streamUrl,
			resolvingAgainstBaseURL: false
		)?.queryItems,
			let code = items.first(where: {
				$0.name.lowercased() == "stationcode"
			})?.value,
			!code.isEmpty
		{
			return code.lowercased()
		}

		let path = streamUrl.path.lowercased()
		guard let key = Self.sortedKeys.first(where: { path.contains($0) })
		else { return nil }
		return Self.mountToCode[key]
	}

	func poll(streamUrl: URL, completion: @escaping (String, String) -> Void) {
		guard let code = stationCode(from: streamUrl),
			let apiUrl = URL(
				string:
					"https://listenapi.planetradio.co.uk/api9.2/nowplaying/\(code)"
			)
		else { return }

		URLSession.shared.dataTask(with: .noCacheRequest(url: apiUrl)) {
			data,
			_,
			error in
			guard let data, error == nil,
				let json = try? JSONSerialization.jsonObject(with: data)
					as? [String: Any],
				(json["EventType"] as? String) == "S"
			else { return }

			let artist = (json["ArtistName"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			let title = (json["TrackTitle"] as? String ?? "")
				.trimmingCharacters(in: .whitespaces)
			guard !title.isEmpty,
				!StreamInfo.shared.junkMetadata(title)
			else { return }

			if let imageString = json["EventImageUrl"] as? String,
				!imageString.isEmpty,
				let imageUrl = URL(string: imageString)
			{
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
