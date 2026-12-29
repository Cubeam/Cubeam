import Foundation
import CoreBluetooth
import IOBluetooth

/// Joins a Bluetooth device this Mac already knows, or lets it go. macOS asks for the permission the first time it is really used, never before.
public enum GadgetLink {
    public enum Answer: Sendable, Equatable { case done, forbidden, failed }

    public static func set(_ address: String, on: Bool) async -> Answer {
        // macOS joins what it knows by itself, perhaps a moment before the press. Seeing that needs no permission, so nothing is asked in vain.
        if await isDone(address, on: on) { return .done }
        // Without this line in the property list macOS ends the program that asks.
        guard Bundle.main.object(forInfoDictionaryKey: "NSBluetoothAlwaysUsageDescription") != nil else { return .forbidden }
        if CBManager.authorization == .notDetermined { await Permission().ask() }
        if [.denied, .restricted].contains(CBManager.authorization) { return .forbidden }
        // The device answers when it likes, and the call waits for it.
        return await withCheckedContinuation { c in
            DispatchQueue.global(qos: .userInitiated).async {
                guard let device = IOBluetoothDevice(addressString: address), device.isPaired() else { c.resume(returning: CBManager.authorization == .denied ? .forbidden : .failed); return }
                if device.isConnected() == on { c.resume(returning: .done); return }
                let code = on ? device.openConnection() : device.closeConnection()
                for _ in 0..<20 where device.isConnected() != on { usleep(150_000) }
                c.resume(returning: device.isConnected() == on ? .done : code == kIOReturnNotPermitted ? .forbidden : .failed)
            }
        }
    }

    private static func isDone(_ address: String, on: Bool) async -> Bool {
        await withCheckedContinuation { c in
            DispatchQueue.global(qos: .userInitiated).async { c.resume(returning: Gadget.wireless()?.first { $0.id == address }?.isConnected == on) }
        }
    }

    /// Raises macOS's question and waits for the answer: a device asked for before it would look like a stranger.
    private final class Permission: NSObject, CBCentralManagerDelegate, @unchecked Sendable {
        private let queue = DispatchQueue(label: "uz.cubeam.bluetooth")
        private var manager: CBCentralManager?, waiting: CheckedContinuation<Void, Never>?

        func ask() async {
            await withCheckedContinuation { c in
                queue.async {
                    self.waiting = c
                    self.manager = CBCentralManager(delegate: self, queue: self.queue, options: [CBCentralManagerOptionShowPowerAlertKey: false])
                    // Somebody may leave the question open and go away.
                    self.queue.asyncAfter(deadline: .now() + 120) { self.end() }
                }
            }
        }
        func centralManagerDidUpdateState(_ central: CBCentralManager) { if CBManager.authorization != .notDetermined { end() } }
        private func end() {
            waiting?.resume()
            waiting = nil
            manager = nil
        }
    }
}
