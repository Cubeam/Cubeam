import Foundation

public extension NSError {
    /// The internet is not there, or was lost half-way. Whoever loads something for the app may wrap that into an error of its own.
    var isLostConnection: Bool {
        if domain == NSURLErrorDomain {
            return [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorTimedOut, NSURLErrorCannotFindHost,
                    NSURLErrorCannotConnectToHost, NSURLErrorDNSLookupFailed, NSURLErrorDataNotAllowed, NSURLErrorInternationalRoamingOff].contains(code)
        }
        return (userInfo[NSUnderlyingErrorKey] as? NSError)?.isLostConnection ?? false
    }
}
