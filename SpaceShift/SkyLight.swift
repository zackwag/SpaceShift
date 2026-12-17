import Cocoa

// MARK: - SkyLight private framework bindings

let skylight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW)!

let CGSMainConnectionID = unsafeBitCast(
    dlsym(skylight, "CGSMainConnectionID"),
    to: (@convention(c) () -> Int).self
)
let CGSCopyManagedDisplaySpaces = unsafeBitCast(
    dlsym(skylight, "CGSCopyManagedDisplaySpaces"),
    to: (@convention(c) (Int) -> CFArray).self
)

// SLSProcessAssignToSpace: moves all windows of a process to a space.
// Works on macOS 27 with SIP enabled. Returns CGError (0 = success).
let SLSProcessAssignToSpace = unsafeBitCast(
    dlsym(skylight, "SLSProcessAssignToSpace"),
    to: (@convention(c) (Int, pid_t, Int) -> Int32).self
)

struct SpaceInfo: Identifiable {
    let id: Int          // ManagedSpaceID
    let globalIndex: Int // 1-based across all displays
    let displayIndex: Int
    let displayName: String
    let displayUUID: String
}

struct DisplayInfo: Identifiable {
    let id: String       // UUID
    let index: Int
    let name: String
    let spaces: [SpaceInfo]
}

func getDisplays() -> [DisplayInfo] {
    let cid = CGSMainConnectionID()
    let displays = CGSCopyManagedDisplaySpaces(cid) as! [[String: Any]]
    var result: [DisplayInfo] = []
    var globalIdx = 1

    for (di, d) in displays.enumerated() {
        let uuid = d["Display Identifier"] as? String ?? "unknown"
        let screenName = NSScreen.screens.first(where: { screen in
            let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! CGDirectDisplayID
            if let screenUUID = CGDisplayCreateUUIDFromDisplayID(num) {
                return CFUUIDCreateString(nil, screenUUID.takeRetainedValue()) as String == uuid
            }
            return false
        })?.localizedName ?? uuid

        var spaces: [SpaceInfo] = []
        for s in (d["Spaces"] as? [[String: Any]] ?? []) {
            if let sid = s["ManagedSpaceID"] as? Int {
                spaces.append(SpaceInfo(
                    id: sid, globalIndex: globalIdx, displayIndex: di,
                    displayName: screenName, displayUUID: uuid
                ))
                globalIdx += 1
            }
        }
        result.append(DisplayInfo(id: uuid, index: di, name: screenName, spaces: spaces))
    }
    return result
}

func getAllSpaces() -> [SpaceInfo] {
    getDisplays().flatMap(\.spaces)
}

/// Move all windows of a process to a space. Returns 0 on success.
func assignProcessToSpace(pid: pid_t, spaceID: Int) -> Int32 {
    let cid = CGSMainConnectionID()
    return SLSProcessAssignToSpace(cid, pid, spaceID)
}
