import CoreServices
import Foundation
import Security
import ServiceManagement

// Up to 0.23.0 Cubeam had another identifier. Its key in the Keychain and its entries for opening at login belong to that one,
// and macOS lets only a program with the same identifier and signature change them. This is that program: it lies in Cubeam.app, and `MoveIn` runs it once.
// The key never leaves it. It goes into a new Keychain item that Cubeam itself may read, and only numbers are printed. Remove it when nobody has 0.23.0 any more.

let old = Bundle.main.bundleIdentifier ?? "", families = (old: "uz.chinni.", new: "uz.cubeam.")
// macOS may start its inner copy once more at login, from an entry nobody took away.
guard CommandLine.arguments.count == 1, old.hasPrefix(families.old), !old.hasSuffix(".menu") else { exit(0) }
let new = families.new + old.dropFirst(families.old.count)
/// Cubeam.app/Contents/Helpers/Cubeam (eski).app: macOS shows that name wherever something of the old identifier is left.
let app = Bundle.main.bundleURL.appending(path: "../../..").standardizedFileURL

func facts(_ code: SecStaticCode) -> [CFString: Any] {
    var info: CFDictionary?
    SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info)
    return info as? [CFString: Any] ?? [:]
}
/// Cubeam, whole, and signed by whoever signed this. A locally signed copy proves nothing, so its key stays where it is.
func isOurs() -> Bool {
    var me: SecCode?, mine: SecStaticCode?, its: SecStaticCode?, rule: SecRequirement?
    guard SecCodeCopySelf([], &me) == errSecSuccess, let me, SecCodeCopyStaticCode(me, [], &mine) == errSecSuccess, let mine,
          let team = facts(mine)[kSecCodeInfoTeamIdentifier] as? String,
          SecStaticCodeCreateWithPath(app as CFURL, [], &its) == errSecSuccess, let its,
          SecRequirementCreateWithString("anchor apple generic and identifier \"\(new)\" and certificate leaf[subject.OU] = \"\(team)\"" as CFString, [], &rule) == errSecSuccess
    else { return false }
    return SecStaticCodeCheckValidity(its, [], rule) == errSecSuccess
}
let ours = isOurs()

func carryKeys() -> String {
    // Nobody is to be asked for a password here.
    SecKeychainSetUserInteractionAllowed(false)
    var found: CFTypeRef?
    let all: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: old + ".assistant", kSecMatchLimit: kSecMatchLimitAll, kSecReturnAttributes: true, kSecReturnRef: true]
    guard SecItemCopyMatching(all as CFDictionary, &found) == errSecSuccess, let items = found as? [[CFString: Any]], !items.isEmpty else { return "no key" }
    var reader: SecTrustedApplication?, access: SecAccess?
    guard ours, SecTrustedApplicationCreateFromPath(app.path, &reader) == errSecSuccess, let reader,
          SecAccessCreate("Cubeam" as CFString, [reader] as CFArray, &access) == errSecSuccess, let access else { return "keys stay" }
    var carried = 0
    for item in items {
        guard let account = item[kSecAttrAccount] as? String, let ref = item[kSecValueRef] else { continue }
        var data: CFTypeRef?
        let one: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: old + ".assistant", kSecAttrAccount: account, kSecReturnData: true]
        guard SecItemCopyMatching(one as CFDictionary, &data) == errSecSuccess, let key = data as? Data else { continue }
        let label = (item[kSecAttrLabel] as? String)?.split(separator: ": ", maxSplits: 1).last.map { "Cubeam: " + $0 } ?? "Cubeam"
        let fresh: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: new + ".assistant", kSecAttrAccount: account, kSecAttrLabel: label, kSecValueData: key, kSecAttrAccess: access]
        let status = SecItemAdd(fresh as CFDictionary, nil)
        guard status == errSecSuccess || status == errSecDuplicateItem else { continue }
        // `SecItemDelete` refuses an item of the old kind.
        if SecKeychainItemDelete(ref as! SecKeychainItem) == errSecSuccess { carried += 1 }
    }
    return "keys \(carried) of \(items.count)"
}

func leave(_ service: SMAppService) -> String {
    guard [.enabled, .requiresApproval].contains(service.status) else { return "none" }
    do { try service.unregister(); return "gone" } catch { return "failed: \(error.localizedDescription)" }
}

/// Full Disk Access and the like stay with the old identifier, where nobody uses them any more. Only its own two rows go, the new ones are the person's to give.
func forgetPermissions() -> String {
    guard ours else { return "permissions stay" }
    let inner = Bundle.main.bundleURL.appending(path: "Contents/Library/LoginItems/Cubeam (eski).app"), parts = [(old, Bundle.main.bundleURL), (old + ".menu", inner)]
    let gone = parts.filter { id, place in
        // `tccutil` takes only an identifier macOS knows.
        LSRegisterURL(place as CFURL, true)
        let p = Process()
        p.executableURL = URL(filePath: "/usr/bin/tccutil")
        p.arguments = ["reset", "All", id]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }
    return "permissions \(gone.count) of \(parts.count)"
}

let said = [carryKeys(), "login " + leave(.loginItem(identifier: old + ".menu")), "daily look " + leave(.agent(plistName: old + ".watch.plist")), forgetPermissions()]
print(said.joined(separator: ", "))
exit(said.contains { $0.contains("failed") } ? 1 : 0)
