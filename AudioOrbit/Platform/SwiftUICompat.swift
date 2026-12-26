import SwiftUI

/// Alias for SwiftUI's `State` property wrapper that resolves directly to
/// the wrapper type instead of the `State()` macro attribute.
///
/// Xcode ships the `SwiftUIMacros` compiler plugin required by the macro
/// spelling. Command Line Tools does not, so local CI uses this alias to
/// type-check and build with `swiftc` while producing the same `State<Value>`
/// storage in the view struct.
typealias ZQState<Value> = SwiftUI.State<Value>
