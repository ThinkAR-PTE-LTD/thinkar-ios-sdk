import SwiftUI

/// The name and password of the Wi-Fi network the glass joins, as form rows.
struct WifiNetworkFields: View {
    @Binding var name: String
    @Binding var password: String

    var body: some View {
        TextField("Network name", text: $name)
            .textContentType(.none)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
        SecureField("Password", text: $password)
    }
}
