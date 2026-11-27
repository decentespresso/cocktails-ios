import SwiftUI
import PhotosUI

// Your Bar's sharing and photographed bottles, as on the site (cocktails/js/bar.js renderSettings,
// renderPeople; /cocktails/<book>/bar/photo): the Settings tab, the list of people who share their
// bar, and "Bottle not here? Take a photo".

extension BarView {
	/// Settings: what you share, your pages' links, and the name other members see
	@ViewBuilder var settingsView: some View {
		let member = Member.shared
		VStack(alignment: .leading, spacing: 14) {
			Text(T("Share").uppercased()).font(Theme.mono(12)).kerning(0.6).foregroundStyle(Theme.faint).padding(.top, 22)
			let s = member.share ?? Member.Share(made: true, liked: true)
			Toggle(isOn: Binding(get: { s.made }, set: { member.setShare(Member.Share(made: $0, liked: s.liked)) })) {
				Text(T("Share what I made")).font(Theme.sans(15)).foregroundStyle(Theme.ink)
			}.toggleStyle(CheckboxStyle())
			Toggle(isOn: Binding(get: { s.liked }, set: { member.setShare(Member.Share(made: s.made, liked: $0)) })) {
				Text(T("Share what I liked")).font(Theme.sans(15)).foregroundStyle(Theme.ink)
			}.toggleStyle(CheckboxStyle())
			Text(T("Members who add you under Other people's bars see what you share, listed as {name}.", ["name": member.shareName]))
				.font(Theme.sans(13.5)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
			if s.made || s.liked {
				Text(T("Your pages to share with other members:")).font(Theme.sans(14)).foregroundStyle(Theme.soft).padding(.top, 6)
				if s.made, let u = member.shareURL("made", book) { shareRow(T("What I made"), u) }
				if s.liked, let u = member.shareURL("liked", book) { shareRow(T("What I liked"), u) }
			}
			ShareNameEditor().padding(.top, 10)
		}
		// the first visit saves the prechecked choice, once the member's data is in
		.task(id: member.loaded) { member.openedSettings() }
	}
	private func shareRow(_ label: String, _ url: URL) -> some View {
		HStack(spacing: 10) {
			VStack(alignment: .leading, spacing: 2) {
				Text(label).font(Theme.sans(14.5, .semibold)).foregroundStyle(Theme.ink)
				Text(url.absoluteString).font(Theme.mono(11.5)).foregroundStyle(Theme.soft).lineLimit(1).truncationMode(.middle)
			}
			Spacer(minLength: 8)
			ShareLink(item: url) { Image(systemName: "square.and.arrow.up").font(.system(size: 16)).foregroundStyle(Theme.acc) }
		}
		.padding(12).overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line2))
	}
}

/// "Name other members see": the site's share name (Cocktails and Cookbooks share it)
struct ShareNameEditor: View {
	@ObservedObject private var member = Member.shared
	@State private var draft = ""
	@State private var editing = false
	@State private var error: String?
	@State private var saving = false
	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text(T("Name other members see")).font(Theme.sans(14.5, .semibold)).foregroundStyle(Theme.ink)
			if editing {
				HStack(spacing: 8) {
					TextField("", text: $draft).font(Theme.sans(15)).textInputAutocapitalization(.words).autocorrectionDisabled()
						.padding(.horizontal, 10).padding(.vertical, 8).overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line2))
						.onSubmit(save)
					Button(T("Save"), action: save).buttonStyle(.bordered).disabled(saving)
					Button(T("Cancel")) { editing = false; error = nil }.buttonStyle(.plain).foregroundStyle(Theme.soft)
				}
				Text(T("Leave empty to use {name} from your account.", ["name": member.shareName])).font(Theme.sans(13)).foregroundStyle(Theme.faint)
				Text(T("This name is also used in Decent Cookbooks.")).font(Theme.sans(13)).foregroundStyle(Theme.faint)
				if let error { Text(error).font(Theme.sans(13.5)).foregroundStyle(Theme.acc) }
			} else {
				HStack(spacing: 10) {
					Text(member.shareName.isEmpty ? "—" : member.shareName).font(Theme.sans(15)).foregroundStyle(Theme.ink)
					Button(T("Choose")) { draft = member.shareName; editing = true }.font(Theme.sans(14)).foregroundStyle(Theme.acc).buttonStyle(.plain)
				}
			}
		}
	}
	private func save() {
		saving = true
		Task {
			let e = await member.setShareName(draft)
			saving = false; error = e
			if e == nil { editing = false }
		}
	}
}

/// "Other people's bars": members who share, each with + to add them to your location menu
struct PeopleSheet: View {
	let book: Book
	let pick: (Member.Person) -> Void
	@ObservedObject private var member = Member.shared
	@Environment(\.dismiss) private var dismiss
	@State private var people: [Member.Sharer]?
	@State private var q = ""
	var body: some View {
		NavigationStack {
			List {
				if let people {
					if people.isEmpty { Text(T("Nobody shares their bar yet.")).foregroundStyle(Theme.faint) }
					ForEach(people.filter { q.isEmpty || BarIndex.fold($0.name).contains(BarIndex.fold(q)) }) { p in
						let added = member.following.contains { $0.u == p.u }
						HStack(spacing: 12) {
							Button { dismiss(); pick(Member.Person(u: p.u, name: p.name)) } label: {
								VStack(alignment: .leading, spacing: 3) {
									Text(p.name).font(Theme.sans(16, .semibold)).foregroundStyle(Theme.ink)
									Text([p.made > 0 ? T("{n} made", ["n": p.made]) : nil, p.wish > 0 ? T("{n} liked", ["n": p.wish]) : nil].compactMap { $0 }.joined(separator: " · "))
										.font(Theme.mono(11.5)).foregroundStyle(Theme.soft)
								}.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
							}.buttonStyle(.plain)
							Button { added ? member.unfollow(p.u) : member.follow(Member.Person(u: p.u, name: p.name)) } label: {
								Text(added ? "✓ " + T("Added") : "+").font(Theme.sans(14, .semibold)).foregroundStyle(added ? Theme.green : Theme.acc)
									.padding(.horizontal, 12).padding(.vertical, 6).overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line2))
							}.buttonStyle(.plain)
						}
					}
				} else {
					ProgressView()
				}
			}
			.searchable(text: $q, prompt: T("Search by name…"))
			.navigationTitle(T("People who share their bar"))
			.navigationBarTitleDisplayMode(.inline)
			.toolbar { ToolbarItem(placement: .cancellationAction) { Button(T("Close")) { dismiss() } } }
			.task { people = await member.sharers(book) ?? [] }
		}
	}
}

/// "Add bottles from photos" (the site's /<book>/bar/photo, pdt_bar_photo_page): up to 100 photos
/// at once, three sent at a time; the site works out what each is and adds it to Your Bar. Each
/// result can be corrected ("Wrong name?") or taken back out ("Undo"). Below, "Add something
/// homemade": a limoncello or an infusion, described in words.
struct BottlePhotoSheet: View {
	static let maxPhotos = 100
	@ObservedObject private var member = Member.shared
	@Environment(\.dismiss) private var dismiss
	enum St: Equatable { case wait, up, ok(Member.Placed), saving(Member.Placed), bad(String) }
	struct Cell: Identifiable { let id = UUID(); let image: UIImage; var st: St = .wait }
	@State private var cells: [Cell] = []
	@State private var picked: [PhotosPickerItem] = []
	@State private var camera = false
	@State private var busy = 0
	@State private var stopped = false
	@State private var tooMany = false
	@State private var fixing: UUID?
	@State private var fixName = ""
	@State private var undoing: UUID?
	@State private var changed = false

	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 16) {
					Text(T("Photograph the front of each bottle, with the label filling most of the picture, or choose up to 100 photos at once. We'll work out what each one is, add it to Your Bar, and find out how it tastes and which cocktails it suits."))
						.font(Theme.sans(15.5)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
					HStack(spacing: 10) {
						if UIImagePickerController.isSourceTypeAvailable(.camera) {
							Button { camera = true } label: { Label(T("Take a photo"), systemImage: "camera") }.buttonStyle(.borderedProminent).tint(Theme.acc)
						}
						PhotosPicker(selection: $picked, maxSelectionCount: max(1, room), matching: .images) { Label(T("Choose photos"), systemImage: "photo.on.rectangle") }
							.buttonStyle(.bordered).disabled(room <= 0)
					}
					if !cells.isEmpty {
						summary
						LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .top)], alignment: .leading, spacing: 12) {
							ForEach(cells) { c in cell(c) }
						}
					}
					Divider().padding(.vertical, 12)
					HomemadeForm { changed = true }
				}
				.padding(20).padding(.bottom, 30)
			}
			.navigationTitle(T("Add bottles from photos"))
			.navigationBarTitleDisplayMode(.inline)
			.toolbar { ToolbarItem(placement: .confirmationAction) { Button(cells.contains { if case .ok = $0.st { return true }; return false } ? T("Done") : T("Close")) { dismiss() } } }
			.onChange(of: picked) { _, items in
				guard !items.isEmpty else { return }
				picked = []
				Task {
					var imgs: [UIImage] = []
					for it in items { if let d = try? await it.loadTransferable(type: Data.self), let img = UIImage(data: d) { imgs.append(img) } }
					add(imgs)
				}
			}
			.fullScreenCover(isPresented: $camera) { CameraPicker { img in camera = false; if let img { add([img]) } }.ignoresSafeArea() }
			.alert(T("Up to {n} photos at a time: the first ones are being added.", ["n": Self.maxPhotos]), isPresented: $tooMany) { Button(T("OK")) {} }
			.alert(T("Wrong name?"), isPresented: Binding(get: { fixing != nil }, set: { if !$0 { fixing = nil } })) {
				TextField("", text: $fixName)
				Button(T("Save")) { if let id = fixing { rename(id, fixName) } }
				Button(T("Cancel"), role: .cancel) {}
			} message: { Text(T("Type the name as it is on the label: brand, then what it is.")) }
			.confirmationDialog(undoQuestion, isPresented: Binding(get: { undoing != nil }, set: { if !$0 { undoing = nil } }), titleVisibility: .visible) {
				Button(T("Undo"), role: .destructive) { if let id = undoing { undo(id) } }
				Button(T("Cancel"), role: .cancel) {}
			}
			// the bar picks up what was added (and the pending bottles' notes) when the sheet closes
			.onDisappear { if changed { Task { await member.load() } } }
		}
	}

	private var room: Int { Self.maxPhotos - cells.count }
	private var undoQuestion: String {
		guard let id = undoing, let c = cells.first(where: { $0.id == id }), case .ok(let p) = c.st else { return "" }
		return T("Take {name} out of Your Bar?", ["name": p.name])
	}
	private var summary: some View {
		var done = 0, known = 0, new = 0, bad = 0
		for c in cells {
			switch c.st {
			case .ok(let p): done += 1; if p.how == "catalog" { known += 1 } else { new += 1 }
			case .bad: done += 1; bad += 1
			default: break
			}
		}
		var parts = [T("{done} of {all} photos done", ["done": done, "all": cells.count])]
		if known > 0 { parts.append(T("{n} we know", ["n": known])) }
		if new > 0 { parts.append(T("{n} new to us", ["n": new])) }
		if bad > 0 { parts.append(T("{n} not recognised", ["n": bad])) }
		return Text(parts.joined(separator: " · ")).font(Theme.mono(12.5)).foregroundStyle(Theme.faint)
	}

	@ViewBuilder private func cell(_ c: Cell) -> some View {
		VStack(alignment: .leading, spacing: 6) {
			Image(uiImage: c.image).resizable().scaledToFill().frame(height: 130).frame(maxWidth: .infinity).clipped()
				.clipShape(RoundedRectangle(cornerRadius: 8))
			switch c.st {
			case .wait: Text(T("Waiting…")).font(Theme.sans(13)).foregroundStyle(Theme.faint)
			case .up: HStack(spacing: 6) { ProgressView().controlSize(.small); Text(T("Looking at your bottle…")).font(Theme.sans(13)).foregroundStyle(Theme.soft) }
			case .saving: HStack(spacing: 6) { ProgressView().controlSize(.small); Text(T("Saving…")).font(Theme.sans(13)).foregroundStyle(Theme.soft) }
			case .bad(let e):
				Text(e).font(Theme.sans(13)).foregroundStyle(Theme.acc).fixedSize(horizontal: false, vertical: true)
				Button(T("Dismiss")) { cells.removeAll { $0.id == c.id } }.font(Theme.sans(13)).buttonStyle(.plain).foregroundStyle(Theme.soft).underline()
			case .ok(let p):
				Text(p.name).font(Theme.sans(14.5, .semibold)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
				Text(p.how == "catalog" ? (p.had ? T("Already in Your Bar") : T("Added to Your Bar")) : T("New to us: added with your photo"))
					.font(Theme.sans(12.5)).foregroundStyle(p.how == "catalog" ? Theme.green : Theme.soft)
				HStack(spacing: 14) {
					Button(T("Wrong name?")) { fixName = p.name; fixing = c.id }
					Button(T("Undo")) { undoing = c.id }
				}.font(Theme.sans(13)).buttonStyle(.plain).foregroundStyle(Theme.acc)
			}
		}
		.padding(8)
		.overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
	}

	// MARK: sending

	private func add(_ imgs: [UIImage]) {
		var list = imgs
		if list.count > room { tooMany = true; list = Array(list.prefix(max(0, room))) }
		cells += list.map { Cell(image: $0) }
		pump()
	}
	/// three at a time, as the site's page
	private func pump() {
		while busy < 3 && !stopped, let i = cells.firstIndex(where: { $0.st == .wait }) {
			cells[i].st = .up
			busy += 1
			let id = cells[i].id, img = cells[i].image
			Task {
				let r: Result<Member.Placed, Member.BottleError>
				if let jpeg = Self.jpeg(img) { r = await member.addBottle(photo: jpeg) } else { r = .failure(.init(T("Something went wrong. Please try again."))) }
				busy -= 1
				if let j = cells.firstIndex(where: { $0.id == id }) {
					switch r {
					case .success(let p): cells[j].st = .ok(p); changed = true
					case .failure(let e):
						cells[j].st = .bad(e.message)
						// the daily limit: stop sending the rest
						if e.message.contains("tomorrow") { stopped = true }
					}
				}
				pump()
			}
		}
	}
	private func rename(_ id: UUID, _ name: String) {
		guard let i = cells.firstIndex(where: { $0.id == id }), case .ok(let p) = cells[i].st else { return }
		let v = name.trimmingCharacters(in: .whitespaces)
		guard !v.isEmpty, v != p.name else { return }
		cells[i].st = .saving(p)
		Task {
			let n = await member.renameBottle(p, to: v)
			if let j = cells.firstIndex(where: { $0.id == id }) { cells[j].st = .ok(n ?? p) }
			changed = true
		}
	}
	private func undo(_ id: UUID) {
		guard let i = cells.firstIndex(where: { $0.id == id }), case .ok(let p) = cells[i].st else { return }
		cells[i].st = .saving(p)
		Task {
			await member.undoBottle(p)
			cells.removeAll { $0.id == id }
			changed = true
		}
	}
	/// shrunk to 1600px (as the site's page does in the browser)
	static func jpeg(_ img: UIImage) -> Data? {
		let s = min(1, 1600 / max(img.size.width, img.size.height))
		let size = CGSize(width: (img.size.width * s).rounded(), height: (img.size.height * s).rounded())
		let small = UIGraphicsImageRenderer(size: size, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }()).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
		return small.jpegData(compressionQuality: 0.88)
	}
}

/// "Add something homemade" (the photo page's form): a name, what's in it and how it was made,
/// the kind it can stand in for, its strength and sweetness, and a photo if there is one. The
/// site writes its tasting note and finds recipes it suits in the background.
struct HomemadeForm: View {
	var added: () -> Void
	@ObservedObject private var member = Member.shared
	@State private var name = ""
	@State private var made = ""
	@State private var base = ""
	@State private var abv = ""
	@State private var sweet = ""
	@State private var photoItem: PhotosPickerItem?
	@State private var photo: UIImage?
	@State private var busy = false
	@State private var status: (ok: Bool, text: String)?
	private var kinds: [(String, String)] {
		[("", T("Nothing in particular"))] + Store.baseSpirits.map { ($0, Store.spiritLabel($0)) } + BarIndex.kindList.map { ($0.0, T($0.1)) }
	}
	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			Text(T("Add something homemade")).font(Theme.sans(20, .semibold)).foregroundStyle(Theme.ink)
			Text(T("A limoncello, an infused spirit, a liqueur you made: tell us what's in it and we'll describe it and find cocktails it suits."))
				.font(Theme.sans(14.5)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
			field(T("Name")) { TextField(T("e.g. Meyer Lemon Limoncello"), text: $name).textFieldStyle(.roundedBorder) }
			field(T("What's in it, and how you made it")) {
				TextField(T("e.g. vodka with toasted oak chips for three weeks, a little maple syrup"), text: $made, axis: .vertical)
					.lineLimit(3...6).textFieldStyle(.roundedBorder)
			}
			field(T("It can stand in for")) {
				Picker("", selection: $base) { ForEach(kinds, id: \.0) { k, l in Text(l).tag(k) } }.labelsHidden().pickerStyle(.menu)
					.fixedSize().padding(.leading, -12)
			}
			field(T("Alcohol % (if you know)")) { TextField("", text: $abv).keyboardType(.decimalPad).textFieldStyle(.roundedBorder).frame(maxWidth: 110) }
			field(T("How sweet is it?")) {
				Picker("", selection: $sweet) {
					Text(T("Dry")).tag("dry"); Text(T("A little sweet")).tag("medium"); Text(T("Sweet")).tag("sweet")
				}.labelsHidden().pickerStyle(.segmented)
			}
			field(T("A photo of it (optional)")) {
				HStack(spacing: 10) {
					PhotosPicker(selection: $photoItem, matching: .images) { Label(T("Choose a photo"), systemImage: "photo") }.buttonStyle(.bordered)
					if let photo { Image(uiImage: photo).resizable().scaledToFill().frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 6)) }
				}
			}
			Button { submit() } label: { Text(busy ? T("Adding…") : T("Add to Your Bar")) }
				.buttonStyle(.borderedProminent).tint(Theme.acc).disabled(busy)
			if let status {
				Text(status.text).font(Theme.sans(14.5, status.ok ? .semibold : .regular)).foregroundStyle(status.ok ? Theme.ink : Theme.acc)
					.fixedSize(horizontal: false, vertical: true)
			}
		}
		.onChange(of: photoItem) { _, it in
			guard let it else { return }
			Task { if let d = try? await it.loadTransferable(type: Data.self) { photo = UIImage(data: d) } }
		}
	}
	private func field<C: View>(_ label: String, @ViewBuilder _ c: () -> C) -> some View {
		VStack(alignment: .leading, spacing: 5) { Text(label).font(Theme.sans(13.5, .medium)).foregroundStyle(Theme.soft); c() }
	}
	private func submit() {
		let n = name.trimmingCharacters(in: .whitespacesAndNewlines), m = made.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !n.isEmpty, !m.isEmpty else { status = (false, T("Please give it a name and say what it's made from.")); return }
		busy = true; status = nil
		let f = ["name": n, "made_from": m, "base": base, "sweet": sweet, "abv": abv.replacingOccurrences(of: ",", with: ".")]
		let jpeg = photo.flatMap { BottlePhotoSheet.jpeg($0) }
		Task {
			switch await member.addHomemade(f, photo: jpeg) {
			case .success(let p):
				status = (true, T("Added {name} to Your Bar.", ["name": p.name]) + "\n" + T("We're writing its tasting notes and finding recipes it suits. They show in Your Bar in a minute or two."))
				name = ""; made = ""; base = ""; abv = ""; sweet = ""; photo = nil; photoItem = nil
				added()
			case .failure(let e): status = (false, e.message)
			}
			busy = false
		}
	}
}

/// the system camera (UIImagePickerController)
struct CameraPicker: UIViewControllerRepresentable {
	let done: (UIImage?) -> Void
	func makeUIViewController(context: Context) -> UIImagePickerController {
		let p = UIImagePickerController()
		p.sourceType = .camera
		p.delegate = context.coordinator
		return p
	}
	func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}
	func makeCoordinator() -> Coordinator { Coordinator(done) }
	final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
		let done: (UIImage?) -> Void
		init(_ d: @escaping (UIImage?) -> Void) { done = d }
		func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) { done(info[.originalImage] as? UIImage) }
		func imagePickerControllerDidCancel(_ p: UIImagePickerController) { done(nil) }
	}
}
