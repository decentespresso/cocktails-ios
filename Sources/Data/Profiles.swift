import Foundation

/// How a bottle tastes, and book recipes adapted to use it (the site's lib/cocktails_profiles.tcl).
/// Approved bottles' come from the bundled admin/ingredient_profiles.json and
/// ingredient_adaptations.json; a bottle still waiting for an admin has its own in
/// /cocktails/api/me ("bottles": profile, adapt), kept in PendingBottles.
enum Profiles {
	struct Profile {
		let notes: String
		let flavours: [String]
		let sweetness: Double?
		let bitterness: Double?
		let found: Bool
		let via: String
		/// pdt_taste_html's source line
		var source: String {
			via == "homemade" ? T("AI-written from how it was made.")
				: found ? T("AI-written tasting note.") : T("AI-written estimate: little is known about this exact bottle.")
		}
	}
	/// one book recipe with this bottle in place of one of its ingredients
	struct Adapt: Hashable {
		let book: String
		let id: Int
		let drink: String
		let replaces: Int
		let replacesName: String
		let amount: String
		let tip: String
	}

	static func profile(_ iid: Int) -> Profile? {
		if let p = profiles[iid] { return p }
		return PendingBottles.get(iid)?.profile
	}
	static func adapt(_ iid: Int) -> [Adapt] {
		if let a = adapts[iid], !a.isEmpty { return a }
		return PendingBottles.get(iid)?.adapt ?? []
	}

	// MARK: reading them

	static func parseProfile(_ v: [String: Any]?) -> Profile? {
		guard let v, let notes = v["notes"] as? String, !notes.isEmpty else { return nil }
		return Profile(notes: notes, flavours: v["flavours"] as? [String] ?? [], sweetness: num(v["sweetness"]), bitterness: num(v["bitterness"]),
			found: v["found"] as? Bool ?? false, via: v["via"] as? String ?? "")
	}
	static func parseAdapt(_ v: [[String: Any]]?) -> [Adapt] {
		(v ?? []).compactMap { a in
			guard let bk = a["book"] as? String, let id = int(a["id"]), let dn = a["drink"] as? String else { return nil }
			return Adapt(book: bk, id: id, drink: dn, replaces: int(a["replaces"]) ?? 0, replacesName: a["replaces_name"] as? String ?? "",
				amount: a["amount"] as? String ?? "", tip: a["tip"] as? String ?? "")
		}
	}
	private static func file(_ name: String) -> [String: [String: Any]] {
		guard let d = try? Data(contentsOf: Img.dataDir.appendingPathComponent(name)),
			  let o = try? JSONSerialization.jsonObject(with: d) as? [String: [String: Any]] else { return [:] }
		return o
	}
	private static let profiles: [Int: Profile] = {
		var r: [Int: Profile] = [:]
		for (k, v) in file("ingredient_profiles.json") { if let id = Int(k), let p = parseProfile(v) { r[id] = p } }
		return r
	}()
	private static let adapts: [Int: [Adapt]] = {
		var r: [Int: [Adapt]] = [:]
		for (k, v) in file("ingredient_adaptations.json") { if let id = Int(k) { r[id] = parseAdapt(v["adapt"] as? [[String: Any]]) } }
		return r
	}()
	private static func num(_ v: Any?) -> Double? { (v as? Double) ?? (v as? Int).map(Double.init) }
	private static func int(_ v: Any?) -> Int? { (v as? Int) ?? (v as? Double).map { Int($0) } ?? (v as? String).flatMap { Int($0) } }
}
