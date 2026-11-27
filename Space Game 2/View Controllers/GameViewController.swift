import SpriteKit
import UIKit

final class GameViewController: UIViewController {
    override func loadView() {
        view = SKView()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let gameView = view as? SKView, !gameView.bounds.isEmpty, gameView.scene == nil else { return }

        gameView.ignoresSiblingOrder = true
        let scene = GameScene(size: gameView.bounds.size)
        scene.scaleMode = .resizeFill
        gameView.presentScene(scene)
    }

    func resume() {
        guard isViewLoaded else { return }
        ((view as? SKView)?.scene as? GameScene)?.resume()
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        traitCollection.userInterfaceIdiom == .pad ? .all : .portrait
    }
    override var prefersStatusBarHidden: Bool { true }
}
