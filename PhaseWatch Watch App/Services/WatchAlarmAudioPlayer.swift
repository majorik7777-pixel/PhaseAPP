//
//  WatchAlarmAudioPlayer.swift
//  PhaseWatch Watch App
//
//  Created by Claude on 11.01.2026.
//

import Foundation
import AVFoundation
import WatchKit
import Combine

/// Manages continuous alarm sound playback on Apple Watch
/// Uses AVAudioPlayer with numberOfLoops for seamless looping
@MainActor
final class WatchAlarmAudioPlayer: ObservableObject {

    static let shared = WatchAlarmAudioPlayer()

    // MARK: - Published State

    @Published private(set) var isPlaying = false

    // MARK: - Private Properties

    private var audioPlayer: AVAudioPlayer?
    private var audioSession: AVAudioSession?

    private init() {}

    // MARK: - Public Methods

    /// Start playing alarm sound in a loop
    func startAlarmSound() {
        guard !isPlaying else {
            print("WatchAlarmAudioPlayer: Already playing")
            return
        }

        print("WatchAlarmAudioPlayer: Starting alarm sound...")

        // Configure audio session for playback
        configureAudioSession()

        // Find alarm sound file
        guard let soundURL = findAlarmSoundFile() else {
            print("WatchAlarmAudioPlayer: Alarm sound file not found, falling back to system sounds")
            startFallbackSounds()
            return
        }

        do {
            // Create AVAudioPlayer for looping playback
            let player = try AVAudioPlayer(contentsOf: soundURL)
            player.numberOfLoops = -1  // Loop indefinitely
            player.volume = 1.0
            player.prepareToPlay()
            player.play()

            audioPlayer = player
        } catch {
            print("WatchAlarmAudioPlayer: Failed to create audio player: \(error)")
            startFallbackSounds()
            return
        }

        isPlaying = true
        print("WatchAlarmAudioPlayer: Alarm sound started successfully")
    }

    /// Stop alarm sound playback
    func stopAlarmSound() {
        print("WatchAlarmAudioPlayer: Stopping alarm sound...")

        audioPlayer?.stop()
        audioPlayer = nil

        // Deactivate audio session
        try? audioSession?.setActive(false)

        isPlaying = false
        print("WatchAlarmAudioPlayer: Alarm sound stopped")
    }

    // MARK: - Private Methods

    private func configureAudioSession() {
        do {
            audioSession = AVAudioSession.sharedInstance()

            // Set category for alarm playback
            try audioSession?.setCategory(
                .playback,
                mode: .default,
                options: [.mixWithOthers]
            )

            // Activate session
            try audioSession?.setActive(true)

            print("WatchAlarmAudioPlayer: Audio session configured")
        } catch {
            print("WatchAlarmAudioPlayer: Failed to configure audio session: \(error)")
        }
    }

    private func findAlarmSoundFile() -> URL? {
        // Try different file formats
        let formats = ["caf", "wav", "mp3", "m4a", "aiff"]

        for format in formats {
            if let url = Bundle.main.url(forResource: "alarm", withExtension: format) {
                print("WatchAlarmAudioPlayer: Found alarm.\(format)")
                return url
            }
        }

        // Also try "alarm_sound" naming
        for format in formats {
            if let url = Bundle.main.url(forResource: "alarm_sound", withExtension: format) {
                print("WatchAlarmAudioPlayer: Found alarm_sound.\(format)")
                return url
            }
        }

        return nil
    }

    /// Fallback to system sounds if no custom sound file available
    private func startFallbackSounds() {
        isPlaying = true

        // Play system notification sound repeatedly
        playSystemSoundLoop()
    }

    private func playSystemSoundLoop() {
        guard isPlaying else { return }

        // Play system notification sound
        WKInterfaceDevice.current().play(.notification)

        // Schedule next sound
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.playSystemSoundLoop()
        }
    }
}
