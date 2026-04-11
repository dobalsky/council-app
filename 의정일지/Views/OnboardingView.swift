import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var userSettings: UserSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.navy.ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                // App Icon Placeholder
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.15))
                        .frame(width: 110, height: 110)
                    Image(systemName: "calendar.badge.checkmark")
                        .font(.system(size: 52))
                        .foregroundColor(.white)
                }

                // Title & Subtitle
                VStack(spacing: 12) {
                    Text("의정일지")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundColor(.white)

                    Text("의원님의 의정활동을 관리하세요")
                        .font(.system(size: 17))
                        .foregroundColor(.white.opacity(0.8))
                        .multilineTextAlignment(.center)
                }

                Spacer()

                // Input Fields
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("성함")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white.opacity(0.7))
                        TextField("성함을 입력해주세요", text: $userSettings.userName)
                            .font(.system(size: 16))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .background(Color.white.opacity(0.15))
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
                            )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("직함")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white.opacity(0.7))
                        TextField("직함", text: $userSettings.userTitle)
                            .font(.system(size: 16))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .background(Color.white.opacity(0.15))
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
                            )
                    }
                }
                .padding(.horizontal, 32)

                Spacer()

                // Start Button
                Button(action: {
                    userSettings.hasCompletedSetup = true
                    dismiss()
                }) {
                    Text("시작하기")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.navy)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(Color.white)
                        .cornerRadius(16)
                        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
                }
                .padding(.horizontal, 32)
                .disabled(userSettings.userName.trimmingCharacters(in: .whitespaces).isEmpty)
                .opacity(userSettings.userName.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1.0)

                Spacer().frame(height: 20)
            }
        }
        .interactiveDismissDisabled(true)
    }
}

struct OnboardingView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingView()
            .environmentObject(UserSettings())
    }
}
