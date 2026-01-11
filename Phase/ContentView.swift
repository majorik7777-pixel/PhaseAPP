//
//  ContentView.swift
//  Phase
//
//  Created by Максим Емельянов on 18.12.2025.
//

import SwiftUI
import SwiftData
import PhaseShared

struct ContentView: View {
    @Query(sort: \Alarm.time) private var alarms: [Alarm]

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                Image(systemName: "applewatch")
                    .font(.system(size: 80))
                    .foregroundStyle(.blue)

                VStack(spacing: 12) {
                    Text("Phase")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Умный будильник для Apple Watch")
                        .font(.headline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                Spacer()

                VStack(spacing: 16) {
                    if alarms.isEmpty {
                        Text("Откройте приложение на Apple Watch для создания первого будильника")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Ваши будильники:")
                                .font(.headline)

                            ForEach(alarms.prefix(3)) { alarm in
                                HStack {
                                    Text(alarm.time, style: .time)
                                        .font(.title3)
                                        .fontWeight(.semibold)
                                    Text(alarm.label)
                                        .foregroundColor(.secondary)
                                    Spacer()
                                    if alarm.isEnabled {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.green)
                                    }
                                }
                                .padding()
                                .background(Color(.secondarySystemBackground))
                                .cornerRadius(12)
                            }

                            if alarms.count > 3 {
                                Text("И еще \(alarms.count - 3)...")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding()
                    }

                    Text("📱 Полноценный iPhone UI будет добавлен в следующей версии")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Phase")
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Alarm.self, UserSettings.self], inMemory: true)
}
