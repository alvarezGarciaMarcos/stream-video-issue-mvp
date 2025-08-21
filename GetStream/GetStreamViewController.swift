//
//  ViewController.swift
//  GetStream
//
//  Created by Marcos Álvarez García on 11/2/25.
//

import UIKit
import Combine
import StreamVideo
import StreamVideoUIKit
import OSLog
import AVFAudio
import Fakery

class GetStreamViewController: UIViewController {
    private var cancellables: Set<AnyCancellable> = []
    
    private lazy var faker: Faker = Faker()
    
    private var currentUser: User?
    private var client: StreamVideo?
    
    private lazy var callViewController: CallViewController = {
        let callViewController = CallViewController()
        return callViewController
    }()
    
    private lazy var usernameTextField: UITextField = {
        let textField = UITextField(frame: .zero)
        textField.text = self.faker.name.name()
        textField.translatesAutoresizingMaskIntoConstraints = false
        return textField
    }()
    
    private lazy var callIDTextField: UITextField = {
        let textField = UITextField(frame: .zero)
        textField.text = Constants.GetStream.callId
        textField.translatesAutoresizingMaskIntoConstraints = false
        return textField
    }()
    
    private lazy var initCallButton: UIButton = {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle("Init Call", for: .normal)
        button.addTarget(self,
                         action: #selector(self.handleInitCallButtonPressed(_:)),
                         for: .touchUpInside)
        return button
    }()
    
    private lazy var joinCallButton: UIButton = {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle("Join Call", for: .normal)
        button.addTarget(self,
                         action: #selector(self.handleJoinCallButtonPressed(_:)),
                         for: .touchUpInside)
        return button
    }()

    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        
        self.setupView()
    }
    
    private func setupView() {
        // Add the callID textField
        self.view.addSubview(self.usernameTextField)
        self.view.addSubview(self.callIDTextField)
        self.view.addSubview(self.initCallButton)
        self.view.addSubview(self.joinCallButton)

        NSLayoutConstraint.activate([
            self.usernameTextField.leadingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.leadingAnchor),
            self.usernameTextField.trailingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.trailingAnchor),
            self.usernameTextField.centerYAnchor.constraint(equalTo: self.view.centerYAnchor),
            
            self.callIDTextField.leadingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.leadingAnchor),
            self.callIDTextField.trailingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.trailingAnchor),
            self.callIDTextField.topAnchor.constraint(equalTo: self.usernameTextField.bottomAnchor, constant: 8),
            
            self.initCallButton.trailingAnchor.constraint(equalTo: self.view.centerXAnchor, constant: -12),
            self.initCallButton.leadingAnchor.constraint(greaterThanOrEqualTo: self.view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            self.initCallButton.topAnchor.constraint(equalTo: self.callIDTextField.bottomAnchor, constant: 8),
            
            self.joinCallButton.leadingAnchor.constraint(equalTo: self.view.centerXAnchor, constant: 12),
            self.joinCallButton.topAnchor.constraint(equalTo: self.callIDTextField.bottomAnchor, constant: 8),
            self.joinCallButton.trailingAnchor.constraint(lessThanOrEqualTo: self.view.safeAreaLayoutGuide.trailingAnchor, constant: -12)

        ])
    }
    
    @objc func handleInitCallButtonPressed(_ sender: UIButton) {
        if let callID = self.callIDTextField.text {
            self.initCall(withCallID: callID)
        }
    }
    
    @objc func handleJoinCallButtonPressed(_ sender: UIButton) {
        if let callID = self.callIDTextField.text {
            self.joinCall(withCallID: callID)
        }
    }
    
    private func setupClient() {
        let user = User(id: self.usernameTextField.text ?? Constants.GetStream.userId)
        let client = StreamVideo(apiKey: Constants.GetStream.apiKey,
                                 user: user,
                                 token: .init(stringLiteral: Constants.GetStream.token))
        
        client
            .state
            .$activeCall
            .receive(on: DispatchQueue.main)
            .sink { [weak self] activeCall in
                if activeCall == nil { // The call ended
                    self?.usernameTextField.isHidden = false
                    self?.callIDTextField.isHidden = false
                    self?.initCallButton.isHidden = false
                    self?.joinCallButton.isHidden = false
                    
                } else {
                    self?.usernameTextField.isHidden = true
                    self?.callIDTextField.isHidden = false
                    self?.callIDTextField.isHidden = true
                    self?.initCallButton.isHidden = true
                    self?.joinCallButton.isHidden = true
                }
                self?.callViewController.viewModel.setActiveCall(activeCall)
            }
            .store(in: &self.cancellables)
        
        self.currentUser = user
        self.client = client
    }

    
    /**
     Start a call with a particular callID
     */
    private func initCall(withCallID callID: String) {
        self.setupClient()
        
        guard let user = self.currentUser else { return }
        DispatchQueue.main.async {
            self.setupCallView()
            let members: [Member] = [
                .init(user: user)
            ]
            
            self.callViewController.viewModel.startCall(callType: .default,
                                                        callId: callID,
                                                        members: members)
        }
    }
    
    private func joinCall(withCallID callID: String) {
        self.setupClient()
        
        DispatchQueue.main.async {
            self.setupCallView()
            
            if let client = self.client,
               let callID = self.callIDTextField.text {
                let callSettings = CallSettings(audioOn: true, videoOn: true, speakerOn: true, audioOutputOn: true)
                let call = client.call(callType: .default, callId: callID, callSettings: callSettings)
                let policy = DefaultAudioSessionPolicy()
                
                Task { [weak self] in
                    await call.updateAudioSessionPolicy(policy)
                    try await call.join(create: false)
                    self?.callViewController.viewModel.setActiveCall(call)
                }
            }
        }
    }
    
    private func setupCallView() {
        self.callViewController.view.translatesAutoresizingMaskIntoConstraints = false
        
        // ViewController containment
        self.addChild(self.callViewController)
        self.view.addSubview(self.callViewController.view)
        self.callViewController.didMove(toParent: self)
        
        NSLayoutConstraint.activate([
            self.callViewController.view.leadingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.leadingAnchor),
            self.callViewController.view.trailingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.trailingAnchor),
            self.callViewController.view.topAnchor.constraint(equalTo: self.view.topAnchor),
            self.callViewController.view.bottomAnchor.constraint(equalTo: self.view.bottomAnchor),
        ])
        
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}
