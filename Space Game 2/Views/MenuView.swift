//
//  MenuView.swift
//  Space Game 2
//
//  Created by Aaron Becker on 4/11/19.
//  Copyright © 2019 Aaron Becker. All rights reserved.
//

import Foundation
import UIKit

class MenuView : UIView{
    
    let flagsButton = UIButton()
    let backButton = UIButton()
    let flagScrollView = UIScrollView()
    weak var gameScene: GameScene!
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        
        
        addSubview(flagsButton)
        formatButton(flagsButton)
        flagsButton.addTarget(self, action:#selector(buttonPressed), for: .touchUpInside)
        flagsButton.setTitle("Flags", for: .normal)
        flagsButton.translatesAutoresizingMaskIntoConstraints = false
        flagsButton.centerXAnchor.constraint(equalTo: self.centerXAnchor).isActive = true
        flagsButton.topAnchor.constraint(equalTo: self.safeTopAnchor, constant: 20).isActive = true
        flagsButton.widthAnchor.constraint(equalToConstant: 80).isActive = true
        flagsButton.heightAnchor.constraint(equalToConstant: 30).isActive = true
        
        addSubview(backButton)
        backButton.addTarget(self, action:#selector(buttonPressed), for: .touchUpInside)
        backButton.setImage(UIImage(named: "backIcon"), for: .normal)
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.leftAnchor.constraint(equalTo: self.leftAnchor, constant: 5).isActive = true
        backButton.topAnchor.constraint(equalTo: self.safeTopAnchor, constant: 20).isActive = true
        backButton.widthAnchor.constraint(equalToConstant: 30).isActive = true
        backButton.heightAnchor.constraint(equalToConstant: 30).isActive = true
        
        addSubview(flagScrollView)
        flagScrollView.isHidden = true
        flagScrollView.translatesAutoresizingMaskIntoConstraints = false
        flagScrollView.centerXAnchor.constraint(equalTo: self.centerXAnchor).isActive = true
        flagScrollView.topAnchor.constraint(equalTo: backButton.bottomAnchor, constant: 15).isActive = true
        flagScrollView.widthAnchor.constraint(equalToConstant: 300).isActive = true
        flagScrollView.bottomAnchor.constraint(equalTo: self.safeBottomAnchor, constant: -5).isActive = true
        
        

        
        self.backgroundColor = UIColor.black.withAlphaComponent(0.8)
    }
    
    convenience init(frame: CGRect, gamescene: GameScene)
    {
        self.init(frame: frame)
        self.gameScene = gamescene
        
    }
    
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func formatButton(_ button: UIButton)
    {
        button.setTitleColor(UIColor.white, for: .normal)
        button.tintColor = UIColor.black
        button.backgroundColor = UIColor("000000").withAlphaComponent(0.8)
        button.setBackgroundColor(color: UIColor("111111").withAlphaComponent(1.0), forState: UIControl.State.highlighted)
        button.layer.cornerRadius = 12
        button.layer.borderWidth = 1
        button.layer.borderColor = UIColor.white.cgColor
    }
    
    @objc private func buttonPressed(_ button: UIButton) {
        if button == backButton {
            if flagScrollView.isHidden {
                gameScene.hideMenu()
            } else {
                flagScrollView.isHidden = true
                flagsButton.isHidden = false
            }
            return
        }

        for subview in flagScrollView.subviews {
            subview.removeFromSuperview()
        }

        let flags = gameScene.flags.sorted {
            if $0.value == $1.value { return $0.key < $1.key }
            return $0.value < $1.value
        }
        flagsButton.isHidden = true
        flagScrollView.isHidden = false
        flagScrollView.setContentOffset(.zero, animated: false)

        let spacing: CGFloat = 120
        flagScrollView.contentSize = CGSize(width: 300, height: spacing * CGFloat(max(1, flags.count)))

        if flags.isEmpty {
            let message = UILabel(frame: CGRect(x: 5, y: 0, width: 290, height: 60))
            message.text = "Land on a destination to collect its flag."
            message.numberOfLines = 2
            message.textColor = .white
            message.font = UIFont(name: "Courier", size: 16)
            flagScrollView.addSubview(message)
        }

        for (index, flag) in flags.enumerated() {
            let name = flag.key
            let top = CGFloat(index) * spacing
            let imageView = UIImageView(frame: CGRect(x: 0, y: top, width: 190, height: 100))
            imageView.image = UIImage(named: "\(name) Flag (v0,3 edition)") ?? UIImage(named: "FlagNotFound")
            flagScrollView.addSubview(imageView)

            let label = UILabel(frame: CGRect(x: 195, y: top, width: 100, height: 100))
            label.font = UIFont(name: "Courier", size: 16)
            label.numberOfLines = 5
            label.text = name
            label.textColor = .white
            flagScrollView.addSubview(label)
        }
    }
}
