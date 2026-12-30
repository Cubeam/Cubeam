#if DEBUG
import Foundation

/// `CUBEAM_PRETEND=617,78,10000,3,6900` gives a sandbox the disk of a real Mac: 617 GB with 78 free, every file so many times as large as it is, and so many milliseconds for each folder,
/// and says how many files and folders it holds, so that the page can be seen while the disk is read. Nothing without a sandbox.
struct PretendDisk {
    let space: DiskSpace, times: Int64, pause: useconds_t, entries: Int
    static let now: PretendDisk? = {
        let env = ProcessInfo.processInfo.environment, all = env["CUBEAM_PRETEND"]?.split(separator: ",").compactMap { Double($0) } ?? []
        guard env["CUBEAM_SANDBOX"] != nil, all.count == 5 else { return nil }
        return PretendDisk(space: DiskSpace(total: Int64(all[0] * 1e9), free: Int64(all[1] * 1e9)), times: Int64(all[2]), pause: useconds_t(all[3] * 1000), entries: Int(all[4]))
    }()
    var lister: Census.Lister {
        let (times, pause) = (times, pause)
        return { path, device, buffer, capacity, arrivals, each in
            if pause > 0 { usleep(pause) }
            return Census.lister(path, device, buffer, capacity, arrivals) { e in
                var e = e
                (e.bytes, e.shared) = (e.bytes * times, e.shared * times)
                each(e)
            }
        }
    }
}
#endif
