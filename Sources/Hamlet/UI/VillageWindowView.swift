import SwiftUI
import SpriteKit

struct VillageWindowView: View {
    let controller: AppController
    @State private var scene: VillageScene = {
        let s = VillageScene(size: ScenePlan.sceneSize)
        s.scaleMode = .aspectFill
        return s
    }()

    var body: some View {
        SpriteView(scene: scene)
            .ignoresSafeArea()
            .navigationTitle(controller.state.villageName ?? "Hamlet")
            .onAppear { scene.sync(state: controller.state) }
            .onChange(of: controller.state) { _, newState in
                scene.sync(state: newState)
            }
    }
}
