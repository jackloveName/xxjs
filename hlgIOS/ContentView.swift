import SwiftUI
import Playgrounds

struct ContentView: View {
    var body: some View {
        MainTabView()
            .background(KeyboardDismissOnTap())
    }
}

#Preview {
    ContentView()
}

#Playground {
    _ = 1 + 2
}
